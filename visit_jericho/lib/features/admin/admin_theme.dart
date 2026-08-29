import 'package:flutter/material.dart';

import '../../core/app_typography.dart';
import '../../core/app_colors.dart';
import '../../shared/app_scaffold.dart';

/// Premium light admin console — purple accent on Jericho Oasis canvas.
class AdminTheme {
  static const accent = AppColors.adminAccent;
  static const accentMuted = Color(0xFF6D28D9);
  static const accentSoft = Color(0xFFA78BFA);
  static const accentLight = Color(0xFFEDE9FE);

  static const bg = AppColors.background;
  static const bgTop = Color(0xFFFDF8FF);
  static const bgMid = AppColors.background;
  static const bgBottom = Color(0xFFF7F3ED);
  static const surface = AppColors.surface;
  static const surfaceHigh = AppColors.surfaceElevated;
  static const surfaceElevated = AppColors.surfaceElevated;
  static const border = AppColors.border;
  static const borderStrong = AppColors.border;

  static const textPrimary = AppColors.textPrimary;
  static const textSecondary = AppColors.textSecondary;
  static const textMuted = AppColors.textMuted;
  static const success = AppColors.success;
  static const danger = AppColors.error;
  static const warning = AppColors.warning;

  static const fieldTextStyle = TextStyle(color: textPrimary);

  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [bgTop, bgMid, bgBottom],
  );

  static const statTints = <Color>[
    AppColors.adminAccent,
    AppColors.info,
    AppColors.studentAccent,
    AppColors.sunset,
    AppColors.success,
    AppColors.secondary,
  ];

  static BoxDecoration glassCard({
    Color? tint,
    double radius = 20,
    double borderOpacity = 0.12,
  }) {
    final bar = tint ?? accent;
    return BoxDecoration(
      color: surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: bar.withValues(alpha: borderOpacity.clamp(0.08, 0.35))),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0F000000),
          blurRadius: 20,
          offset: Offset(0, 8),
        ),
      ],
    );
  }

  static Widget gradientBackground({required Widget child}) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(decoration: BoxDecoration(gradient: gradient)),
        Positioned(
          top: -80,
          right: -60,
          child: Container(
            width: 260,
            height: 260,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withValues(alpha: 0.07),
            ),
          ),
        ),
        Positioned(
          bottom: 120,
          left: -40,
          child: Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.sunset.withValues(alpha: 0.06),
            ),
          ),
        ),
        child,
      ],
    );
  }

  static Widget glassPanel({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(16),
    double radius = 20,
    Color? tint,
  }) {
    return Container(
      padding: padding,
      decoration: glassCard(radius: radius, tint: tint),
      child: child,
    );
  }

  static TextStyle get pageTitle => const TextStyle(
        color: textPrimary,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
      );

  static TextStyle get pageSubtitle => const TextStyle(
        color: textSecondary,
        fontSize: 13,
        height: 1.4,
        fontWeight: FontWeight.w500,
      );

  static InputDecoration fieldDecoration(String label, {String? hint}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(color: textSecondary),
        hintStyle: const TextStyle(color: textMuted),
        filled: true,
        fillColor: surfaceElevated,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: accent, width: 1.4),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      );

  static ThemeData formTheme() => ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: bg,
        textTheme: AppTypography.textTheme(isArabic: false),
        colorScheme: ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.light,
          surface: surface,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          foregroundColor: textPrimary,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
        dropdownMenuTheme: DropdownMenuThemeData(
          menuStyle: MenuStyle(
            backgroundColor: WidgetStatePropertyAll(surface),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: surfaceElevated,
          labelStyle: const TextStyle(color: textSecondary),
          hintStyle: const TextStyle(color: textMuted),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: accent, width: 1.4),
          ),
        ),
      );
}
