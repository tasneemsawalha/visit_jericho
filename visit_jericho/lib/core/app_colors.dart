import 'package:flutter/material.dart';

/// Visit Jericho — Jericho Oasis luxury tourism palette.
class AppColors {
  // Canvas
  static const Color background = Color(0xFFF7F3ED);
  static const Color backgroundAlt = Color(0xFFEDE6DA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceElevated = Color(0xFFFDFCFA);
  static const Color surfaceMuted = Color(0xFFF0EBE3);

  static const Color border = Color(0xFFE4DDD3);
  static const Color borderLight = Color(0xFFF0EBE3);

  // Primary — oasis teal
  static const Color primary = Color(0xFF0B7A6E);
  static const Color primaryLight = Color(0xFFD4F5F0);
  static const Color primaryDark = Color(0xFF065F56);

  // Legacy aliases (keep imports working)
  static const Color accent = primary;
  static const Color accentLight = primaryLight;
  static const Color accentDark = primaryDark;

  // Secondary — desert sand
  static const Color secondary = Color(0xFFB8894A);
  static const Color secondaryLight = Color(0xFFF3E6D4);
  static const Color sand = secondary;
  static const Color sandLight = secondaryLight;

  // Accents
  static const Color sunset = Color(0xFFE8A04A);
  static const Color olive = Color(0xFF5C7A4A);
  static const Color clay = Color(0xFF9C6B4E);

  // Role accents
  static const Color visitorAccent = Color(0xFF0B7A6E);
  static const Color studentAccent = Color(0xFF4F6FD8);
  static const Color familyAccent = Color(0xFF059669);
  static const Color adminAccent = Color(0xFF7C3AED);

  // Text
  static const Color textPrimary = Color(0xFF1C2430);
  static const Color textSecondary = Color(0xFF5C6578);
  static const Color textMuted = Color(0xFF8B95A8);

  // Status
  static const Color error = Color(0xFFDC2626);
  static const Color warning = Color(0xFFD97706);
  static const Color success = Color(0xFF059669);
  static const Color info = Color(0xFF0284C7);

  static Color roleAccent(String role) {
    switch (role.toLowerCase()) {
      case 'student':
        return studentAccent;
      case 'family':
        return familyAccent;
      case 'admin':
        return adminAccent;
      default:
        return visitorAccent;
    }
  }

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFDF8F0), Color(0xFFF7F3ED)],
  );

  static const LinearGradient sunsetGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE8A04A), Color(0xFFB8894A)],
  );

  static const LinearGradient imageFade = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Colors.transparent, Color(0x00000000), Color(0xF5FFFFFF)],
    stops: [0.0, 0.5, 1.0],
  );

  static const LinearGradient glassOverlay = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xCCFFFFFF),
      Color(0xE6FFFFFF),
    ],
  );
}
