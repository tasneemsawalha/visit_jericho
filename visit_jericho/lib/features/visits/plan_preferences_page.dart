import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_colors.dart';
import '../../data/auth_service.dart';
import '../auth/auth_locale.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/navigation_helpers.dart';
import '../../shared/role_config.dart';
import '../../shared/role_ui_widgets.dart';
import '../../design_system/premium_chip.dart';

class PlanPreferencesPage extends ConsumerStatefulWidget {
  const PlanPreferencesPage({super.key});

  @override
  ConsumerState<PlanPreferencesPage> createState() => _PlanPreferencesPageState();
}

class _PlanPreferencesPageState extends ConsumerState<PlanPreferencesPage> {
  final _auth = AuthService();
  bool _loading = true;
  bool _saving = false;
  List<Map<String, dynamic>> _interests = [];

  String _duration = 'half_day';
  String _budget = 'medium';
  String _tripType = 'balanced';
  String _pace = 'easy';
  final Set<String> _selectedInterests = {};
  String _userRole = 'visitor';

  bool get _isArabic => ref.watch(authLanguageProvider) == AuthLanguage.ar;
  RoleExperience get _roleExp => experienceForRole(_userRole);
  String _t(String en, String ar) => _isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null) {
      setState(() => _loading = false);
      return;
    }

    final pending = prefs.getStringList('pending_interest_slugs') ?? [];
    if (pending.isNotEmpty) {
      _selectedInterests.addAll(pending);
    }

    final pendingRole = prefs.getString('pending_role');
    final pendingTripType = prefs.getString('pending_role_trip_type');
    final pendingPace = prefs.getString('pending_role_pace');
    final pendingDuration = prefs.getString('pending_role_duration');
    final pendingBudget = prefs.getString('pending_role_budget');

    final results = await Future.wait([
      _auth.getInterests(),
      _auth.getPlanPreferences(token),
      _auth.getProfile(token),
    ]);

    final interestsResp = results[0];
    if (interestsResp.statusCode == 200 && interestsResp.data is Map) {
      final data = Map<String, dynamic>.from(interestsResp.data as Map);
      _interests = (data['interests'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    final prefResp = results[1];
    final profileResp = results[2];
    if (profileResp.statusCode == 200 && profileResp.data is Map) {
      final data = Map<String, dynamic>.from(profileResp.data as Map);
      final profile = data['profile'] as Map<String, dynamic>?;
      _userRole = (profile?['role'] ?? _userRole).toString();
    }

    var hasSavedPrefs = false;
    if (prefResp.statusCode == 200 && prefResp.data is Map) {
      final data = Map<String, dynamic>.from(prefResp.data as Map);
      final p = data['preferences'] as Map<String, dynamic>?;
      if (p != null) {
        hasSavedPrefs = true;
        _duration = (p['preferred_duration'] ?? _duration).toString();
        _budget = (p['preferred_budget'] ?? _budget).toString();
        _tripType = (p['preferred_trip_type'] ?? _tripType).toString();
        _pace = (p['preferred_pace'] ?? _pace).toString();
        final slugs = (p['interest_slugs'] as List? ?? [])
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty);
        if (slugs.isNotEmpty) {
          _selectedInterests
            ..clear()
            ..addAll(slugs);
        }
      }
    }

    if (!hasSavedPrefs) {
      if (pendingTripType != null && pendingTripType.isNotEmpty) {
        _tripType = pendingTripType;
      }
      if (pendingPace != null && pendingPace.isNotEmpty) {
        _pace = pendingPace;
      }
      if (pendingDuration != null && pendingDuration.isNotEmpty) {
        _duration = pendingDuration;
      }
      if (pendingBudget != null && pendingBudget.isNotEmpty) {
        _budget = pendingBudget;
      }
      if (pendingRole != null && pendingRole.isNotEmpty) {
        for (final slug in defaultInterestSlugsForRole(pendingRole)) {
          _selectedInterests.add(slug);
        }
      }
    }

    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null) return;

    setState(() => _saving = true);
    final resp = await _auth.updatePlanPreferences(
      token,
      duration: _duration,
      budget: _budget,
      tripType: _tripType,
      pace: _pace,
      interests: _selectedInterests.toList(),
    );
    if (resp.statusCode == 200) {
      await prefs.remove('pending_interest_slugs');
      await prefs.remove('pending_role');
      await prefs.remove('pending_role_trip_type');
      await prefs.remove('pending_role_pace');
      await prefs.remove('pending_role_duration');
      await prefs.remove('pending_role_budget');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_t('Preferences saved', 'تم حفظ التفضيلات')),
          ),
        );
        context.go('/visits');
      }
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t('Could not save preferences', 'تعذر حفظ التفضيلات')),
          backgroundColor: AppColors.error,
        ),
      );
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final accent = _roleExp.accentColor;

    return AppScaffold(
      showHeroGradient: true,
      appBar: AppBar(
        title: Text(_t('Plan Preferences', 'تفضيلات الخطة')),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => safeBack(context, fallbackRoute: '/visits'),
        ),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: accent))
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                RoleContextBanner(
                  role: _userRole,
                  isArabic: _isArabic,
                  accent: accent,
                ),
                const SizedBox(height: 18),
                _sectionCard(
                  accent: accent,
                  title: _t('Trip duration', 'مدة الرحلة'),
                  child: _chipGroup(
                    accent,
                    {
                      'short': _t('Short (2-3h)', 'قصيرة (2-3 س)'),
                      'half_day': _t('Half day', 'نصف يوم'),
                      'full_day': _t('Full day', 'يوم كامل'),
                    },
                    _duration,
                    (v) => setState(() => _duration = v),
                  ),
                ),
                const SizedBox(height: 14),
                _sectionCard(
                  accent: accent,
                  title: _t('Budget', 'الميزانية'),
                  child: _chipGroup(
                    accent,
                    {
                      'low': _t('Low', 'منخفضة'),
                      'medium': _t('Medium', 'متوسطة'),
                      'high': _t('High', 'مرتفعة'),
                      'flexible': _t('Flexible', 'مرنة'),
                    },
                    _budget,
                    (v) => setState(() => _budget = v),
                  ),
                ),
                const SizedBox(height: 14),
                _sectionCard(
                  accent: accent,
                  title: _t('Trip type', 'نوع الرحلة'),
                  child: _chipGroup(
                    accent,
                    {
                      'balanced': _t('Balanced', 'متوازن'),
                      'heritage': _t('Heritage', 'تراث'),
                      'scenic': _t('Scenic', 'سياحي'),
                      'cultural': _t('Cultural', 'ثقافي'),
                      'family': _t('Family', 'عائلي'),
                      'educational': _t('Educational', 'تعليمي'),
                      'adventure': _t('Adventure', 'مغامرة'),
                      'quick': _t('Quick', 'سريع'),
                    },
                    _tripType,
                    (v) => setState(() => _tripType = v),
                  ),
                ),
                const SizedBox(height: 14),
                _sectionCard(
                  accent: accent,
                  title: _t('Pace', 'الإيقاع'),
                  child: _chipGroup(
                    accent,
                    {
                      'relaxed': _t('Relaxed', 'هادئ'),
                      'easy': _t('Easy', 'مريح'),
                      'moderate': _t('Moderate', 'متوسط'),
                      'intensive': _t('Intensive', 'مكثف'),
                    },
                    _pace,
                    (v) => setState(() => _pace = v),
                  ),
                ),
                const SizedBox(height: 14),
                _sectionCard(
                  accent: accent,
                  title: _t('Interests', 'الاهتمامات'),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _interests.map((item) {
                      final slug = item['slug']?.toString() ?? '';
                      final label = _isArabic &&
                              (item['title_ar'] ?? '').toString().isNotEmpty
                          ? item['title_ar'].toString()
                          : item['title_en']?.toString() ?? slug;
                      final selected = _selectedInterests.contains(slug);
                      return _preferenceChip(
                        accent: accent,
                        label: label,
                        selected: selected,
                        onTap: () {
                          setState(() {
                            if (selected) {
                              _selectedInterests.remove(slug);
                            } else {
                              _selectedInterests.add(slug);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            _t('Save & regenerate plan', 'حفظ وإعادة توليد الخطة'),
                          ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _sectionCard({
    required Color accent,
    required String title,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AppSurface.card(context,radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionTitle(title: title, accent: accent),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _chipGroup(
    Color accent,
    Map<String, String> options,
    String selected,
    ValueChanged<String> onChanged,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.entries.map((entry) {
        final isSelected = entry.key == selected;
        return _preferenceChip(
          accent: accent,
          label: entry.value,
          selected: isSelected,
          onTap: () => onChanged(entry.key),
        );
      }).toList(),
    );
  }

  Widget _preferenceChip({
    required Color accent,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return PremiumChip(
      label: label,
      selected: selected,
      accent: accent,
      onTap: onTap,
    );
  }
}
