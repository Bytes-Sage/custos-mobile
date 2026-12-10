import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../chain.dart' show formatUnits;
import '../data/indexer.dart';
import '../theme/tokens.dart';
import '../theme/widgets.dart';

/// Glyph, label and colour for each escrow status (prototype `ST`).
({String glyph, String label, Color color}) statusStyle(CustosColors c, EscrowStatus s) => switch (s) {
      EscrowStatus.held => (glyph: '◔', label: 'Held', color: c.held),
      EscrowStatus.delivered => (glyph: '◑', label: 'In review', color: c.held),
      EscrowStatus.paid => (glyph: '✓', label: 'Paid', color: c.paid),
      EscrowStatus.refunded => (glyph: '↺', label: 'Refunded', color: c.refunded),
    };

/// "2 min ago", "3 h ago", "yesterday", "Dec 2".
String timeAgo(DateTime? t) {
  if (t == null) return '';
  final d = DateTime.now().difference(t);
  if (d.inSeconds < 45) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} h ago';
  if (d.inDays == 1) return 'yesterday';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final l = t.toLocal();
  return '${m[l.month - 1]} ${l.day}';
}

/// Tappable card used for list rows (radius 20, border, surface).
class RowCard extends StatelessWidget {
  const RowCard({super.key, required this.child, this.onTap, this.borderColor});
  final Widget child;
  final VoidCallback? onTap;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(R.card), side: BorderSide(color: borderColor ?? c.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), child: child),
      ),
    );
  }
}

/// Small status chip (26 tall), as in Activity rows.
class SmallChip extends StatelessWidget {
  const SmallChip({super.key, required this.glyph, required this.label, required this.color});
  final String glyph, label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: CustosColors.tint(color, 14), borderRadius: BorderRadius.circular(13)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(glyph, style: TextStyle(fontFamily: fontMono, fontSize: 12, color: color)),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: color, height: 1)),
        ]),
      );
}

/// Filter chip for the Activity filters.
class FilterPill extends StatelessWidget {
  const FilterPill({super.key, required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      selected: on,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? c.text : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: on ? c.text : c.border2),
          ),
          child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: on ? c.bg : c.text2)),
        ),
      ),
    );
  }
}

/// "0.40" with the decimals fainter, in Geist Mono.
class Amount extends StatelessWidget {
  const Amount(this.value, {super.key, this.size = 16});
  final BigInt value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = formatUnits(value);
    final dot = s.indexOf('.');
    return Text.rich(TextSpan(
      style: TextStyle(fontFamily: fontMono, fontSize: size, fontWeight: FontWeight.w500, color: c.text),
      children: [TextSpan(text: s.substring(0, dot)), TextSpan(text: s.substring(dot), style: TextStyle(color: c.text3))],
    ));
  }
}

/// One step on a vertical timeline, with an optional explorer link.
class TimelineTile extends StatelessWidget {
  const TimelineTile({
    super.key,
    required this.label,
    required this.time,
    required this.last,
    required this.color,
    this.link,
    this.tx,
    this.pending = false,
  });
  final String label;
  final DateTime? time;
  final bool last, pending;
  final Color color;
  final String? link, tx;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 20,
          child: Column(children: [
            const SizedBox(height: 4),
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: pending ? Colors.transparent : color,
                border: pending ? Border.all(color: c.border2, width: 1.5) : null,
              ),
            ),
            if (!last) Expanded(child: Container(width: 1.5, color: c.border2, margin: const EdgeInsets.symmetric(vertical: 4))),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: 14, color: pending ? c.text3 : c.text)),
              if (time != null || tx != null) ...[
                const SizedBox(height: 3),
                Row(children: [
                  if (time != null) Text(_stamp(time!), style: TextStyle(fontSize: 12, color: c.text3)),
                  if (tx != null) ...[
                    if (time != null) Text('  ·  ', style: TextStyle(fontSize: 12, color: c.text3)),
                    if (link != null)
                      GestureDetector(
                        onTap: () => launchUrl(Uri.parse(link!), mode: LaunchMode.externalApplication),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(shortAddr(tx!), style: T.mono(c, 12).copyWith(color: c.accent, fontWeight: FontWeight.w400)),
                          const SizedBox(width: 3),
                          Icon(Icons.open_in_new_rounded, size: 12, color: c.accent),
                        ]),
                      )
                    else
                      Text(shortAddr(tx!), style: T.mono(c, 12).copyWith(color: c.text3, fontWeight: FontWeight.w400)),
                  ],
                ]),
              ],
            ]),
          ),
        ),
      ]),
    );
  }

  static String _stamp(DateTime t) {
    final l = t.toLocal();
    return '${timeAgo(t)} · ${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }
}

/// Bottom sheet in Custos style (radius 26, drag handle, slides up).
Future<V?> showCustosSheet<V>(BuildContext context, Widget child) {
  final c = context.c;
  return showModalBottomSheet<V>(
    context: context,
    isScrollControlled: true,
    backgroundColor: c.surface,
    barrierColor: Colors.black.withValues(alpha: .45),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * .85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Center(
              child: Container(
                  width: 36, height: 4, decoration: BoxDecoration(color: c.border2, borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 18),
            child,
          ]),
        ),
      ),
    ),
  );
}

/// Screen title + optional subtitle at the top of a tab.
class TabTitle extends StatelessWidget {
  const TabTitle(this.title, {super.key, this.sub});
  final String title;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: T.h1(c).copyWith(fontSize: 28)),
        if (sub != null) ...[
          const SizedBox(height: 6),
          Text(sub!, style: TextStyle(fontSize: 14, height: 1.4, color: c.text2)),
        ],
      ]),
    );
  }
}
