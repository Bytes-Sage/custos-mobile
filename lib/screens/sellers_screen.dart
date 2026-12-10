import 'package:material_ui/material_ui.dart';

import '../data/vault_data.dart';
import '../theme/motion.dart';
import '../theme/tokens.dart';
import '../theme/widgets.dart';
import '../widgets/latch.dart';
import 'activity_screen.dart';
import 'common.dart';

Color scoreColor(CustosColors c, int s) => s >= 70 ? c.paid : s >= 40 ? c.refunded : c.blocked;

/// Sellers: score rings from the reputation adapter, "Cut off" below the
/// vault's minimum (the same rule the vault uses).
class SellersScreen extends StatelessWidget {
  const SellersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final d = VaultDataScope.of(context);
    final min = d.mandate?.minSellerScore;
    return RefreshIndicator(
      onRefresh: d.refresh,
      color: c.accent,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 100), children: [
        TabTitle('Sellers',
            sub: min == null ? 'Scores from the chain.' : 'The agent only pays sellers scoring $min or more.'),
        const SizedBox(height: 14),
        if (d.sellers.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(children: [
              if (!d.index.ready) const Spinner(size: 20),
              const SizedBox(height: 12),
              Text(d.index.ready ? 'No sellers yet. They appear after the first payment.' : 'Reading seller scores…',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.text3)),
            ]),
          )
        else
          for (final (i, s) in d.sellers.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Entrance(
                kind: Enter.rise,
                delay: Motion.stagger * i,
                child: _SellerCard(s: s, cut: min != null && s.score < min, data: d),
              ),
            ),
        const SizedBox(height: 8),
        Text('Score = (sum of outcomes + 150) ÷ (count + 3). New sellers start at 50.',
            style: T.small(c), textAlign: TextAlign.center),
      ]),
    );
  }
}

class _SellerCard extends StatelessWidget {
  const _SellerCard({required this.s, required this.cut, required this.data});
  final SellerView s;
  final bool cut;
  final VaultData data;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final col = scoreColor(c, s.score);
    return RowCard(
      onTap: () => _showSeller(context, s, cut, data),
      child: Row(children: [
        _ScoreRing(score: s.score, color: col, size: 52),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: Text(s.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.text)),
              ),
              if (cut) ...[const SizedBox(width: 8), _CutChip()],
            ]),
            const SizedBox(height: 5),
            Text('${shortAddr(s.address.eip55With0x)} · ${s.escrows.length} payments',
                style: T.mono(c, 12).copyWith(color: c.text3, fontWeight: FontWeight.w400)),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, size: 18, color: c.text3),
      ]),
    );
  }
}

class _CutChip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: CustosColors.tint(c.blocked, 16), borderRadius: BorderRadius.circular(10)),
      child: Text('⊘ Cut off', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: c.blocked)),
    );
  }
}

class _ScoreRing extends StatelessWidget {
  const _ScoreRing({required this.score, required this.color, required this.size});
  final int score;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          RingGauge(size: size, value: score / 100, color: color, strokeWidth: 8),
          Text('$score',
              style: TextStyle(fontFamily: fontMono, fontSize: size * .29, fontWeight: FontWeight.w600, color: color)),
        ]),
      );
}

void _showSeller(BuildContext context, SellerView s, bool cut, VaultData data) {
  final c = context.c;
  final col = scoreColor(c, s.score);
  final min = data.mandate?.minSellerScore;
  showCustosSheet(
    context,
    Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        _ScoreRing(score: s.score, color: col, size: 72),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.label, style: T.h2(c)),
            const SizedBox(height: 4),
            Text(shortAddr(s.address.eip55With0x), style: T.mono(c, 13).copyWith(color: c.text3)),
            if (cut) ...[const SizedBox(height: 8), _CutChip()],
          ]),
        ),
      ]),
      if (cut && min != null) ...[
        const SizedBox(height: 14),
        Text('Below your minimum of $min, so the vault refuses payments to this seller.',
            style: T.body(c).copyWith(fontSize: 14)),
      ],
      const SizedBox(height: 22),
      const Eyebrow('Recent outcomes (from the chain)'),
      const SizedBox(height: 12),
      if (s.outcomes.isEmpty)
        Text('No delivery outcomes recorded yet.', style: T.small(c))
      else
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (i, f) in s.outcomes.reversed.take(24).indexed)
            Entrance(
              kind: Enter.pop,
              delay: Duration(milliseconds: 40 * i),
              child: Tooltip(
                message: f.score >= 50 ? 'Delivered (escrow #${f.escrowId})' : 'Failed (escrow #${f.escrowId})',
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(color: f.score >= 50 ? c.paid : c.blocked, shape: BoxShape.circle),
                ),
              ),
            ),
        ]),
      const SizedBox(height: 22),
      const Eyebrow('Payments from your vault'),
      const SizedBox(height: 10),
      if (s.escrows.isEmpty)
        Text('None yet.', style: T.small(c))
      else
        for (final e in s.escrows.take(10))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: RowCard(
              onTap: () => showEscrowSheet(context, e, data),
              child: Row(children: [
                Builder(builder: (_) {
                  final st = statusStyle(c, e.status);
                  return SmallChip(glyph: st.glyph, label: st.label, color: st.color);
                }),
                const Spacer(),
                Text(timeAgo(e.lastAt), style: TextStyle(fontSize: 12, color: c.text3)),
                const SizedBox(width: 12),
                Amount(e.amount, size: 14),
              ]),
            ),
          ),
    ]),
  );
}
