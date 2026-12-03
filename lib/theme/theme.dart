import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Builds a Material theme from the Custos tokens.
ThemeData buildTheme(CustosTheme which) {
  final c = CustosColors.of(which);
  final brightness = c.dark ? Brightness.dark : Brightness.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    secondary: c.accentHi,
    onSecondary: c.onAccent,
    error: c.blocked,
    onError: Colors.white,
    surface: c.surface,
    onSurface: c.text,
    surfaceContainerLowest: c.surfaceSunk,
    surfaceContainerHighest: c.surface2,
    outline: c.border,
    outlineVariant: c.divider,
  );
  final base = ThemeData(brightness: brightness, fontFamily: fontUi, colorScheme: scheme);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.md));
  return base.copyWith(
    scaffoldBackgroundColor: c.bg,
    extensions: [c],
    textTheme: base.textTheme.apply(bodyColor: c.text, displayColor: c.text),
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      foregroundColor: c.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
          fontFamily: fontUi, fontSize: 17, fontWeight: FontWeight.w600, color: c.text),
    ),
    dividerTheme: DividerThemeData(color: c.divider, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.accent,
        foregroundColor: c.onAccent,
        disabledBackgroundColor: c.surface2,
        disabledForegroundColor: c.faint,
        minimumSize: const Size.fromHeight(48),
        shape: shape,
        textStyle: const TextStyle(fontFamily: fontUi, fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.text,
        backgroundColor: c.surface2,
        side: BorderSide(color: c.borderStrong),
        minimumSize: const Size.fromHeight(44),
        shape: shape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: c.muted)),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surfaceSunk,
      labelStyle: TextStyle(color: c.muted),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: c.border)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: c.border)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: c.accent)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.surface2,
      contentTextStyle: TextStyle(fontFamily: fontUi, color: c.text),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(R.card), side: BorderSide(color: c.border)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
    }),
  );
}
