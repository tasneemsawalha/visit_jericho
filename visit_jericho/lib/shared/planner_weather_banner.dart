import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/app_palette.dart';
import 'app_scaffold.dart';

/// Compact weather strip for Trip Planner (uses plan.weather from API).
class PlannerWeatherBanner extends StatelessWidget {
  final Map<String, dynamic> weather;
  final bool isArabic;
  final Color accent;

  const PlannerWeatherBanner({
    super.key,
    required this.weather,
    required this.isArabic,
    required this.accent,
  });

  String _t(String en, String ar) => isArabic ? ar : en;

  IconData _iconFor(String? icon) {
    switch (icon) {
      case 'sunny':
        return Icons.wb_sunny_rounded;
      case 'partly_cloudy':
        return Icons.wb_cloudy_rounded;
      case 'rain':
        return Icons.grain_rounded;
      case 'storm':
        return Icons.thunderstorm_rounded;
      case 'snow':
        return Icons.ac_unit_rounded;
      case 'fog':
        return Icons.foggy;
      default:
        return Icons.cloud_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final current = weather['current'] is Map
        ? Map<String, dynamic>.from(weather['current'] as Map)
        : <String, dynamic>{};
    final planNote = weather['planNote'] is Map
        ? Map<String, dynamic>.from(weather['planNote'] as Map)
        : <String, dynamic>{};

    final temp = (current['temperature'] as num?)?.round() ?? 0;
    final condition = isArabic
        ? (current['conditionAr'] ?? current['condition'] ?? '').toString()
        : (current['condition'] ?? '').toString();
    final score = (weather['outdoorScore'] as num?)?.round() ??
        (planNote['outdoorScore'] as num?)?.round() ??
        0;
    final note = isArabic
        ? (planNote['ar'] ?? planNote['en'] ?? '').toString()
        : (planNote['en'] ?? '').toString();
    final icon = planNote['icon']?.toString() ?? current['icon']?.toString();

    Color scoreColor;
    if (score >= 75) {
      scoreColor = AppColors.success;
    } else if (score >= 50) {
      scoreColor = AppColors.warning;
    } else {
      scoreColor = AppColors.error;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppSurface.accentCard(context,accent, radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_iconFor(icon), color: accent, size: 22),
              const SizedBox(width: 10),
              Text(
                '$temp°',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  condition,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: scoreColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: scoreColor.withValues(alpha: 0.3)),
                ),
                child: Text(
                  _t('Outdoor $score', 'خارجي $score'),
                  style: TextStyle(
                    color: scoreColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              note,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
