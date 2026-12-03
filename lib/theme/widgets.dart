import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// `.card` from shell.css: 1px border, radius 20, surface background.
class CCard extends StatelessWidget {
  const CCard({super.key, required this.child, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(R.panel),
        border: Border.all(color: c.border),
      ),
      child: child,
    );
  }
}

/// `.chip` from vault.css: tinted pill with a small dot.
class CChip extends StatelessWidget {
  const CChip({super.key, required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
            color: CustosColors.tint(color), borderRadius: BorderRadius.circular(R.chip)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 5, height: 5, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: color, height: 1)),
        ]),
      );
}

/// `.error-card` from vault.css.
class ErrorCard extends StatelessWidget {
  const ErrorCard({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CustosColors.tint(c.blocked, .04),
        borderRadius: BorderRadius.circular(R.card),
        border: Border.all(color: CustosColors.tint(c.blocked, .27)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
              color: CustosColors.tint(c.blocked), borderRadius: BorderRadius.circular(10)),
          child: Icon(Icons.error_outline, size: 18, color: c.blockedHi),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(message, style: TextStyle(color: c.text2, fontSize: 13.5))),
      ]),
    );
  }
}

/// A wallet address in Geist Mono, selectable.
class Mono extends StatelessWidget {
  const Mono(this.text, {super.key, this.size = 13});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => SelectableText(text,
      style: TextStyle(fontFamily: fontMono, fontSize: size, color: context.c.text));
}

/// Small grey section label.
class Label extends StatelessWidget {
  const Label(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(text,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: context.c.muted, letterSpacing: .2));
}
