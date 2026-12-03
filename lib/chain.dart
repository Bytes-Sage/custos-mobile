import 'package:http/http.dart' as http;
import 'package:wallet/wallet.dart' show EthereumAddress;
import 'package:web3dart/web3dart.dart';

const _vaultAbi = '''[
 {"type":"function","name":"owner","stateMutability":"view","inputs":[],"outputs":[{"type":"address"}]},
 {"type":"function","name":"guardian","stateMutability":"view","inputs":[],"outputs":[{"type":"address"}]},
 {"type":"function","name":"frozen","stateMutability":"view","inputs":[],"outputs":[{"type":"bool"}]}
]''';

const _factoryAbi = '''[
 {"type":"function","name":"vaultsOf","stateMutability":"view","inputs":[{"name":"owner","type":"address"}],"outputs":[{"type":"address[]"}]}
]''';

/// Read-only access to the chain.
class Chain {
  Chain(Uri rpc) : _client = Web3Client(rpc.toString(), http.Client());

  final Web3Client _client;

  DeployedContract _vault(String a) => DeployedContract(
      ContractAbi.fromJson(_vaultAbi, 'CustosVault'), EthereumAddress.fromHex(a));

  Future<List<dynamic>> _call(DeployedContract c, String fn, [List<dynamic> p = const []]) =>
      _client.call(contract: c, function: c.function(fn), params: p);

  Future<int> chainId() async => (await _client.getChainId()).toInt();

  Future<EthereumAddress> ownerOf(String vault) async =>
      (await _call(_vault(vault), 'owner')).first as EthereumAddress;

  Future<EthereumAddress> guardianOf(String vault) async =>
      (await _call(_vault(vault), 'guardian')).first as EthereumAddress;

  /// The factory's list of vaults for [owner].
  Future<List<EthereumAddress>> vaultsOf(String factory, EthereumAddress owner) async {
    final c = DeployedContract(
        ContractAbi.fromJson(_factoryAbi, 'CustosFactory'), EthereumAddress.fromHex(factory));
    final out = (await _call(c, 'vaultsOf', [owner])).first as List;
    return out.cast<EthereumAddress>();
  }

  void dispose() => _client.dispose();
}
