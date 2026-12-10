import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import '../theme/widgets.dart';
import '../widgets/haptics.dart';
import '../widgets/latch.dart';

const _pages = [
  ('Your agent spends. You set the rules.',
      'The agent pays sellers from your vault, only inside rules you set on the web app.'),
  ('Payments wait until data arrives.',
      'Every payment is held in escrow. No delivery means an automatic refund.'),
  ('One tap. Everything stops.',
      'Your phone can freeze the vault instantly. It can never move your money.'),
  ('Protected by post-quantum keys.',
      'Your rules are signed with a quantum-safe key and checked on-chain.'),
];

/// Four onboarding screens (first launch only). Swipe, Next/Back, or Skip.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _i = 0;

  void _go(int i) => setState(() => _i = i.clamp(0, _pages.length - 1));

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (title, body) = _pages[_i];
    return Scaffold(
      backgroundColor: c.bg,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -200 && _i < 3) _go(_i + 1);
          if (v > 200 && _i > 0) _go(_i - 1);
        },
        child: Stack(children: [
          const Positioned.fill(child: GridBackdrop(radial: false)),
          SafeArea(
            child: Column(children: [
              // Progress pills + Skip
              SizedBox(
                height: 56,
                child: Padding(
                  padding: const EdgeInsets.only(left: 24, right: 12),
                  child: Row(children: [
                    Semantics(
                      label: 'Step ${_i + 1} of 4',
                      child: Row(children: [
                        for (var k = 0; k < 4; k++)
                          AnimatedContainer(
                            duration: Motion.normal,
                            curve: Motion.easeOut,
                            margin: const EdgeInsets.only(right: 6),
                            width: k == _i ? 26 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(3),
                              color: k == _i
                                  ? c.accent
                                  : k < _i
                                      ? CustosColors.tint(c.accent, 45)
                                      : c.border2,
                            ),
                          ),
                      ]),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: widget.onDone,
                      style: TextButton.styleFrom(
                          foregroundColor: c.text2, minimumSize: const Size(48, 48)),
                      child: const Text('Skip', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                    ),
                  ]),
                ),
              ),
              // Illustration
              SizedBox(
                height: 360,
                child: Center(
                  child: AnimatedSwitcher(
                    duration: Motion.normal,
                    child: SizedBox(
                      key: ValueKey(_i),
                      width: 340,
                      height: 300,
                      child: switch (_i) {
                        0 => const _FlowArt(),
                        1 => const _EscrowArt(),
                        2 => const _LockArt(),
                        _ => const _LatticeArt(),
                      },
                    ),
                  ),
                ),
              ),
              // Text
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 8, 28, 0),
                child: AnimatedSwitcher(
                  duration: Motion.normal,
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                        position: Tween(begin: const Offset(0, .08), end: Offset.zero).animate(a), child: child),
                  ),
                  child: Column(
                    key: ValueKey(_i),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: double.infinity, child: Text(title, style: T.h1(c))),
                      const SizedBox(height: 12),
                      Text(body, style: T.body(c).copyWith(fontSize: 16)),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
                child: Row(children: [
                  if (_i > 0) ...[
                    RoundIconButton(icon: Icons.arrow_back_rounded, label: 'Back', onPressed: () => _go(_i - 1)),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: PrimaryButton(
                      label: _i == 3 ? 'Link my vault →' : 'Next',
                      onPressed: () => _i < 3 ? _go(_i + 1) : widget.onDone(),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ── 1. Coins flow from the vault out to sellers through a gate ──────────────

class _FlowArt extends StatefulWidget {
  const _FlowArt();
  @override
  State<_FlowArt> createState() => _FlowArtState();
}

class _FlowArtState extends State<_FlowArt> with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// The CSS `flowOut` keyframes, sampled at t (0..1).
  (double x, double scale, double opacity) _flow(double t) {
    t = Curves.fastOutSlowIn.transform(t);
    if (t < .15) {
      final k = t / .15;
      return (8 * k, .4 + .6 * k, k);
    }
    if (t < .5) return (8 + 62 * (t - .15) / .35, 1, 1);
    if (t < .58) {
      final k = (t - .5) / .08;
      return (70 + 12 * k, 1 + .35 * k, 1);
    }
    final k = (t - .58) / .42;
    return (82 + 68 * k, 1.35 - .55 * k, 1 - k);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget sellerRow(double w, bool on) => Row(children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
                shape: BoxShape.circle, border: Border.all(color: on ? c.accent : c.border2, width: 1.5)),
          ),
          const SizedBox(width: 8),
          Container(
              width: w,
              height: 6,
              decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(3))),
        ]);
    return Stack(clipBehavior: Clip.none, children: [
      Positioned(
        left: 236,
        top: 0,
        bottom: 0,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          sellerRow(46, false),
          const SizedBox(height: 22),
          sellerRow(60, true),
          const SizedBox(height: 22),
          sellerRow(38, false),
        ]),
      ),
      AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) => Stack(clipBehavior: Clip.none, children: [
          for (var i = 0; i < 4; i++)
            Builder(builder: (context) {
              final t = (_ctrl.value - i * .25) % 1; // .7 s apart over 2.8 s
              final (x, s, o) = _flow(t);
              return Positioned(
                left: 96 + x - 5,
                top: 150 - 5,
                child: Opacity(
                  opacity: o.clamp(0, 1),
                  child: Transform.scale(
                    scale: s,
                    child: Container(
                        width: 10, height: 10, decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle)),
                  ),
                ),
              );
            }),
        ]),
      ),
      const Positioned(left: 16, top: 65, child: Latch(size: 170, glow: true, breath: true)),
      Positioned(
        left: 52,
        right: 30,
        bottom: 8,
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('YOUR VAULT', style: T.eyebrow(c)),
          Text('SELLERS', style: T.eyebrow(c)),
        ]),
      ),
    ]);
  }
}

// ── 2. A payment is held, then released to the seller or refunded ──────────

class _EscrowArt extends StatefulWidget {
  const _EscrowArt();
  @override
  State<_EscrowArt> createState() => _EscrowArtState();
}

class _EscrowArtState extends State<_EscrowArt> {
  int _phase = 0;
  late final Timer _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 1600), (_) => setState(() => _phase = (_phase + 1) % 4));
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final phases = [
      ('Held in escrow', '◔', c.held, 0.0, 1.0),
      ('Delivered · released', '✓', c.paid, 96.0, 0.0),
      ('Held in escrow', '◔', c.held, 0.0, 1.0),
      ('No delivery · refunded', '↺', c.refunded, -96.0, 0.0),
    ];
    final (label, glyph, col, x, op) = phases[_phase];
    // Centre the latch + chip in the 340×300 box (labels sit either side of
    // the ring's centre line at y≈124, like the prototype).
    return Stack(alignment: Alignment.center, children: [
      Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 160,
          height: 160,
          child: Stack(alignment: Alignment.center, children: [
            const Latch(size: 160),
            AnimatedSlide(
              offset: Offset(x / 22, 0),
              duration: const Duration(milliseconds: 900),
              curve: Motion.easeOut,
              child: AnimatedOpacity(
                opacity: op,
                duration: const Duration(milliseconds: 900),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: col,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: CustosColors.tint(col, 20), spreadRadius: 6)],
                  ),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 20),
        CChip(label: label, glyph: glyph, color: col),
      ]),
      Positioned(left: 6, top: 118, child: Text('BACK TO YOU', style: T.eyebrow(c))),
      Positioned(right: 6, top: 118, child: Text('SELLER', style: T.eyebrow(c))),
    ]);
  }
}

// ── 3. The hero moment: the latch locks shut ───────────────────────────────

class _LockArt extends StatefulWidget {
  const _LockArt();
  @override
  State<_LockArt> createState() => _LockArtState();
}

class _LockArtState extends State<_LockArt> with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  bool _locked = false;
  int _q = 0;
  int _wave = 0;
  Timer? _start;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(() {
      final q = (_ctrl.value * 4).floor();
      if (q > _q && q < 4) {
        _q = q;
        Haptics.tick();
      }
    });
    _ctrl.addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        setState(() {
          _locked = true;
          _wave++;
        });
        Haptics.clunk();
      }
    });
    _start = Timer(const Duration(milliseconds: 500), _play);
  }

  void _play() {
    setState(() => _locked = false);
    _q = 0;
    _ctrl.forward(from: 0);
  }

  @override
  void dispose() {
    _start?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      SizedBox(
        width: 220,
        height: 220,
        child: Stack(alignment: Alignment.center, children: [
          Wave(size: 160, color: c.frozen, trigger: _wave == 0 ? null : _wave),
          AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) => Latch(
              size: 200,
              progress: Curves.easeOutCubic.transform(_ctrl.value),
              frozen: _locked,
              glow: true,
              glowOpacity: _locked ? .3 : .15,
            ),
          ),
        ]),
      ),
      const SizedBox(height: 18),
      AnimatedOpacity(
        opacity: _locked ? 1 : 0,
        duration: const Duration(milliseconds: 300),
        child: SizedBox(
          height: 36,
          child: OutlinedButton(
            onPressed: _locked ? _play : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: c.text2,
              side: BorderSide(color: c.border2),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            child: const Text('↻ Replay', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
          ),
        ),
      ),
    ]);
  }
}

// ── 4. A lattice grid draws itself behind the latch ────────────────────────

class _LatticeArt extends StatefulWidget {
  const _LatticeArt();
  @override
  State<_LatticeArt> createState() => _LatticeArtState();
}

class _LatticeArtState extends State<_LatticeArt> with SingleTickerProviderStateMixin {
  // 11 lines each way, 60 ms apart, .9 s each; chip appears at 1.2 s.
  late final _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1650))..forward();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  double _line(int i) {
    final start = i * 60 / 1650, len = 900 / 1650;
    return Motion.easeOut.transform(((_ctrl.value - start) / len).clamp(0, 1));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final chip = Motion.easeOut.transform(((_ctrl.value * 1650 - 1200) / 450).clamp(0, 1));
        return Stack(alignment: Alignment.center, children: [
          Positioned.fill(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const RadialGradient(
                      radius: .68, stops: [.29, 1], colors: [Colors.black, Colors.transparent])
                  .createShader(r),
              child: CustomPaint(
                painter: _LinesPainter([for (var i = 0; i < 11; i++) _line(i)], CustosColors.tint(c.accent, 28)),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: c.bg, shape: BoxShape.circle),
            child: const Latch(size: 150, glow: true, breath: true),
          ),
          Positioned(
            bottom: 22,
            child: Opacity(
              opacity: chip,
              child: Transform.translate(
                offset: Offset(0, 12 * (1 - chip)),
                child: Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.bg,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: c.accent),
                  ),
                  child: Text('ML-DSA-65 · FIPS 204',
                      style: TextStyle(
                          fontFamily: fontMono, fontSize: 12, fontWeight: FontWeight.w500, letterSpacing: .7, color: c.accent)),
                ),
              ),
            ),
          ),
        ]);
      },
    );
  }
}

class _LinesPainter extends CustomPainter {
  _LinesPainter(this.p, this.color);
  final List<double> p;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var i = 0; i < p.length; i++) {
      final f = (i + .5) / p.length;
      canvas.drawLine(Offset(0, size.height * f), Offset(size.width * p[i], size.height * f), paint);
      canvas.drawLine(Offset(size.width * f, 0), Offset(size.width * f, size.height * p[i]), paint);
    }
  }

  @override
  bool shouldRepaint(_LinesPainter o) => true;
}
