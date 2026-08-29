import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/auth_service.dart';
import '../../data/admin_service.dart';
import 'admin_theme.dart';
import 'sections/admin_analytics_section.dart';
import 'sections/admin_activities_section.dart';
import 'sections/admin_landmarks_section.dart';
import 'sections/admin_overview_section.dart';
import 'sections/admin_quizzes_section.dart';
import 'sections/admin_reviews_section.dart';
import 'sections/admin_routes_section.dart';
import 'sections/admin_services_section.dart';
import 'sections/admin_users_section.dart';
import 'sections/admin_vendor_shops_section.dart';
import 'sections/admin_guide_section.dart';
import 'sections/admin_cities_section.dart';
import 'sections/admin_support_messages_section.dart';
class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminNavItem {
  final IconData icon;
  final String label;

  const _AdminNavItem({required this.icon, required this.label});
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  final _auth = AuthService();
  final _admin = AdminService();
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _section = 0;
  String? _token;
  String? _adminName;
  String? _error;
  bool _checking = true;


  bool _adminApplicationNotificationsEnabled = true;
bool _updatingNotifications = false;
  List<Map<String, dynamic>> _destinations = [];
  String _selectedDestinationSlug = 'jericho-palestine';

  static const _navItems = <_AdminNavItem>[
    _AdminNavItem(icon: Icons.dashboard_rounded, label: 'Overview'),
    _AdminNavItem(icon: Icons.insights_rounded, label: 'Analytics'),
    _AdminNavItem(icon: Icons.place_rounded, label: 'Landmarks'),
    _AdminNavItem(icon: Icons.quiz_rounded, label: 'Quizzes'),
    _AdminNavItem(icon: Icons.route_rounded, label: 'Routes'),
    _AdminNavItem(icon: Icons.local_activity_rounded, label: 'Activities'),
    _AdminNavItem(icon: Icons.medical_services_rounded, label: 'Services'),
    _AdminNavItem(icon: Icons.storefront_rounded, label: 'Vendors'),
    _AdminNavItem(
  icon: Icons.badge_rounded,
  label: 'Guides',
),
    _AdminNavItem(icon: Icons.people_rounded, label: 'Users'),
    _AdminNavItem(icon: Icons.rate_review_rounded, label: 'Reviews'),
    _AdminNavItem(icon: Icons.location_city_rounded, label: 'Cities'),
    _AdminNavItem(icon: Icons.support_agent_rounded, label: 'Support'),
  ];

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      context.go('/signin');
      return;
    }

    final profileResp = await _auth.getProfile(token);
    if (!mounted) return;

    if (profileResp.statusCode != 200 || profileResp.data is! Map) {
      setState(() {
        _checking = false;
        _error = 'Could not verify admin access';
      });
      return;
    }

    final data = Map<String, dynamic>.from(profileResp.data as Map);
    final profile = data['profile'] is Map
        ? Map<String, dynamic>.from(data['profile'] as Map)
        : <String, dynamic>{};
    final role = (profile['role'] ?? '').toString().toLowerCase();

    if (role != 'admin') {
      if (!mounted) return;
      context.go('/visitor');
      return;
    }

    setState(() {
      _token = token;
      _adminName = profile['full_name']?.toString() ?? profile['email']?.toString();
    });
    await _loadDestinations(token);
    await _loadNotificationPreferences(token);
    if (!mounted) return;
    setState(() => _checking = false);
  }

  Future<void> _loadDestinations(String token) async {
    final response = await _admin.listDestinations(token);
    if (response.statusCode != 200 || response.data is! Map) return;
    final data = Map<String, dynamic>.from(response.data as Map);
    final items = (data['destinations'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .where((item) => item['is_active'] != false)
        .toList();
    if (!mounted || items.isEmpty) return;
    setState(() {
      _destinations = items;
      if (!items.any((item) => item['slug']?.toString() == _selectedDestinationSlug)) {
        _selectedDestinationSlug = items.first['slug'].toString();
      }
    });
  }

Future<void> _loadNotificationPreferences(
  String token,
) async {
  final response =
      await _auth.getNotificationPreferences(token);

  if (
    response.statusCode != 200 ||
    response.data is! Map
  ) {
    return;
  }

  final data =
      Map<String, dynamic>.from(
    response.data as Map,
  );

  if (!mounted) return;

  setState(() {
    _adminApplicationNotificationsEnabled =
        data['adminApplicationNotificationsEnabled']
            as bool? ??
        true;
  });
}

Future<void> _setApplicationNotifications(
  bool enabled,
) async {
  final token = _token;

  if (
    token == null ||
    _updatingNotifications
  ) {
    return;
  }

  setState(() {
    _updatingNotifications = true;
    _adminApplicationNotificationsEnabled =
        enabled;
  });

  try {
    final response =
        await _auth.updateNotificationPreferences(
      token,
      adminApplicationNotificationsEnabled:
          enabled,
    );

    final statusCode = response.statusCode ?? 0;

if (
  statusCode < 200 ||
  statusCode >= 300
) {
      throw Exception(
        response.data is Map
            ? response.data['error'] ??
                'Could not update notifications.'
            : 'Could not update notifications.',
      );
    }
  } catch (error) {
    if (!mounted) return;

    setState(() {
      _adminApplicationNotificationsEnabled =
          !enabled;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Could not update notification settings: $error',
        ),
      ),
    );
  } finally {
    if (mounted) {
      setState(() {
        _updatingNotifications = false;
      });
    }
  }
}


  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('refresh_token');
    if (!mounted) return;
    context.go('/signin');
  }

  void _selectSection(int index) {
    setState(() => _section = index);
    if (_scaffoldKey.currentState?.isDrawerOpen == true) {
      Navigator.pop(context);
    }
  }

  Widget _sectionBody() {
    final token = _token!;
    switch (_section) {
      case 0:
        return AdminOverviewSection(token: token, destinationSlug: _selectedDestinationSlug, onNavigate: _selectSection);
      case 1:
        return AdminAnalyticsSection(token: token, destinationSlug: _selectedDestinationSlug);
      case 2:
        return AdminLandmarksSection(token: token, destinationSlug: _selectedDestinationSlug);
      case 3:
        return AdminQuizzesSection(token: token, destinationSlug: _selectedDestinationSlug);
      case 4:
        return AdminRoutesSection(token: token, destinationSlug: _selectedDestinationSlug);
      case 5:
        return AdminActivitiesSection(token: token, destinationSlug: _selectedDestinationSlug);
      case 6:
        return AdminServicesSection(token: token, destinationSlug: _selectedDestinationSlug);
    case 7:
  return AdminVendorShopsSection(token: token, destinationSlug: _selectedDestinationSlug);

case 8:
  return AdminGuidesSection(token: token, destinationSlug: _selectedDestinationSlug);

case 9:
  return AdminUsersSection(token: token, destinationSlug: _selectedDestinationSlug);

case 10:
  return AdminReviewsSection(token: token, destinationSlug: _selectedDestinationSlug);

case 11:
  return AdminCitiesSection(token: token, onChanged: () => _loadDestinations(token));
case 12:
  return AdminSupportMessagesSection(token: token);
default:
        return AdminOverviewSection(token: token, destinationSlug: _selectedDestinationSlug, onNavigate: _selectSection);
    }
  }

  Widget _navTile(int index, {bool compact = false}) {
    final selected = _section == index;
    final item = _navItems[index];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _selectSection(index),
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 12 : 14,
              vertical: compact ? 10 : 12,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? AdminTheme.accent.withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? AdminTheme.accent.withValues(alpha: 0.28)
                    : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  item.icon,
                  size: 20,
                  color: selected ? AdminTheme.accent : AdminTheme.textMuted,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      color: selected ? AdminTheme.textPrimary : AdminTheme.textSecondary,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      fontSize: 13,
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


Widget _notificationToggle({
  bool compact = false,
}) {
  return Padding(
    padding: EdgeInsets.fromLTRB(
      10,
      compact ? 6 : 8,
      10,
      4,
    ),
    child: Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: AdminTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AdminTheme.border,
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.notifications_active_rounded,
            size: 20,
            color: AdminTheme.textMuted,
          ),

          const SizedBox(width: 12),

          const Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Notifications',
                  style: TextStyle(
                    color: AdminTheme.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Guide & vendor applications',
                  style: TextStyle(
                    color: AdminTheme.textMuted,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),

          Switch(
            value:
                _adminApplicationNotificationsEnabled,
            onChanged: _updatingNotifications
                ? null
                : _setApplicationNotifications,
          ),
        ],
      ),
    ),
  );
}


  Widget _buildDrawer() {
    return Drawer(
      backgroundColor: AdminTheme.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Tourism Admin',
                    style: TextStyle(
                      color: AdminTheme.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _adminName ?? 'Admin',
                    style: const TextStyle(color: AdminTheme.textMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const Divider(color: AdminTheme.border, height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
             children: [
  ...List.generate(
    _navItems.length,
    (i) => _navTile(i, compact: true),
  ),

  _notificationToggle(
    compact: true,
  ),
],
            ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Sign out'),
                style: TextButton.styleFrom(foregroundColor: AdminTheme.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return Scaffold(
        body: AdminTheme.gradientBackground(
          child: const Center(
            child: CircularProgressIndicator(color: AdminTheme.accent),
          ),
        ),
      );
    }

    if (_error != null || _token == null) {
      return Scaffold(
        body: AdminTheme.gradientBackground(
          child: Center(
            child: Text(
              _error ?? 'Unauthorized',
              style: const TextStyle(color: AdminTheme.textPrimary),
            ),
          ),
        ),
      );
    }

   final screenWidth =
    MediaQuery.sizeOf(context).width;

final wide = screenWidth > 960;
final mobile = screenWidth < 600;

    return PopScope(
      canPop: false,
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: AdminTheme.bg,
        drawer: wide ? null : _buildDrawer(),
        body: AdminTheme.gradientBackground(
          child: SafeArea(
            child: Column(
              children: [
                Padding(
  padding: const EdgeInsets.fromLTRB(
    12,
    10,
    16,
    0,
  ),
  child: mobile
      ? Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () =>
                      _scaffoldKey.currentState
                          ?.openDrawer(),
                  icon: const Icon(
                    Icons.menu_rounded,
                    color:
                        AdminTheme.textPrimary,
                  ),
                ),

                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AdminTheme.accent
                        .withValues(
                      alpha: 0.14,
                    ),
                    borderRadius:
                        BorderRadius.circular(13),
                    border: Border.all(
                      color: AdminTheme.accent
                          .withValues(
                        alpha: 0.24,
                      ),
                    ),
                  ),
                  child: const Icon(
                    Icons
                        .admin_panel_settings_rounded,
                    color: AdminTheme.accent,
                    size: 21,
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Admin Console',
                        maxLines: 1,
                        overflow:
                            TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AdminTheme
                              .textPrimary,
                          fontSize: 16,
                          fontWeight:
                              FontWeight.w800,
                        ),
                      ),
                      Text(
                        _adminName ?? '',
                        maxLines: 1,
                        overflow:
                            TextOverflow.ellipsis,
                        style: const TextStyle(
                          color:
                              AdminTheme.textMuted,
                          fontSize: 10,
                          fontWeight:
                              FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (_destinations.isNotEmpty) ...[
              const SizedBox(height: 10),

              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(
                  horizontal: 12,
                ),
                decoration: BoxDecoration(
                  color: AdminTheme.surface,
                  borderRadius:
                      BorderRadius.circular(14),
                  border: Border.all(
                    color: AdminTheme.border,
                  ),
                ),
                child:
                    DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value:
                        _selectedDestinationSlug,
                    icon: const Icon(
                      Icons
                          .keyboard_arrow_down_rounded,
                    ),
                    isExpanded: true,
                    items: _destinations.map(
                      (destination) {
                        final slug =
                            destination['slug']
                                .toString();

                        final title =
                            destination[
                                        'title_en']
                                    ?.toString() ??
                                slug;

                        return DropdownMenuItem<
                            String>(
                          value: slug,
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow:
                                TextOverflow.ellipsis,
                          ),
                        );
                      },
                    ).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          _selectedDestinationSlug =
                              value;
                        });
                      }
                    },
                  ),
                ),
              ),
            ],
          ],
        )

      // Tablet / Desktop
      : Row(
          children: [
            if (!wide)
              IconButton(
                onPressed: () =>
                    _scaffoldKey.currentState
                        ?.openDrawer(),
                icon: const Icon(
                  Icons.menu_rounded,
                  color:
                      AdminTheme.textPrimary,
                ),
              ),

            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AdminTheme.accent
                    .withValues(alpha: 0.14),
                borderRadius:
                    BorderRadius.circular(14),
                border: Border.all(
                  color: AdminTheme.accent
                      .withValues(alpha: 0.24),
                ),
              ),
              child: const Icon(
                Icons
                    .admin_panel_settings_rounded,
                color: AdminTheme.accent,
                size: 22,
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Admin Console',
                    maxLines: 1,
                    overflow:
                        TextOverflow.ellipsis,
                    style: TextStyle(
                      color:
                          AdminTheme.textPrimary,
                      fontSize: 17,
                      fontWeight:
                          FontWeight.w800,
                    ),
                  ),
                  Text(
                    _adminName ?? '',
                    maxLines: 1,
                    overflow:
                        TextOverflow.ellipsis,
                    style: const TextStyle(
                      color:
                          AdminTheme.textMuted,
                      fontSize: 11,
                      fontWeight:
                          FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),

            if (_destinations.isNotEmpty)
              Container(
                constraints:
                    const BoxConstraints(
                  maxWidth: 220,
                ),
                padding:
                    const EdgeInsets.symmetric(
                  horizontal: 12,
                ),
                decoration: BoxDecoration(
                  color: AdminTheme.surface,
                  borderRadius:
                      BorderRadius.circular(14),
                  border: Border.all(
                    color: AdminTheme.border,
                  ),
                ),
                child:
                    DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value:
                        _selectedDestinationSlug,
                    icon: const Icon(
                      Icons
                          .keyboard_arrow_down_rounded,
                    ),
                    isExpanded: true,
                    items: _destinations.map(
                      (destination) {
                        final slug =
                            destination['slug']
                                .toString();

                        final title =
                            destination[
                                        'title_en']
                                    ?.toString() ??
                                slug;

                        return DropdownMenuItem<
                            String>(
                          value: slug,
                          child: Text(
                            title,
                            overflow:
                                TextOverflow.ellipsis,
                          ),
                        );
                      },
                    ).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          _selectedDestinationSlug =
                              value;
                        });
                      }
                    },
                  ),
                ),
              ),

            if (_destinations.isNotEmpty)
              const SizedBox(width: 10),

            if (wide)
              TextButton.icon(
                onPressed: _logout,
                icon: const Icon(
                  Icons.logout_rounded,
                  size: 17,
                ),
                label:
                    const Text('Sign out'),
                style: TextButton.styleFrom(
                  foregroundColor:
                      AdminTheme.textSecondary,
                ),
              ),
          ],
        ),
),
                Expanded(
                  child: Row(
                    children: [
                      if (wide)
                        SizedBox(
                          width: 236,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 16, 0, 16),
                            child: AdminTheme.glassPanel(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            child: ListView(
  children: [
    ...List.generate(
      _navItems.length,
      _navTile,
    ),

    _notificationToggle(),
  ],
),
                            ),
                          ),
                        ),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(wide ? 8 : 16, 12, 16, 16),
                          child: _sectionBody(),
                        ),
                      ),
                    ],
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
