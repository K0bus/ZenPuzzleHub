import 'package:material_ui/material_ui.dart';

/// Palette tirée de l'icône : galets sable, jade et ambre.
abstract final class ZenColors {
  static const sand = Color(0xFFD9C9A6);
  static const sandDark = Color(0xFFAE9A76);
  static const jade = Color(0xFF1DB98A);
  static const jadeDark = Color(0xFF14936D);
  static const amber = Color(0xFFF5A10E);
  static const amberDark = Color(0xFFD68508);
  static const cream = Color(0xFFF1E6C8);
  static const paper = Color(0xFFF6F3EE);
  static const ink = Color(0xFF2B2A27);
  static const error = Color(0xFFE06A5F);
  static const water = jade;

  /// Couleurs douces pour les zones (Rois, Sudoku à formes).
  static const regions = [
    Color(0xFFE5B1AE),
    Color(0xFFC2B5DC),
    Color(0xFFA2D1CF),
    Color(0xFFE8D69C),
    Color(0xFFCFDDE6),
    Color(0xFFAA9C8F),
    Color(0xFFE0C2A6),
    Color(0xFFB9D4A7),
    Color(0xFFE7BFD3),
    Color(0xFFB4BEDF),
  ];

  /// Noms des couleurs de [regions], pour les lecteurs d'écran.
  static const regionNames = [
    'corail',
    'lilas',
    'turquoise',
    'jaune',
    'gris',
    'brun',
    'pêche',
    'vert',
    'rose',
    'bleu',
  ];
}

abstract final class AppTheme {
  static ThemeData dark() => _base(
    const ColorScheme(
      brightness: Brightness.dark,
      primary: ZenColors.amber,
      onPrimary: Color(0xFF1A1305),
      primaryContainer: Color(0xFF3B2C12),
      onPrimaryContainer: ZenColors.amber,
      secondary: ZenColors.jade,
      onSecondary: Color(0xFF04140F),
      secondaryContainer: Color(0xFF143A2F),
      onSecondaryContainer: Color(0xFF8FE3C8),
      tertiary: ZenColors.sand,
      onTertiary: Color(0xFF1F1A10),
      error: ZenColors.error,
      onError: Colors.white,
      surface: Color(0xFF131316),
      onSurface: Color(0xFFEDEDEF),
      onSurfaceVariant: Color(0xFF94949C),
      surfaceContainerLowest: Color(0xFF0F0F12),
      surfaceContainerLow: Color(0xFF17171B),
      surfaceContainer: Color(0xFF1C1C21),
      surfaceContainerHigh: Color(0xFF25252B),
      surfaceContainerHighest: Color(0xFF2E2E35),
      outline: Color(0xFF55555E),
      outlineVariant: Color(0xFF2A2A31),
    ),
  );

  static ThemeData light() => _base(
    const ColorScheme(
      brightness: Brightness.light,
      primary: ZenColors.amberDark,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFFCE9C6),
      onPrimaryContainer: Color(0xFF8A5300),
      secondary: ZenColors.jadeDark,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFCDEFE2),
      onSecondaryContainer: Color(0xFF0B4F3B),
      tertiary: ZenColors.sandDark,
      onTertiary: Colors.white,
      error: ZenColors.error,
      onError: Colors.white,
      surface: ZenColors.paper,
      onSurface: ZenColors.ink,
      onSurfaceVariant: Color(0xFF7D786F),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Color(0xFFFBF9F5),
      surfaceContainer: Colors.white,
      surfaceContainerHigh: Color(0xFFEFEAE2),
      surfaceContainerHighest: Color(0xFFE6E0D6),
      outline: Color(0xFFB8B1A5),
      outlineVariant: Color(0xFFE7E1D7),
    ),
  );

  static ThemeData _base(ColorScheme scheme) {
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    final text = base.textTheme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: text.copyWith(
        headlineMedium: text.headlineMedium?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
        ),
        headlineSmall: text.headlineSmall?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        bodyMedium: text.bodyMedium?.copyWith(letterSpacing: 0.2),
        bodySmall: text.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
          letterSpacing: 0.3,
        ),
      ),
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainer,
        dragHandleColor: scheme.outline,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.surfaceContainerHighest,
        contentTextStyle: TextStyle(color: scheme.onSurface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
