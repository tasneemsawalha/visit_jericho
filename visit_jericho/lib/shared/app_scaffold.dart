import 'package:flutter/material.dart';

import '../core/app_palette.dart';

class AppScaffold extends StatelessWidget {
  final Widget body;
  final PreferredSizeWidget? appBar;
  final bool embedInShell;
  final bool showHeroGradient;
  final Widget? floatingActionButton;
  final Color? backgroundColor;

  const AppScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.embedInShell = false,
    this.showHeroGradient = false,
    this.floatingActionButton,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bg = backgroundColor ?? palette.background;

    return Scaffold(
      backgroundColor: embedInShell ? Colors.transparent : bg,
      appBar: appBar,
      floatingActionButton: floatingActionButton,
      body: embedInShell
          ? body
          : Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: bg),
                if (showHeroGradient)
                  DecoratedBox(
                    decoration: BoxDecoration(gradient: palette.heroGradient),
                  ),
                body,
              ],
            ),
    );
  }
}

class AppSurface {
  static List<BoxShadow> softShadow(BuildContext context) => [
        BoxShadow(
          color: context.palette.shadowColor,
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ];

  static BoxDecoration card(
    BuildContext context, {
    Color? color,
    Color? borderColor,
    double radius = 20,
    bool shadow = true,
  }) {
    final palette = context.palette;
    return BoxDecoration(
      color: color ?? palette.surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor ?? palette.borderLight),
      boxShadow: shadow ? softShadow(context) : null,
    );
  }

  static BoxDecoration accentCard(
    BuildContext context,
    Color accent, {
    double radius = 20,
  }) {
    final palette = context.palette;
    return BoxDecoration(
      color: palette.surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: accent.withValues(alpha: 0.22)),
      boxShadow: softShadow(context),
    );
  }
}

class AppSectionTitle extends StatelessWidget {
  final String title;
  final Color? accent;

  const AppSectionTitle({
    super.key,
    required this.title,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final barColor = accent ?? palette.primary;
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: barColor,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: palette.textPrimary,
              ),
        ),
      ],
    );
  }
}
