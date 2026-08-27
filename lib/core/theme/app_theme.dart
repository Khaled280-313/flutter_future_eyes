import 'package:flutter/material.dart';

/// سمة التطبيق عالية التباين للمكفوفين
/// High-contrast theme optimized for blind and visually impaired users
class AppTheme {
  AppTheme._();

  // ─── Colors ───
  static const Color primaryBlack = Color(0xFF000000);
  static const Color primaryWhite = Color(0xFFFFFFFF);
  static const Color accentGreen = Color(0xFF00FF00); // Success feedback
  static const Color accentRed = Color(0xFFFF0000); // Error feedback
  static const Color grey = Color(0xFF888888);
  static const Color accentYellow = Color(0xFFFFFF00); // Warning feedback
  // ─── Font Sizes (extra large for accessibility) ───
  static const double fontSizeSmall = 24.0;
  static const double fontSizeMedium = 28.0;
  static const double fontSizeLarge = 36.0;
  static const double fontSizeXLarge = 48.0;

  // ─── Button Dimensions ───
  static const double buttonMinHeight = 120.0;
  static const double buttonBorderWidth = 4.0;
  static const double buttonBorderRadius = 20.0;

  // ─── Spacing ───
  static const double spacingSmall = 16.0;
  static const double spacingMedium = 24.0;
  static const double spacingLarge = 32.0;
  static const double spacingXLarge = 48.0;

  /// السمة الرئيسية - أبيض وأسود عالي التباين
  static ThemeData get darkHighContrast {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: primaryBlack,
      primaryColor: primaryWhite,
      colorScheme: const ColorScheme.dark(
        primary: primaryWhite,
        onPrimary: primaryBlack,
        secondary: primaryWhite,
        onSecondary: primaryBlack,
        surface: primaryBlack,
        onSurface: primaryWhite,
        error: accentRed,
        onError: primaryWhite,
      ),
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontSize: fontSizeXLarge,
          fontWeight: FontWeight.bold,
          color: primaryWhite,
          height: 1.4,
        ),
        displayMedium: TextStyle(
          fontSize: fontSizeLarge,
          fontWeight: FontWeight.bold,
          color: primaryWhite,
          height: 1.3,
        ),
        headlineLarge: TextStyle(
          fontSize: fontSizeLarge,
          fontWeight: FontWeight.w700,
          color: primaryWhite,
          height: 1.3,
        ),
        headlineMedium: TextStyle(
          fontSize: fontSizeMedium,
          fontWeight: FontWeight.w600,
          color: primaryWhite,
          height: 1.3,
        ),
        bodyLarge: TextStyle(
          fontSize: fontSizeMedium,
          fontWeight: FontWeight.normal,
          color: primaryWhite,
          height: 1.5,
        ),
        bodyMedium: TextStyle(
          fontSize: fontSizeSmall,
          fontWeight: FontWeight.normal,
          color: primaryWhite,
          height: 1.5,
        ),
        labelLarge: TextStyle(
          fontSize: fontSizeLarge,
          fontWeight: FontWeight.bold,
          color: primaryBlack,
          height: 1.3,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryWhite,
          foregroundColor: primaryBlack,
          minimumSize: const Size(double.infinity, buttonMinHeight),
          textStyle: const TextStyle(
            fontSize: fontSizeLarge,
            fontWeight: FontWeight.bold,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(buttonBorderRadius),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: primaryBlack,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: spacingMedium,
          vertical: spacingMedium,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonBorderRadius),
          borderSide: const BorderSide(
            color: primaryWhite,
            width: buttonBorderWidth,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonBorderRadius),
          borderSide: const BorderSide(
            color: primaryWhite,
            width: buttonBorderWidth,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonBorderRadius),
          borderSide: const BorderSide(
            color: accentGreen,
            width: buttonBorderWidth + 2,
          ),
        ),
        labelStyle: const TextStyle(
          fontSize: fontSizeMedium,
          color: primaryWhite,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: TextStyle(
          fontSize: fontSizeSmall,
          color: primaryWhite.withValues(alpha: 0.5),
        ),
        errorStyle: const TextStyle(
          fontSize: fontSizeSmall,
          color: accentRed,
          fontWeight: FontWeight.bold,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: primaryBlack,
        foregroundColor: primaryWhite,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontSize: fontSizeLarge,
          fontWeight: FontWeight.bold,
          color: primaryWhite,
        ),
      ),
    );
  }
}
