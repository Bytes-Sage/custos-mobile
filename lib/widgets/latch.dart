import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// The Custos latch: an open C, a centre dot and a pill by the gap.
/// Port of `latch(o)` in design/Custos Mobile.dc.html (120×120 view box).
///
/// - [progress] 0 = open (active), 1 = closed. While holding Freeze it
///   animates 0 → 1: the gap shrinks and the pill slides into it.
/// - [frozen] forces closed + the ice-blue `frozen` colour.
/// - [linking] draws the dashed orbit with an arc filling to [linkProgress].
/// - [glow] a soft blurred halo; [breath] makes the halo and pill breathe.
class Latch extends StatefulWidget {
  const Latch({
    super.key,
    required this.size,
    this.progress = 0,
    this.frozen = false,
    this.color,
    this.strokeWidth = 9,
    this.cutColor,
    this.glow = false,
    this.glowOpacity = .22,
    this.breath = false,
    this.linking = false,
    this.linkProgress = 0,
    this.semanticLabel,
  });

  final double size;
  final double progress;
  final bool frozen;
  final Color? color;
  final double strokeWidth;

  /// Outline drawn round the pill once locked, so it reads as "in" the ring.
  /// Defaults to the page background.
  final Color? cutColor;
  final bool glow;
  final double glowOpacity;
  final bool breath;
  final bool linking;
  final double linkProgress;
  final String? semanticLabel;

  @override
  State<Latch> createState() => _LatchState();
}

class _LatchState extends State<Latch> with SingleTickerProviderStateMixin {
  // cBreath / pillBreath: 3.4 s ease-in-out loop.
  late final AnimationController _breath =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3400));

  @override
  void initState() {
    super.initState();
    _syncBreath();
  }

  @override
  void didUpdateWidget(Latch old) {
    super.didUpdateWidget(old);
    _syncBreath();
  }

  void _syncBreath() {
    final on = widget.breath && !(WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations);
    if (on && !_breath.isAnimating) {
      _breath.repeat();
    } else if (!on && _breath.isAnimating) {
      _breath.stop();
      _breath.value = 0;
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final color = widget.color ?? (widget.frozen ? c.frozen : c.accent);
    final label = widget.semanticLabel ?? (widget.frozen ? 'Vault frozen' : 'Vault active');
    return Semantics(
      label: label,
      image: true,
      child: TweenAnimationBuilder<Color?>(
        // Colour change (active → frozen) eases over .45 s like the CSS.
        tween: ColorTween(end: color),
        duration: Motion.normal,
        builder: (context, col, _) => TweenAnimationBuilder<double>(
          // Linking arc grows over .9 s.
          tween: Tween(end: widget.linkProgress),
          duration: const Duration(milliseconds: 900),
          curve: Motion.easeOut,
          builder: (context, link, _) => AnimatedBuilder(
            animation: _breath,
            builder: (context, _) {
              // 0 → 1 → 0 ease-in-out over the loop.
              final b = (1 - math.cos(_breath.value * 2 * math.pi)) / 2;
              return CustomPaint(
                size: Size.square(widget.size),
                painter: _LatchPainter(
                  color: col ?? color,
                  progress: widget.frozen ? 1 : widget.progress.clamp(0, 1),
                  strokeWidth: widget.strokeWidth,
                  cut: widget.cutColor ?? c.bg,
                  glow: widget.glow,
                  glowOpacity: widget.breath ? .12 + .22 * b : widget.glowOpacity,
                  glowScale: widget.breath ? .94 + .11 * b : 1,
                  pillOpacity: widget.breath ? .7 + .3 * b : 1,
                  linking: widget.linking,
                  linkProgress: link,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LatchPainter extends CustomPainter {
  _LatchPainter({
    required this.color,
    required this.progress,
    required this.strokeWidth,
    required this.cut,
    required this.glow,
    required this.glowOpacity,
    required this.glowScale,
    required this.pillOpacity,
    required this.linking,
    required this.linkProgress,
  });

  final Color color, cut;
  final double progress, strokeWidth, glowOpacity, glowScale, pillOpacity, linkProgress;
  final bool glow, linking;

  static const _r = 38.0;
  static const _o = Offset(60, 60);

  @override
  void paint(Canvas canvas, Size size) {
    // Work in the prototype's 120×120 view box. overflow: visible, like the SVG.
    canvas.scale(size.width / 120);

    if (glow) {
      canvas.drawCircle(
        _o,
        44 * glowScale,
        Paint()
          ..color = color.withValues(alpha: glowOpacity)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
      );
    }

    final arc = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    final rect = Rect.fromCircle(center: _o, radius: _r);

    if (linking) {
      // Dashed orbit "2 7", stroke 3, 55% opacity.
      final dash = Paint()
        ..color = color.withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      const circ = 2 * math.pi * _r;
      final n = (circ / 9).floor();
      for (var i = 0; i < n; i++) {
        final a = i * 2 * math.pi / n;
        canvas.drawArc(rect, a, 2 / _r, false, dash);
      }
      if (linkProgress > 0.001) {
        canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * linkProgress, false, arc);
      }
      canvas.drawCircle(_o, 7, Paint()..color = color);
      return;
    }

    // The C: a gap of 58° (centred on the right) that closes as progress → 1.
    final gapDeg = 58 * (1 - progress);
    final start = gapDeg / 2 * math.pi / 180;
    final sweep = (360 - gapDeg) * math.pi / 180;
    if (gapDeg < .5) {
      canvas.drawCircle(_o, _r, arc);
    } else {
      canvas.drawArc(rect, start, sweep, false, arc);
    }

    canvas.drawCircle(_o, 7, Paint()..color = color);

    // The latch pill: slides from x=113 to x=98 (into the gap).
    final px = 98 + 15 * (1 - progress);
    final pill = RRect.fromRectAndRadius(Rect.fromLTWH(px - 5, 49, 10, 22), const Radius.circular(5));
    if (progress > .98) {
      canvas.drawRRect(
        pill,
        Paint()
          ..color = cut
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    canvas.drawRRect(pill, Paint()..color = color.withValues(alpha: pillOpacity));
  }

  @override
  bool shouldRepaint(_LatchPainter o) =>
      o.color != color ||
      o.progress != progress ||
      o.glowOpacity != glowOpacity ||
      o.glowScale != glowScale ||
      o.pillOpacity != pillOpacity ||
      o.linkProgress != linkProgress ||
      o.linking != linking ||
      o.cut != cut;
}

/// Ring gauge (prototype `ring()`): a track plus a value arc that draws in
/// over 1.3 s.
class RingGauge extends StatelessWidget {
  const RingGauge({super.key, required this.size, required this.value, required this.color, this.strokeWidth = 8});
  final double size, value, strokeWidth;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final track = context.c.border2;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0, 1)),
      duration: Motion.ring,
      curve: Motion.easeOut,
      builder: (context, v, _) => CustomPaint(
        size: Size.square(size),
        painter: _RingPainter(v, color, track, strokeWidth),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.color, this.track, this.sw);
  final double v, sw;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    final r = 50 - sw / 2 - 1;
    final rect = Rect.fromCircle(center: const Offset(50, 50), radius: r);
    canvas.drawCircle(const Offset(50, 50), r,
        Paint()
          ..color = track
          ..style = PaintingStyle.stroke
          ..strokeWidth = sw);
    if (v > 0) {
      canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * v, false,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = sw
            ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v || o.color != color || o.track != track;
}

/// The faint 28px background grid, faded out by a radial or top-down mask.
class GridBackdrop extends StatelessWidget {
  const GridBackdrop({super.key, this.radial = true, this.opacity = 1, this.center = const Alignment(0, -.08)});
  final bool radial;
  final double opacity;
  final Alignment center;

  @override
  Widget build(BuildContext context) {
    final grid = context.c.grid;
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: opacity,
        duration: const Duration(milliseconds: 300),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => radial
              ? RadialGradient(center: center, radius: .7, colors: const [Colors.black, Colors.transparent])
                  .createShader(rect)
              : const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, .62],
                  colors: [Colors.black, Colors.transparent],
                ).createShader(rect),
          child: CustomPaint(painter: _GridPainter(grid), size: Size.infinite),
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 28) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y < size.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_GridPainter o) => o.color != color;
}

/// An expanding ring that fades out once (prototype `wave`), e.g. when the
/// latch locks or the link is verified. Changing [trigger] replays it.
class Wave extends StatefulWidget {
  const Wave({super.key, required this.size, required this.color, required this.trigger, this.duration = const Duration(milliseconds: 900)});
  final double size;
  final Color color;
  final Object? trigger;
  final Duration duration;

  @override
  State<Wave> createState() => _WaveState();
}

class _WaveState extends State<Wave> with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(vsync: this, duration: widget.duration);

  @override
  void initState() {
    super.initState();
    if (widget.trigger != null) _ctrl.forward();
  }

  @override
  void didUpdateWidget(Wave old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger && widget.trigger != null) _ctrl.forward(from: 0);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            if (_ctrl.value == 0 || _ctrl.value == 1) return SizedBox.square(dimension: widget.size);
            final t = Motion.easeOut.transform(_ctrl.value);
            return Transform.scale(
              scale: .85 + .85 * t,
              child: Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: widget.color.withValues(alpha: .7 * (1 - t)), width: 2),
                ),
              ),
            );
          },
        ),
      );
}
