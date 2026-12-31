import 'package:flutter/material.dart';

/// Fixed colours of the night-sky screens: games, saved words and the review
/// card. They look the same in the light and dark themes.
abstract final class Night {
  static const sky = Color(0xFF14173F);
  static const panel = Color(0xFF1F2260);
  static const raised = Color(0xFF2E338A);
  static const line = Color(0xFF5C63C9);
  static const outline = Color(0xFF8F95DE);
  static const soft = Color(0xFFC9CCF5); // secondary text on sky and panel
  static const star = Color(0xFFFFD66B);
  static const dimStar = Color(0xFFF0E3BC);
  static const coral = Color(0xFFFF8A75);
  static const coralPaper = Color(0xFFFFD5CC);
  static const coralInk = Color(0xFF5C1509);
  static const ink = Color(0xFF171A3D);
}

ThemeData buildTheme(Color seed, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  // The default accent is the ink itself, which turns star yellow at night.
  final own = seed == Night.ink;
  var scheme = ColorScheme.fromSeed(
      seedColor: own ? const Color(0xFF3D45C4) : seed, brightness: brightness);
  scheme = dark
      ? scheme.copyWith(
          primary: own ? Night.star : null,
          onPrimary: own ? Night.ink : null,
          primaryContainer: own ? Night.raised : null,
          onPrimaryContainer: own ? Colors.white : null,
          secondaryContainer: Night.raised,
          onSecondaryContainer: Colors.white,
          surface: Night.sky,
          onSurface: Colors.white,
          onSurfaceVariant: Night.soft,
          surfaceContainerLowest: Night.sky,
          surfaceContainerLow: Night.panel,
          surfaceContainer: Night.panel,
          surfaceContainerHigh: const Color(0xFF282C78),
          surfaceContainerHighest: Night.raised,
          outline: Night.outline,
          outlineVariant: const Color(0xFF3A3F96),
        )
      : scheme.copyWith(
          primary: own ? Night.ink : null,
          onPrimary: Colors.white,
          primaryContainer: own ? const Color(0xFFE4E7FB) : null,
          onPrimaryContainer: own ? const Color(0xFF2F37A8) : null,
          secondaryContainer: const Color(0xFFE4E7FB),
          onSecondaryContainer: const Color(0xFF2F37A8),
          surface: const Color(0xFFF1F3FC),
          onSurface: Night.ink,
          onSurfaceVariant: const Color(0xFF5A5E85),
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Colors.white,
          surfaceContainer: Colors.white,
          surfaceContainerHigh: const Color(0xFFE4E7FB),
          surfaceContainerHighest: const Color(0xFFDDE1F8),
          outlineVariant: const Color(0xFFD5D9F2),
        );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'LINESeedSansTH',
    brightness: brightness,
  );
  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'LINESeedSansTH',
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      side: BorderSide(color: scheme.outlineVariant),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        textStyle: const TextStyle(
            fontFamily: 'LINESeedSansTH',
            fontSize: 16,
            fontWeight: FontWeight.w700),
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
    }),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    ),
  );
}
