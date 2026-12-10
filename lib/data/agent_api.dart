import 'dart:convert';

import 'package:http/http.dart' as http;

/// A blocked payment attempt. Blocked payments revert on-chain and leave no
/// event, so only the agent knows about them ("Reported by agent").
class BlockedAttempt {
  BlockedAttempt({required this.id, required this.time, required this.reason, this.seller, this.amount});
  final int id;
  final DateTime time;
  final String reason;
  final String? seller;
  final BigInt? amount;
}

class AgentSeller {
  AgentSeller(this.name, this.wallet);
  final String name;
  final String wallet;
}

class AgentMandate {
  AgentMandate(this.ok, this.reason);
  final bool ok;
  final String reason;
}

/// Read-only client for the agent service. It has no keys from the phone and
/// can't freeze or move money; its data is shown as "Reported by agent".
class AgentApi {
  AgentApi(this.base);
  final Uri? base;
  final _http = http.Client();

  Future<dynamic> _get(String path) async {
    if (base == null) throw StateError('No agent address in the link.');
    final r = await _http.get(base!.resolve(path)).timeout(const Duration(seconds: 6));
    if (r.statusCode != 200) throw StateError('Agent returned ${r.statusCode}');
    return jsonDecode(r.body);
  }

  Future<bool> healthy() async {
    try {
      final j = await _get('/health');
      return j is Map && j['ok'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<List<BlockedAttempt>> blocked() async {
    final j = await _get('/activity?limit=200') as List;
    return [
      for (final a in j.cast<Map>())
        if (a['kind'] == 'blocked' || a['kind'] == 'blocked_onchain')
          BlockedAttempt(
            id: (a['id'] as num).toInt(),
            time: DateTime.fromMillisecondsSinceEpoch((a['ts'] as num).toInt()),
            reason: '${a['message'] ?? 'Blocked by the vault rules.'}',
            seller: a['seller'] as String?,
            amount: a['amount'] == null ? null : BigInt.tryParse('${a['amount']}'),
          ),
    ];
  }

  Future<List<AgentSeller>> sellers() async {
    final j = await _get('/sellers') as List;
    return [for (final s in j.cast<Map>()) AgentSeller('${s['name']}', '${s['wallet']}')];
  }

  Future<AgentMandate> mandate() async {
    final j = await _get('/mandate') as Map;
    return AgentMandate(j['ok'] == true, '${j['reason'] ?? ''}');
  }

  void dispose() => _http.close();
}
