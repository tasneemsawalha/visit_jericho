import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/app_palette.dart';
import '../features/auth/auth_locale.dart';
import 'theme_mode_provider.dart';

/// Language + dark mode + About controls for page headers (matches EN | AR pill style).
class AppTopControls extends ConsumerWidget {
  final bool compact;

  const AppTopControls({super.key, this.compact = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final isArabic = ref.watch(authLanguageProvider) == AuthLanguage.ar;
    final isDark = ref.watch(themeModeProvider) == AppThemeMode.dark;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // About — على يسار EN | AR
        _pillButton(
          context,
          palette: palette,
          compact: compact,
          onPressed: () => context.push('/about'),
          tooltip: isArabic ? 'عن التطبيق' : 'About app',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: compact ? 16 : 18,
                color: palette.textPrimary,
              ),
              const SizedBox(width: 6),
              Text(
                isArabic ? 'حول' : 'About',
                style: TextStyle(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: compact ? 12 : 13,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),

        // Language
        _pillButton(
          context,
          palette: palette,
          compact: compact,
          onPressed: () {
            ref.read(authLanguageProvider.notifier).state =
                isArabic ? AuthLanguage.en : AuthLanguage.ar;
          },
          child: Text(
            isArabic ? 'AR | EN' : 'EN | AR',
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: compact ? 12 : 13,
            ),
          ),
        ),
        const SizedBox(width: 8),

        // Dark / Light mode
        _pillButton(
          context,
          palette: palette,
          compact: compact,
          onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
          tooltip: isDark ? 'Light mode' : 'Dark mode',
          child: Icon(
            isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            color: palette.textPrimary,
            size: compact ? 18 : 20,
          ),
        ),
      ],
    );
  }
}

Widget _pillButton(
  BuildContext context, {
  required AppPalette palette,
  required bool compact,
  required VoidCallback onPressed,
  required Widget child,
  String? tooltip,
}) {
  final button = TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      minimumSize: Size(compact ? 36 : 40, compact ? 36 : 40),
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
    ),
    child: child,
  );

  return Container(
    decoration: BoxDecoration(
      color: palette.surface,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: palette.border),
    ),
    child: tooltip == null ? button : Tooltip(message: tooltip, child: button),
  );
}