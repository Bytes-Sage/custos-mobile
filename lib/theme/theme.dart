import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Builds a Material theme from the Custos tokens.
ThemeData buildTheme(CustosTheme which) {
  final c = CustosColors.of(which);
  final brightness = c.dark ? Brightness.dark : Brightness.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.accentInk,
    secondary: c.accent,
    onSecondary: c.accentInk,
    error: c.blocked,
    onError: Colors.white,
    surface: c.surface,
    onSurface: c.text,
    surfaceContainerHighest: c.surface2,
    outline: c.border2,
    outlineVariant: c.border,
  );
  final base = ThemeData(brightness: brightness, fontFamily: fontUi, colorScheme: scheme);
  return base.copyWith(
    scaffoldBackgroundColor: c.bg,
    extensions: [c],
    textTheme: base.textTheme.apply(bodyColor: c.text, displayColor: c.text),
    dividerTheme: DividerThemeData(color: c.border, space: 1),
    textSelectionTheme: TextSelectionThemeData(cursorColor: c.accent),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      labelStyle: TextStyle(color: c.text2),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(R.field), borderSide: BorderSide(color: c.border)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(R.field), borderSide: BorderSide(color: c.border)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(R.field), borderSide: BorderSide(color: c.accent)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent),
  );
}
