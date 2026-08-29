import 'package:flutter/material.dart';

/// Semantic palette resolved from the active theme (light or dark).
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color background;
  final Color backgroundAlt;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceMuted;
  final Color border;
  final Color borderLight;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color primary;
  final Color primaryLight;
  final Color primaryDark;
  final Color onPrimary;
  final LinearGradient heroGradient;
  final Color shadowColor;
  final Color snackBarBackground;

  const AppPalette({
    required this.background,
    required this.backgroundAlt,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceMuted,
    required this.border,
    required this.borderLight,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.primary,
    required this.primaryLight,
    required this.primaryDark,
    required this.onPrimary,
    required this.heroGradient,
    required this.shadowColor,
    required this.snackBarBackground,
  });

  static const light = AppPalette(
    background: Color(0xFFF7F3ED),
    backgroundAlt: Color(0xFFEDE6DA),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFFDFCFA),
    surfaceMuted: Color(0xFFF0EBE3),
    border: Color(0xFFE4DDD3),
    borderLight: Color(0xFFF0EBE3),
    textPrimary: Color(0xFF1C2430),
    textSecondary: Color(0xFF5C6578),
    textMuted: Color(0xFF8B95A8),
    primary: Color(0xFF0B7A6E),
    primaryLight: Color(0xFFD4F5F0),
    primaryDark: Color(0xFF065F56),
    onPrimary: Colors.white,
    heroGradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFDF8F0), Color(0xFFF7F3ED)],
    ),
    shadowColor: Color(0x0F000000),
    snackBarBackground: Color(0xFF1C2430),
  );

  static const dark = AppPalette(
    background: Color(0xFF0F1419),
    backgroundAlt: Color(0xFF151C24),
    surface: Color(0xFF1A222D),
    surfaceElevated: Color(0xFF212B38),
    surfaceMuted: Color(0xFF182028),
    border: Color(0xFF2D3848),
    borderLight: Color(0xFF242E3C),
    textPrimary: Color(0xFFF0F4F8),
    textSecondary: Color(0xFFB8C4D4),
    textMuted: Color(0xFF8B98A8),
    primary: Color(0xFF3DD9C4),
    primaryLight: Color(0xFF1A3D38),
    primaryDark: Color(0xFF5EEAD4),
    onPrimary: Color(0xFF042F2E),
    heroGradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF151C24), Color(0xFF0F1419)],
    ),
    shadowColor: Color(0x66000000),
    snackBarBackground: Color(0xFF212B38),
  );

  @override
  AppPalette copyWith({
    Color? background,
    Color? backgroundAlt,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceMuted,
    Color? border,
    Color? borderLight,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? primary,
    Color? primaryLight,
    Color? primaryDark,
    Color? onPrimary,
    LinearGradient? heroGradient,
    Color? shadowColor,
    Color? snackBarBackground,
  }) {
    return AppPalette(
      background: background ?? this.background,
      backgroundAlt: backgroundAlt ?? this.backgroundAlt,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      border: border ?? this.border,
      borderLight: borderLight ?? this.borderLight,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      primary: primary ?? this.primary,
      primaryLight: primaryLight ?? this.primaryLight,
      primaryDark: primaryDark ?? this.primaryDark,
      onPrimary: onPrimary ?? this.onPrimary,
      heroGradient: heroGradient ?? this.heroGradient,
      shadowColor: shadowColor ?? this.shadowColor,
      snackBarBackground: snackBarBackground ?? this.snackBarBackground,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      backgroundAlt: Color.lerp(backgroundAlt, other.backgroundAlt, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderLight: Color.lerp(borderLight, other.borderLight, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryLight: Color.lerp(primaryLight, other.primaryLight, t)!,
      primaryDark: Color.lerp(primaryDark, other.primaryDark, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      heroGradient: LinearGradient(
        begin: other.heroGradient.begin,
        end: other.heroGradient.end,
        colors: [
          Color.lerp(heroGradient.colors.first, other.heroGradient.colors.first, t)!,
          Color.lerp(heroGradient.colors.last, other.heroGradient.colors.last, t)!,
        ],
      ),
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t)!,
      snackBarBackground: Color.lerp(snackBarBackground, other.snackBarBackground, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;

  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
}
