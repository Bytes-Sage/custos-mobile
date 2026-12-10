import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Big pill button (56 tall, radius 28), accent fill. Prototype CTA.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AnimatedOpacity(
      opacity: onPressed == null ? .45 : 1,
      duration: const Duration(milliseconds: 300),
      child: SizedBox(
        height: 56,
        width: double.infinity,
        child: TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            backgroundColor: c.accent,
            foregroundColor: c.accentInk,
            disabledBackgroundColor: c.accent,
            disabledForegroundColor: c.accentInk,
            shape: const StadiumBorder(),
            textStyle: const TextStyle(fontFamily: fontUi, fontSize: 16, fontWeight: FontWeight.w600),
          ),
          child: Text(label),
        ),
      ),
    );
  }
}

/// Outlined pill (48 tall). Prototype secondary button.
class GhostButton extends StatelessWidget {
  const GhostButton({super.key, required this.label, this.onPressed, this.height = 48});
  final String label;
  final VoidCallback? onPressed;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: c.text,
          side: BorderSide(color: c.border2),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontFamily: fontUi, fontSize: 15, fontWeight: FontWeight.w500),
        ),
        child: Text(label),
      ),
    );
  }
}

/// Round 48/56 icon button with a border (back buttons).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({super.key, required this.icon, this.onPressed, this.size = 56, this.label});
  final IconData icon;
  final VoidCallback? onPressed;
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      label: label,
      child: SizedBox(
        width: size,
        height: size,
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.zero,
            foregroundColor: c.text,
            side: BorderSide(color: c.border2),
            shape: const CircleBorder(),
          ),
          child: Icon(icon, size: 22),
        ),
      ),
    );
  }
}

/// Card: radius 20, 1px border, surface fill.
class CCard extends StatelessWidget {
  const CCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.dashed = false});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: dashed ? null : c.surface,
        borderRadius: BorderRadius.circular(R.card),
        border: Border.all(color: dashed ? c.border2 : c.border),
      ),
      child: child,
    );
  }
}

/// Status chip: tinted pill, glyph + label.
class CChip extends StatelessWidget {
  const CChip({super.key, required this.label, required this.color, this.glyph, this.height = 32});
  final String label;
  final Color color;
  final String? glyph;
  final double height;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
            color: CustosColors.tint(color, 14), borderRadius: BorderRadius.circular(R.chip)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (glyph != null) ...[
            Text(glyph!, style: TextStyle(fontFamily: fontMono, fontSize: 13, color: color)),
            const SizedBox(width: 8),
          ],
          Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: color, height: 1)),
        ]),
      );
}

/// Red-tinted error card.
class ErrorCard extends StatelessWidget {
  const ErrorCard({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CustosColors.tint(c.blocked, 6),
        borderRadius: BorderRadius.circular(R.field),
        border: Border.all(color: CustosColors.tint(c.blocked, 30)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.error_outline_rounded, size: 20, color: c.blocked),
        const SizedBox(width: 12),
        Expanded(child: Text(message, style: TextStyle(color: c.text, fontSize: 14, height: 1.4))),
      ]),
    );
  }
}

/// Eyebrow label, e.g. "OWNER WALLET".
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(), style: T.eyebrow(context.c));
}

/// Title + subtitle block used at the top of each step.
class StepHeading extends StatelessWidget {
  const StepHeading(this.title, this.sub, {super.key});
  final String title, sub;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: T.h2(context.c)),
          const SizedBox(height: 6),
          Text(sub, style: T.body(context.c)),
        ],
      );
}

/// Shortens 0x8679A1e1…1321.
String shortAddr(String a) => a.length < 12 ? a : '${a.substring(0, 6)}…${a.substring(a.length - 4)}';

/// A full address split into groups of 4, first and last group in accent
/// (prototype "Is this your wallet?").
class GroupedAddress extends StatelessWidget {
  const GroupedAddress(this.address, {super.key});
  final String address;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final hex = address.substring(2);
    final groups = <String>[for (var i = 0; i < hex.length; i += 4) hex.substring(i, i + 4)];
    groups[0] = '0x${groups[0]}';
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        for (var i = 0; i < groups.length; i++)
          Text(groups[i],
              style: T.mono(c, 18).copyWith(
                  color: i == 0 || i == groups.length - 1 ? c.accent : c.text, height: 1.2)),
      ],
    );
  }
}

/// Copy-to-clipboard row: address on the left, "Copy" / "Copied" on the right.
class CopyRow extends StatefulWidget {
  const CopyRow({super.key, required this.value, required this.display});
  final String value, display;

  @override
  State<CopyRow> createState() => _CopyRowState();
}

class _CopyRowState extends State<CopyRow> {
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(R.field), side: BorderSide(color: c.border)),
      child: InkWell(
        borderRadius: BorderRadius.circular(R.field),
        onTap: () async {
          await Clipboard.setData(ClipboardData(text: widget.value));
          HapticFeedback.selectionClick();
          setState(() => _copied = true);
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) setState(() => _copied = false);
          });
        },
        child: SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(child: Text(widget.display, style: T.mono(c))),
              Icon(_copied ? Icons.check_rounded : Icons.copy_rounded,
                  size: 16, color: _copied ? c.accent : c.text2),
              const SizedBox(width: 6),
              Text(_copied ? 'Copied' : 'Copy',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: _copied ? c.accent : c.text2)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Spinner like the prototype's (ring with an accent top).
class Spinner extends StatelessWidget {
  const Spinner({super.key, this.size = 16});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CircularProgressIndicator(
            strokeWidth: 2, color: context.c.accent, backgroundColor: context.c.border2),
      );
}
