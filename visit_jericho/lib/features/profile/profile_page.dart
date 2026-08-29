import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../vendor/vendor_menu_controller.dart';
import '../../data/auth_service.dart';
import '../auth/auth_locale.dart';
import '../../shared/navigation_helpers.dart';
import '../../shared/role_config.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/app_top_controls.dart';
import '../../core/app_colors.dart';
import '../../core/app_palette.dart';

class ProfilePage extends ConsumerStatefulWidget {
  final bool embedInShell;

  const ProfilePage({super.key, this.embedInShell = false});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  final _auth = AuthService();
  late Future<Map<String, dynamic>?> _profileFuture;

 

  bool get _isArabic => ref.watch(authLanguageProvider) == AuthLanguage.ar;
  String _t(String en, String ar) => _isArabic ? ar : en;

 @override
void initState() {
  super.initState();
  _profileFuture = _loadProfile();
}

  Future<Map<String, dynamic>?> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) return null;

    final response = await _auth.getProfile(token);
    if (response.statusCode != 200 || response.data is! Map) return null;
    return Map<String, dynamic>.from(response.data as Map);
  }


  


  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('refresh_token');
    if (!mounted) return;
    context.go('/signin');
  }

  Future<void> _openEditProfile() async {
    final updated = await context.push<bool>('/profile/edit');
    if (updated == true && mounted) {
      setState(() {
        _profileFuture = _loadProfile();
      });
    }
  }

  Future<void> _openChangePassword() async {
    await context.push('/profile/password');
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      embedInShell: widget.embedInShell,
      showHeroGradient: !widget.embedInShell,
      body: SafeArea(
        child: Directionality(
          textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: FutureBuilder<Map<String, dynamic>?>(
            future: _profileFuture,
            builder: (context, snapshot) {
                  final palette = context.palette;
                  final profile =
                      snapshot.data?['profile'] as Map<String, dynamic>?;
                  final user = snapshot.data?['user'] as Map<String, dynamic>?;
                  final fullName = (profile?['full_name'] ??
                          user?['email'] ??
                          _t('Explorer', 'مستكشف'))
                      .toString();
                  final email =
                      (profile?['email'] ?? user?['email'] ?? '').toString();
                  final role = (profile?['role'] ?? 'visitor').toString();

                  final normalizedRole =
    role.trim().toLowerCase();

final canUseOrders =
    normalizedRole == 'visitor' ||
    normalizedRole == 'student' ||
    normalizedRole == 'family';


    final canUseNotifications =
    canUseOrders ||
    normalizedRole == 'guide';

    final showVendorMenu =
    widget.embedInShell &&
    normalizedRole == 'vendor';
                  final roleExp = experienceForRole(role);
                  final accent = roleExp.accentColor;
                  final country = (profile?['country'] ?? '').toString();
                  final city = (profile?['city'] ?? '').toString();
                  final phone = (profile?['phone'] ?? '').toString();
                  final dob = (profile?['date_of_birth'] ?? '').toString();
                  final avatarUrl =
                      (profile?['avatar_url'] ?? '').toString().trim();

                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
  children: [
    if (showVendorMenu)
      Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius:
              BorderRadius.circular(14),
          border: Border.all(
            color: palette.borderLight,
          ),
        ),
        child: IconButton(
          padding: EdgeInsets.zero,
          tooltip: _t(
            'Menu',
            'القائمة',
          ),
          onPressed: () {
            openVendorMenu(
              isArabic: _isArabic,
            );
          },
          icon: Icon(
            Icons.menu_rounded,
            color: accent,
            size: 24,
          ),
        ),
      ),

    if (!widget.embedInShell)
      IconButton(
        onPressed: () => safeBack(
          context,
          fallbackRoute:
              homeRouteForRole(role),
        ),
        icon: Icon(
          Icons.arrow_back_rounded,
          color: palette.textPrimary,
        ),
        tooltip: _t(
          'Back',
          'رجوع',
        ),
      ),

    if (widget.embedInShell &&
        !showVendorMenu)
      const SizedBox(width: 4),

    const Spacer(),

    const AppTopControls(
      compact: true,
    ),

    const SizedBox(width: 4),

    IconButton(
      onPressed: _logout,
      icon: Icon(
        Icons.logout_rounded,
        color: palette.textPrimary,
      ),
      tooltip: _t(
        'Sign out',
        'تسجيل الخروج',
      ),
    ),
  ],
),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: AppSurface.accentCard(context,accent, radius: 28),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  _ProfileAvatar(
                                    imageUrl: avatarUrl,
                                    accent: accent,
                                    fallbackIcon: roleExp.icon,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _t('Your Profile', 'ملفك الشخصي'),
                                          style: Theme.of(context)
                                              .textTheme
                                              .headlineSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          _t(
                                              'Manage your personal details and account settings',
                                              'أدر بياناتك الشخصية وإعدادات الحساب'),
                                          style: TextStyle(
                                            color: palette.textSecondary,
                                            fontSize: 13,
                                            height: 1.35,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              _profileHeaderRow(
                                  _t('Name', 'الاسم'), fullName),
                              const SizedBox(height: 10),
                              _profileHeaderRow(
                                _t('Role', 'الدور'),
                                localizedRoleLabel(role, _isArabic),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        _sectionTitle(_t('Account Details', 'تفاصيل الحساب')),
                        const SizedBox(height: 10),
                        _detailCard([
                          _detailRow(
                              Icons.email_outlined,
                              _t('Email', 'البريد الإلكتروني'),
                              email.isEmpty
                                  ? _t('Not available', 'غير متوفر')
                                  : email),
                          _detailRow(
                              Icons.phone_outlined,
                              _t('Phone', 'الهاتف'),
                              phone.isEmpty
                                  ? _t('Not available', 'غير متوفر')
                                  : phone),
                          _detailRow(
                              Icons.location_city_rounded,
                              _t('City', 'المدينة'),
                              city.isEmpty
                                  ? _t('Not available', 'غير متوفر')
                                  : city),
                          _detailRow(
                              Icons.public_rounded,
                              _t('Country', 'الدولة'),
                              country.isEmpty
                                  ? _t('Not available', 'غير متوفر')
                                  : country),
                          _detailRow(
                              Icons.cake_rounded,
                              _t('Date of Birth', 'تاريخ الميلاد'),
                              dob.isEmpty
                                  ? _t('Not available', 'غير متوفر')
                                  : dob),
                        ]),
                                                const SizedBox(height: 18),

                        _sectionTitle(
                          _t(
                            'Actions',
                            'الإجراءات',
                          ),
                        ),

                        const SizedBox(height: 10),

                        _actionTile(
                          icon: Icons.edit_note_rounded,
                          title: _t(
                            'Edit Profile',
                            'تعديل الملف',
                          ),
                          subtitle: _t(
                            'Update your personal information later',
                            'حدّث بياناتك الشخصية لاحقًا',
                          ),
                          accent: accent,
                          onTap: _openEditProfile,
                        ),

                        if (role.toLowerCase() != 'vendor') ...[
                          const SizedBox(height: 12),
if (canUseOrders) ...[
  _actionTile(
    icon: Icons.receipt_long_rounded,
    title: _t(
      'My Orders',
      'طلباتي',
    ),
    subtitle: _t(
      'Track your orders and view their current status',
      'تابع طلباتك وشاهد حالتها الحالية',
    ),
    accent: accent,
    onTap: () {
      context.push('/my-orders');
    },
  ),

  const SizedBox(height: 12),
],

if (canUseNotifications) ...[
  _actionTile(
    icon: Icons.notifications_active_rounded,
    title: _t(
      'Notifications',
      'الإشعارات',
    ),
    subtitle: normalizedRole == 'guide'
        ? _t(
            'Manage booking and group tour notifications',
            'تحكم بإشعارات الحجوزات والجولات الجماعية',
          )
        : _t(
            'Manage order, tour and guide notifications',
            'تحكم بإشعارات الطلبات والجولات والمرشد',
          ),
    accent: accent,
    onTap: () {
      context.push('/profile/notifications');
    },
  ),

  const SizedBox(height: 12),
],
                          _actionTile(
                            icon: Icons.favorite_rounded,
                            title: _t(
                              'Favorite Products',
                              'المنتجات المفضلة',
                            ),
                            subtitle: _t(
                              'View products you saved from local shops',
                              'شاهد المنتجات التي حفظتها من المحلات المحلية',
                            ),
                            accent: Colors.red,
                            onTap: () {
                              context.push('/favorites/products');
                            },
                          ),

                          const SizedBox(height: 12),

                          _actionTile(
                            icon: Icons.landscape_rounded,
                            title: _t(
                              'Favorite Landmarks',
                              'المعالم المفضلة',
                            ),
                            subtitle: _t(
                              'View the landmarks you saved',
                              'شاهد المعالم التي حفظتها',
                            ),
                            accent: const Color(0xFFE85D75),
                            onTap: () {
                              context.push('/favorite-landmarks');
                            },
                          ),
                        ],

                        const SizedBox(height: 12),

                        _actionTile(
                          icon: Icons.lock_reset_rounded,
                          title: _t(
                            'Change Password',
                            'تغيير كلمة المرور',
                          ),
                          subtitle: _t(
                            'Update it securely from this account screen',
                            'حدّثها بأمان من شاشة الحساب',
                          ),
                          accent: accent,
                          onTap: _openChangePassword,
                        ),

                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _logout,
                            icon: const Icon(Icons.logout_rounded),
                            label: Text(_t('Sign Out', 'تسجيل الخروج')),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              backgroundColor: AppColors.accent,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18)),
                            ),
                          ),
                        ),
                        if (snapshot.connectionState == ConnectionState.waiting)
                          Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: Text(
                              _t('Loading your profile…', 'جاري تحميل ملفك…'),
                              style: TextStyle(
                                  color: palette.textMuted),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
    );
  }

  Widget _sectionTitle(String title) {
    return AppSectionTitle(title: title);
  }

  Widget _detailCard(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppSurface.card(context,radius: 24),
      child: Column(
        children: [
          for (var index = 0; index < children.length; index++) ...[
            children[index],
            if (index != children.length - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    final palette = context.palette;
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: palette.surfaceMuted,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: palette.textSecondary, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      color: palette.textMuted, fontSize: 11)),
              const SizedBox(height: 2),
              Text(value,
                  style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _actionTile(
      {required IconData icon,
      required String title,
      required String subtitle,
      required Color accent,
      required VoidCallback onTap}) {
    final palette = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: AppSurface.card(context,radius: 20),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(icon, color: accent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                          height: 1.35)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                color: palette.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _profileHeaderRow(String label, String value) {
    final palette = context.palette;
    return Row(
      children: [
        Text(label,
            style: TextStyle(
                color: palette.textMuted, fontSize: 12)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
                color: palette.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  final String imageUrl;
  final Color accent;
  final IconData fallbackIcon;

  const _ProfileAvatar({
    required this.imageUrl,
    required this.accent,
    required this.fallbackIcon,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl.isNotEmpty;
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(22),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasImage
          ? CachedNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              errorWidget: (_, __, ___) =>
                  Icon(fallbackIcon, color: accent, size: 32),
            )
          : Icon(fallbackIcon, color: accent, size: 32),
    );
  }
}
