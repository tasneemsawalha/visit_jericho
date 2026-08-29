import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/auth_service.dart';
import '../../data/guide_service.dart';
import '../auth/auth_locale.dart';
import '../../shared/role_config.dart';
import '../../shared/role_ui_widgets.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/app_top_controls.dart';
import '../../shared/jericho_fact_popup.dart';
import '../../shared/role_shell_tab_provider.dart';
import '../../core/app_palette.dart';
import '../../design_system/stat_card.dart';
import '../student/student_learning_card.dart';

class RoleDashboardPage extends ConsumerStatefulWidget {
  final RoleExperience experience;
  final bool embedInShell;

  const RoleDashboardPage({
    super.key,
    required this.experience,
    this.embedInShell = false,
  });

  @override
  ConsumerState<RoleDashboardPage> createState() => _RoleDashboardPageState();
}

class _RoleDashboardPageState extends ConsumerState<RoleDashboardPage> {
  final _auth = AuthService();
  final _guide = GuideService();
  late Future<_DashboardData?> _dashboardFuture;
  Timer? _locationTimer;
  bool _isSharingLocation = false;
  bool _isLocationBusy = false;
  String? _sharingBookingId;
  String? _sharingGroupTourId;
  final Set<String> _postTourBusyBookings = <String>{};
  final Map<String, int> _localRatings = <String, int>{};

  bool get _isArabic => ref.watch(authLanguageProvider) == AuthLanguage.ar;

  String _t(String en, String ar) => _isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _dashboardFuture = _loadDashboard();
    _dashboardFuture.then(_scheduleJerichoFactPopup);
  }

  void _scheduleJerichoFactPopup(_DashboardData? data) {
    if (!mounted || data == null) return;

    // The original "Did You Know?" popup is a Jericho-specific visitor
    // experience, so show it only for visitor accounts whose selected
    // destination is Jericho.
    if (widget.experience.role.toLowerCase() != 'visitor') return;

    final rawProfile = data.profileData['profile'];
    final profile = rawProfile is Map
        ? Map<String, dynamic>.from(rawProfile)
        : <String, dynamic>{};

    final city = (profile['city'] ?? '').toString().trim().toLowerCase();
    final destination = (profile['destination_slug'] ?? '')
        .toString()
        .trim()
        .toLowerCase();

    final isJericho = destination.contains('jericho') ||
        city == 'jericho' ||
        city == 'أريحا';

    if (!isJericho) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      JerichoFactPopup.show(
        context: context,
        isArabic: ref.read(authLanguageProvider) == AuthLanguage.ar,
      );
    });
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    super.dispose();
  }

  Future<_DashboardData?> _loadDashboard() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) return null;

    final profileResponse = await _auth.getProfile(token);
    if (profileResponse.statusCode != 200 || profileResponse.data is! Map) {
      return null;
    }
    final profileData = Map<String, dynamic>.from(profileResponse.data as Map);

    Map<String, dynamic>? stats;
    final statsResponse = await _auth.getVisitHubStats(token);
    if (statsResponse.statusCode == 200 && statsResponse.data is Map) {
      final data = Map<String, dynamic>.from(statsResponse.data as Map);
      if (data['stats'] is Map) {
        stats = Map<String, dynamic>.from(data['stats'] as Map);
      }
    }

    List<Map<String, dynamic>> guideBookings = const [];
    final bookingsResponse = await _guide.getMyGuideBookings(token);
    if (bookingsResponse.statusCode == 200) {
      guideBookings = _extractGuideBookings(bookingsResponse.data);
    }

    List<Map<String, dynamic>> groupTours = const [];
    final groupResponse = await _guide.getMyGroupTours(token);
    if (groupResponse.statusCode == 200) {
      final responseData = groupResponse.data;
      dynamic raw;

      if (responseData is List) {
        raw = responseData;
      } else if (responseData is Map) {
        raw = responseData['groupTours'] ??
            responseData['group_tours'] ??
            responseData['memberships'] ??
            responseData['data'];
      }

      if (raw is List) {
        groupTours = raw
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .where(_isVisibleGroupTourMembership)
            .toList();
      }
    }

    return _DashboardData(
      profileData: profileData,
      stats: stats,
      guideBookings: guideBookings,
      groupTours: groupTours,
    );
  }


  Map<String, dynamic> _groupTourFromMembership(
    Map<String, dynamic> membership,
  ) {
    final rawTour = membership['group_tour'] ??
        membership['groupTour'] ??
        membership['tour'] ??
        membership['guide_group_tours'];

    return rawTour is Map
        ? Map<String, dynamic>.from(rawTour)
        : membership;
  }

  bool _isVisibleGroupTourMembership(
    Map<String, dynamic> membership,
  ) {
    final tour = _groupTourFromMembership(membership);
    final status = (tour['status'] ?? '').toString().toLowerCase();

    if (const ['cancelled', 'expired'].contains(status)) {
      return false;
    }

    if (status == 'completed') {
      final paymentStatus =
          (membership['payment_status'] ?? '').toString().toLowerCase();
      final rating =
          int.tryParse((membership['visitor_rating'] ?? '').toString()) ?? 0;

      return paymentStatus != 'paid' || rating < 1;
    }

    final dateText = (tour['tour_date'] ?? tour['date'] ?? '')
        .toString()
        .split('T')
        .first;
    final tourDate = DateTime.tryParse(dateText);
    if (tourDate == null) return false;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(tourDate.year, tourDate.month, tourDate.day);

    if (day.isBefore(today)) return false;
    if (day.isAfter(today)) return true;

    final rawEnd = (tour['end_time'] ?? '').toString();
    if (rawEnd.length < 5) return true;

    final pieces = rawEnd.substring(0, 5).split(':');
    if (pieces.length != 2) return true;

    final hour = int.tryParse(pieces[0]);
    final minute = int.tryParse(pieces[1]);
    if (hour == null || minute == null) return true;

    final end = DateTime(now.year, now.month, now.day, hour, minute);
    return now.isBefore(end);
  }


  bool _canShareLocation(Map<String, dynamic> booking) {
    final status =
        (booking['booking_status'] ?? booking['status'] ?? '')
            .toString()
            .toLowerCase();
    final bookingId = (booking['id'] ?? '').toString();

    return bookingId.isNotEmpty &&
        (status == 'confirmed' || status == 'in_progress');
  }

  Future<bool> _ensureLocationPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_t(
              'Please turn on Location Services first.',
              'فعّلي خدمة الموقع على الجهاز أولًا.',
            )),
          ),
        );
      }
      return false;
    }

    var permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_t(
              'Location permission was denied.',
              'تم رفض إذن الوصول إلى الموقع.',
            )),
          ),
        );
      }
      return false;
    }

    if (permission == LocationPermission.deniedForever) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_t(
              'Location permission is permanently denied. Enable it from Settings.',
              'إذن الموقع مرفوض نهائيًا. فعّليه من إعدادات التطبيق.',
            )),
            action: SnackBarAction(
              label: _t('Settings', 'الإعدادات'),
              onPressed: Geolocator.openAppSettings,
            ),
          ),
        );
      }
      return false;
    }

    return true;
  }

  Future<String?> _accessToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    return token == null || token.isEmpty ? null : token;
  }

  Future<bool> _sendCurrentLocation(String bookingId) async {
    final token = await _accessToken();
    if (token == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_t('Please sign in again.', 'سجّلي الدخول مرة أخرى.'))),
        );
      }
      return false;
    }

    try {
final position = await Geolocator.getCurrentPosition(
  desiredAccuracy: LocationAccuracy.high,
  timeLimit: const Duration(seconds: 12),
);
      

      final locationService = GuideService();
      final response = await locationService.shareLiveLocation(
        token,
        bookingId: bookingId,
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
      );

      if (response.statusCode == 200 ||
          response.statusCode == 201 ||
          response.statusCode == 204) {
        return true;
      }

      final data = response.data;
final message = data is Map
    ? (data['error'] ?? data['message'] ?? '').toString()
    : '';

final bookingNoLongerExists =
    message.toLowerCase().contains(
      'booking not found or does not belong to this visitor',
    );

if (bookingNoLongerExists) {
  _locationTimer?.cancel();
  _locationTimer = null;

  if (mounted) {
    setState(() {
      _isSharingLocation = false;
      _sharingBookingId = null;
    });
  }

  return false;
}

if (mounted && message.isNotEmpty) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
    ),
  );
}

return false;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_t(
              'Could not read or send your location.',
              'تعذّر قراءة موقعك أو إرساله.',
            )),
          ),
        );
      }
      return false;
    }
  }

  Future<void> _startLocationSharing(Map<String, dynamic> booking) async {
    if (_isLocationBusy) return;

    final bookingId = (booking['id'] ?? '').toString();
    if (bookingId.isEmpty) return;

    setState(() => _isLocationBusy = true);

    final permissionGranted = await _ensureLocationPermission();
    if (!permissionGranted) {
      if (mounted) setState(() => _isLocationBusy = false);
      return;
    }

    final sent = await _sendCurrentLocation(bookingId);
    if (!mounted) return;

    if (!sent) {
      setState(() => _isLocationBusy = false);
      return;
    }

    _locationTimer?.cancel();
    _locationTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _sendCurrentLocation(bookingId),
    );

    setState(() {
      _isLocationBusy = false;
      _isSharingLocation = true;
      _sharingBookingId = bookingId;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_t(
          'Live location sharing started.',
          'بدأت مشاركة الموقع المباشر.',
        )),
      ),
    );
  }

  Future<void> _stopLocationSharing(Map<String, dynamic> booking) async {
    if (_isLocationBusy) return;

    final bookingId =
        (_sharingBookingId ?? booking['id'] ?? '').toString();
    if (bookingId.isEmpty) return;

    setState(() => _isLocationBusy = true);
    _locationTimer?.cancel();
    _locationTimer = null;

    final token = await _accessToken();

    try {
      if (token != null) {
        final locationService = GuideService();
        await locationService.stopSharingLiveLocation(token, bookingId);
      }
    } finally {
      if (!mounted) return;
      setState(() {
        _isLocationBusy = false;
        _isSharingLocation = false;
        _sharingBookingId = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t(
            'Location sharing stopped.',
            'تم إيقاف مشاركة الموقع.',
          )),
        ),
      );
    }
  }

  Future<bool> _sendCurrentGroupLocation(
  String groupTourId,
) async {
  final token = await _accessToken();

  if (token == null) {
    return false;
  }

  try {
    final position =
        await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
      timeLimit: const Duration(seconds: 12),
    );

    final locationService = GuideService();

    final response =
        await locationService
            .shareVisitorGroupTourLiveLocation(
      token,
      groupTourId: groupTourId,
      latitude: position.latitude,
      longitude: position.longitude,
      accuracyMeters: position.accuracy,
    );

    if (response.statusCode == 200 ||
        response.statusCode == 201 ||
        response.statusCode == 204) {
      return true;
    }

    final message = _responseMessage(
      response.data,
      _t(
        'Could not share location.',
        'تعذر مشاركة الموقع.',
      ),
    );

    final normalizedMessage =
        message.toLowerCase();

    final groupTourNoLongerActive =
        normalizedMessage.contains(
          'group tour not found',
        ) ||
        normalizedMessage.contains(
          'location can only be shared for an active group tour',
        ) ||
        normalizedMessage.contains(
          'you are not an active participant in this group tour',
        );

    if (groupTourNoLongerActive) {
      _locationTimer?.cancel();
      _locationTimer = null;

      if (mounted) {
        setState(() {
          _isSharingLocation = false;
          _sharingGroupTourId = null;
          _sharingBookingId = null;
        });
      }

      return false;
    }

    if (mounted && message.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
    }

    return false;
  } catch (_) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t(
              'Could not read or send your location.',
              'تعذر قراءة موقعك أو إرساله.',
            ),
          ),
        ),
      );
    }

    return false;
  }
}

  Future<void> _startGroupLocationSharing(String groupTourId) async {
    if (_isLocationBusy || groupTourId.isEmpty) return;
    setState(() => _isLocationBusy = true);
    final allowed = await _ensureLocationPermission();
    if (!allowed) {
      if (mounted) setState(() => _isLocationBusy = false);
      return;
    }
    final sent = await _sendCurrentGroupLocation(groupTourId);
    if (!mounted) return;
    if (!sent) {
      setState(() => _isLocationBusy = false);
      return;
    }
    _locationTimer?.cancel();
    _locationTimer = Timer.periodic(const Duration(seconds: 15), (_) => _sendCurrentGroupLocation(groupTourId));
    setState(() {
      _isLocationBusy = false;
      _isSharingLocation = true;
      _sharingBookingId = null;
      _sharingGroupTourId = groupTourId;
    });
  }

  Future<void> _stopGroupLocationSharing(String groupTourId) async {
    if (_isLocationBusy) return;
    setState(() => _isLocationBusy = true);
    _locationTimer?.cancel();
    _locationTimer = null;
    final token = await _accessToken();
    try {
      if (token != null) {
        final locationService = GuideService();
        await locationService.stopGroupTourLiveLocation(
          token,
          groupTourId,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLocationBusy = false;
          _isSharingLocation = false;
          _sharingGroupTourId = null;
        });
      }
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _dashboardFuture = _loadDashboard();
    });
    await _dashboardFuture;
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('refresh_token');

    // Allow the Jericho fact to appear again after the next visitor login,
    // even when logging out and back in without fully restarting the app.
    JerichoFactPopup.resetSession();

    if (!mounted) return;
    context.go('/signin');
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isArabic = _isArabic;
    final experience = widget.experience;
    final accent = experience.accentColor;

    return AppScaffold(
      embedInShell: widget.embedInShell,
      showHeroGradient: !widget.embedInShell,
      body: SafeArea(
        child: Directionality(
          textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: FutureBuilder<_DashboardData?>(
            future: _dashboardFuture,
            builder: (context, snapshot) {
                  final profile =
                      snapshot.data?.profileData['profile'] as Map<String, dynamic>?;
                  final user =
                      snapshot.data?.profileData['user'] as Map<String, dynamic>?;
                  final stats = snapshot.data?.stats;
                  final guideBookings =
                      snapshot.data?.guideBookings ?? const <Map<String, dynamic>>[];
                  final groupTours =
                      snapshot.data?.groupTours ?? const <Map<String, dynamic>>[];
                  final fullName = (profile?['full_name'] ??
                          user?['email'] ??
                          _t('Explorer', 'مستكشف'))
                      .toString();
                  final email =
                      (profile?['email'] ?? user?['email'] ?? '').toString();
                  final country = (profile?['country'] ?? '').toString();
                  final city = (profile?['city'] ?? '').toString();
                  final localizedCity = city.trim().isNotEmpty
                      ? city.trim()
                      : _t('your city', 'مدينتك');
                  final role = (profile?['role'] ?? experience.role).toString();
                  final roleExp = experienceForRole(role);
                  final copy = _dashboardCopy(role);
                  final completion = _profileCompletion(profile);
                  final roleLabel = localizedRoleLabel(role, isArabic);

                  return RefreshIndicator(
                    onRefresh: _refresh,
                    color: accent,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                      child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Spacer(),
                            const AppTopControls(compact: true),
                            if (!widget.embedInShell) ...[
                              const SizedBox(width: 4),
                              IconButton(
                                onPressed: _logout,
                                icon: Icon(Icons.logout_rounded,
                                    color: palette.textPrimary),
                                tooltip: _t('Sign out', 'تسجيل الخروج'),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: AppSurface.accentCard(context,accent, radius: 24),
                          child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 62,
                                        height: 62,
                                        decoration: BoxDecoration(
                                          color: accent.withValues(alpha: 0.18),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          border: Border.all(
                                            color:
                                                accent.withValues(alpha: 0.26),
                                          ),
                                        ),
                                        child: Icon(roleExp.icon,
                                            color: accent, size: 30),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              roleExp.dashboardTitle(isArabic),
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .headlineSmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              roleExp
                                                  .dashboardSubtitle(isArabic)
                                                  .replaceAll('Jericho', localizedCity)
                                                  .replaceAll('أريحا', localizedCity),
                                              style: TextStyle(
                                                color: palette.textSecondary,
                                                fontSize: 14,
                                                height: 1.4,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 18),
                                  Text(
                                    _t('Welcome back', 'أهلًا بعودتك'),
                                    style: TextStyle(
                                      color: palette.textMuted,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    fullName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      _pill(_t('Role', 'الدور'), roleLabel, accent),
                                      _pill(
                                          _t('Completion', 'الاكتمل'),
                                          '${(completion * 100).round()}%',
                                          accent),
                                      _pill(
                                        _t('Location', 'الموقع'),
                                        [city, country]
                                                .where((value) =>
                                                    value.trim().isNotEmpty)
                                                .join(', ')
                                                .isNotEmpty
                                            ? [city, country]
                                                .where((value) =>
                                                    value.trim().isNotEmpty)
                                                .join(', ')
                                            : _t('Not set', 'غير محدد'),
                                        accent,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      minHeight: 7,
                                      value: completion,
                                      backgroundColor: palette.surfaceMuted,
                                      valueColor:
                                          AlwaysStoppedAnimation<Color>(accent),
                                    ),
                                  ),
                                ],
                              ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: StatCard(
                                label: copy.routeLabel,
                                value: (stats?['routes'] ?? 0).toString(),
                                icon: Icons.route_rounded,
                                accent: accent,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: StatCard(
                                label: copy.savedLabel,
                                value: (stats?['savedPlans'] ?? 0).toString(),
                                icon: Icons.bookmark_rounded,
                                accent: accent,
                              ),
                            ),
                          ],
                        ),
                        if (role.toLowerCase() == 'student') ...[
                          const SizedBox(height: 18),
                          StudentLearningCard(
                            accent: accent,
                            isArabic: isArabic,
                            tr: _t,
                          ),
                        ],
                        const SizedBox(height: 18),
                        RoleTipsCard(
                          experience: roleExp,
                          isArabic: isArabic,
                          sectionTitle: _t('How this role works', 'كيف يعمل هذا الدور'),
                        ),
                        const SizedBox(height: 18),
                        _sectionTitle(_t('Quick Actions', 'إجراءات سريعة')),
                        const SizedBox(height: 10),
                        _actionTile(
                          icon: Icons.route_rounded,
                          title: copy.primaryActionTitle,
                          subtitle: copy.primaryActionSubtitle,
                          accent: accent,
                          onTap: () {
                            if (role.toLowerCase() == 'family') {
                              context.push('/family/planner');
                              return;
                            }

                            if (widget.embedInShell) {
                              ref.read(roleShellTabProvider.notifier).state = 1;
                            } else {
                              context.go('/visits');
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        _actionTile(
                          icon: Icons.tune_rounded,
                          title: _t('Plan Preferences', 'تفضيلات الخطة'),
                          subtitle: _t(
                              'Duration, budget, interests',
                              'المدة والميزانية والاهتمامات'),
                          accent: accent,
                          onTap: () => context.push('/visits/preferences'),
                        ),
                        const SizedBox(height: 12),
                        _actionTile(
                          icon: Icons.auto_awesome_rounded,
                          title: _t('$localizedCity Guide AI', 'مرشد $localizedCity الذكي'),
                          subtitle: _t(
                              'Ask about routes, landmarks, and travel tips',
                              'اسأل عن المسارات والمعالم ونصائح السفر'),
                          accent: accent,
                          onTap: () {
                            if (widget.embedInShell) {
                              ref.read(roleShellTabProvider.notifier).state = 3;
                            } else {
                              context.push('/ai-chat');
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        _actionTile(
                          icon: Icons.person_rounded,
                          title: copy.secondaryActionTitle,
                          subtitle: copy.secondaryActionSubtitle,
                          accent: accent,
                          onTap: () => context.go('/profile/edit'),
                        ),
                        const SizedBox(height: 12),
                        _actionTile(
                          icon: Icons.lock_reset_rounded,
                          title: _t('Update Security', 'تحديث الأمان'),
                          subtitle: _t('Change password or recovery options',
                              'غيّر كلمة المرور أو خيارات الاسترجاع'),
                          accent: accent,
                          onTap: () => context.go('/profile/password'),
                        ),
                        const SizedBox(height: 18),
                        _sectionTitle(
                          _t('My Guide Bookings', 'حجوزات المرشد الخاصة بي'),
                        ),
                        const SizedBox(height: 10),
                        if (guideBookings.isEmpty)
                          _guideBookingCard(
                            booking: null,
                            accent: accent,
                          )
                        else
                          ...[
                            for (var index = 0;
                                index < guideBookings.length;
                                index++) ...[
                              _guideBookingCard(
                                booking: guideBookings[index],
                                accent: accent,
                              ),
                              if (index != guideBookings.length - 1)
                                const SizedBox(height: 14),
                            ],
                          ],
                        if (groupTours.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          _sectionTitle(
                            _t('My Group Tours', 'رحلاتي الجماعية'),
                          ),
                          const SizedBox(height: 10),
                          for (var index = 0;
                              index < groupTours.length;
                              index++) ...[
                            _groupTourCard(
                              groupTours[index],
                              accent,
                            ),
                            if (index != groupTours.length - 1)
                              const SizedBox(height: 14),
                          ],
                        ],
                        const SizedBox(height: 18),
                        _sectionTitle(_t('Profile Summary', 'ملخص الملف')),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Container(
                            padding: const EdgeInsets.all(18),
                            decoration: AppSurface.card(context,radius: 24),
                            child: Column(
                                children: [
                                  _infoRow(
                                      Icons.email_outlined,
                                      _t('Email', 'البريد الإلكتروني'),
                                      email.isEmpty
                                          ? _t('Not available', 'غير متوفر')
                                          : email),
                                  const SizedBox(height: 12),
                                  _infoRow(
                                      Icons.phone_outlined,
                                      _t('Phone', 'الهاتف'),
                                      (profile?['phone'] ?? '')
                                              .toString()
                                              .isEmpty
                                          ? _t('Not available', 'غير متوفر')
                                          : profile!['phone'].toString()),
                                  const SizedBox(height: 12),
                                  _infoRow(
                                      Icons.location_city_rounded,
                                      _t('City', 'المدينة'),
                                      city.isEmpty
                                          ? _t('Not available', 'غير متوفر')
                                          : city),
                                  const SizedBox(height: 12),
                                  _infoRow(
                                      Icons.public_rounded,
                                      _t('Country', 'الدولة'),
                                      country.isEmpty
                                          ? _t('Not available', 'غير متوفر')
                                          : country),
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              if (widget.embedInShell) {
                                ref.read(roleShellTabProvider.notifier).state = 4;
                              } else {
                                context.go('/profile');
                              }
                            },
                            icon: const Icon(Icons.badge_rounded),
                            label: Text(
                                _t('View Full Profile', 'عرض الملف الكامل')),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              backgroundColor: accent,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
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
                    ),
                  );
                },
              ),
            ),
          ),
    );
  }


List<Map<String, dynamic>> _extractGuideBookings(dynamic responseData) {
  List<dynamic> rawBookings = const [];

  if (responseData is List) {
    rawBookings = responseData;
  } else if (responseData is Map) {
    final data = Map<String, dynamic>.from(responseData);

    final value = data['bookings'] ??
        data['guideBookings'] ??
        data['data'] ??
        data['booking'];

    if (value is List) {
      rawBookings = value;
    } else if (value is Map) {
      rawBookings = [value];
    }
  }

  final bookings = rawBookings
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .where((booking) {
        final status = (booking['booking_status'] ??
                booking['status'] ??
                '')
            .toString()
            .toLowerCase();

        return status != 'cancelled' &&
            status != 'rejected';
      })
      .toList();

  bookings.sort((a, b) {
    final aDate = _bookingDateTime(a);
    final bDate = _bookingDateTime(b);
    final dateComparison = aDate.compareTo(bDate);

    if (dateComparison != 0) return dateComparison;

    final aStatus =
        (a['booking_status'] ?? a['status'] ?? '').toString().toLowerCase();
    final bStatus =
        (b['booking_status'] ?? b['status'] ?? '').toString().toLowerCase();

    const statusOrder = {
      'in_progress': 0,
      'confirmed': 1,
      'assigned': 1,
      'pending': 2,
    };

    return (statusOrder[aStatus] ?? 99)
        .compareTo(statusOrder[bStatus] ?? 99);
  });

  return bookings;
}

  DateTime _bookingDateTime(Map<String, dynamic> booking) {
    final date = (booking['booking_date'] ?? booking['tour_date'] ?? booking['date'] ?? '').toString();
    final time = (booking['start_time'] ?? booking['time'] ?? '00:00').toString();
    final normalizedTime = time.length >= 5 ? time.substring(0, 5) : time;
    return DateTime.tryParse('${date.split('T').first}T$normalizedTime:00') ?? DateTime(2100);
  }

  Map<String, dynamic> _guideInfo(Map<String, dynamic> booking) {
    for (final candidate in [booking['assignedGuide'], booking['assigned_guide'], booking['guide'], booking['guide_profile'], booking['guide_profiles']]) {
      if (candidate is Map) return Map<String, dynamic>.from(candidate);
    }
    return <String, dynamic>{};
  }

  Map<String, dynamic> _guidePersonalInfo(Map<String, dynamic> guide) {
    for (final candidate in [guide['profiles'], guide['profile'], guide['user_profile']]) {
      if (candidate is Map) return Map<String, dynamic>.from(candidate);
    }
    return <String, dynamic>{};
  }

  String _bookingStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'confirmed':
      case 'assigned':
        return _t('Confirmed', 'مؤكد');
      case 'in_progress':
        return _t('In progress', 'قيد التنفيذ');
      case 'completed':
        return _t('Completed', 'مكتمل');
      case 'cancelled':
        return _t('Cancelled', 'ملغي');
      default:
        return _t('Pending', 'قيد الانتظار');
    }
  }

  String _paymentStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
      case 'completed':
        return _t('Paid', 'مدفوع');
      case 'failed':
        return _t('Failed', 'فشل');
      default:
        return _t('Unpaid', 'غير مدفوع');
    }
  }

  Future<String?> _bookingToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    return token == null || token.isEmpty ? null : token;
  }

  String _responseMessage(dynamic data, String fallback) {
    if (data is Map) {
      return (data['error'] ?? data['message'] ?? fallback).toString();
    }
    return fallback;
  }

  Future<void> _payCompletedBooking(
    Map<String, dynamic> booking,
  ) async {
    final bookingId = (booking['id'] ?? '').toString();
    if (bookingId.isEmpty || _postTourBusyBookings.contains(bookingId)) return;

    setState(() => _postTourBusyBookings.add(bookingId));

    try {
      final token = await _bookingToken();
      if (token == null) return;

      final response = await _guide.markGuideBookingPaid(token, bookingId);
      if (!mounted) return;

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _t(
                'Payment completed successfully.',
                'تم الدفع بنجاح.',
              ),
            ),
          ),
        );
        await _refresh();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _responseMessage(
                response.data,
                _t('Payment failed.', 'فشل الدفع.'),
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _postTourBusyBookings.remove(bookingId));
      }
    }
  }

  Future<void> _rateCompletedBooking(
    Map<String, dynamic> booking,
    int rating,
  ) async {
    final bookingId = (booking['id'] ?? '').toString();
    if (bookingId.isEmpty || _postTourBusyBookings.contains(bookingId)) return;

    setState(() {
      _localRatings[bookingId] = rating;
      _postTourBusyBookings.add(bookingId);
    });

    try {
      final token = await _bookingToken();
      if (token == null) return;

      final response = await _guide.rateGuideBooking(
        token,
        bookingId,
        rating: rating,
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _t('Rating saved.', 'تم حفظ التقييم.'),
            ),
          ),
        );
        await _refresh();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _responseMessage(
                response.data,
                _t('Could not save the rating.', 'تعذّر حفظ التقييم.'),
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _postTourBusyBookings.remove(bookingId));
      }
    }
  }

  Future<void> _finishCompletedBooking(
    Map<String, dynamic> booking,
  ) async {
    final bookingId = (booking['id'] ?? '').toString();
    if (bookingId.isEmpty || _postTourBusyBookings.contains(bookingId)) return;

    setState(() => _postTourBusyBookings.add(bookingId));

    try {
      final token = await _bookingToken();
      if (token == null) return;

      final response = await _guide.finishGuideBooking(token, bookingId);
      if (!mounted) return;

      if (response.statusCode == 200) {
        _localRatings.remove(bookingId);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _t(
                'Booking finished and removed.',
                'تم إنهاء الحجز وحذفه.',
              ),
            ),
          ),
        );
        await _refresh();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _responseMessage(
                response.data,
                _t(
                  'Complete payment and rating first.',
                  'أكملي الدفع والتقييم أولًا.',
                ),
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _postTourBusyBookings.remove(bookingId));
      }
    }
  }

  Future<void> _rateCompletedGroupTour(
    Map<String, dynamic> membership,
    int rating,
  ) async {
    final memberId = (membership['id'] ?? '').toString();
    final tour = _groupTourFromMembership(membership);
    final tourId = (tour['id'] ?? '').toString();

    if (memberId.isEmpty ||
        tourId.isEmpty ||
        _postTourBusyBookings.contains(memberId)) {
      return;
    }

    setState(() {
      _localRatings[memberId] = rating;
      _postTourBusyBookings.add(memberId);
    });

    try {
      final token = await _bookingToken();
      if (token == null) return;

      final response = await _guide.rateCompletedGroupTour(
        token,
        tourId,
        memberId,
        rating: rating,
      );

      if (!mounted) return;

      final message = _responseMessage(
        response.data,
        _t('Rating saved.', 'تم حفظ التقييم.'),
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );

      if ((response.statusCode ?? 500) < 300) {
        await _refresh();
      }
    } finally {
      if (mounted) {
        setState(() => _postTourBusyBookings.remove(memberId));
      }
    }
  }

  String _shortGroupTime(dynamic value) {
    final text = (value ?? '').toString();
    return text.length >= 5 ? text.substring(0, 5) : text;
  }

  Widget _groupTourCard(
    Map<String, dynamic> membership,
    Color accent,
  ) {
    final palette = context.palette;

    final tour = _groupTourFromMembership(membership);

    final guide = tour['guide'] is Map
        ? Map<String, dynamic>.from(tour['guide'] as Map)
        : <String, dynamic>{};

    final profile = guide['profiles'] is Map
        ? Map<String, dynamic>.from(
            guide['profiles'] as Map,
          )
        : <String, dynamic>{};

    final id = (tour['id'] ?? '').toString();
    final status =
        (tour['status'] ?? 'open').toString().toLowerCase();

    final shareable =
        const ['open', 'full', 'in_progress'].contains(status);
    final sharing =
        _isSharingLocation && _sharingGroupTourId == id;

    final rawPlan = tour['plan'];
    final plan = rawPlan is List
        ? rawPlan.join(' • ')
        : (rawPlan ?? '')
            .toString()
            .replaceAll('[', '')
            .replaceAll(']', '')
            .replaceAll('"', '')
            .replaceAll("'", '');

    final title = (tour['title'] ??
            _t('Group tour', 'رحلة جماعية'))
        .toString();

    final guideName = (profile['full_name'] ??
            _t('Tour guide', 'مرشد سياحي'))
        .toString();

    final price =
        (tour['price_per_person'] ?? 0).toString();

    final memberId = (membership['id'] ?? '').toString();
    final paymentStatus =
        (membership['payment_status'] ?? '').toString().toLowerCase();
    final savedRating =
        int.tryParse((membership['visitor_rating'] ?? '').toString()) ??
            _localRatings[memberId] ??
            0;
    final isCompleted = status == 'completed';
    final isPostTourBusy = _postTourBusyBookings.contains(memberId);
    final isPaid = paymentStatus == 'paid';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: AppSurface.card(context, radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  Icons.groups_rounded,
                  color: accent,
                  size: 28,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      guideName,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _bookingStatusLabel(status),
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Wrap(
            spacing: 18,
            runSpacing: 12,
            children: [
              _groupTourDetail(
                Icons.calendar_month_rounded,
                _t('Date', 'التاريخ'),
                (tour['tour_date'] ?? '').toString(),
                accent,
              ),
              _groupTourDetail(
                Icons.schedule_rounded,
                _t('Time', 'الوقت'),
                '${_shortGroupTime(tour['start_time'])} - '
                    '${_shortGroupTime(tour['end_time'])}',
                accent,
              ),
              _groupTourDetail(
                Icons.payments_outlined,
                _t('Price', 'السعر'),
                '\$$price',
                accent,
              ),
            ],
          ),
          const SizedBox(height: 14),
          _guideInfoLine(
            Icons.location_on_outlined,
            _t('Meeting point', 'نقطة الالتقاء'),
            (tour['meeting_point'] ?? '').toString(),
          ),
          if (plan.trim().isNotEmpty) ...[
            const SizedBox(height: 9),
            _guideInfoLine(
              Icons.route_rounded,
              _t('Plan', 'الخطة'),
              plan,
            ),
          ],
          const SizedBox(height: 16),
          if (isCompleted)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: accent.withValues(alpha: 0.22),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _t(
                      'Group tour completed',
                      'اكتملت الرحلة الجماعية',
                    ),
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _t(
                      'Rate your guide. This tour will disappear only after your rating and the guide confirms payment.',
                      'قيّمي المرشد. ستختفي الرحلة فقط بعد التقييم وتأكيد المرشد استلام الدفع.',
                    ),
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (var star = 1; star <= 5; star++)
                        IconButton(
                          onPressed: isPostTourBusy
                              ? null
                              : () => _rateCompletedGroupTour(
                                    membership,
                                    star,
                                  ),
                          icon: Icon(
                            star <= savedRating
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            color: Colors.amber,
                            size: 30,
                          ),
                          tooltip: '$star',
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isPaid
                        ? _t(
                            'The guide confirmed receiving payment.',
                            'أكد المرشد استلام الدفع.',
                          )
                        : _t(
                            'Waiting for the guide to confirm payment.',
                            'بانتظار تأكيد المرشد استلام الدفع.',
                          ),
                    style: TextStyle(color: palette.textSecondary),
                  ),
                ],
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: !shareable || _isLocationBusy
                    ? null
                    : sharing
                        ? () => _stopGroupLocationSharing(id)
                        : () => _startGroupLocationSharing(id),
                icon: Icon(
                  sharing
                      ? Icons.stop_circle_outlined
                      : Icons.my_location_rounded,
                ),
                label: Text(
                  sharing
                      ? _t(
                          'Stop sharing location',
                          'إيقاف مشاركة الموقع',
                        )
                      : _t(
                          'Share my live location',
                          'مشاركة موقعي المباشر',
                        ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      sharing ? palette.textSecondary : accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _groupTourDetail(
    IconData icon,
    String label,
    String value,
    Color accent,
  ) {
    final palette = context.palette;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: accent, size: 18),
        const SizedBox(width: 7),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: palette.textMuted,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _guideBookingCard({required Map<String, dynamic>? booking, required Color accent}) {
    final palette = context.palette;
    if (booking == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: AppSurface.card(context, radius: 24),
        child: Column(
          children: [
            Icon(Icons.tour_rounded, color: accent, size: 42),
            const SizedBox(height: 12),
            Text(_t('No guide booking yet', 'لا يوجد حجز مرشد بعد'), style: TextStyle(color: palette.textPrimary, fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 6),
            Text(_t('Book a certified local guide for your next tour.', 'احجز مرشدًا محليًا معتمدًا لجولتك القادمة.'), textAlign: TextAlign.center, style: TextStyle(color: palette.textSecondary)),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => context.push('/guide-booking'),
                icon: const Icon(Icons.add_rounded),
                label: Text(_t('Book a Guide', 'احجز مرشدًا')),
                style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              ),
            ),
          ],
        ),
      );
    }

    final guide = _guideInfo(booking);
    final personal = _guidePersonalInfo(guide);
    final guideName = (personal['full_name'] ?? guide['full_name'] ?? booking['guide_name'] ?? _t('Assigned guide', 'المرشد المعيّن')).toString();
    final languagesValue = guide['languages'] ?? booking['guide_languages'] ?? const [];
    final languages = languagesValue is List ? languagesValue.join(', ') : languagesValue.toString();
    final rating = (guide['rating'] ?? guide['average_rating'] ?? '—').toString();
    final phone = (personal['phone'] ?? guide['phone'] ?? '').toString();
    final date = (booking['booking_date'] ?? booking['tour_date'] ?? booking['date'] ?? _t('Not set', 'غير محدد')).toString().split('T').first;
    final time = (booking['start_time'] ?? booking['time'] ?? _t('Not set', 'غير محدد')).toString();
    final meetingPoint = (booking['meeting_point'] ?? booking['meetingPoint'] ?? _t('Not set', 'غير محدد')).toString();
    final price = (booking['price'] ?? booking['estimated_price'] ?? booking['guide_fee'] ?? 35).toString();
    final bookingStatus = (booking['booking_status'] ?? booking['status'] ?? 'pending').toString();
    final paymentStatus = (booking['payment_status'] ?? booking['paymentStatus'] ?? 'unpaid').toString();
    final bookingId = (booking['id'] ?? '').toString();
    final canShareLocation = _canShareLocation(booking);
    final sharingThisBooking =
        _isSharingLocation && _sharingBookingId == bookingId;
    final isCompleted = bookingStatus.toLowerCase() == 'completed';
    final savedRating = int.tryParse(
          (booking['visitor_rating'] ?? '').toString(),
        ) ??
        _localRatings[bookingId] ??
        0;
    final isPostTourBusy = _postTourBusyBookings.contains(bookingId);
    final isPaid = paymentStatus.toLowerCase() == 'paid';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: AppSurface.accentCard(context, accent, radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(radius: 25, backgroundColor: accent.withValues(alpha: 0.14), child: Icon(Icons.person_rounded, color: accent)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(guideName, style: TextStyle(color: palette.textPrimary, fontWeight: FontWeight.w800, fontSize: 17)),
                const SizedBox(height: 3),
                Text(_t('Your assigned tour guide', 'مرشد جولتك المعيّن'), style: TextStyle(color: palette.textSecondary, fontSize: 12)),
              ])),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
                child: Text(_bookingStatusLabel(bookingStatus), style: TextStyle(color: accent, fontWeight: FontWeight.w700, fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _guideInfoLine(Icons.calendar_month_rounded, _t('Date', 'التاريخ'), date),
          const SizedBox(height: 10),
          _guideInfoLine(Icons.schedule_rounded, _t('Time', 'الوقت'), time),
          const SizedBox(height: 10),
          _guideInfoLine(Icons.location_on_outlined, _t('Meeting point', 'نقطة الالتقاء'), meetingPoint),
          if (languages.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            _guideInfoLine(Icons.language_rounded, _t('Languages', 'اللغات'), languages),
          ],
          const SizedBox(height: 10),
          _guideInfoLine(Icons.star_rounded, _t('Rating', 'التقييم'), rating),
          if (phone.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            _guideInfoLine(Icons.phone_outlined, _t('Phone', 'الهاتف'), phone),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: palette.surface.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              Icon(Icons.payments_outlined, color: accent),
              const SizedBox(width: 10),
              Expanded(child: Text('${_t('Guide fee', 'رسوم المرشد')}: \$$price', style: TextStyle(color: palette.textPrimary, fontWeight: FontWeight.w700))),
              Text(_paymentStatusLabel(paymentStatus), style: TextStyle(color: accent, fontWeight: FontWeight.w800)),
            ]),
          ),
          if (!isCompleted) ...[
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: sharingThisBooking
                  ? accent.withValues(alpha: 0.12)
                  : palette.surface.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: sharingThisBooking
                    ? accent.withValues(alpha: 0.35)
                    : palette.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      sharingThisBooking
                          ? Icons.location_on_rounded
                          : Icons.location_off_outlined,
                      color: sharingThisBooking ? accent : palette.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        sharingThisBooking
                            ? _t(
                                'Your live location is being shared with the assigned guide.',
                                'يتم الآن مشاركة موقعك المباشر مع المرشد المعيّن.',
                              )
                            : _t(
                                'Share your location so the guide can confirm your arrival.',
                                'شاركي موقعك حتى يتمكن المرشد من تأكيد وصولك.',
                              ),
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: !canShareLocation || _isLocationBusy
                        ? null
                        : sharingThisBooking
                            ? () => _stopLocationSharing(booking)
                            : () => _startLocationSharing(booking),
                    icon: _isLocationBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            sharingThisBooking
                                ? Icons.stop_circle_outlined
                                : Icons.my_location_rounded,
                          ),
                    label: Text(
                      _isLocationBusy
                          ? _t('Please wait…', 'يرجى الانتظار…')
                          : sharingThisBooking
                              ? _t(
                                  'Stop sharing location',
                                  'إيقاف مشاركة الموقع',
                                )
                              : _t(
                                  'Share my live location',
                                  'مشاركة موقعي المباشر',
                                ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          sharingThisBooking ? palette.textSecondary : accent,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor:
                          palette.textMuted.withValues(alpha: 0.28),
                      disabledForegroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                if (!canShareLocation) ...[
                  const SizedBox(height: 8),
                  Text(
                    _t(
                      'Location sharing becomes available after the booking is confirmed.',
                      'تتاح مشاركة الموقع بعد تأكيد الحجز.',
                    ),
                    style: TextStyle(
                      color: palette.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ],
          if (isCompleted) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: accent.withValues(alpha: 0.22),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _t(
                      'Tour completed',
                      'اكتملت الجولة',
                    ),
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _t(
                      'Rate your guide. The booking will disappear after the guide confirms receiving payment.',
                      'قيّمي المرشد، وسيختفي الحجز بعد أن يؤكد المرشد استلام الدفع.',
                    ),
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _t('Rate your guide', 'قيّمي المرشد'),
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (var star = 1; star <= 5; star++)
                        IconButton(
                          onPressed: isPostTourBusy
                              ? null
                              : () => _rateCompletedBooking(
                                    booking,
                                    star,
                                  ),
                          icon: Icon(
                            star <= savedRating
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            color: Colors.amber,
                            size: 30,
                          ),
                          tooltip: '$star',
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isPaid
                        ? _t('The guide confirmed receiving payment.', 'أكد المرشد استلام الدفع.')
                        : _t('Waiting for the guide to confirm payment.', 'بانتظار تأكيد المرشد لاستلام الدفع.'),
                    style: TextStyle(color: palette.textSecondary),
                  ),
                ],
              ),
            ),
          ] else ...[
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: null,
              icon: const Icon(Icons.paypal_rounded),
              label: Text(paymentStatus.toLowerCase() == 'paid' ? _t('Payment completed', 'تم الدفع') : _t('Pay with PayPal', 'الدفع عبر PayPal')),
              style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.white, disabledBackgroundColor: accent.withValues(alpha: 0.35), disabledForegroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
            ),
          ),
          ],
        ],
      ),
    );
  }

  Widget _guideInfoLine(IconData icon, String label, String value) {
    final palette = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: palette.textSecondary, size: 20),
        const SizedBox(width: 10),
        Expanded(child: RichText(text: TextSpan(style: TextStyle(color: palette.textPrimary, fontSize: 13, height: 1.35), children: [
          TextSpan(text: '$label: ', style: const TextStyle(fontWeight: FontWeight.w700)),
          TextSpan(text: value),
        ]))),
      ],
    );
  }

  Widget _sectionTitle(String title) {
    return AppSectionTitle(title: title);
  }

  Widget _actionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color accent,
    required VoidCallback onTap,
  }) {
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
                  Text(
                    title,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: palette.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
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
              Text(
                label,
                style: TextStyle(
                  color: palette.textMuted,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  _DashboardCopy _dashboardCopy(String role) {
    switch (role.toLowerCase()) {
      case 'student':
        return _DashboardCopy(
          primaryActionTitle: _t('Plan Study Visit', 'خطط لزيارة دراسية'),
          primaryActionSubtitle: _t(
            'Student-only routes with educational landmarks',
            'مسارات خاصة بالطلاب ومعالم تعليمية',
          ),
          secondaryActionTitle: _t('Edit Profile', 'تعديل الملف'),
          secondaryActionSubtitle: _t(
            'Update your name, contact, and location',
            'حدّث اسمك وبيانات التواصل والموقع',
          ),
          routeLabel: _t('Routes', 'المسارات'),
          savedLabel: _t('Saved', 'المحفوظات'),
        );
      case 'family':
        return _DashboardCopy(
          primaryActionTitle: _t('Plan Family Day', 'خطط ليوم عائلي'),
          primaryActionSubtitle: _t(
            'Ages, stroller, walking comfort, breaks & kids interests',
            'الأعمار وعربة الأطفال ومستوى المشي والاستراحات واهتمامات الأطفال',
          ),
          secondaryActionTitle: _t('Edit Profile', 'تعديل الملف'),
          secondaryActionSubtitle: _t(
            'Update your name, contact, and location',
            'حدّث اسمك وبيانات التواصل والموقع',
          ),
          routeLabel: _t('Routes', 'المسارات'),
          savedLabel: _t('Saved', 'المحفوظات'),
        );
      default:
        return _DashboardCopy(
          primaryActionTitle: _t('Plan Your Visit', 'خطط لزيارتك'),
          primaryActionSubtitle: _t(
            'Visitor routes, landmarks, and day plans',
            'مسارات الزوار والمعالم وخطط اليوم',
          ),
          secondaryActionTitle: _t('Edit Profile', 'تعديل الملف'),
          secondaryActionSubtitle: _t(
            'Update your name, contact, and location',
            'حدّث اسمك وبيانات التواصل والموقع',
          ),
          routeLabel: _t('Routes', 'المسارات'),
          savedLabel: _t('Saved', 'المحفوظات'),
        );
    }
  }

  double _profileCompletion(Map<String, dynamic>? profile) {
    if (profile == null) return 0.2;
    final fields = [
      profile['full_name'],
      profile['email'],
      profile['phone'],
      profile['country'],
      profile['city'],
    ];
    final filled = fields
        .where((value) => value != null && value.toString().trim().isNotEmpty)
        .length;
    return (filled / fields.length).clamp(0.0, 1.0);
  }

  Widget _pill(String label, String value, Color accent) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.2)),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(
          color: palette.textPrimary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _DashboardData {
  final Map<String, dynamic> profileData;
  final Map<String, dynamic>? stats;
  final List<Map<String, dynamic>> guideBookings;
  final List<Map<String, dynamic>> groupTours;

  const _DashboardData({
    required this.profileData,
    this.stats,
    this.guideBookings = const [],
    this.groupTours = const [],
  });
}

class _DashboardCopy {
  final String primaryActionTitle;
  final String primaryActionSubtitle;
  final String secondaryActionTitle;
  final String secondaryActionSubtitle;
  final String routeLabel;
  final String savedLabel;

  const _DashboardCopy({
    required this.primaryActionTitle,
    required this.primaryActionSubtitle,
    required this.secondaryActionTitle,
    required this.secondaryActionSubtitle,
    required this.routeLabel,
    required this.savedLabel,
  });
}
