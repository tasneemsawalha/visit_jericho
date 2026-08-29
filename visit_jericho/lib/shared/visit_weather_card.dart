import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/app_palette.dart';
import 'app_scaffold.dart';

class VisitWeatherCard extends StatelessWidget {
  final Map<String, dynamic> weather;
  final bool isArabic;
  final Color accent;

  const VisitWeatherCard({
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
    final insight = weather['travelInsight'] is Map
        ? Map<String, dynamic>.from(weather['travelInsight'] as Map)
        : <String, dynamic>{};
    final forecast = (weather['forecast'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    final temp = (current['temperature'] as num?)?.round() ?? 0;
    final feels = (current['feelsLike'] as num?)?.round();
    final humidity = current['humidity'];
    final wind = (current['windKmh'] as num?)?.round();
    final uv = (current['uvIndex'] as num?)?.round();
    final precip = (current['precipProb'] as num?)?.round();
    final condition = isArabic
        ? (current['conditionAr'] ?? current['condition'] ?? '').toString()
        : (current['condition'] ?? '').toString();
    final score = (weather['outdoorScore'] as num?)?.round() ?? 0;
    final insightText = isArabic
        ? (insight['ar'] ?? insight['en'] ?? '').toString()
        : (insight['en'] ?? '').toString();
    final city = isArabic
        ? (weather['cityAr'] ?? weather['city'] ?? 'Your City').toString()
        : (weather['city'] ?? 'Your City').toString();

    Color scoreColor;
    if (score >= 75) {
      scoreColor = AppColors.success;
    } else if (score >= 50) {
      scoreColor = AppColors.warning;
    } else {
      scoreColor = AppColors.error;
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppSurface.accentCard(context,accent, radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  _iconFor(current['icon']?.toString()),
                  color: accent,
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _t('$city Weather', 'طقس $city'),
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      city,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$temp°',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                  ),
                  Text(
                    condition,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (feels != null)
                _chip(palette, Icons.thermostat_rounded, _t('Feels', 'يشعر'), '$feels°'),
              if (humidity != null)
                _chip(palette, Icons.water_drop_outlined, _t('Humidity', 'رطوبة'), '$humidity%'),
              if (wind != null)
                _chip(palette, Icons.air_rounded, _t('Wind', 'رياح'), '$wind km/h'),
              if (uv != null) _chip(palette, Icons.wb_sunny_outlined, 'UV', '$uv'),
              if (precip != null)
                _chip(palette, Icons.umbrella_rounded, _t('Rain', 'مطر'), '$precip%'),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.surfaceMuted,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.borderLight),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scoreColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$score',
                    style: TextStyle(
                      color: scoreColor,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _t('Outdoor visit score', 'مؤشر الزيارة الخارجية'),
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        insightText,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (forecast.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              _t('3-day outlook', 'توقعات 3 أيام'),
              style: TextStyle(
                color: palette.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: forecast.take(3).map((day) {
                final max = (day['tempMax'] as num?)?.round();
                final min = (day['tempMin'] as num?)?.round();
                final label = isArabic
                    ? (day['conditionAr'] ?? day['condition'] ?? '').toString()
                    : (day['condition'] ?? '').toString();
                final date = (day['date'] ?? '').toString();
                final shortDate = date.length >= 10 ? date.substring(5) : date;
                return Expanded(
                  child: Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: palette.borderLight),
                    ),
                    child: Column(
                      children: [
                        Text(
                          shortDate,
                          style: TextStyle(
                            color: palette.textMuted,
                            fontSize: 10,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Icon(
                          _iconFor(day['icon']?.toString()),
                          color: accent,
                          size: 18,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          max != null && min != null ? '$max° / $min°' : '—',
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textMuted,
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _chip(AppPalette palette, IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.borderLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: palette.textSecondary),
          const SizedBox(width: 6),
          Text(
            '$label $value',
            style: TextStyle(color: palette.textPrimary, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
