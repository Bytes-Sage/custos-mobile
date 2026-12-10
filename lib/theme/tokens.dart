import 'package:material_ui/material_ui.dart';

/// Custos Mobile design tokens. Values come from the approved prototype
/// (`design/Custos Mobile.dc.html`, `TH`), which follows custos-web's three
/// themes. Rule: no purple, violet, lavender, magenta or indigo.
enum CustosTheme { obsidian, ivory, lattice }

@immutable
class CustosColors extends ThemeExtension<CustosColors> {
  const CustosColors({
    required this.name,
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.border,
    required this.border2,
    required this.text,
    required this.text2,
    required this.text3,
    required this.accent,
    required this.accentInk,
    required this.frozen,
    required this.paid,
    required this.held,
    required this.refunded,
    required this.blocked,
    required this.grid,
    required this.dark,
  });

  final String name;
  final Color bg, surface, surface2, border, border2;
  final Color text, text2, text3;
  final Color accent, accentInk, frozen;
  final Color paid, held, refunded, blocked;
  final Color grid;
  final bool dark;

  /// A colour mixed toward transparent, like the prototype's `tint(c, p)`.
  static Color tint(Color c, double percent) => c.withValues(alpha: percent / 100);

  static const obsidian = CustosColors(
    name: 'Obsidian',
    bg: Color(0xFF0B0D12),
    surface: Color(0xFF11141B),
    surface2: Color(0xFF171B24),
    border: Color(0x14FFFFFF),
    border2: Color(0x24FFFFFF),
    text: Color(0xFFECEEF2),
    text2: Color(0xFF9BA2AE),
    text3: Color(0xFF6B7280),
    accent: Color(0xFF34D399),
    accentInk: Color(0xFF05140E),
    frozen: Color(0xFF8FD8FF),
    paid: Color(0xFF34D399),
    held: Color(0xFF6CB4FF),
    refunded: Color(0xFFF2B451),
    blocked: Color(0xFFF87171),
    grid: Color(0x0AFFFFFF),
    dark: true,
  );

  static const ivory = CustosColors(
    name: 'Ivory',
    bg: Color(0xFFF7F6F2),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFEFEDE6),
    border: Color(0x1A1C1A14),
    border2: Color(0x2E1C1A14),
    text: Color(0xFF18191B),
    text2: Color(0xFF55585E),
    text3: Color(0xFF85888E),
    accent: Color(0xFF0F766E),
    accentInk: Color(0xFFFFFFFF),
    frozen: Color(0xFF0A78AE),
    paid: Color(0xFF15803D),
    held: Color(0xFF1D63C9),
    refunded: Color(0xFFB45309),
    blocked: Color(0xFFB91C1C),
    grid: Color(0x0D000000),
    dark: false,
  );

  static const lattice = CustosColors(
    name: 'Lattice',
    bg: Color(0xFF07111A),
    surface: Color(0xFF0B1924),
    surface2: Color(0xFF10212E),
    border: Color(0x1A96D2F0),
    border2: Color(0x3396D2F0),
    text: Color(0xFFE3F0F6),
    text2: Color(0xFF8DA8B7),
    text3: Color(0xFF5E7A8A),
    accent: Color(0xFF22D3EE),
    accentInk: Color(0xFF03141A),
    frozen: Color(0xFFD2F1FF),
    paid: Color(0xFF34D399),
    held: Color(0xFF5AB8FF),
    refunded: Color(0xFFFBBF24),
    blocked: Color(0xFFF87171),
    grid: Color(0x0F22D3EE),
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

/// Corner radii used by the prototype.
class R {
  static const chip = 999.0, sm = 10.0, field = 16.0, card = 20.0, viewfinder = 24.0, button = 28.0;
}

/// Motion from the prototype / web: ease cubic-bezier(.2,.8,.2,1).
class Motion {
  static const easeOut = Cubic(.2, .8, .2, 1);
  static const fast = Duration(milliseconds: 200);
  static const normal = Duration(milliseconds: 450);
  static const ring = Duration(milliseconds: 1300);
  static const stagger = Duration(milliseconds: 70);
  static const hold = Duration(milliseconds: 1500); // hold-to-freeze
}

const fontUi = 'Geist';
const fontMono = 'GeistMono';

extension CustosContext on BuildContext {
  CustosColors get c => Theme.of(this).extension<CustosColors>()!;
}

/// Small text styles reused everywhere.
class T {
  static TextStyle eyebrow(CustosColors c) => TextStyle(
      fontFamily: fontMono, fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 1.1, color: c.text3, height: 1);
  static TextStyle h1(CustosColors c) =>
      TextStyle(fontSize: 30, fontWeight: FontWeight.w600, letterSpacing: -.6, height: 1.12, color: c.text);
  static TextStyle h2(CustosColors c) =>
      TextStyle(fontSize: 22, fontWeight: FontWeight.w600, letterSpacing: -.2, height: 1.2, color: c.text);
  static TextStyle body(CustosColors c) => TextStyle(fontSize: 15, height: 1.5, color: c.text2);
  static TextStyle small(CustosColors c) => TextStyle(fontSize: 13, height: 1.4, color: c.text3);
  static TextStyle mono(CustosColors c, [double size = 16]) =>
      TextStyle(fontFamily: fontMono, fontSize: size, fontWeight: FontWeight.w500, color: c.text);
}
