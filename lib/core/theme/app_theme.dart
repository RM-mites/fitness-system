import 'package:flutter/material.dart';

class AppColors {
  const AppColors._();

  static const primary = Color(0xFF6C63FF);
  static const secondary = Color(0xFF7B61FF);
  static const onPrimary = Colors.white;
  static const success = Color(0xFF22C58B);
  static const error = Color(0xFFE5484D);
  static const favorite = Color(0xFFFF4D6D);
  static const protein = Color(0xFF2BB894);
  static const carbs = Color(0xFF5B8DEF);
  static const fats = Color(0xFFF59E42);
  static const water = Color(0xFF3B9BF5);
  static const steps = Color(0xFF7CB342);
  static const calories = Color(0xFFFF7A45);
  static const beginner = Color(0xFF2BB673);
  static const intermediate = Color(0xFFF5A623);

  static const light = AppPalette(
    background: Color(0xFFF5F4FB),
    surface: Colors.white,
    surfaceAlt: Color(0xFFEFEDF8),
    text: Color(0xFF1B1B2F),
    muted: Color(0xFF6E6E85),
    border: Color(0xFFE6E6F0),
    shadow: Color(0x1A000000),
  );

  static const dark = AppPalette(
    background: Color(0xFF141422),
    surface: Color(0xFF1E1E30),
    surfaceAlt: Color(0xFF141422),
    text: Colors.white,
    muted: Colors.white70,
    border: Color(0xFF2E2E45),
    shadow: Color(0x40000000),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

class AppPalette {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.text,
    required this.muted,
    required this.border,
    required this.shadow,
  });

  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color text;
  final Color muted;
  final Color border;
  final Color shadow;
}

class AppTheme {
  const AppTheme._();

  static ThemeData get light => _build(Brightness.light, AppColors.light);
  static ThemeData get dark => _build(Brightness.dark, AppColors.dark);

  static ThemeData _build(Brightness brightness, AppPalette palette) {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: brightness,
        ).copyWith(
          primary: AppColors.primary,
          onPrimary: AppColors.onPrimary,
          secondary: AppColors.secondary,
          onSecondary: AppColors.onPrimary,
          surface: palette.surface,
          onSurface: palette.text,
          error: AppColors.error,
          onError: AppColors.onPrimary,
          outline: palette.border,
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.background,
      appBarTheme: AppBarTheme(
        backgroundColor: palette.surface,
        foregroundColor: palette.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.surface,
        indicatorColor: AppColors.primary.withValues(alpha: 0.2),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceAlt,
        hintStyle: TextStyle(color: palette.muted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}
