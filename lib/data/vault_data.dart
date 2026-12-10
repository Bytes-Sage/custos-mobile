import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:wallet/wallet.dart' show EthereumAddress;
import 'package:web3dart/web3dart.dart';

import '../linked_vault.dart';
import 'agent_api.dart';
import 'indexer.dart';

/// Kinds of alert the user can switch on or off.
enum AlertKind { freeze, refund, cutOff, blocked }

/// One seller as the Sellers screen shows it.
class SellerView {
  SellerView({required this.address, required this.score, this.name});
  final EthereumAddress address;
  final int score;
  final String? name;
  final escrows = <EscrowItem>[];
  final outcomes = <Outcome>[];

  String get label => name ?? '${address.eip55With0x.substring(0, 6)}…${address.eip55With0x.substring(38)}';
}

/// An alert raised while the app is open.
class AlertEvent {
  AlertEvent(this.kind, this.title, this.sub);
  final AlertKind kind;
  final String title, sub;
}

/// Shared data for Activity, Sellers and Rules. Chain first, agent second.
class VaultData extends ChangeNotifier {
  VaultData(this.vault)
      : _client = Web3Client(vault.link.rpc.toString(), http.Client()),
        api = AgentApi(vault.link.api) {
    index = ChainIndex(_client, vault.link.vault, vault.link.chain.deployBlock);
    _loadPrefs();
    refresh();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => refresh());
  }

  final LinkedVault vault;
  final Web3Client _client;
  final AgentApi api;
  late final ChainIndex index;
  Timer? _timer;
  bool _busy = false, _disposed = false;

  bool agentOnline = true;
  bool chainOnline = true;
  String? chainError;
  List<BlockedAttempt> blocked = [];
  final _seenBlocked = <int>{};
  bool _blockedPrimed = false;
  Map<String, String> sellerNames = {};
  List<SellerView> sellers = [];
  final _cutOff = <String>{};
  bool _sellersPrimed = false;
  MandateCheck? mandate;
  AgentMandate? agentMandate;

  /// Alerts on/off (saved on the phone).
  final alerts = {for (final k in AlertKind.values) k: true};
  static const _store = FlutterSecureStorage();

  /// Listeners get alerts as they happen (the shell shows them as toasts).
  final alertStream = StreamController<AlertEvent>.broadcast();

  Future<void> _loadPrefs() async {
    for (final k in AlertKind.values) {
      alerts[k] = await _store.read(key: 'alert_${k.name}') != '0';
    }
    _notify();
  }

  Future<void> setAlert(AlertKind k, bool on) async {
    alerts[k] = on;
    _notify();
    await _store.write(key: 'alert_${k.name}', value: on ? '1' : '0');
  }

  void raise(AlertEvent e) {
    if (alerts[e.kind] == true && !_disposed) alertStream.add(e);
  }

  Future<void> refresh() async {
    if (_busy || _disposed) return;
    _busy = true;
    try {
      await Future.wait([_syncChain(), _syncAgent()]);
      await _buildSellers();
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<void> _syncChain() async {
    try {
      final firstScan = !index.ready;
      final r = await index.sync();
      chainOnline = true;
      chainError = null;
      if (!firstScan) {
        for (final e in r.changed) {
          if (e.status == EscrowStatus.refunded && e.steps.last.label.contains('refunded')) {
            raise(AlertEvent(AlertKind.refund, 'Payment refunded',
                '${_amt(e.amount)} tUSD8 came back from ${_name(e.seller)}.'));
          }
        }
      }
      mandate = await index.checkMandate();
    } catch (e) {
      chainOnline = false;
      chainError = "Can't reach the network. Showing what was loaded before.";
    }
  }

  Future<void> _syncAgent() async {
    agentOnline = await api.healthy();
    if (!agentOnline) return;
    try {
      final b = await api.blocked();
      for (final x in b) {
        if (_seenBlocked.add(x.id) && _blockedPrimed) {
          raise(AlertEvent(AlertKind.blocked, 'Payment blocked', x.reason));
        }
      }
      _blockedPrimed = true;
      blocked = b;
    } catch (_) {}
    try {
      sellerNames = {for (final s in await api.sellers()) s.wallet.toLowerCase(): s.name};
    } catch (_) {}
    try {
      agentMandate = await api.mandate();
    } catch (_) {}
  }

  Future<void> _buildSellers() async {
    final addrs = <String, EthereumAddress>{};
    for (final e in index.escrows.values) {
      addrs[e.seller.eip55With0x.toLowerCase()] = e.seller;
    }
    for (final w in sellerNames.keys) {
      try {
        addrs[w] ??= EthereumAddress.fromHex(w);
      } catch (_) {}
    }
    final min = mandate?.minSellerScore ?? 0;
    final out = <SellerView>[];
    for (final entry in addrs.entries) {
      int score;
      try {
        score = await index.scoreOf(entry.value);
      } catch (_) {
        continue;
      }
      final v = SellerView(address: entry.value, score: score, name: sellerNames[entry.key]);
      v.escrows.addAll(index.escrowList.where((e) => e.seller == entry.value));
      v.outcomes.addAll(index.feedback.where((f) => f.seller == entry.value));
      out.add(v);
      final cut = score < min;
      if (cut && !_cutOff.contains(entry.key) && _sellersPrimed) {
        raise(AlertEvent(AlertKind.cutOff, 'Seller cut off', '${v.label} scores $score, below your minimum of $min.'));
      }
      cut ? _cutOff.add(entry.key) : _cutOff.remove(entry.key);
    }
    _sellersPrimed = true;
    out.sort((a, b) => b.score.compareTo(a.score));
    sellers = out;
  }

  String _name(EthereumAddress a) =>
      sellerNames[a.eip55With0x.toLowerCase()] ?? '${a.eip55With0x.substring(0, 6)}…${a.eip55With0x.substring(38)}';
  String nameOf(EthereumAddress a) => _name(a);
  String? nameOfHex(String? a) => a == null ? null : sellerNames[a.toLowerCase()];

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    alertStream.close();
    api.dispose();
    _client.dispose();
    super.dispose();
  }
}

String _amt(BigInt v) {
  final s = v.toString().padLeft(7, '0');
  return '${s.substring(0, s.length - 6)}.${s.substring(s.length - 6, s.length - 4)}';
}

/// Makes [VaultData] available to the tabs.
class VaultDataScope extends InheritedNotifier<VaultData> {
  const VaultDataScope({super.key, required VaultData data, required super.child}) : super(notifier: data);

  static VaultData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<VaultDataScope>()!.notifier!;
}
