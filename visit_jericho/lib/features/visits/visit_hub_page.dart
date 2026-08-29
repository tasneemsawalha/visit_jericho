import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/auth_service.dart';
import '../../shared/offline_cache_service.dart';
import '../../shared/plan_share_sheet.dart';
import '../../shared/visit_reminder_service.dart';
import '../auth/auth_locale.dart';
import '../../shared/navigation_helpers.dart';
import '../../shared/role_config.dart';
import '../../shared/role_ui_widgets.dart';
import '../../design_system/empty_state.dart';
import '../../design_system/stat_card.dart';
import '../../shared/visit_weather_card.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/app_top_controls.dart';
import '../../core/app_palette.dart';
import 'trip_planner_page.dart';

class VisitHubPage extends ConsumerStatefulWidget {
  final bool embedInShell;

  const VisitHubPage({super.key, this.embedInShell = false});

  @override
  ConsumerState<VisitHubPage> createState() => _VisitHubPageState();
}

class _VisitHubPageState extends ConsumerState<VisitHubPage>
    with SingleTickerProviderStateMixin {
  final _auth = AuthService();
  final _cache = OfflineCacheService();
  late Future<_VisitHubData?> _hubFuture;
  late TabController _tabController;

  bool get _isArabic => ref.watch(authLanguageProvider) == AuthLanguage.ar;
  String _t(String en, String ar) => _isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _hubFuture = _loadHubData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<_VisitHubData?> _loadHubData() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) return null;

    final profileResponse = await _auth.getProfile(token);
    if (profileResponse.statusCode != 200 || profileResponse.data is! Map) {
      return _offlineFallback(profile: null);
    }
    final profileData = Map<String, dynamic>.from(profileResponse.data as Map);
    final profile = profileData['profile'] as Map<String, dynamic>?;

    try {
      final results = await Future.wait([
        _auth.getVisitPlan(token),
        _auth.getVisitHubStats(token),
        _auth.getTripPlans(token),
        _auth.getWeather(token),
      ]);

      VisitPlanView? plan;
      final planResponse = results[0];
      if (planResponse.statusCode == 200 && planResponse.data is Map) {
        final raw = Map<String, dynamic>.from(planResponse.data as Map);
        plan = VisitPlanView.fromJson(raw);
        await _cache.cacheVisitPlan(raw);
      }

      Map<String, dynamic>? stats;
      final statsResponse = results[1];
      if (statsResponse.statusCode == 200 && statsResponse.data is Map) {
        final data = Map<String, dynamic>.from(statsResponse.data as Map);
        if (data['stats'] is Map) {
          stats = Map<String, dynamic>.from(data['stats'] as Map);
        }
      }

      List<Map<String, dynamic>> savedPlans = const [];
      final plansResponse = results[2];
      if (plansResponse.statusCode == 200 && plansResponse.data is Map) {
        final data = Map<String, dynamic>.from(plansResponse.data as Map);
        savedPlans = (data['plans'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        await _cache.cacheSavedPlans(savedPlans);
      }

      Map<String, dynamic>? weather;
      final weatherResponse = results[3];
      if (weatherResponse.statusCode == 200 && weatherResponse.data is Map) {
        final data = Map<String, dynamic>.from(weatherResponse.data as Map);
        if (data['weather'] is Map) {
          weather = Map<String, dynamic>.from(data['weather'] as Map);
          await _cache.cacheWeather(weather);
        }
      }

      return _VisitHubData(
        profile: profile,
        plan: plan,
        stats: stats,
        savedPlans: savedPlans,
        weather: weather,
      );
    } catch (_) {
      return _offlineFallback(profile: profile);
    }
  }

  Future<_VisitHubData?> _offlineFallback({Map<String, dynamic>? profile}) async {
    final cachedPlan = await _cache.getVisitPlan();
    final cachedPlans = await _cache.getSavedPlans();
    final cachedWeather = await _cache.getWeather();
    if (cachedPlan == null && cachedPlans.isEmpty) return null;

    VisitPlanView? plan;
    if (cachedPlan != null) {
      plan = VisitPlanView.fromJson(cachedPlan);
    }

    return _VisitHubData(
      profile: profile,
      plan: plan,
      savedPlans: cachedPlans,
      weather: cachedWeather,
      isOffline: true,
    );
  }

  Future<void> _refreshHub() async {
    setState(() {
      _hubFuture = _loadHubData();
    });
    await _hubFuture;
  }

  String? _routeIdFromNotes(String? notes) {
    if (notes == null || notes.isEmpty) return null;
    final match = RegExp(r'route:([^\s|]+)').firstMatch(notes);
    return match?.group(1);
  }

  Map<String, dynamic>? _familyPrefsFromNotes(String? notes) {
    if (notes == null || notes.isEmpty) return null;

    final match =
        RegExp(r'family-json:([A-Za-z0-9_-]+)').firstMatch(notes);

    final encoded = match?.group(1);
    if (encoded == null || encoded.isEmpty) {
      return null;
    }

    try {
      final decoded = utf8.decode(
        base64Url.decode(
          base64Url.normalize(encoded),
        ),
      );

      final value = jsonDecode(decoded);
      if (value is Map) {
        return Map<String, dynamic>.from(value);
      }
    } catch (_) {
      // Old saved plans simply have no family metadata.
    }

    return null;
  }

  void _openSavedPlanOnMap(Map<String, dynamic> plan) {
    final title = plan['title']?.toString() ?? '';
    final notes = plan['notes']?.toString();
    final routeId = _routeIdFromNotes(notes);
    final familyPrefs = _familyPrefsFromNotes(notes);
    final landmarks = (plan['landmarks'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final slugs = landmarks
        .map((e) => e['slug']?.toString())
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .toList();

    if (slugs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('No landmarks in this plan.', 'لا توجد معالم في هذه الخطة.'))),
      );
      return;
    }

    final uri = Uri(
      path: '/planner',
      queryParameters: {
        if (routeId != null && routeId.isNotEmpty)
          'routeId': routeId,
        'slugs': slugs.join(','),
        if (title.isNotEmpty) 'title': title,
        if (familyPrefs != null) ...{
          'familyMode': 'true',
          'adults':
              (familyPrefs['adults'] ?? 2).toString(),
          'children':
              (familyPrefs['children'] ?? 0).toString(),
          'youngestAge':
              (familyPrefs['youngestAge'] ?? 18).toString(),
          'stroller':
              (familyPrefs['stroller'] == true)
                  ? 'true'
                  : 'false',
          'walkingTolerance':
              (familyPrefs['walkingTolerance'] ?? 'easy')
                  .toString(),
          'restBreaks':
              (familyPrefs['restBreaks'] == true)
                  ? 'true'
                  : 'false',
          'kidsInterest':
              (familyPrefs['kidsInterest'] ?? 'mixed')
                  .toString(),
          'tripType':
              (familyPrefs['tripType'] ?? 'family')
                  .toString(),
          'pace':
              (familyPrefs['pace'] ?? 'easy').toString(),
        },
      },
    );
    context.push(uri.toString());
  }

  Future<void> _deleteSavedPlan(String planId) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) return;

    final response = await _auth.deleteTripPlan(token, planId);
    if (!mounted) return;

    if (response.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('Plan deleted.', 'تم حذف الخطة.'))),
      );
      await _refreshHub();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('Could not delete plan.', 'تعذّر حذف الخطة.'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      embedInShell: widget.embedInShell,
      body: SafeArea(
        child: Directionality(
          textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: FutureBuilder<_VisitHubData?>(
            future: _hubFuture,
            builder: (context, snapshot) {
                  final palette = context.palette;
                  final data = snapshot.data;
                  final profile = data?.profile;
                  final plan = data?.plan;
                  final role = (profile?['role'] ?? 'visitor').toString();
                  final fullName = (profile?['full_name'] ??
                          _t('Guest explorer', 'مستكشف ضيف'))
                      .toString();
                  final roleExp = experienceForRole(role);
                  final accent = roleExp.accentColor;
                  final homeRoute = homeRouteForRole(role);
                  final roleLabel = localizedRoleLabel(role, _isArabic);

                  final durationLabel = plan != null
                      ? (_isArabic && plan.durationLabelAr.isNotEmpty
                          ? plan.durationLabelAr
                          : plan.durationLabel)
                      : '';
                  final budgetLabel = plan != null
                      ? (_isArabic && plan.budgetLabelAr.isNotEmpty
                          ? plan.budgetLabelAr
                          : plan.budgetLabel)
                      : '';
                  final paceLabel = plan != null
                      ? (_isArabic && plan.paceLabelAr.isNotEmpty
                          ? plan.paceLabelAr
                          : plan.paceLabel)
                      : '';

                  final journeys = plan?.itinerary ?? const <VisitStopView>[];
                  final communityExperiences =
                      plan?.experiences ?? const <VisitExperienceView>[];
                  final stats = data?.stats;
                  final routesCount = (stats?['routes'] as num?)?.toInt();
                  final savedCount = (stats?['savedPlans'] as num?)?.toInt();
                  final landmarksCount =
                      (stats?['landmarksInArea'] as num?)?.toInt() ??
                      (stats?['landmarks'] as num?)?.toInt();
                  final savedPlans = data?.savedPlans ?? const [];
                  final weather = data?.weather;
                  final isOffline = data?.isOffline ?? false;

                  return Column(
                    children: [
                      if (isOffline)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFBBF24).withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFFBBF24).withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.wifi_off_rounded,
                                  color: Color(0xFFFBBF24), size: 18),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _t(
                                    'Offline mode — showing your last saved data.',
                                    'وضع بدون إنترنت — عرض آخر بيانات محفوظة.',
                                  ),
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        child: Row(
                          children: [
                            if (!widget.embedInShell)
                              IconButton(
                                onPressed: () =>
                                    safeBack(context, fallbackRoute: homeRoute),
                                icon: Icon(Icons.arrow_back_rounded,
                                    color: palette.textPrimary),
                                tooltip: _t('Back', 'رجوع'),
                              ),
                            if (widget.embedInShell) const SizedBox(width: 4),
                            const Spacer(),
                            IconButton(
                              onPressed: () =>
                                  context.push('/visits/preferences'),
                              icon: Icon(Icons.tune_rounded,
                                  color: palette.textPrimary),
                              tooltip: _t('Plan preferences', 'تفضيلات الخطة'),
                            ),
                            const AppTopControls(compact: true),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                        child: _heroCard(
                          roleExp: roleExp,
                          accent: accent,
                          roleLabel: roleLabel,
                          fullName: fullName,
                          plan: plan,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: TabBar(
                          controller: _tabController,
                          indicatorColor: accent,
                          indicatorWeight: 3,
                          labelColor: palette.textPrimary,
                          unselectedLabelColor: palette.textMuted,
                          labelStyle: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                          tabs: [
                            Tab(text: _t('Overview', 'نظرة عامة')),
                            Tab(text: _t('My Plan', 'خطتي')),
                            Tab(
                              text: savedPlans.isEmpty
                                  ? _t('Saved', 'محفوظة')
                                  : '${_t('Saved', 'محفوظة')} (${savedPlans.length})',
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _overviewTab(
                              accent: accent,
                              role: role,
                              stats: stats,
                              weather: weather,
                              routesCount: routesCount,
                              savedCount: savedCount,
                              landmarksCount: landmarksCount,
                            ),
                            _myPlanTab(
                              accent: accent,
                              roleExp: roleExp,
                              plan: plan,
                              durationLabel: durationLabel,
                              budgetLabel: budgetLabel,
                              paceLabel: paceLabel,
                              journeys: journeys,
                              communityExperiences: communityExperiences,
                            ),
                            _savedTab(
                              accent: accent,
                              savedPlans: savedPlans,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
    );
  }

  Widget _heroCard({
    required RoleExperience roleExp,
    required Color accent,
    required String roleLabel,
    required String fullName,
    required VisitPlanView? plan,
  }) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppSurface.accentCard(context,accent, radius: 24),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(roleExp.hubIcon, color: accent, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  roleExp.hubTitle(_isArabic),
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  fullName,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                _pill(_t('Role', 'الدور'), roleLabel, accent),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabScroll({required Color accent, required List<Widget> children}) {
    return RefreshIndicator(
      onRefresh: _refreshHub,
      color: accent,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: children,
      ),
    );
  }

  Widget _overviewTab({
    required Color accent,
    required String role,
    required Map<String, dynamic>? stats,
    required Map<String, dynamic>? weather,
    required int? routesCount,
    required int? savedCount,
    required int? landmarksCount,
  }) {
    return _tabScroll(
      accent: accent,
      children: [
        RoleContextBanner(role: role, isArabic: _isArabic, accent: accent),
        if (weather != null) ...[
          const SizedBox(height: 16),
          VisitWeatherCard(weather: weather, isArabic: _isArabic, accent: accent),
        ],
        if (stats != null) ...[
          const SizedBox(height: 18),
          _sectionTitle(_t('Your activity', 'نشاطك'), accent),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _statTile(
                  routesCount?.toString() ?? '0',
                  _t('Routes', 'مسارات'),
                  Icons.route_rounded,
                  accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _statTile(
                  savedCount?.toString() ?? '0',
                  _t('Saved', 'محفوظ'),
                  Icons.bookmark_rounded,
                  accent,
                ),
              ),
            ],
          ),
          if (landmarksCount != null) ...[
            const SizedBox(height: 10),
            _pill(
              _t('Landmarks in area', 'معالم في المنطقة'),
              landmarksCount.toString(),
              accent,
            ),
          ],
        ],
        const SizedBox(height: 22),
        _sectionTitle(_t('Visit reminders', 'تذكيرات الزيارة'), accent),
        const SizedBox(height: 10),
        _hubReminderCard(
          icon: Icons.alarm_rounded,
          title: _t('Start in 1 hour', 'ابدأ بعد ساعة'),
          subtitle: _t(
            'Get a notification when it is time to begin your tour.',
            'إشعار عند حلول وقت بدء جولتك.',
          ),
          accent: accent,
          onTap: () => _scheduleTourReminder(context),
        ),
        const SizedBox(height: 10),
        _hubReminderCard(
          icon: Icons.near_me_rounded,
          title: _t('Nearby landmark', 'معلم قريب'),
          subtitle: _t(
            'Reminder when you are close to Tell es-Sultan.',
            'تذكير عند اقترابك من تل السلطان.',
          ),
          accent: const Color(0xFF63B3ED),
          onTap: () => _scheduleNearbyReminder(context),
        ),
        const SizedBox(height: 22),
        _sectionTitle(_t('Quick actions', 'إجراءات سريعة'), accent),
        const SizedBox(height: 12),
        _quickActionsGrid(accent),
      ],
    );
  }

  Future<void> _scheduleTourReminder(BuildContext context) async {
    try {
      final ok = await VisitReminderService.scheduleTourStart(
        after: const Duration(hours: 1),
        title: _t('Your tour starts now.', 'حان وقت جولتك.'),
        isArabic: _isArabic,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? _t('Reminder set for 1 hour.', 'تم ضبط التذكير بعد ساعة.')
                : _t('Could not set reminder.', 'تعذّر ضبط التذكير.'),
          ),
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t('Could not set reminder.', 'تعذّر ضبط التذكير.')),
        ),
      );
    }
  }

  Future<void> _scheduleNearbyReminder(BuildContext context) async {
    try {
      final ok = await VisitReminderService.scheduleNearbyLandmark(
        landmarkName: _t('Tell es-Sultan', 'تل السلطان'),
        isArabic: _isArabic,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? _t('Nearby reminder set (30 min).', 'تم ضبط تذكير المعلم القريب (30 دقيقة).')
                : _t('Could not set reminder.', 'تعذّر ضبط التذكير.'),
          ),
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t('Could not set reminder.', 'تعذّر ضبط التذكير.')),
        ),
      );
    }
  }

  Widget _hubReminderCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color accent,
    required VoidCallback onTap,
  }) {
    final palette = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withValues(alpha: 0.25)),
            boxShadow: AppSurface.softShadow(context),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accent, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: palette.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _quickActionsGrid(Color accent) {
    
  final actions = <_QuickAction>[
    _QuickAction(
      icon: Icons.map_rounded,
      imagePath: 'assets/images/tripmap.png',
      label: _t('Trip map', 'خريطة الرحلة'),
      subtitle: _t('Plan your route', 'خطّط مسارك'),
      onTap: () => context.go('/planner'),
      accent: accent,
    ),
    
    _QuickAction(
      icon: Icons.qr_code_scanner_rounded,
      imagePath: 'assets/images/qr.png',
      label: _t('Scan QR', 'مسح QR'),
      subtitle: _t('Open landmarks', 'افتح المعالم'),
      onTap: () => context.push('/qr-scan'),
      accent: const Color(0xFF63B3ED),
    ),
    _QuickAction(
      icon: Icons.auto_awesome_rounded,
      imagePath: 'assets/images/aiguide.png',
      label: _t('AI Guide', 'المرشد الذكي'),
      subtitle: _t('Ask anything', 'اسأل ما تريد'),
      onTap: () => context.push('/ai-chat'),
      accent: const Color(0xFFB794F4),
    ),
    _QuickAction(
      icon: Icons.tune_rounded,
      imagePath: 'assets/images/perfre.png',
      label: _t('Preferences', 'التفضيلات'),
      subtitle: _t('Customize visit', 'خصّص زيارتك'),
      onTap: () => context.push('/visits/preferences'),
      accent: const Color(0xFFF6AD55),
    ),
    _QuickAction(
  icon: Icons.support_agent_rounded,
  imagePath: 'assets/images/aiguide.png',
  label: _t('Tour Guide', 'مرشد سياحي'),
  subtitle: _t('Book a local guide', 'احجز مرشدًا محليًا'),
  onTap: () => context.push('/guide-booking'),
  accent: const Color(0xFF10B981),
),
  ];

  return GridView.count(
    crossAxisCount: 2,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    crossAxisSpacing: 10,
    mainAxisSpacing: 10,
    childAspectRatio: 1.35,
    children: actions
        .map(
          (action) => _QuickActionCard(
            action: action,
          ),
        )
        .toList(),
  );
}

  Widget _myPlanTab({
    required Color accent,
    required RoleExperience roleExp,
    required VisitPlanView? plan,
    required String durationLabel,
    required String budgetLabel,
    required String paceLabel,
    required List<VisitStopView> journeys,
    required List<VisitExperienceView> communityExperiences,
  }) {
    return _tabScroll(
      accent: accent,
      children: [
        if (plan != null &&
            durationLabel.isNotEmpty &&
            budgetLabel.isNotEmpty &&
            paceLabel.isNotEmpty) ...[
          _glassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t('Visit snapshot', 'ملخص الزيارة'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _pill(_t('Duration', 'المدة'), durationLabel, accent),
                    _pill(_t('Budget', 'الميزانية'), budgetLabel, accent),
                    _pill(_t('Pace', 'الوتيرة'), paceLabel, accent),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (plan != null && plan.routeOptions.isNotEmpty) ...[
          _sectionTitle(_t('Available routes', 'المسارات المتاحة')),
          const SizedBox(height: 10),
          SizedBox(
            height: 118,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: plan.routeOptions.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) =>
                  _routePreviewCard(plan.routeOptions[index], accent),
            ),
          ),
          const SizedBox(height: 18),
        ],
        _sectionTitle(_t('Suggested day plan', 'خطة اليوم المقترحة')),
        const SizedBox(height: 10),
        if (journeys.isEmpty)
          _emptyStateCard(
            _t(
              'No itinerary available yet.',
              'لا يوجد جدول زمني بعد.',
            ),
            accent,
          )
        else
          ...journeys.map((stop) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _itineraryCard(stop, accent),
              )),
        const SizedBox(height: 8),
        _sectionTitle(_t('Community experiences', 'تجارب مجتمعية')),
        const SizedBox(height: 10),
        if (communityExperiences.isEmpty)
          _emptyStateCard(
            _t('No experiences linked yet.', 'لا توجد تجارب مرتبطة بعد.'),
            accent,
          )
        else
          _glassPanel(
            child: Column(
              children: communityExperiences
                  .map((e) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _experienceCard(e, accent),
                      ))
                  .toList(),
            ),
          ),
        const SizedBox(height: 8),
        RoleTipsCard(
          experience: roleExp,
          isArabic: _isArabic,
          sectionTitle: _t('Tips for your visit', 'نصائح لزيارتك'),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => context.go('/planner'),
            icon: const Icon(Icons.map_rounded),
            label: Text(_t('Open full map planner', 'فتح المخطط الكامل')),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 15),
              backgroundColor: accent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _savedTab({
    required Color accent,
    required List<Map<String, dynamic>> savedPlans,
  }) {
    final palette = context.palette;
    if (savedPlans.isEmpty) {
      return _tabScroll(
        accent: accent,
        children: [
          _emptyStateCard(
            _t(
              'No saved plans yet. Save a route from the trip planner.',
              'لا توجد خطط محفوظة بعد. احفظ مساراً من مخطط الرحلة.',
            ),
            accent,
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => context.go('/planner'),
              icon: const Icon(Icons.map_rounded),
              label: Text(_t('Go to planner', 'اذهب للمخطط')),
              style: OutlinedButton.styleFrom(
                foregroundColor: accent,
                side: BorderSide(color: accent.withValues(alpha: 0.4)),
              ),
            ),
          ),
        ],
      );
    }

    return _tabScroll(
      accent: accent,
      children: [
        Text(
          _t(
            'Open any saved plan on the map or share it with QR.',
            'افتح أي خطة محفوظة على الخريطة أو شاركها عبر QR.',
          ),
          style: TextStyle(
            color: palette.textSecondary,
            fontSize: 13,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        ...savedPlans.map(
          (saved) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _savedPlanCard(saved, accent),
          ),
        ),
      ],
    );
  }

  Widget _glassPanel({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AppSurface.card(context,radius: 22),
      child: child,
    );
  }

  Widget _savedPlanCard(Map<String, dynamic> plan, Color accent) {
    final palette = context.palette;
    final planId = plan['id']?.toString() ?? '';
    final title = plan['title']?.toString() ?? _t('Saved plan', 'خطة محفوظة');
    final landmarks = (plan['landmarks'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final stopCount = landmarks.length;
    final createdAt = plan['createdAt']?.toString() ?? '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AppSurface.card(context,radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bookmark_rounded, color: accent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              if (planId.isNotEmpty)
                IconButton(
                  onPressed: () => _deleteSavedPlan(planId),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: palette.textMuted,
                    size: 20,
                  ),
                  tooltip: _t('Delete', 'حذف'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$stopCount ${_t('stops', 'محطات')}',
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 12,
            ),
          ),
          if (createdAt.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              createdAt.split('T').first,
              style: TextStyle(
                color: palette.textMuted,
                fontSize: 11,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: ElevatedButton.icon(
                  onPressed: landmarks.isEmpty
                      ? null
                      : () => _openSavedPlanOnMap(plan),
                  icon: const Icon(Icons.map_rounded, size: 18),
                  label: Text(_t('Open on map', 'فتح على الخريطة')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: landmarks.isEmpty
                    ? null
                    : () {
                        final slugs = landmarks
                            .map((e) => e['slug']?.toString())
                            .whereType<String>()
                            .where((s) => s.isNotEmpty)
                            .toList();
                        PlanShareSheet.show(
                          context,
                          title: title,
                          slugs: slugs,
                          routeId: _routeIdFromNotes(plan['notes']?.toString()),
                          isArabic: _isArabic,
                        );
                      },
                icon: Icon(Icons.qr_code_2_rounded, color: accent),
                tooltip: _t('Share plan QR', 'مشاركة QR للخطة'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statTile(String value, String label, IconData icon, Color accent) {
    return StatCard(
      value: value,
      label: label,
      icon: icon,
      accent: accent,
    );
  }

  Widget _routePreviewCard(RouteVariantView route, Color accent) {
    final palette = context.palette;
    return Container(
      width: 200,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: route.isDefault
            ? accent.withValues(alpha: 0.1)
            : palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: route.isDefault
              ? accent.withValues(alpha: 0.35)
              : palette.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            route.localizedTitle(_isArabic),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${route.landmarks.length} ${_t('stops', 'محطات')}',
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 11,
            ),
          ),
          if (route.durationLabel.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              route.durationLabel,
              style: TextStyle(
                color: accent,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, [Color? accent]) {
    return AppSectionTitle(title: title, accent: accent);
  }

  Widget _itineraryCard(VisitStopView stop, Color accent) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppSurface.card(context,radius: 24),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(Icons.schedule_rounded, color: accent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isArabic && stop.titleAr.isNotEmpty
                      ? stop.titleAr
                      : stop.title,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isArabic && stop.subtitleAr.isNotEmpty
                      ? stop.subtitleAr
                      : stop.subtitle,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                _pill(
                  stop.time,
                  '${stop.duration} · ${stop.cost}',
                  accent,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _experienceCard(VisitExperienceView experience, Color accent) {
    final palette = context.palette;
    return Row(
      children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(experience.icon, color: accent),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isArabic && experience.titleAr.isNotEmpty
                    ? experience.titleAr
                    : experience.title,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _isArabic && experience.subtitleAr.isNotEmpty
                    ? experience.subtitleAr
                    : experience.subtitle,
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 10),
              _pill(_t('Status', 'الحالة'), experience.label, accent),
            ],
          ),
        ),
      ],
    );
  }

  Widget _emptyStateCard(String message, Color accent) {
    return PremiumEmptyState(
      icon: Icons.inbox_rounded,
      title: _t('Nothing here yet', 'لا يوجد شيء بعد'),
      message: message,
      accent: accent,
    );
  }

  Widget _pill(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.2)),
      ),
      child: Text(
        '$label · $value',
        style: TextStyle(
          color: accent,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _QuickAction {
  final IconData icon;
  final String imagePath;
  final String label;
  final String subtitle;
  final VoidCallback onTap;
  final Color accent;

  const _QuickAction({
    required this.icon,
    required this.imagePath,
    required this.label,
    required this.subtitle,
    required this.onTap,
    required this.accent,
  });
}
class _QuickActionCard extends StatefulWidget {
  final _QuickAction action;

  const _QuickActionCard({
    required this.action,
  });

  @override
  State<_QuickActionCard> createState() =>
      _QuickActionCardState();
}

class _QuickActionCardState
    extends State<_QuickActionCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final action = widget.action;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        setState(() {
          _isHovered = true;
        });
      },
      onExit: (_) {
        setState(() {
          _isHovered = false;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(
          milliseconds: 280,
        ),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(
          0,
          _isHovered ? -6 : 0,
          0,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _isHovered
                ? action.accent.withValues(
                    alpha: 0.75,
                  )
                : action.accent.withValues(
                    alpha: 0.28,
                  ),
            width: _isHovered ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: action.accent.withValues(
                alpha: _isHovered ? 0.30 : 0.10,
              ),
              blurRadius: _isHovered ? 22 : 10,
              spreadRadius: _isHovered ? 1 : 0,
              offset: Offset(
                0,
                _isHovered ? 10 : 5,
              ),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            onTap: action.onTap,
            borderRadius: BorderRadius.circular(18),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedScale(
                    scale: _isHovered ? 1.09 : 1.0,
                    duration: const Duration(
                      milliseconds: 450,
                    ),
                    curve: Curves.easeOutCubic,
                    child: Image.asset(
                      action.imagePath,
                      fit: BoxFit.cover,
                      errorBuilder: (
                        context,
                        error,
                        stackTrace,
                      ) {
                        return Container(
                          color: action.accent.withValues(
                            alpha: 0.12,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            action.icon,
                            color: action.accent,
                            size: 42,
                          ),
                        );
                      },
                    ),
                  ),

                  // طبقة داكنة حتى تبقى الكتابة واضحة.
                  AnimatedContainer(
                    duration: const Duration(
                      milliseconds: 280,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(
                            alpha: _isHovered
                                ? 0.06
                                : 0.14,
                          ),
                          Colors.black.withValues(
                            alpha: _isHovered
                                ? 0.32
                                : 0.48,
                          ),
                          Colors.black.withValues(
                            alpha: _isHovered
                                ? 0.78
                                : 0.86,
                          ),
                        ],
                      ),
                    ),
                  ),

                  Positioned(
                    top: 12,
                    right: 12,
                    child: AnimatedScale(
                      scale: _isHovered ? 1.12 : 1,
                      duration: const Duration(
                        milliseconds: 280,
                      ),
                      curve: Curves.easeOutBack,
                      child: AnimatedRotation(
                        turns: _isHovered ? 0.025 : 0,
                        duration: const Duration(
                          milliseconds: 280,
                        ),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: _isHovered
                                ? action.accent
                                : Colors.white.withValues(
                                    alpha: 0.88,
                                  ),
                            borderRadius:
                                BorderRadius.circular(13),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: 0.18,
                                ),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Icon(
                            action.icon,
                            color: _isHovered
                                ? Colors.white
                                : action.accent,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),

                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 14,
                    child: AnimatedSlide(
                      offset: _isHovered
                          ? const Offset(0, -0.06)
                          : Offset.zero,
                      duration: const Duration(
                        milliseconds: 280,
                      ),
                      curve: Curves.easeOutCubic,
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            action.label,
                            maxLines: 1,
                            overflow:
                                TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              shadows: [
                                Shadow(
                                  color: Colors.black54,
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            action.subtitle,
                            maxLines: 1,
                            overflow:
                                TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(
                                alpha: 0.82,
                              ),
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              shadows: const [
                                Shadow(
                                  color: Colors.black54,
                                  blurRadius: 5,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
class _VisitHubData {
  final Map<String, dynamic>? profile;
  final VisitPlanView? plan;
  final Map<String, dynamic>? stats;
  final List<Map<String, dynamic>> savedPlans;
  final Map<String, dynamic>? weather;
  final bool isOffline;

  const _VisitHubData({
    this.profile,
    this.plan,
    this.stats,
    this.savedPlans = const [],
    this.weather,
    this.isOffline = false,
  });
}
