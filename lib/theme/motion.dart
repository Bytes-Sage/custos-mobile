import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// The web's keyframes (custos-web `tokens/motion.css`) as Flutter widgets.
/// All of them respect the system "remove animations" setting.

bool _reduced(BuildContext context) => MediaQuery.of(context).disableAnimations;

/// One-shot entrance: `fade` (up 8px), `rise` (down from -10px), `pop`
/// (scale .97), `slideL` (from the right 18px). For lists, stagger with
/// `delay: Motion.stagger * i`.
enum Enter { fade, rise, pop, slideL }

class Entrance extends StatefulWidget {
  const Entrance({
    super.key,
    required this.child,
    this.kind = Enter.fade,
    this.delay = Duration.zero,
    this.duration = Motion.normal,
  });

  final Widget child;
  final Enter kind;
  final Duration delay;
  final Duration duration;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance> with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(vsync: this, duration: widget.duration);
  late final _t = CurvedAnimation(parent: _ctrl, curve: Motion.easeOut);

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reduced(context)) return widget.child;
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) {
        final v = _t.value, inv = 1 - v;
        final Matrix4 m = switch (widget.kind) {
          Enter.fade => Matrix4.translationValues(0, 8 * inv, 0),
          Enter.rise => Matrix4.translationValues(0, -10 * inv, 0),
          Enter.slideL => Matrix4.translationValues(18 * inv, 0, 0),
          Enter.pop => Matrix4.diagonal3Values(.97 + .03 * v, .97 + .03 * v, 1),
        };
        return Opacity(
          opacity: v,
          child: Transform(transform: m, alignment: Alignment.center, child: child),
        );
      },
    );
  }
}

/// Wizard steps: the new step slides in from the right (`slideL`).
class StepSwitcher extends StatelessWidget {
  const StepSwitcher({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: _reduced(context) ? Duration.zero : Motion.normal,
      switchInCurve: Motion.easeOut,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) =>
          Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween(begin: const Offset(.05, 0), end: Offset.zero).animate(anim),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Shakes once each time [trigger] changes (web `shake`, for errors / blocked).
class Shake extends StatefulWidget {
  const Shake({super.key, required this.trigger, required this.child});
  final Object? trigger;
  final Widget child;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger && widget.trigger != null && !_reduced(context)) {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _ctrl,
        child: widget.child,
        builder: (context, child) {
          // 0 → -5 → 5 → -3 → 3 → 0, like the CSS keyframes.
          const pts = [0.0, -5.0, 5.0, -3.0, 3.0, 0.0];
          final x = _ctrl.value * (pts.length - 1);
          final i = x.floor().clamp(0, pts.length - 2);
          final dx = pts[i] + (pts[i + 1] - pts[i]) * (x - i);
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
      );
}

/// Live dot on the network pill: a green ring that pulses outwards (`live`).
class LiveDot extends StatefulWidget {
  const LiveDot({super.key, this.on = true});
  final bool on;

  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final color = widget.on ? c.paid : c.text3;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final p = math.sin(_ctrl.value * math.pi); // 0 → 1 → 0
        return Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: widget.on && !_reduced(context)
                ? [BoxShadow(color: color.withValues(alpha: .55 * (1 - p)), spreadRadius: 5 * p)]
                : null,
          ),
        );
      },
    );
  }
}

/// The shield's outward scan pulse (`scan`), drawn behind [child].
class ScanPulse extends StatefulWidget {
  const ScanPulse({super.key, required this.child, required this.color, this.size = 72});
  final Widget child;
  final Color color;
  final double size;

  @override
  State<ScanPulse> createState() => _ScanPulseState();
}

class _ScanPulseState extends State<ScanPulse> with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))
    ..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size * 1.4,
      height: widget.size * 1.4,
      child: Stack(alignment: Alignment.center, children: [
        if (!_reduced(context))
          AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) => Transform.scale(
              scale: .86 + .36 * _ctrl.value,
              child: Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: widget.color.withValues(alpha: .55 * (1 - _ctrl.value)), width: 2),
                ),
              ),
            ),
          ),
        widget.child,
      ]),
    );
  }
}
