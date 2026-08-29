import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/auth_service.dart';
import '../../core/app_palette.dart';
import '../../shared/role_config.dart';

class VendorSideMenu extends StatelessWidget {
  final bool isArabic;
  final int selectedIndex;
  final ValueChanged<int> onSelectTab;

  const VendorSideMenu({
    super.key,
    required this.isArabic,
    required this.selectedIndex,
    required this.onSelectTab,
  });

  String _t(String en, String ar) {
    return isArabic ? ar : en;
  }

  void _closeAndSelectTab(
    BuildContext context,
    int tab,
  ) {
    Navigator.of(context).pop();
    onSelectTab(tab);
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

  Future<void> _logout(
    BuildContext context,
  ) async {
    Navigator.of(context).pop();

    final prefs =
        await SharedPreferences.getInstance();

    await prefs.remove('access_token');
    await prefs.remove('refresh_token');

    if (!context.mounted) return;

    context.go('/signin');
  }

  @override
  Widget build(BuildContext context) {
    final experience =
        experienceForRole('vendor');

    final accent =
        experience.accentColor;

    final palette =
        context.palette;

    return Drawer(
      width: 310,
      backgroundColor: palette.background,
      child: SafeArea(
        child: Column(
          children: [
            // رأس القائمة
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(
                20,
                22,
                20,
                20,
              ),
              decoration: BoxDecoration(
                color: accent.withValues(
                  alpha: 0.10,
                ),
                border: Border(
                  bottom: BorderSide(
                    color: accent.withValues(
                      alpha: 0.20,
                    ),
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: accent.withValues(
                        alpha: 0.16,
                      ),
                      borderRadius:
                          BorderRadius.circular(15),
                    ),
                    child: Icon(
                      experience.icon,
                      color: accent,
                      size: 26,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    experience.dashboardTitle(
                      isArabic,
                    ),
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    localizedRoleLabel(
                      'vendor',
                      isArabic,
                    ),
                    style: TextStyle(
                      color: accent,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),

            // عناصر القائمة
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
                    isSelected: selectedIndex == 0,
                    onTap: () {
                      _closeAndSelectTab(
                        context,
                        0,
                      );
                    },
                  ),

                  _menuItem(
                    context: context,
                    icon: Icons.storefront_rounded,
                    title: _t(
                      'My Shop',
                      'محلي',
                    ),
                    accent: accent,
                    isSelected: selectedIndex == 1,
                    onTap: () {
                      _closeAndSelectTab(
                        context,
                        1,
                      );
                    },
                  ),

                  _menuItem(
                    context: context,
                    icon: Icons.inventory_2_rounded,
                    title: _t(
                      'Products',
                      'المنتجات',
                    ),
                    accent: accent,
                    isSelected: selectedIndex == 2,
                    onTap: () {
                      _closeAndSelectTab(
                        context,
                        2,
                      );
                    },
                  ),

                  _menuItem(
                    context: context,
                    icon: Icons.receipt_long_rounded,
                    title: _t(
                      'Orders',
                      'الطلبات',
                    ),
                    accent: accent,
                    isSelected: selectedIndex == 3,
                    onTap: () {
                      _closeAndSelectTab(
                        context,
                        3,
                      );
                    },
                  ),
_VendorOrderNotificationToggle(
  isArabic: isArabic,
  accent: accent,
),
                  _menuItem(
                    context: context,
                    icon: Icons.star_rounded,
                    title: _t(
                      'Reviews',
                      'التقييمات',
                    ),
                    accent: accent,
                    isSelected: selectedIndex == 4,
                    onTap: () {
                      _closeAndSelectTab(
                        context,
                        4,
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
                    isSelected: selectedIndex == 5,
                    onTap: () {
                      _closeAndSelectTab(
                        context,
                        5,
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
                    icon:
                        Icons.help_outline_rounded,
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
                    icon:
                        Icons.privacy_tip_outlined,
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
                    icon:
                        Icons.info_outline_rounded,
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

            // تسجيل الخروج
            Padding(
              padding: const EdgeInsets.all(12),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(14),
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
                onTap: () {
                  _logout(context);
                },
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
    bool isSelected = false,
  }) {
    final palette =
        context.palette;

    return Padding(
      padding: const EdgeInsets.only(
        bottom: 3,
      ),
      child: ListTile(
        dense: true,
        selected: isSelected,
        selectedTileColor: accent.withValues(
          alpha: 0.12,
        ),
        shape: RoundedRectangleBorder(
          borderRadius:
              BorderRadius.circular(14),
        ),
        leading: Icon(
          icon,
          size: 21,
          color: accent,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: isSelected
                ? accent
                : palette.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        trailing: Icon(
          isArabic
              ? Icons.chevron_left_rounded
              : Icons.chevron_right_rounded,
          color: isSelected
              ? accent
              : palette.textMuted,
          size: 20,
        ),
        onTap: onTap,
      ),
    );
  }
}
class _VendorOrderNotificationToggle
    extends StatefulWidget {
  final bool isArabic;
  final Color accent;

  const _VendorOrderNotificationToggle({
    required this.isArabic,
    required this.accent,
  });

  @override
  State<_VendorOrderNotificationToggle>
      createState() =>
          _VendorOrderNotificationToggleState();
}

class _VendorOrderNotificationToggleState
    extends State<_VendorOrderNotificationToggle> {
  final _auth = AuthService();

  bool _enabled = true;
  bool _loading = true;
  bool _updating = false;

  String _t(String en, String ar) {
    return widget.isArabic ? ar : en;
  }

  @override
  void initState() {
    super.initState();
    _loadPreference();
  }

  Future<void> _loadPreference() async {
    try {
      final prefs =
          await SharedPreferences.getInstance();

      final token =
          prefs.getString('access_token');

      if (token == null || token.isEmpty) {
        if (mounted) {
          setState(() {
            _loading = false;
          });
        }
        return;
      }

      final response =
          await _auth.getNotificationPreferences(
        token,
      );

      if (!mounted) return;

      if (
        response.statusCode == 200 &&
        response.data is Map
      ) {
        final data =
            Map<String, dynamic>.from(
          response.data as Map,
        );

        setState(() {
          _enabled =
              data['vendorOrderNotificationsEnabled']
                  as bool? ??
              true;

          _loading = false;
        });

        return;
      }
    } catch (error) {
      debugPrint(
        'Load vendor notification preference error: $error',
      );
    }

    if (mounted) {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _setEnabled(
    bool enabled,
  ) async {
    if (_updating) return;

    final prefs =
        await SharedPreferences.getInstance();

    final token =
        prefs.getString('access_token');

    if (token == null || token.isEmpty) {
      return;
    }

    final previous = _enabled;

    setState(() {
      _enabled = enabled;
      _updating = true;
    });

    try {
      final response =
          await _auth.updateNotificationPreferences(
        token,
        vendorOrderNotificationsEnabled:
            enabled,
      );

      final statusCode =
          response.statusCode ?? 0;

      if (
        statusCode < 200 ||
        statusCode >= 300
      ) {
        throw Exception(
          'Could not update notifications.',
        );
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _enabled = previous;
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text(
            _t(
              'Could not update notification settings.',
              'تعذر تحديث إعدادات الإشعارات.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _updating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.only(
        bottom: 3,
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius:
              BorderRadius.circular(14),
          color: widget.accent.withValues(
            alpha: 0.06,
          ),
        ),
        child: SwitchListTile.adaptive(
          dense: true,
          value: _enabled,
          onChanged:
              _loading || _updating
                  ? null
                  : _setEnabled,
          secondary: Icon(
            Icons.notifications_active_rounded,
            color: widget.accent,
            size: 21,
          ),
          title: Text(
            _t(
              'Order Notifications',
              'إشعارات الطلبات',
            ),
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Text(
            _loading
                ? _t(
                    'Loading...',
                    'جارٍ التحميل...',
                  )
                : _enabled
                    ? _t(
                        'Active • New orders',
                        'مفعّلة • الطلبات الجديدة',
                      )
                    : _t(
                        'Inactive • New orders',
                        'متوقفة • الطلبات الجديدة',
                      ),
            style: TextStyle(
              color: palette.textMuted,
              fontSize: 10,
            ),
          ),
          activeThumbColor:
              widget.accent,
        ),
      ),
    );
  }
}