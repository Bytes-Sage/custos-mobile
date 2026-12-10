import 'package:material_ui/material_ui.dart';

import '../chain.dart' show formatUnits;
import '../data/vault_data.dart';
import '../theme/motion.dart';
import '../theme/tokens.dart';
import '../theme/widgets.dart';
import 'common.dart';

/// Rules (mandate): the live rules from the chain, plus honest trust labels:
/// the hash is checked by the phone; the PQ signature is checked by the agent.
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final d = VaultDataScope.of(context);
    final m = d.mandate;
    if (m == null) {
      return Center(child: d.chainError == null ? const Spinner(size: 20) : Padding(padding: const EdgeInsets.all(24), child: ErrorCard(message: d.chainError!)));
    }
    final left = m.expiry.difference(DateTime.now().toUtc());
    final e = m.expiry;
    final expiry = '${e.year}-${_pad(e.month)}-${_pad(e.day)} ${_pad(e.hour)}:${_pad(e.minute)} UTC';
    final sellers = m.sellers;

    Widget rule(String k, String v, {String? sub}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(k, style: TextStyle(fontSize: 14, color: c.text2)),
                if (sub != null) ...[const SizedBox(height: 3), Text(sub, style: T.small(c).copyWith(fontSize: 12))],
              ]),
            ),
            Text(v, style: T.mono(c, 15)),
          ]),
        );

    return RefreshIndicator(
      onRefresh: d.refresh,
      color: c.accent,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 100), children: [
        TabTitle('Rules', sub: 'What the agent is allowed to do. Mandate #${m.nonce}.'),
        const SizedBox(height: 14),
        Entrance(
          child: CCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
            child: Column(children: [
              rule('Max per payment', '${formatUnits(m.maxPerPayment)} tUSD8'),
              Divider(color: c.border),
              rule('Max per day', '${formatUnits(m.maxPerDay)} tUSD8'),
              Divider(color: c.border),
              rule('Expires', left.isNegative ? 'Expired' : '${left.inDays} d ${left.inHours % 24} h', sub: expiry),
              Divider(color: c.border),
              rule('Min seller score', '${m.minSellerScore}'),
              Divider(color: c.border),
              rule(
                'Allowed sellers',
                sellers == null ? '—' : (sellers.isEmpty ? 'Any seller' : '${sellers.length}'),
              ),
              if (sellers != null && sellers.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(children: [
                    for (final s in sellers)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(children: [
                          Expanded(child: Text(d.nameOf(s), style: TextStyle(fontSize: 13, color: c.text))),
                          Text(shortAddr(s.eip55With0x), style: T.mono(c, 12).copyWith(color: c.text3)),
                        ]),
                      ),
                  ]),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        const Eyebrow('Trust'),
        const SizedBox(height: 10),
        Entrance(
          delay: Motion.stagger,
          child: _TrustRow(
            icon: m.matches == true ? Icons.verified_rounded : (m.matches == false ? Icons.gpp_bad_rounded : Icons.hourglass_empty_rounded),
            color: m.matches == true ? c.paid : (m.matches == false ? c.blocked : c.text3),
            title: m.matches == true
                ? 'Mandate hash matches ✓'
                : m.matches == false
                    ? (m.hash == '0x${'0' * 64}' ? 'No active mandate' : 'Mandate hash does NOT match')
                    : 'Hash check pending',
            sub: m.matches == null
                ? "Couldn't find the event that set these rules yet."
                : 'Checked against the chain by this phone.',
            extra: shortAddr(m.hash),
          ),
        ),
        const SizedBox(height: 8),
        Entrance(
          delay: Motion.stagger * 2,
          child: _TrustRow(
            icon: Icons.key_rounded,
            color: c.text2,
            title: d.agentMandate == null
                ? 'PQ signature: agent offline'
                : d.agentMandate!.ok
                    ? 'PQ signature verified by agent service'
                    : 'Agent says the PQ signature is NOT valid',
            sub: d.agentMandate == null
                ? 'The ML-DSA-65 check runs on the agent service.'
                : 'Reported by agent. The phone trusts the agent for this check.',
            extra: 'ML-DSA-65',
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text('Rules can only be changed on the web app with the owner wallet and PQ key.', style: T.small(c)),
        ),
      ]),
    );
  }
}

class _TrustRow extends StatelessWidget {
  const _TrustRow({required this.icon, required this.color, required this.title, required this.sub, this.extra});
  final IconData icon;
  final Color color;
  final String title, sub;
  final String? extra;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return CCard(
      padding: const EdgeInsets.all(16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: CustosColors.tint(color, 14), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: color == c.text2 ? c.text : color)),
            const SizedBox(height: 4),
            Text(sub, style: T.small(c)),
            if (extra != null) ...[
              const SizedBox(height: 6),
              Text(extra!, style: T.mono(c, 11.5).copyWith(color: c.text3, fontWeight: FontWeight.w400)),
            ],
          ]),
        ),
      ]),
    );
  }
}

String _pad(int n) => n.toString().padLeft(2, '0');
