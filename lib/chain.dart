import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:wallet/wallet.dart' show EthereumAddress, EtherAmount;
import 'package:web3dart/web3dart.dart';

const _vaultAbi = '''[
 {"type":"function","name":"owner","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"address"}]},
 {"type":"function","name":"guardian","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"address"}]},
 {"type":"function","name":"frozen","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"bool"}]},
 {"type":"function","name":"balance","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"uint256"}]},
 {"type":"function","name":"remainingToday","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"uint256"}]},
 {"type":"function","name":"maxPerPayment","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"uint256"}]},
 {"type":"function","name":"maxPerDay","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"uint256"}]},
 {"type":"function","name":"expiry","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"uint64"}]},
 {"type":"function","name":"minSellerScore","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"uint8"}]},
 {"type":"function","name":"freeze","stateMutability":"nonpayable","inputs":[],"outputs":[]},
 {"type":"event","name":"FrozenSet","anonymous":false,"inputs":[{"name":"frozen","type":"bool","indexed":false},{"name":"by","type":"address","indexed":true}]}
]''';

const _factoryAbi = '''[
 {"type":"function","name":"vaultsOf","stateMutability":"view","inputs":[{"name":"owner","type":"address"}],"outputs":[{"name":"","type":"address[]"}]}
]''';

/// Gas limit used for freeze(), and to estimate how many freezes the phone can afford.
const freezeGasLimit = 60000;

/// Everything the Vault screen shows, read straight from the chain.
class VaultState {
  const VaultState({
    required this.balance,
    required this.frozen,
    required this.remainingToday,
    required this.maxPerPayment,
    required this.maxPerDay,
    required this.expiry,
    required this.minSellerScore,
    required this.guardian,
    required this.frozenBy,
    required this.gasBalance,
    required this.gasPrice,
  });

  final BigInt balance, remainingToday, maxPerPayment, maxPerDay;
  final bool frozen;
  final DateTime expiry;
  final int minSellerScore;
  final EthereumAddress guardian;

  /// Who sent the latest freeze, if found in recent blocks.
  final EthereumAddress? frozenBy;

  /// The phone's own native balance (for gas), and the current gas price.
  final BigInt gasBalance, gasPrice;

  /// About how many freezes the phone's gas pays for.
  int get freezesLeft {
    final cost = gasPrice * BigInt.from(freezeGasLimit);
    if (cost == BigInt.zero) return 99;
    return (gasBalance ~/ cost).toInt();
  }
}

/// Read access to the chain, plus the guardian's single write: freeze().
class Chain {
  Chain(Uri rpc) : _client = Web3Client(rpc.toString(), http.Client());

  final Web3Client _client;

  static final _vaultContractAbi = ContractAbi.fromJson(_vaultAbi, 'CustosVault');

  DeployedContract _vault(String a) => DeployedContract(_vaultContractAbi, EthereumAddress.fromHex(a));

  Future<List<dynamic>> _call(DeployedContract c, String fn, [List<dynamic> p = const []]) =>
      _client.call(contract: c, function: c.function(fn), params: p);

  Future<T> _one<T>(String vault, String fn) async => (await _call(_vault(vault), fn)).first as T;

  Future<int> chainId() async => (await _client.getChainId()).toInt();

  Future<bool> hasCode(String address) async =>
      (await _client.getCode(EthereumAddress.fromHex(address))).isNotEmpty;

  Future<EthereumAddress> ownerOf(String vault) => _one<EthereumAddress>(vault, 'owner');

  Future<EthereumAddress> guardianOf(String vault) => _one<EthereumAddress>(vault, 'guardian');

  /// The factory's list of vaults for [owner].
  Future<List<EthereumAddress>> vaultsOf(String factory, EthereumAddress owner) async {
    final c = DeployedContract(
        ContractAbi.fromJson(_factoryAbi, 'CustosFactory'), EthereumAddress.fromHex(factory));
    final out = (await _call(c, 'vaultsOf', [owner])).first as List;
    return out.cast<EthereumAddress>();
  }

  /// Reads the whole Vault screen in parallel.
  Future<VaultState> vaultState(String vault, EthereumAddress me) async {
    final r = await Future.wait<dynamic>([
      _one<BigInt>(vault, 'balance'),
      _one<bool>(vault, 'frozen'),
      _one<BigInt>(vault, 'remainingToday'),
      _one<BigInt>(vault, 'maxPerPayment'),
      _one<BigInt>(vault, 'maxPerDay'),
      _one<BigInt>(vault, 'expiry'),
      _one<BigInt>(vault, 'minSellerScore'),
      _one<EthereumAddress>(vault, 'guardian'),
      _client.getBalance(me),
      _client.getGasPrice(),
    ]);
    final frozen = r[1] as bool;
    return VaultState(
      balance: r[0] as BigInt,
      frozen: frozen,
      remainingToday: r[2] as BigInt,
      maxPerPayment: r[3] as BigInt,
      maxPerDay: r[4] as BigInt,
      expiry: DateTime.fromMillisecondsSinceEpoch((r[5] as BigInt).toInt() * 1000, isUtc: true),
      minSellerScore: (r[6] as BigInt).toInt(),
      guardian: r[7] as EthereumAddress,
      frozenBy: frozen ? await _lastFreezer(vault) : null,
      gasBalance: (r[8] as EtherAmount).getInWei,
      gasPrice: (r[9] as EtherAmount).getInWei,
    );
  }

  /// Finds who sent the latest FrozenSet(true) in the last 1,000 blocks
  /// (the Aevum RPC limit). Returns null if it is older than that.
  Future<EthereumAddress?> _lastFreezer(String vault) async {
    try {
      final c = _vault(vault);
      final ev = c.event('FrozenSet');
      final head = await _client.getBlockNumber();
      final logs = await _client.getLogs(FilterOptions.events(
        contract: c,
        event: ev,
        fromBlock: BlockNum.exact(head > 999 ? head - 999 : 0),
        toBlock: const BlockNum.current(),
      ));
      for (final log in logs.reversed) {
        final d = ev.decodeResults(log.topics!, log.data!);
        if (d[0] == true) return d[1] as EthereumAddress;
      }
    } catch (_) {
      // Not critical: the screen then just says "Frozen".
    }
    return null;
  }

  /// Sends freeze() from the guardian key (legacy transaction, which the
  /// Aevum fork needs) and waits until it is mined. Throws on failure.
  Future<String> freeze(String vault, EthPrivateKey key, int chainId) async {
    final c = _vault(vault);
    final hash = await _client.sendTransaction(
      key,
      Transaction.callContract(
        contract: c,
        function: c.function('freeze'),
        parameters: const [],
        maxGas: freezeGasLimit,
      ),
      chainId: chainId,
    );
    for (var i = 0; i < 60; i++) {
      final receipt = await _client.getTransactionReceipt(hash);
      if (receipt != null) {
        if (receipt.status == false) throw StateError('The freeze transaction was rejected by the vault.');
        return hash;
      }
      await Future.delayed(const Duration(seconds: 1));
    }
    throw TimeoutException('The network did not confirm the freeze in time.');
  }

  void dispose() => _client.dispose();
}

/// Formats a token amount with [decimals] (tUSD8 has 6) as "3.00".
String formatUnits(BigInt v, {int decimals = 6, int places = 2}) {
  final s = v.toString().padLeft(decimals + 1, '0');
  final whole = s.substring(0, s.length - decimals);
  final frac = s.substring(s.length - decimals).padRight(places, '0').substring(0, places);
  return places == 0 ? whole : '$whole.$frac';
}
