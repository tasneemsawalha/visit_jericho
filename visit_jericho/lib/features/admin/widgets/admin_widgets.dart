import 'package:flutter/material.dart';

import '../../../core/app_typography.dart';
import '../admin_error_utils.dart';
import '../admin_theme.dart';

class AdminScaffoldBody extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? action;
  final Widget child;

  const AdminScaffoldBody({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AdminTheme.pageTitle),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(subtitle!, style: AdminTheme.pageSubtitle),
        ],
        if (action != null) ...[
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: action!),
        ],
        const SizedBox(height: 16),
        Expanded(child: child),
      ],
    );
  }
}

class AdminStatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color tint;
  final VoidCallback? onTap;

  const AdminStatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AdminTheme.glassPanel(
          radius: 20,
          tint: tint,
          padding: EdgeInsets.all(
  MediaQuery.of(context).size.width < 700 ? 14 : 18,
),
          child: Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisAlignment: MainAxisAlignment.spaceBetween,
  children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: tint.withValues(alpha: 0.22)),
                ),
                child: Icon(icon, color: tint, size: 22),
              ),
              SizedBox(
  height: MediaQuery.of(context).size.width < 700 ? 8 : 12,
),
              Text(
                value,
                style: const TextStyle(
                  color: AdminTheme.textPrimary,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
          Text(
  label,
  maxLines: 2,
  overflow: TextOverflow.ellipsis,
  style: TextStyle(
    color: AdminTheme.textMuted,
    fontSize: MediaQuery.of(context).size.width < 700 ? 11 : 12,
    fontWeight: FontWeight.w600,
    height: 1.2,
  ),
),
            ],
          ),
        ),
      ),
    );
  }
}

class AdminListTileCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? trailing;
  final bool active;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const AdminListTileCard({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.active = true,
    this.onTap,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: AdminTheme.glassCard(radius: 16, borderOpacity: 0.14),
            child: Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: active ? AdminTheme.success : AdminTheme.danger,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (active ? AdminTheme.success : AdminTheme.danger)
                            .withValues(alpha: 0.35),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: AdminTheme.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            color: AdminTheme.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AdminTheme.accentLight,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      trailing!,
                      style: const TextStyle(
                        color: AdminTheme.accentMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (onEdit != null)
                  IconButton(
                    onPressed: onEdit,
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.edit_rounded,
                      color: AdminTheme.accent.withValues(alpha: 0.9),
                      size: 19,
                    ),
                  ),
                if (onDelete != null)
                  IconButton(
                    onPressed: onDelete,
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: AdminTheme.danger.withValues(alpha: 0.9),
                      size: 19,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AdminPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool compact;

  const AdminPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: loading ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AdminTheme.accent,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AdminTheme.accent.withValues(alpha: 0.35),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 14 : 18,
          vertical: compact ? 10 : 12,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),
      child: loading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: compact ? 12 : 13,
              ),
            ),
    );
  }
}

class AdminFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const AdminFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? AdminTheme.accent.withValues(alpha: 0.12)
                  : AdminTheme.surfaceElevated,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected
                    ? AdminTheme.accent.withValues(alpha: 0.4)
                    : AdminTheme.border,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? AdminTheme.accentMuted : AdminTheme.textSecondary,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AdminActiveSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const AdminActiveSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: onChanged,
      title: const Text(
        'Visible in app',
        style: TextStyle(
          color: AdminTheme.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        value
            ? 'Active — shown on the map and in trip plans for users.'
            : 'Inactive — hidden from the app until you turn this on.',
        style: const TextStyle(color: AdminTheme.textMuted, fontSize: 12, height: 1.35),
      ),
      activeTrackColor: AdminTheme.accent.withValues(alpha: 0.45),
    );
  }
}

class AdminStatusLegend extends StatelessWidget {
  const AdminStatusLegend({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AdminTheme.accentLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AdminTheme.border),
      ),
      child: Row(
        children: [
          Expanded(child: _dot(AdminTheme.success, 'Active = visible on map')),
          const SizedBox(width: 12),
          Expanded(child: _dot(AdminTheme.danger, 'Inactive = hidden')),
        ],
      ),
    );
  }

  Widget _dot(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: AdminTheme.textSecondary, fontSize: 11),
          ),
        ),
      ],
    );
  }
}

class AdminErrorBanner extends StatelessWidget {
  final String message;

  const AdminErrorBanner({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AdminTheme.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AdminTheme.danger.withValues(alpha: 0.22)),
      ),
      child: Text(
        friendlyAdminError(message),
        style: TextStyle(color: AdminTheme.danger.withValues(alpha: 0.95)),
      ),
    );
  }
}

class AdminFormScaffold extends StatelessWidget {
  final String title;
  final Widget child;
  final bool loading;

  const AdminFormScaffold({
    super.key,
    required this.title,
    required this.child,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AdminTheme.formTheme(),
      child: Scaffold(
        body: AdminTheme.gradientBackground(
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: AdminTheme.textPrimary,
                        ),
                      ),
                      Expanded(
                        child: Text(title, style: AdminTheme.pageTitle),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: loading
                      ? const Center(
                          child: CircularProgressIndicator(color: AdminTheme.accent),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                          child: AdminTheme.glassPanel(
                            padding: const EdgeInsets.all(20),
                            child: child,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
