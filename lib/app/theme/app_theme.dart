import 'package:flutter/material.dart';

class AppColors {
  const AppColors._();

  static const Color parchment = Color(0xFFFAF6EE);
  static const Color sandstone = Color(0xFFF3ECE0);
  static const Color sandstoneHover = Color(0xFFEAE0CE);
  static const Color lapis = Color(0xFF13294B);
  static const Color lapisDark = Color(0xFF0E1E38);
  static const Color lapisMid = Color(0xFF18335C);
  static const Color mapSky = Color(0xFF10223E);
  static const Color saffron = Color(0xFFD97706);
  static const Color saffronDark = Color(0xFFB45309);
  static const Color amberLight = Color(0xFFFBBF24);
  static const Color turquoise = Color(0xFF0D9488);
  static const Color turquoiseDark = Color(0xFF0F766E);
  static const Color slateBody = Color(0xFF334155);
  static const Color slateMuted = Color(0xFF475569);
  static const Color emeraldText = Color(0xFF34D399);
}

class AppTheme {
  const AppTheme._();

  static ThemeData buildTheme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.parchment,
      colorScheme: const ColorScheme.light(
        primary: AppColors.saffron,
        secondary: AppColors.turquoise,
        surface: AppColors.parchment,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: AppColors.lapis,
      ),
      fontFamilyFallback: const ['Vazirmatn', 'IRANSans', 'Tahoma', 'sans-serif'],
    );

    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.lapis,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.lapis,
        displayColor: AppColors.lapis,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.saffron,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
      ),
    );
  }
}
