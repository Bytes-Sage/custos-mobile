import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import '../widgets/latch.dart';

/// Splash, from the prototype's timeline:
///   60 ms   grid fades in
///   300 ms  logo fades in, scales .92 → 1 (.6 s ease-out)
///   900 ms  a soft glow breathes behind the C, the pill pulses
///   1100 ms "CUSTOS" fades up
///   1900 ms done. Tap anywhere to skip.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  int _sp = 0;
  final _timers = <Timer>[];
  bool _done = false;

  @override
  void initState() {
    super.initState();
    for (final (ms, v) in [(60, 1), (300, 2), (900, 3), (1100, 4)]) {
      _timers.add(
        Timer(Duration(milliseconds: ms), () => setState(() => _sp = v)),
      );
    }
    _timers.add(Timer(const Duration(milliseconds: 1900), _finish));
  }

  void _finish() {
    if (_done) return;
    _done = true;
    for (final t in _timers) {
      t.cancel();
    }
    widget.onDone();
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    const ease = Motion.easeOut;
    return Material(
      color: c.bg,
      child: Semantics(
        button: true,
        label: 'Custos. Tap to skip',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _finish,
          child: Container(
            color: c.bg,
            child: Stack(
              fit: StackFit.expand,
              children: [
                GridBackdrop(
                  opacity: _sp >= 1 ? 1 : 0,
                  center: const Alignment(0, -.08),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedOpacity(
                      opacity: _sp >= 2 ? 1 : 0,
                      duration: const Duration(milliseconds: 600),
                      curve: ease,
                      child: AnimatedScale(
                        scale: _sp >= 2 ? 1 : .92,
                        duration: const Duration(milliseconds: 600),
                        curve: ease,
                        child: Latch(
                          size: 132,
                          glow: _sp >= 3,
                          glowOpacity: _sp >= 3 ? .3 : 0,
                          breath: _sp >= 3,
                          semanticLabel: 'Custos',
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),
                    AnimatedOpacity(
                      opacity: _sp >= 4 ? 1 : 0,
                      duration: Motion.normal,
                      child: AnimatedSlide(
                        offset: _sp >= 4 ? Offset.zero : const Offset(0, .6),
                        duration: Motion.normal,
                        curve: ease,
                        child: Padding(
                          // letter-spacing adds space after the last letter; balance it.
                          padding: const EdgeInsets.only(left: 6.3),
                          child: Text(
                            'CUSTOS',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 6.3,
                              color: c.text2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
