import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_palette.dart';
import '../../data/student_learning_service.dart';
import '../../shared/app_scaffold.dart';

final ValueNotifier<int> studentLearningRefreshNotifier =
    ValueNotifier<int>(0);


class StudentLearningCard extends StatefulWidget {
  final Color accent;
  final bool isArabic;
  final String Function(String en, String ar) tr;

  const StudentLearningCard({
    super.key,
    required this.accent,
    required this.isArabic,
    required this.tr,
  });

  @override
  State<StudentLearningCard> createState() => _StudentLearningCardState();
}

class _StudentLearningCardState extends State<StudentLearningCard> {
  final _service = StudentLearningService();
  Map<String, dynamic>? _stats;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    studentLearningRefreshNotifier.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    studentLearningRefreshNotifier.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null) {
      if (mounted) {
        setState(() => _loading = false);
      }
      return;
    }
    final resp = await _service.getStats(token);
    if (!mounted) return;
    if (resp.statusCode == 200 && resp.data is Map) {
      final data = Map<String, dynamic>.from(resp.data as Map);
      setState(() {
        _stats = data['stats'] is Map
            ? Map<String, dynamic>.from(data['stats'] as Map)
            : null;
        _loading = false;
      });
    } else {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (_loading) {
      return const SizedBox(
        height: 100,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    final points = _stats?['totalPoints'] ?? 0;
    final rank = _stats?['rank'] ?? '-';
    final badges = (_stats?['badges'] as List? ?? const []).length;
    final correct = _stats?['correctAttempts'] ?? 0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: widget.accent.withValues(alpha: 0.22)),
        boxShadow: AppSurface.softShadow(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.school_rounded, color: widget.accent),
              const SizedBox(width: 8),
              Text(
                widget.tr('Learning progress', 'تقدّمك التعليمي'),
                style: TextStyle(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _miniStat(
                palette,
                widget.tr('Points', 'النقاط'),
                '$points',
                Icons.stars_rounded,
              ),
              const SizedBox(width: 10),
              _miniStat(
                palette,
                widget.tr('Rank', 'الترتيب'),
                '#$rank',
                Icons.leaderboard_rounded,
              ),
              const SizedBox(width: 10),
              _miniStat(
                palette,
                widget.tr('Correct', 'صحيحة'),
                '$correct',
                Icons.check_circle_outline_rounded,
              ),
              const SizedBox(width: 10),
              _miniStat(
                palette,
                widget.tr('Badges', 'شارات'),
                '$badges',
                Icons.military_tech_rounded,
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => context.push('/student/leaderboard'),
              icon: Icon(Icons.emoji_events_outlined, color: widget.accent),
              label: Text(widget.tr('View leaderboard', 'عرض الترتيب')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniStat(
    AppPalette palette,
    String label,
    String value,
    IconData icon,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: widget.accent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, size: 18, color: widget.accent),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                color: palette.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            Text(
              label,
              style: TextStyle(color: palette.textMuted, fontSize: 10),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
