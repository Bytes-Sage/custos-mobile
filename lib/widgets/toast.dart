import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'latch.dart';

/// A toast like the prototype: slides up, latch icon, title + sub, and a
/// colour bar that drains over 4 s.
class ToastData {
  const ToastData(this.title, this.sub, this.color, {this.frozen = false});
  final String title, sub;
  final Color color;
  final bool frozen;
}

class ToastHost extends StatefulWidget {
  const ToastHost({super.key, required this.child, required this.bottom});
  final Widget child;
  final double bottom;

  static ToastHostState of(BuildContext context) => context.findAncestorStateOfType<ToastHostState>()!;

  @override
  State<ToastHost> createState() => ToastHostState();
}

class ToastHostState extends State<ToastHost> {
  ToastData? _toast;
  int _key = 0;
  Timer? _t;

  void show(ToastData t) {
    _t?.cancel();
    setState(() {
      _toast = t;
      _key++;
    });
    _t = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = _toast;
    return Stack(children: [
      widget.child,
      if (t != null)
        Positioned(
          left: 16,
          right: 16,
          bottom: widget.bottom,
          child: TweenAnimationBuilder<double>(
            key: ValueKey(_key),
            tween: Tween(begin: 0, end: 1),
            duration: Motion.normal,
            curve: Motion.easeOut,
            builder: (context, v, child) =>
                Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 20 * (1 - v)), child: child)),
            child: Semantics(
              liveRegion: true,
              child: Container(
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.border2),
                  boxShadow: const [BoxShadow(color: Color(0x47000000), blurRadius: 32, offset: Offset(0, 12))],
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Row(children: [
                      SizedBox(
                        width: 30,
                        height: 30,
                        child: Center(
                          child: Latch(
                              size: 28, frozen: t.frozen, color: t.frozen ? null : t.color, strokeWidth: 11, cutColor: c.surface2),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t.title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.text)),
                          const SizedBox(height: 3),
                          Text(t.sub, style: TextStyle(fontSize: 12.5, height: 1.35, color: c.text2)),
                        ]),
                      ),
                    ]),
                  ),
                  TweenAnimationBuilder<double>(
                    key: ValueKey('d$_key'),
                    tween: Tween(begin: 1, end: 0),
                    duration: const Duration(seconds: 4),
                    builder: (context, v, _) => Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(widthFactor: v, child: Container(height: 3, color: t.color)),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}
