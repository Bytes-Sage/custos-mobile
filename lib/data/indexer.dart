import 'package:wallet/wallet.dart' show EthereumAddress;
import 'package:web3dart/web3dart.dart';

/// ABI pieces the indexer and the Rules/Sellers screens need.
const _escrowAbi = '''[
 {"type":"event","name":"EscrowOpened","anonymous":false,"inputs":[{"name":"id","type":"uint256","indexed":true},{"name":"vault","type":"address","indexed":true},{"name":"seller","type":"address","indexed":true},{"name":"agent","type":"address","indexed":false},{"name":"amount","type":"uint256","indexed":false},{"name":"deliverBy","type":"uint64","indexed":false}]},
 {"type":"event","name":"EscrowDelivered","anonymous":false,"inputs":[{"name":"id","type":"uint256","indexed":true},{"name":"receiptHash","type":"bytes32","indexed":false},{"name":"reviewEndsAt","type":"uint64","indexed":false}]},
 {"type":"event","name":"EscrowReleased","anonymous":false,"inputs":[{"name":"id","type":"uint256","indexed":true},{"name":"seller","type":"address","indexed":true},{"name":"amount","type":"uint256","indexed":false},{"name":"byAgent","type":"bool","indexed":false}]},
 {"type":"event","name":"EscrowRefunded","anonymous":false,"inputs":[{"name":"id","type":"uint256","indexed":true},{"name":"vault","type":"address","indexed":true},{"name":"amount","type":"uint256","indexed":false},{"name":"rejected","type":"bool","indexed":false},{"name":"reasonHash","type":"bytes32","indexed":false}]}
]''';

const _adapterAbi = '''[
 {"type":"function","name":"scoreOf","stateMutability":"view","inputs":[{"name":"seller","type":"address"}],"outputs":[{"name":"","type":"uint8"}]},
 {"type":"event","name":"FeedbackRecorded","anonymous":false,"inputs":[{"name":"agentId","type":"uint256","indexed":true},{"name":"seller","type":"address","indexed":true},{"name":"escrowId","type":"uint256","indexed":true},{"name":"score","type":"uint8","indexed":false},{"name":"tag","type":"string","indexed":false}]}
]''';

const _vaultExtraAbi = '''[
 {"type":"function","name":"escrow","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"address"}]},
 {"type":"function","name":"reputation","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"address"}]},
 {"type":"function","name":"mandateHash","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"bytes32"}]},
 {"type":"function","name":"nonce","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"uint256"}]},
 {"type":"function","name":"maxPerPayment","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"uint256"}]},
 {"type":"function","name":"maxPerDay","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"uint256"}]},
 {"type":"function","name":"expiry","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"uint64"}]},
 {"type":"function","name":"minSellerScore","stateMutability":"view","inputs":[],"outputs":[{"name":"","type":"uint8"}]},
 {"type":"function","name":"mandateHashFor","stateMutability":"view","inputs":[{"name":"p","type":"tuple","components":[{"name":"maxPerPayment","type":"uint256"},{"name":"maxPerDay","type":"uint256"},{"name":"expiry","type":"uint64"},{"name":"minSellerScore","type":"uint8"},{"name":"nonce","type":"uint256"}]},{"name":"sellers","type":"address[]"}],"outputs":[{"name":"","type":"bytes32"}]},
 {"type":"event","name":"MandateSet","anonymous":false,"inputs":[{"name":"mandateHash","type":"bytes32","indexed":true},{"name":"nonce","type":"uint256","indexed":true},{"name":"sellers","type":"address[]","indexed":false},{"name":"pqPublicKey","type":"bytes","indexed":false},{"name":"pqSignature","type":"bytes","indexed":false}]}
]''';

enum EscrowStatus { held, delivered, paid, refunded }

/// One step on an escrow's timeline.
class TimelineStep {
  TimelineStep(this.label, this.block, this.tx);
  final String label;
  final int block;
  final String tx;
  DateTime? time;
}

/// One payment through the escrow, built from its events.
class EscrowItem {
  EscrowItem({required this.id, required this.seller, required this.amount, required this.deliverBy});
  final BigInt id;
  final EthereumAddress seller;
  final BigInt amount;
  final DateTime deliverBy;
  EscrowStatus status = EscrowStatus.held;
  bool rejected = false;
  final steps = <TimelineStep>[];

  DateTime? get openedAt => steps.isEmpty ? null : steps.first.time;
  DateTime? get lastAt => steps.isEmpty ? null : steps.last.time;
}

/// A delivery outcome recorded for a seller (100 = delivered, low = refunded).
class Outcome {
  Outcome(this.seller, this.escrowId, this.score, this.block);
  final EthereumAddress seller;
  final BigInt escrowId;
  final int score;
  final int block;
}

/// The latest mandate from MandateSet: its hash, nonce and allowed sellers.
class MandateEvent {
  MandateEvent(this.hash, this.nonce, this.sellers, this.block, this.tx);
  final String hash;
  final BigInt nonce;
  final List<EthereumAddress> sellers;
  final int block;
  final String tx;
}

/// Reads this vault's history from the chain, as the spec says:
/// start at the vault's creation block, 1,000-block chunks (Aevum's limit),
/// re-read the last ~5 blocks each time, ignore duplicates by tx + log index.
class ChainIndex {
  ChainIndex(this._client, String vault, this._deployBlock) : vault = EthereumAddress.fromHex(vault);

  final Web3Client _client;
  final EthereumAddress vault;
  final int _deployBlock;

  static final _escrowC = ContractAbi.fromJson(_escrowAbi, 'CustosEscrow');
  static final _adapterC = ContractAbi.fromJson(_adapterAbi, 'CustosReputationAdapter');
  static final _vaultC = ContractAbi.fromJson(_vaultExtraAbi, 'CustosVault');

  late final DeployedContract _vaultK = DeployedContract(_vaultC, vault);
  DeployedContract? _escrowK, _adapterK;

  int? _start, _last;
  final _seen = <String>{};
  final _blockTimes = <int, DateTime>{};

  /// Escrows newest first.
  final escrows = <String, EscrowItem>{};
  final feedback = <Outcome>[];
  MandateEvent? mandate;

  /// True after the first full scan.
  bool get ready => _last != null;

  /// How far the first scan has got (0..1), for a progress hint.
  double progress = 0;

  List<EscrowItem> get escrowList =>
      escrows.values.toList()..sort((a, b) => b.id.compareTo(a.id));

  Future<void> _init() async {
    if (_escrowK != null) return;
    final e = (await _client.call(contract: _vaultK, function: _vaultK.function('escrow'), params: [])).first
        as EthereumAddress;
    final r = (await _client.call(contract: _vaultK, function: _vaultK.function('reputation'), params: [])).first
        as EthereumAddress;
    _escrowK = DeployedContract(_escrowC, e);
    _adapterK = DeployedContract(_adapterC, r);
  }

  /// Finds the vault's creation block by binary search on "does it have code
  /// yet". Falls back to the deploy block if the RPC can't read old state.
  Future<int> _findStart(int head) async {
    try {
      var lo = _deployBlock, hi = head;
      while (lo < hi) {
        final mid = (lo + hi) ~/ 2;
        final code = await _client.getCode(vault, atBlock: BlockNum.exact(mid));
        if (code.isEmpty) {
          lo = mid + 1;
        } else {
          hi = mid;
        }
      }
      return lo;
    } catch (_) {
      return _deployBlock;
    }
  }

  /// Reads new events up to the chain head. Safe to call repeatedly.
  /// Returns the escrows and feedback that are new since the last call.
  Future<({List<EscrowItem> changed, List<Outcome> newFeedback})> sync() async {
    await _init();
    final head = await _client.getBlockNumber();
    _start ??= await _findStart(head);
    var from = _last == null ? _start! : (_last! - 5).clamp(_start!, head);
    final changed = <String, EscrowItem>{};
    final newFb = <Outcome>[];

    final escrowSigs = [
      for (final n in ['EscrowOpened', 'EscrowDelivered', 'EscrowReleased', 'EscrowRefunded'])
        _hex(_escrowK!.event(n).signature),
    ];
    final fbEv = _adapterK!.event('FeedbackRecorded');
    final mEv = _vaultK.event('MandateSet');

    while (from <= head) {
      final to = (from + 999).clamp(from, head);
      final range = (BlockNum.exact(from), BlockNum.exact(to));
      final results = await Future.wait([
        _client.getLogs(FilterOptions(
            address: _escrowK!.address, fromBlock: range.$1, toBlock: range.$2, topics: [escrowSigs])),
        _client.getLogs(FilterOptions.events(contract: _adapterK!, event: fbEv, fromBlock: range.$1, toBlock: range.$2)),
        _client.getLogs(FilterOptions.events(contract: _vaultK, event: mEv, fromBlock: range.$1, toBlock: range.$2)),
      ]);

      for (final log in results[0]) {
        if (!_fresh(log)) continue;
        final t0 = log.topics!.first;
        final id = BigInt.parse(log.topics![1]!.substring(2), radix: 16).toString();
        if (t0 == escrowSigs[0]) {
          final d = _escrowK!.event('EscrowOpened').decodeResults(log.topics!, log.data!);
          if (d[1] != vault) continue;
          final item = EscrowItem(
            id: d[0] as BigInt,
            seller: d[2] as EthereumAddress,
            amount: d[4] as BigInt,
            deliverBy: DateTime.fromMillisecondsSinceEpoch((d[5] as BigInt).toInt() * 1000, isUtc: true),
          )..steps.add(TimelineStep('Opened · held in escrow', log.blockNum!, log.transactionHash!));
          escrows[id] = item;
          changed[id] = item;
          continue;
        }
        final item = escrows[id];
        if (item == null) continue; // another vault's escrow
        if (t0 == escrowSigs[1]) {
          item.status = EscrowStatus.delivered;
          item.steps.add(TimelineStep('Delivered · in review', log.blockNum!, log.transactionHash!));
        } else if (t0 == escrowSigs[2]) {
          item.status = EscrowStatus.paid;
          item.steps.add(TimelineStep('Released to seller', log.blockNum!, log.transactionHash!));
        } else if (t0 == escrowSigs[3]) {
          final d = _escrowK!.event('EscrowRefunded').decodeResults(log.topics!, log.data!);
          item.status = EscrowStatus.refunded;
          item.rejected = d[3] as bool;
          item.steps.add(TimelineStep(
              item.rejected ? 'Rejected · refunded' : 'No delivery · refunded', log.blockNum!, log.transactionHash!));
        }
        changed[id] = item;
      }

      for (final log in results[1]) {
        if (!_fresh(log)) continue;
        final d = fbEv.decodeResults(log.topics!, log.data!);
        final f = Outcome(d[1] as EthereumAddress, d[2] as BigInt, (d[3] as BigInt).toInt(), log.blockNum!);
        feedback.add(f);
        newFb.add(f);
      }

      for (final log in results[2]) {
        if (!_fresh(log)) continue;
        final d = mEv.decodeResults(log.topics!, log.data!);
        final nonce = d[1] as BigInt;
        if (mandate == null || nonce >= mandate!.nonce) {
          mandate = MandateEvent(log.topics![1]!, nonce, (d[2] as List).cast<EthereumAddress>(), log.blockNum!,
              log.transactionHash!);
        }
      }

      if (_last == null && head > _start!) progress = (to - _start!) / (head - _start!);
      from = to + 1;
    }
    _last = head;
    progress = 1;
    await _fillTimes(changed.values);
    return (changed: changed.values.toList(), newFeedback: newFb);
  }

  bool _fresh(FilterEvent log) => _seen.add('${log.transactionHash}:${log.logIndex}');

  Future<void> _fillTimes(Iterable<EscrowItem> items) async {
    for (final it in items) {
      for (final s in it.steps) {
        if (s.time != null) continue;
        s.time = _blockTimes[s.block] ??= (await _client.getBlockInformation(
          blockNumber: '0x${s.block.toRadixString(16)}',
          isContainFullObj: false,
        ))
            .timestamp;
      }
    }
  }

  /// Seller score from the reputation adapter (same number the vault uses).
  Future<int> scoreOf(EthereumAddress seller) async {
    await _init();
    final r = await _client.call(contract: _adapterK!, function: _adapterK!.function('scoreOf'), params: [seller]);
    return (r.first as BigInt).toInt();
  }

  /// Recomputes the mandate hash on-chain from the live rules and the allowed
  /// sellers in the latest MandateSet, and compares with `mandateHash()`.
  /// Null = can't tell (rules event not found in the scanned range).
  Future<MandateCheck> checkMandate() async {
    Future<dynamic> one(String fn) async =>
        (await _client.call(contract: _vaultK, function: _vaultK.function(fn), params: [])).first;
    final r = await Future.wait([
      one('mandateHash'), one('nonce'), one('maxPerPayment'), one('maxPerDay'), one('expiry'), one('minSellerScore'),
    ]);
    final onChain = _hex(r[0] as List<int>);
    final nonce = r[1] as BigInt;
    final m = mandate;
    MandateCheck result(bool? matches) => MandateCheck(
          matches: matches,
          hash: onChain,
          nonce: nonce.toInt(),
          maxPerPayment: r[2] as BigInt,
          maxPerDay: r[3] as BigInt,
          expiry: DateTime.fromMillisecondsSinceEpoch((r[4] as BigInt).toInt() * 1000, isUtc: true),
          minSellerScore: (r[5] as BigInt).toInt(),
          sellers: m?.nonce == nonce ? m!.sellers : null,
          setInTx: m?.nonce == nonce ? m!.tx : null,
        );
    if (onChain == '0x${'0' * 64}') return result(false);
    if (m == null || m.nonce != nonce) return result(null);
    final params = [r[2], r[3], r[4], r[5], nonce];
    final out = await _client.call(
        contract: _vaultK, function: _vaultK.function('mandateHashFor'), params: [params, m.sellers]);
    return result(_hex(out.first as List<int>) == onChain);
  }
}

/// The live rules plus the on-chain hash check.
class MandateCheck {
  MandateCheck({
    required this.matches,
    required this.hash,
    required this.nonce,
    required this.maxPerPayment,
    required this.maxPerDay,
    required this.expiry,
    required this.minSellerScore,
    required this.sellers,
    required this.setInTx,
  });

  /// true = recomputed hash matches; false = mismatch or no mandate; null = can't tell yet.
  final bool? matches;
  final String hash;
  final int nonce;
  final BigInt maxPerPayment, maxPerDay;
  final DateTime expiry;
  final int minSellerScore;

  /// Allowed sellers (empty = any seller). Null if the MandateSet event wasn't found.
  final List<EthereumAddress>? sellers;
  final String? setInTx;
}

String _hex(List<int> b) => '0x${b.map((x) => x.toRadixString(16).padLeft(2, '0')).join()}';
