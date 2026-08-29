import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_palette.dart';
import 'role_config.dart';
import 'role_shell_tab_provider.dart';

class RoleSideMenu extends ConsumerWidget {
  final String role;
  final bool isArabic;

  const RoleSideMenu({
    super.key,
    required this.role,
    required this.isArabic,
  });

  String _t(String en, String ar) {
    return isArabic ? ar : en;
  }

  void _closeAndSelectTab(
    BuildContext context,
    WidgetRef ref,
    int tab,
  ) {
    Navigator.of(context).pop();

    ref.read(roleShellTabProvider.notifier).state = tab;
  }

  void _closeAndOpenRoute(
    BuildContext context,
    String route,
  ) {
    Navigator.of(context).pop();

    Future<void>.delayed(Duration.zero, () {
      if (context.mounted) {
        context.push(route);
      }
    });
  }

  Future<void> _logout(BuildContext context) async {
    Navigator.of(context).pop();

    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('access_token');
    await prefs.remove('refresh_token');

    if (!context.mounted) return;

    context.go('/signin');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final experience = experienceForRole(role);
    final accent = experience.accentColor;
    final palette = context.palette;

    return Drawer(
      width: 310,
      backgroundColor: palette.background,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(
                20,
                22,
                20,
                20,
              ),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.10),
                border: Border(
                  bottom: BorderSide(
                    color: accent.withValues(alpha: 0.20),
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(
                      experience.icon,
                      color: accent,
                      size: 26,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    experience.dashboardTitle(isArabic),
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    localizedRoleLabel(role, isArabic),
                    style: TextStyle(
                      color: accent,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  12,
                  14,
                  12,
                  14,
                ),
                children: [
                  _sectionTitle(
                    _t('MAIN', 'الرئيسية'),
                    palette.textMuted,
                  ),

                  _menuItem(
                    context: context,
                    icon: Icons.dashboard_rounded,
                    title: _t(
                      'Dashboard',
                      'لوحة التحكم',
                    ),
                    accent: accent,
                    onTap: () {
                      _closeAndSelectTab(
                        context,
                        ref,
                        0,
                      );
                    },
                  ),

                  _menuItem(
                    context: context,
                    icon: Icons.explore_rounded,
                    title: _t(
                      'Visit Hub',
                      'مركز الزيارات',
                    ),
                    accent: accent,
                    onTap: () {
                      _closeAndSelectTab(
                        context,
                        ref,
                        1,
                      );
                    },
                  ),

                  _menuItem(
                    context: context,
                    icon: Icons.map_rounded,
                    title: _t(
                      'Trip Planner',
                      'مخطط الرحلة',
                    ),
                    accent: accent,
                    onTap: () {
                      _closeAndSelectTab(
                        context,
                        ref,
                        2,
                      );
                    },
                  ),

                  _menuItem(
                    context: context,
                    icon: Icons.auto_awesome_rounded,
                    title: _t(
                      'AI Guide',
                      'المرشد الذكي',
                    ),
                    accent: accent,
                    onTap: () {
                      _closeAndSelectTab(
                        context,
                        ref,
                        3,
                      );
                    },
                  ),

                  _menuItem(
                    context: context,
                    icon: Icons.person_rounded,
                    title: _t(
                      'Profile',
                      'الملف الشخصي',
                    ),
                    accent: accent,
                    onTap: () {
                      _closeAndSelectTab(
                        context,
                        ref,
                        4,
                      );
                    },
                  ),

                  const SizedBox(height: 14),

                  _sectionTitle(
                    _t('PLANNING', 'التخطيط'),
                    palette.textMuted,
                  ),

                  _menuItem(
                    context: context,
                    icon: Icons.tune_rounded,
                    title: _t(
                      'Plan Preferences',
                      'تفضيلات الخطة',
                    ),
                    accent: accent,
                    onTap: () {
                      _closeAndOpenRoute(
                        context,
                        '/visits/preferences',
                      );
                    },
                  ),

                  _menuItem(
  context: context,
  icon: Icons.qr_code_scanner_rounded,
  title: _t(
    'Scan QR',
    'مسح QR',
  ),
  accent: accent,
  onTap: () {
    _closeAndOpenRoute(
      context,
      '/qr-scan',
    );
  },
),

const SizedBox(height: 14),

_sectionTitle(
  _t('SAFETY', 'السلامة'),
  palette.textMuted,
),

_menuItem(
  context: context,
  icon: Icons.emergency_rounded,
  title: _t(
    'Emergency Services',
    'خدمات الطوارئ',
  ),
  accent: accent,
  onTap: () {
    _closeAndOpenRoute(
      context,
      '/emergency-services',
    );
  },
),

const SizedBox(height: 14),

_sectionTitle(
  _t('SAVED', 'المحفوظات'),
  palette.textMuted,
),

                  _menuItem(
                    context: context,
                    icon: Icons.place_rounded,
                    title: _t(
                      'Favorite Landmarks',
                      'المعالم المفضلة',
                    ),
                    accent: accent,
                    onTap: () {
                      _closeAndOpenRoute(
                        context,
                        '/favorite-landmarks',
                      );
                    },
                  ),

                  _menuItem(
                    context: context,
                    icon: Icons.shopping_bag_rounded,
                    title: _t(
                      'Favorite Products',
                      'المنتجات المفضلة',
                    ),
                    accent: accent,
                    onTap: () {
                      _closeAndOpenRoute(
                        context,
                        '/favorites/products',
                      );
                    },
                  ),

                  const SizedBox(height: 14),

                  _sectionTitle(
                    _t('APP', 'التطبيق'),
                    palette.textMuted,
                  ),


_menuItem(
  context: context,
  icon: Icons.settings_rounded,
  title: _t(
    'Settings',
    'الإعدادات',
  ),
  accent: accent,
  onTap: () {
    _closeAndOpenRoute(
      context,
      '/settings',
    );
  },
),



_menuItem(
  context: context,
  icon: Icons.help_outline_rounded,
  title: _t(
    'Help & Support',
    'المساعدة والدعم',
  ),
  accent: accent,
  onTap: () {
    _closeAndOpenRoute(
      context,
      '/help-support',
    );
  },
),




_menuItem(
  context: context,
  icon: Icons.privacy_tip_outlined,
  title: _t(
    'Privacy & Terms',
    'الخصوصية والشروط',
  ),
  accent: accent,
  onTap: () {
    _closeAndOpenRoute(
      context,
      '/privacy-terms',
    );
  },
),



                  _menuItem(
                    context: context,
                    icon: Icons.info_outline_rounded,
                    title: _t(
                      'About the App',
                      'عن التطبيق',
                    ),
                    accent: accent,
                    onTap: () {
                      _closeAndOpenRoute(
                        context,
                        '/about',
                      );
                    },
                  ),
                ],
              ),
            ),

            Divider(
              height: 1,
              color: palette.borderLight,
            ),

            Padding(
              padding: const EdgeInsets.all(12),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const Icon(
                  Icons.logout_rounded,
                  color: Colors.red,
                ),
                title: Text(
                  _t(
                    'Log out',
                    'تسجيل الخروج',
                  ),
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () => _logout(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(
    String title,
    Color color,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        12,
        8,
        12,
        7,
      ),
      child: Text(
        title,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _menuItem({
    required BuildContext context,
    required IconData icon,
    required String title,
    required Color accent,
    required VoidCallback onTap,
  }) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: ListTile(
        dense: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        leading: Icon(
          icon,
          size: 21,
          color: accent,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        trailing: Icon(
          isArabic
              ? Icons.chevron_left_rounded
              : Icons.chevron_right_rounded,
          color: palette.textMuted,
          size: 20,
        ),
        onTap: onTap,
      ),
    );
  }
}