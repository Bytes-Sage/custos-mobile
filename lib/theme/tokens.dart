import 'package:material_ui/material_ui.dart';

/// Custos design tokens, copied from custos-web `tokens/tokens.css` and
/// `styles/theme.css`. Rule: no purple, violet, lavender, magenta or indigo.
enum CustosTheme { obsidian, ivory, lattice }

@immutable
class CustosColors extends ThemeExtension<CustosColors> {
  const CustosColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.surfaceSunk,
    required this.surfaceHover,
    required this.border,
    required this.borderStrong,
    required this.divider,
    required this.text,
    required this.text2,
    required this.muted,
    required this.faint,
    required this.accent,
    required this.accentHi,
    required this.accentDeep,
    required this.onAccent,
    required this.highlight,
    required this.pillBg,
    required this.lineBright,
    required this.ok,
    required this.escrow,
    required this.refund,
    required this.blocked,
    required this.blockedHi,
    required this.frozen,
    required this.dark,
  });

  final Color bg, surface, surface2, surfaceSunk, surfaceHover;
  final Color border, borderStrong, divider;
  final Color text, text2, muted, faint;
  final Color accent, accentHi, accentDeep, onAccent, highlight;
  final Color pillBg, lineBright;
  // Status colours (on Ivory these are the darker "-ink" versions).
  final Color ok, escrow, refund, blocked, blockedHi, frozen;
  final bool dark;

  /// A status colour at ~12% alpha, for chip backgrounds.
  static Color tint(Color c, [double a = .12]) => c.withValues(alpha: a);

  static const obsidian = CustosColors(
    bg: Color(0xFF0B0D12),
    surface: Color(0xFF11141C),
    surface2: Color(0xFF141821),
    surfaceSunk: Color(0xFF0D1017),
    surfaceHover: Color(0xFF181D27),
    border: Color(0xFF1F2532),
    borderStrong: Color(0xFF232836),
    divider: Color(0xFF1A1F2A),
    text: Color(0xFFE6E8EE),
    text2: Color(0xFFB4B9C6),
    muted: Color(0xFF8A90A0),
    faint: Color(0xFF5F6676),
    accent: Color(0xFF34D399),
    accentHi: Color(0xFF6EE7B7),
    accentDeep: Color(0xFF059669),
    onAccent: Color(0xFF05261A),
    highlight: Color(0xFF34D399),
    pillBg: Color(0xFF10131A),
    lineBright: Color(0xFF2A3040),
    ok: Color(0xFF22C55E),
    escrow: Color(0xFF3B82F6),
    refund: Color(0xFFF59E0B),
    blocked: Color(0xFFEF4444),
    blockedHi: Color(0xFFF87171),
    frozen: Color(0xFF7DD3FC),
    dark: true,
  );

  static const ivory = CustosColors(
    bg: Color(0xFFF7F6F2),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFEFEEE8),
    surfaceSunk: Color(0xFFF4F3EE),
    surfaceHover: Color(0xFFF2F1EC),
    border: Color(0xFFE4E2DB),
    borderStrong: Color(0xFFE4E2DB),
    divider: Color(0xFFE4E2DB),
    text: Color(0xFF14161A),
    text2: Color(0xFF3F434C),
    muted: Color(0xFF6B6F78),
    faint: Color(0xFF74787F),
    accent: Color(0xFF0F766E),
    accentHi: Color(0xFF14B8A6),
    accentDeep: Color(0xFF0B544E),
    onAccent: Color(0xFFFFFFFF),
    highlight: Color(0xFF0F766E),
    pillBg: Color(0xFFFFFFFF),
    lineBright: Color(0xFFD6D3CA),
    ok: Color(0xFF15803D),
    escrow: Color(0xFF2563EB),
    refund: Color(0xFFB45309),
    blocked: Color(0xFFDC2626),
    blockedHi: Color(0xFFDC2626),
    frozen: Color(0xFF0284C7),
    dark: false,
  );

  static const lattice = CustosColors(
    bg: Color(0xFF07111A),
    surface: Color(0xFF0C1923),
    surface2: Color(0xFF0E1C28),
    surfaceSunk: Color(0xFF091520),
    surfaceHover: Color(0xFF112333),
    border: Color(0xFF1C3142),
    borderStrong: Color(0xFF1C3142),
    divider: Color(0xFF16283A),
    text: Color(0xFFE6F1F7),
    text2: Color(0xFFB3C6D3),
    muted: Color(0xFF7E95A6),
    faint: Color(0xFF5C7487),
    accent: Color(0xFF22D3EE),
    accentHi: Color(0xFF67E8F9),
    accentDeep: Color(0xFF0891B2),
    onAccent: Color(0xFF04232B),
    highlight: Color(0xFFF5B544),
    pillBg: Color(0xFF0A1620),
    lineBright: Color(0xFF244058),
    ok: Color(0xFF22C55E),
    escrow: Color(0xFF3B82F6),
    refund: Color(0xFFF59E0B),
    blocked: Color(0xFFEF4444),
    blockedHi: Color(0xFFF87171),
    frozen: Color(0xFF7DD3FC),
    dark: true,
  );

  static CustosColors of(CustosTheme t) => switch (t) {
        CustosTheme.obsidian => obsidian,
        CustosTheme.ivory => ivory,
        CustosTheme.lattice => lattice,
      };

  @override
  CustosColors copyWith() => this;

  @override
  CustosColors lerp(CustosColors? other, double t) => t < .5 ? this : (other ?? this);
}

/// Shapes and motion, from tokens.css.
class R {
  static const chip = 999.0, sm = 8.0, md = 12.0, card = 16.0, panel = 20.0, sheet = 26.0;
}

class Motion {
  static const easeOut = Cubic(.2, .8, .2, 1); // --ease-out
  static const fast = Duration(milliseconds: 200); // --dur-fast
  static const normal = Duration(milliseconds: 450); // --dur
  static const ring = Duration(milliseconds: 1300); // --dur-ring
  static const stagger = Duration(milliseconds: 70); // feed rows, 60-80ms
}

const fontUi = 'Geist';
const fontMono = 'GeistMono';

extension CustosContext on BuildContext {
  CustosColors get c => Theme.of(this).extension<CustosColors>()!;
}
