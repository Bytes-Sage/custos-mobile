import 'package:flutter/services.dart';

/// The three haptics from the prompt: a light tick every 25% while holding,
/// a firm clunk when the latch locks, and a double buzz on errors.
class Haptics {
  static void tick() => HapticFeedback.selectionClick();

  static void clunk() => HapticFeedback.heavyImpact();

  static Future<void> doubleBuzz() async {
    await HapticFeedback.mediumImpact();
    await Future.delayed(const Duration(milliseconds: 120));
    await HapticFeedback.mediumImpact();
  }
}
