import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Primary Green Palette
  static const Color primaryGreen = Color(0xFFD4F35E);
  static const Color limeGreen = Color(0xFFC5F135);
  static const Color lightGreen = Color(0xFFB3E11A);
  static const Color darkGreen = Color(0xFF0DBF0D);

  // Accent Purple Palette
  static const Color accentPurple = Color(0xFF9C7DFC);
  static const Color lightPurple = Color(0xFFB6ACFF);
  static const Color palePurple = Color(0xFFE8E0FF);

  // Orange / Egg Palette
  static const Color eggOrange = Color(0xFFFF9800);
  static const Color eggYellow = Color(0xFFFFD54F);
  static const Color warmOrange = Color(0xFFFFA726);

  // Neutral - Light Mode
  static const Color lightBg = Color(0xFFF5F5F0);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFF8F8F5);
  static const Color lightBorder = Color(0xFFE0E0E0);

  // Neutral - Dark Mode
  static const Color darkBg = Color(0xFF121212);
  static const Color darkCard = Color(0xFF1E1E2A);
  static const Color darkSurface = Color(0xFF1A1A2E);
  static const Color darkBorder = Color(0xFF2A2A3E);

  // Text Colors
  static const Color textDark = Color(0xFF111111);
  static const Color textMedium = Color(0xFF444444);
  static const Color textLight = Color(0xFF666666);
  static const Color textWhite = Color(0xFFFFFFFF);
  static const Color textOnDark = Color(0xFFE0E0E0);

  // Status Colors
  static const Color success = Color(0xFF4CAF50);
  static const Color warning = Color(0xFFFFC107);
  static const Color error = Color(0xFFEF5350);
  static const Color info = Color(0xFF42A5F5);

  // Bottom Nav
  static const Color navBarBg = Color(0xFF1A1A2E);

  // Chart Colors
  static const Color chartGreen = Color(0xFFC5F135);
  static const Color chartPurple = Color(0xFF9C7DFC);
  static const Color chartOrange = Color(0xFFFF9800);
  static const Color chartRed = Color(0xFFEF5350);

  // Gradients
  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accentPurple, lightPurple],
  );

  static const LinearGradient limeGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [limeGreen, lightGreen],
  );

  static const LinearGradient darkCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2A2A3E), Color(0xFF1E1E2A)],
  );

  static const LinearGradient lightCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFFFFF), Color(0xFFF8F8F5)],
  );
}
