import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Plus Jakarta Sans (EN) + Tajawal (AR) — bundled locally for reliable desktop builds.
abstract class AppTypography {
  static const String jakartaFamily = 'PlusJakartaSans';
  static const String tajawalFamily = 'Tajawal';

  static TextTheme textTheme({required bool isArabic}) {
    final family = isArabic ? tajawalFamily : jakartaFamily;
    final base = ThemeData.light().textTheme;

    TextStyle style({
      required double fontSize,
      FontWeight fontWeight = FontWeight.w400,
      Color color = AppColors.textPrimary,
      double? height,
      double letterSpacing = 0,
    }) {
      return TextStyle(
        fontFamily: family,
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );
    }

    return base.copyWith(
      displayLarge: style(
        fontSize: 34,
        fontWeight: FontWeight.w800,
        height: 1.15,
        letterSpacing: isArabic ? 0 : -0.5,
      ),
      headlineMedium: style(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        height: 1.2,
      ),
      titleLarge: style(
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: style(
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: style(
        fontSize: 15,
        color: AppColors.textSecondary,
        height: 1.5,
      ),
      bodyMedium: style(
        fontSize: 14,
        color: AppColors.textSecondary,
        height: 1.45,
      ),
      labelLarge: style(
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      labelSmall: style(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: AppColors.textMuted,
        letterSpacing: isArabic ? 0 : 0.2,
      ),
    );
  }
}
