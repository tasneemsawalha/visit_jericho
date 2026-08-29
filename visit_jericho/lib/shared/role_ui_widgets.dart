import 'package:flutter/material.dart';

import '../core/app_palette.dart';
import 'app_scaffold.dart';
import 'role_config.dart';

class RoleContextBanner extends StatelessWidget {
  final String role;
  final bool isArabic;
  final Color accent;

  const RoleContextBanner({
    super.key,
    required this.role,
    required this.isArabic,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final roleLabel = localizedRoleLabel(role, isArabic);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline_rounded, color: accent, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isArabic
                      ? 'نوع الحساب: $roleLabel'
                      : 'Account type: $roleLabel',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isArabic
                ? 'الدور يحدد مجموعة المسارات المتاحة لك. التفضيلات (المدة، الميزانية، الاهتمامات) تخصّص الخطة ضمن هذه المجموعة.'
                : 'Your account type defines which routes are available. Preferences (duration, budget, interests) fine-tune the plan within that pool.',
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 12,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class RoleTipsCard extends StatelessWidget {
  final RoleExperience experience;
  final bool isArabic;
  final String sectionTitle;

  const RoleTipsCard({
    super.key,
    required this.experience,
    required this.isArabic,
    required this.sectionTitle,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final accent = experience.accentColor;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: AppSurface.accentCard(context, accent, radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            sectionTitle,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: palette.textPrimary,
                ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < experience.tips.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(experience.tips[i].icon, color: accent, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        experience.tips[i].title(isArabic),
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        experience.tips[i].body(isArabic),
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (i < experience.tips.length - 1) const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}

class RoleStopBadge extends StatelessWidget {
  final String label;
  final Color accent;

  const RoleStopBadge({
    super.key,
    required this.label,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: accent,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
