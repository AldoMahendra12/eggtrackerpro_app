import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static TextTheme _buildTextTheme(TextTheme base) {
    return GoogleFonts.montserratTextTheme(base).copyWith(
      bodyLarge: GoogleFonts.montserratTextTheme(base).bodyLarge?.copyWith(
            fontWeight: FontWeight.w400,
            letterSpacing: -0.2,
          ),
      bodyMedium: GoogleFonts.montserratTextTheme(base).bodyMedium?.copyWith(
            fontWeight: FontWeight.w400,
            letterSpacing: -0.2,
          ),
      bodySmall: GoogleFonts.montserratTextTheme(base).bodySmall?.copyWith(
            fontWeight: FontWeight.w400,
            letterSpacing: -0.2,
          ),
      titleLarge: GoogleFonts.montserratTextTheme(base).titleLarge?.copyWith(
            fontWeight: FontWeight.w400,
            letterSpacing: -0.3,
          ),
      titleMedium: GoogleFonts.montserratTextTheme(base).titleMedium?.copyWith(
            fontWeight: FontWeight.w400,
            letterSpacing: -0.2,
          ),
      titleSmall: GoogleFonts.montserratTextTheme(base).titleSmall?.copyWith(
            fontWeight: FontWeight.w400,
            letterSpacing: -0.2,
          ),
    );
  }

  static ThemeData get lightTheme {
    final baseTextTheme = ThemeData.light().textTheme;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.lightBg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primaryGreen,
        brightness: Brightness.light,
        primary: AppColors.primaryGreen,
        secondary: AppColors.accentPurple,
        surface: AppColors.lightCard,
      ),
      textTheme: _buildTextTheme(baseTextTheme).apply(
        bodyColor: AppColors.textDark,
        displayColor: AppColors.textDark,
      ),
      cardTheme: CardTheme(
        color: AppColors.lightCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryGreen,
          foregroundColor: Colors.black,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            inherit: true,
            fontFamily: 'Montserrat',
            fontSize: 16,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.2,
          ),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: const TextStyle(
          inherit: true,
          fontFamily: 'Montserrat',
          fontSize: 18,
          fontWeight: FontWeight.w400,
          color: AppColors.textDark,
          letterSpacing: -0.3,
        ),
        iconTheme: const IconThemeData(color: AppColors.textDark),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.lightCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }

  static ThemeData get darkTheme {
    final baseTextTheme = ThemeData.dark().textTheme;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primaryGreen,
        brightness: Brightness.dark,
        primary: AppColors.primaryGreen,
        secondary: AppColors.accentPurple,
        surface: AppColors.darkCard,
      ),
      textTheme: _buildTextTheme(baseTextTheme),
      cardTheme: CardTheme(
        color: AppColors.darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}
