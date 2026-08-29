import 'package:flutter/material.dart';

import 'app_colors.dart';

class RoleTheme extends ThemeExtension<RoleTheme> {
  final Color accent;
  final Color accentLight;
  final String role;

  const RoleTheme({
    required this.accent,
    required this.accentLight,
    required this.role,
  });

  factory RoleTheme.forRole(String role) {
    final accent = AppColors.roleAccent(role);
    return RoleTheme(
      role: role,
      accent: accent,
      accentLight: Color.alphaBlend(accent.withValues(alpha: 0.12), Colors.white),
    );
  }

  @override
  RoleTheme copyWith({Color? accent, Color? accentLight, String? role}) {
    return RoleTheme(
      accent: accent ?? this.accent,
      accentLight: accentLight ?? this.accentLight,
      role: role ?? this.role,
    );
  }

  @override
  RoleTheme lerp(RoleTheme? other, double t) {
    if (other == null) return this;
    return RoleTheme(
      accent: Color.lerp(accent, other.accent, t)!,
      accentLight: Color.lerp(accentLight, other.accentLight, t)!,
      role: t < 0.5 ? role : other.role,
    );
  }
}

extension RoleThemeContext on BuildContext {
  RoleTheme get roleTheme =>
      Theme.of(this).extension<RoleTheme>() ??
      RoleTheme.forRole('visitor');
}
