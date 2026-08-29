import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/app_palette.dart';

/// Floating snackbar with readable contrast in light and dark mode.
void showAppSnackBar(
  BuildContext context,
  String message, {
  bool error = false,
  double extraBottomMargin = 88,
}) {
  final palette = context.palette;
  final bottom = extraBottomMargin + MediaQuery.paddingOf(context).bottom;

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        backgroundColor: error ? AppColors.error : palette.snackBarBackground,
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(16, 0, 16, bottom),
        duration: Duration(seconds: error ? 4 : 3),
      ),
    );
}

ButtonStyle appPrimaryButtonStyle(AppPalette palette) {
  return FilledButton.styleFrom(
    backgroundColor: palette.primary,
    foregroundColor: palette.onPrimary,
    disabledBackgroundColor: palette.primary.withValues(alpha: 0.38),
    disabledForegroundColor: palette.onPrimary.withValues(alpha: 0.72),
    minimumSize: const Size(double.infinity, 52),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
  );
}

TextStyle appFieldTextStyle(AppPalette palette) =>
    TextStyle(color: palette.textPrimary, fontSize: 15);
