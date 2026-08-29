import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_colors.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/navigation_helpers.dart';
import '../auth/auth_locale.dart';

class FamilyDayPlannerPage extends ConsumerStatefulWidget {
  const FamilyDayPlannerPage({super.key});

  @override
  ConsumerState<FamilyDayPlannerPage> createState() =>
      _FamilyDayPlannerPageState();
}

class _FamilyDayPlannerPageState
    extends ConsumerState<FamilyDayPlannerPage> {
  int _adults = 2;
  int _children = 2;
  int _youngestAge = 6;
  bool _hasStroller = false;
  bool _restBreaks = true;
  String _walkingTolerance = 'easy';
  String _kidsInterest = 'mixed';

  bool get _isArabic =>
      ref.watch(authLanguageProvider) == AuthLanguage.ar;

  String _t(String en, String ar) => _isArabic ? ar : en;

  Color get _accent => AppColors.familyAccent;

  void _openFamilyPlan() {
    final pace = switch (_walkingTolerance) {
      'low' => 'relaxed',
      'moderate' => 'moderate',
      _ => 'easy',
    };

    final query = <String, String>{
      'familyMode': 'true',
      'adults': '$_adults',
      'children': '$_children',
      'youngestAge': _children > 0 ? '$_youngestAge' : '18',
      'stroller': '$_hasStroller',
      'walkingTolerance': _walkingTolerance,
      'restBreaks': '$_restBreaks',
      'kidsInterest': _kidsInterest,
      'tripType': 'family',
      'pace': pace,
      'title': _t('Family Day', 'اليوم العائلي'),
    };

    context.go(
      Uri(
        path: '/planner',
        queryParameters: query,
      ).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      showHeroGradient: true,
      appBar: AppBar(
        title: Text(
          _t('Family Day Planner', 'مخطط اليوم العائلي'),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => safeBack(
            context,
            fallbackRoute: '/family',
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 30),
        children: [
          _introCard(),
          const SizedBox(height: 16),
          _counterCard(
            icon: Icons.people_alt_rounded,
            title: _t('Adults', 'عدد البالغين'),
            subtitle: _t(
              'How many adults are joining the trip?',
              'كم عدد البالغين المشاركين في الرحلة؟',
            ),
            value: _adults,
            min: 1,
            max: 8,
            onChanged: (value) => setState(() => _adults = value),
          ),
          const SizedBox(height: 12),
          _counterCard(
            icon: Icons.child_care_rounded,
            title: _t('Children', 'عدد الأطفال'),
            subtitle: _t(
              'The route will adapt to the number of children.',
              'سيتم تكييف المسار حسب عدد الأطفال.',
            ),
            value: _children,
            min: 0,
            max: 8,
            onChanged: (value) {
              setState(() {
                _children = value;
                if (_children == 0) {
                  _hasStroller = false;
                }
              });
            },
          ),
          if (_children > 0) ...[
            const SizedBox(height: 12),
            _sliderCard(
              icon: Icons.cake_rounded,
              title: _t(
                'Youngest child age',
                'عمر أصغر طفل',
              ),
              valueText: _t(
                '$_youngestAge years',
                '$_youngestAge سنوات',
              ),
              min: 0,
              max: 17,
              value: _youngestAge.toDouble(),
              onChanged: (value) => setState(
                () => _youngestAge = value.round(),
              ),
            ),
          ],
          const SizedBox(height: 12),
          _choiceCard(
            icon: Icons.directions_walk_rounded,
            title: _t(
              'Walking comfort',
              'مستوى المشي المناسب',
            ),
            subtitle: _t(
              'We use landmark effort and visit duration to prioritize easier stops.',
              'نستخدم مستوى جهد المعلم ومدة الزيارة لاختيار محطات أكثر راحة.',
            ),
            options: {
              'low': _t('Very easy', 'سهل جداً'),
              'easy': _t('Easy', 'مريح'),
              'moderate': _t('Moderate', 'متوسط'),
            },
            value: _walkingTolerance,
            onChanged: (value) =>
                setState(() => _walkingTolerance = value),
          ),
          const SizedBox(height: 12),
          _choiceCard(
            icon: Icons.toys_rounded,
            title: _t(
              'Kids interests',
              'اهتمامات الأطفال',
            ),
            subtitle: _t(
              'This changes which family-friendly landmarks receive priority.',
              'يؤثر هذا على أولوية المعالم المناسبة للعائلة.',
            ),
            options: {
              'mixed': _t('Mixed', 'متنوعة'),
              'nature': _t('Nature', 'طبيعة'),
              'history': _t('History', 'تاريخ'),
              'fun': _t('Fun & light', 'مرح وخفيف'),
            },
            value: _kidsInterest,
            onChanged: (value) =>
                setState(() => _kidsInterest = value),
          ),
          if (_children > 0) ...[
            const SizedBox(height: 12),
            _switchCard(
              icon: Icons.child_friendly_rounded,
              title: _t(
                'We have a stroller',
                'معنا عربة أطفال',
              ),
              subtitle: _t(
                'The planner will strongly prefer low-effort and shorter stops.',
                'سيعطي المخطط أولوية كبيرة للمحطات القصيرة والأقل جهداً.',
              ),
              value: _hasStroller,
              onChanged: (value) =>
                  setState(() => _hasStroller = value),
            ),
          ],
          const SizedBox(height: 12),
          _switchCard(
            icon: Icons.free_breakfast_rounded,
            title: _t(
              'Add comfortable breaks',
              'إضافة استراحات مريحة',
            ),
            subtitle: _t(
              'Prefer shorter stops so the family has more time to rest between visits.',
              'تفضيل محطات أقصر لترك وقت أكبر للاستراحة بين الزيارات.',
            ),
            value: _restBreaks,
            onChanged: (value) =>
                setState(() => _restBreaks = value),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _openFamilyPlan,
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  vertical: 17,
                  horizontal: 18,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              icon: const Icon(Icons.auto_awesome_rounded),
              label: Text(
                _t(
                  'Build My Family Day',
                  'أنشئ اليوم العائلي',
                ),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _t(
              'The plan uses the landmark effort, duration, crowd level, family route tags, budget, and your family profile. Stroller preference is used to favor easier stops; it is not a guarantee of physical accessibility.',
              'تستخدم الخطة مستوى جهد المعلم ومدة الزيارة والازدحام وتصنيف المسار العائلي والميزانية وبيانات عائلتك. تفضيل عربة الأطفال يساعد على اختيار محطات أسهل، لكنه لا يُعد ضماناً لإمكانية الوصول.',
            ),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.grey.shade600,
                  height: 1.4,
                ),
          ),
        ],
      ),
    );
  }

  Widget _introCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _accent.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: _accent.withValues(alpha: 0.22),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.family_restroom_rounded,
              color: _accent,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t(
                    'A plan made for your family',
                    'خطة مصممة لعائلتك',
                  ),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _t(
                    'Tell us who is coming. The planner will favor family-friendly, lower-effort stops and adapt the pace to the youngest travelers.',
                    'أخبرنا من سيشارك في الرحلة. سيعطي المخطط أولوية للمحطات المناسبة للعائلة والأقل جهداً ويكيّف الوتيرة مع أصغر المسافرين.',
                  ),
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _baseCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: Colors.black.withValues(alpha: 0.07),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: _accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 11.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }

  Widget _counterCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
  }) {
    return _baseCard(
      icon: icon,
      title: title,
      subtitle: subtitle,
      child: Row(
        children: [
          IconButton.filledTonal(
            onPressed:
                value > min ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove_rounded),
          ),
          Expanded(
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          IconButton.filled(
            onPressed:
                value < max ? () => onChanged(value + 1) : null,
            style: IconButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
    );
  }

  Widget _sliderCard({
    required IconData icon,
    required String title,
    required String valueText,
    required double min,
    required double max,
    required double value,
    required ValueChanged<double> onChanged,
  }) {
    return _baseCard(
      icon: icon,
      title: title,
      subtitle: valueText,
      child: Slider(
        value: value.clamp(min, max),
        min: min,
        max: max,
        divisions: (max - min).round(),
        activeColor: _accent,
        label: value.round().toString(),
        onChanged: onChanged,
      ),
    );
  }

  Widget _choiceCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Map<String, String> options,
    required String value,
    required ValueChanged<String> onChanged,
  }) {
    return _baseCard(
      icon: icon,
      title: title,
      subtitle: subtitle,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: options.entries.map((entry) {
          final selected = entry.key == value;
          return ChoiceChip(
            label: Text(entry.value),
            selected: selected,
            selectedColor: _accent.withValues(alpha: 0.15),
            side: BorderSide(
              color: selected
                  ? _accent
                  : Colors.black.withValues(alpha: 0.08),
            ),
            labelStyle: TextStyle(
              color: selected ? _accent : null,
              fontWeight:
                  selected ? FontWeight.w800 : FontWeight.w600,
            ),
            onSelected: (_) => onChanged(entry.key),
          );
        }).toList(),
      ),
    );
  }

  Widget _switchCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return _baseCard(
      icon: icon,
      title: title,
      subtitle: subtitle,
      child: SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(
          value
              ? _t('Enabled', 'مفعّل')
              : _t('Not needed', 'غير مطلوب'),
          style: const TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
        value: value,
        activeColor: _accent,
        onChanged: onChanged,
      ),
    );
  }
}
