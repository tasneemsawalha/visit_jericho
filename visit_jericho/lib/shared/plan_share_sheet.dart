import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../core/app_palette.dart';
import 'app_scaffold.dart';
import 'plan_qr_utils.dart';

class PlanShareSheet extends StatelessWidget {
  final String title;
  final List<String> slugs;
  final String? routeId;
  final bool isArabic;

  const PlanShareSheet({
    super.key,
    required this.title,
    required this.slugs,
    this.routeId,
    required this.isArabic,
  });

  String _t(String en, String ar) => isArabic ? ar : en;

  @override
  Widget build(BuildContext context) {
  
   final palette = context.palette;

final qrData = PlanQr.encode(
  slugs: slugs,
  routeId: routeId,
  title: title,
);

final deepLinkParams = <String, String>{
  if (slugs.isNotEmpty) 'slugs': slugs.join(','),
  if (routeId != null && routeId!.trim().isNotEmpty)
    'routeId': routeId!.trim(),
  if (title.trim().isNotEmpty) 'title': title.trim(),
};

final link = Uri(
  scheme: 'http',
  host: '127.0.0.1',
  port: 3000,
  path: '/open-plan',
  queryParameters: deepLinkParams,
).toString();

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 24,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: palette.borderLight,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            _t('Share visit plan', 'مشاركة خطة الزيارة'),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: palette.textSecondary,
                ),
          ),
          const SizedBox(height: 14),
          _infoBox(
            context,
            icon: Icons.info_outline_rounded,
            text: _t(
              'Send this QR or link to a friend. When they open the app and scan it, the same route loads on the trip map.',
              'أرسل الـ QR أو الرابط لصديق. لما يفتح التطبيق ويمسحه، نفس المسار يظهر على خريطة الرحلة.',
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: AppSurface.card(context, radius: 18),
              child: QrImageView(
                data: qrData,
                version: QrVersions.auto,
                size: 180,
                eyeStyle: QrEyeStyle(
                  eyeShape: QrEyeShape.square,
                  color: palette.primary,
                ),
                dataModuleStyle: QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: palette.primary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _stepRow(context, '1', _t('Friend opens Scan QR in the app', 'الصديق يفتح "مسح QR" بالتطبيق')),
          _stepRow(context, '2', _t('Scans this code (or pastes the link)', 'يمسح هذا الرمز (أو يلصق الرابط)')),
          _stepRow(context, '3', _t('Trip map opens with your landmarks', 'تفتح خريطة الرحلة بنفس معالمك')),
          const SizedBox(height: 12),
          SelectableText(
            link,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.textMuted,
                ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: link));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(_t('Plan link copied.', 'تم نسخ رابط الخطة.'))),
                );
              },
              icon: const Icon(Icons.link_rounded),
              label: Text(_t('Copy plan link', 'نسخ رابط الخطة')),
              style: ElevatedButton.styleFrom(
                backgroundColor: palette.primary,
                foregroundColor: palette.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),

          const SizedBox(height: 10),

SizedBox(
  width: double.infinity,
  child: OutlinedButton.icon(
    onPressed: () async {
      final message = _t(
        'Open my Visit Jericho plan:\n$link',
        'افتح خطة Visit Jericho الخاصة بي:\n$link',
      );

      await Share.share(
        message,
        subject: title,
      );
    },
    icon: const Icon(Icons.share_rounded),
    label: Text(
      _t(
        'Share plan',
        'مشاركة الخطة',
      ),
    ),
    style: OutlinedButton.styleFrom(
      foregroundColor: palette.primary,
      padding: const EdgeInsets.symmetric(
        vertical: 14,
      ),
      side: BorderSide(
        color: palette.primary,
      ),
    ),
  ),
),
        ],
      ),
    );
  }

  Widget _infoBox(
    BuildContext context, {
    required IconData icon,
    required String text,
  }) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: AppSurface.accentCard(context, palette.primary, radius: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: palette.primary, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepRow(BuildContext context, String number, String text) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Text(
              number,
              style: TextStyle(
                color: palette.primary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> show(
    BuildContext context, {
    required String title,
    required List<String> slugs,
    String? routeId,
    required bool isArabic,
  }) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => PlanShareSheet(
        title: title,
        slugs: slugs,
        routeId: routeId,
        isArabic: isArabic,
      ),
    );
  }
}
