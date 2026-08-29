import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_palette.dart';
import '../../shared/essential_service_map_provider.dart';
import '../../shared/role_shell_tab_provider.dart';
import '../auth/auth_locale.dart';

class EmergencyServicesPage extends ConsumerWidget {
  const EmergencyServicesPage({super.key});

  String _t(
    bool isArabic,
    String en,
    String ar,
  ) {
    return isArabic ? ar : en;
  }

  void _openServiceInsidePlanner({
    required BuildContext context,
    required WidgetRef ref,
    required String serviceType,
  }) {
    ref
        .read(
          essentialServiceMapRequestProvider.notifier,
        )
        .state = EssentialServiceMapRequest(
      serviceType: serviceType,
      nonce: DateTime.now().microsecondsSinceEpoch,
    );

    // الانتقال إلى تبويب Map داخل التطبيق.
    ref.read(roleShellTabProvider.notifier).state = 2;

    // إغلاق صفحة خدمات الطوارئ والرجوع إلى التطبيق.
    Navigator.of(context).pop();
  }

  Future<void> _callNumber({
    required BuildContext context,
    required String number,
    required bool isArabic,
  }) async {
    final uri = Uri(
      scheme: 'tel',
      path: number,
    );

    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!opened && context.mounted) {
        _showMessage(
          context,
          _t(
            isArabic,
            'Could not open the phone app.',
            'تعذّر فتح تطبيق الاتصال.',
          ),
        );
      }
    } catch (_) {
      if (!context.mounted) return;

      _showMessage(
        context,
        _t(
          isArabic,
          'Calling is not available on this device.',
          'الاتصال غير متاح على هذا الجهاز.',
        ),
      );
    }
  }

  Future<void> _copyNumber({
    required BuildContext context,
    required String number,
    required bool isArabic,
  }) async {
    await Clipboard.setData(
      ClipboardData(text: number),
    );

    if (!context.mounted) return;

    _showMessage(
      context,
      _t(
        isArabic,
        'Emergency number copied.',
        'تم نسخ رقم الطوارئ.',
      ),
    );
  }

  void _showMessage(
    BuildContext context,
    String message,
  ) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
  }

  @override
  Widget build(
    BuildContext context,
    WidgetRef ref,
  ) {
    final isArabic =
        ref.watch(authLanguageProvider) ==
            AuthLanguage.ar;

    final palette = context.palette;

    return Directionality(
      textDirection:
          isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(
          title: Text(
            _t(
              isArabic,
              'Emergency Services',
              'خدمات الطوارئ',
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _warningCard(
              context: context,
              isArabic: isArabic,
            ),

            const SizedBox(height: 24),

            _sectionTitle(
              context,
              _t(
                isArabic,
                'EMERGENCY CONTACTS',
                'أرقام الطوارئ',
              ),
            ),

            const SizedBox(height: 8),

            _emergencyCard(
              context: context,
              isArabic: isArabic,
              icon: Icons.local_police_outlined,
              title: _t(
                isArabic,
                'Police',
                'الشرطة',
              ),
              description: _t(
                isArabic,
                'For immediate police assistance and safety incidents.',
                'للحصول على مساعدة الشرطة في الحوادث والمخاطر الأمنية.',
              ),
              number: '100',
              accent: const Color(0xFF2563EB),
            ),

            const SizedBox(height: 12),

            _emergencyCard(
              context: context,
              isArabic: isArabic,
              icon: Icons.emergency_outlined,
              title: _t(
                isArabic,
                'Ambulance – Red Crescent',
                'الإسعاف – الهلال الأحمر',
              ),
              description: _t(
                isArabic,
                'For urgent medical assistance and ambulance services.',
                'للحالات الطبية العاجلة وطلب سيارة إسعاف.',
              ),
              number: '101',
              accent: const Color(0xFFDC2626),
            ),

            const SizedBox(height: 12),

            _emergencyCard(
              context: context,
              isArabic: isArabic,
              icon: Icons.fire_truck_outlined,
              title: _t(
                isArabic,
                'Civil Defense',
                'الدفاع المدني',
              ),
              description: _t(
                isArabic,
                'For fires, rescue operations, and public safety emergencies.',
                'للحرائق وعمليات الإنقاذ وحالات السلامة العامة.',
              ),
              number: '102',
              accent: const Color(0xFFF97316),
            ),

            const SizedBox(height: 24),

            _sectionTitle(
              context,
              _t(
                isArabic,
                'NEARBY ESSENTIAL SERVICES',
                'الخدمات الأساسية القريبة',
              ),
            ),

            const SizedBox(height: 8),

            _servicesCard(
              context: context,
              children: [
                _mapServiceTile(
                  context: context,
                  icon: Icons.local_hospital_outlined,
                  title: _t(
                    isArabic,
                    'Nearby hospitals',
                    'المستشفيات القريبة',
                  ),
                  subtitle: _t(
                    isArabic,
                    'Show hospitals and medical centers on the trip map.',
                    'عرض المستشفيات والمراكز الطبية على خريطة الرحلة.',
                  ),
                  onTap: () {
                    _openServiceInsidePlanner(
                      context: context,
                      ref: ref,
                      serviceType: 'hospital',
                    );
                  },
                ),

                Divider(
                  height: 1,
                  color: palette.borderLight,
                ),

                _mapServiceTile(
                  context: context,
                  icon: Icons.local_pharmacy_outlined,
                  title: _t(
                    isArabic,
                    'Nearby pharmacies',
                    'الصيدليات القريبة',
                  ),
                  subtitle: _t(
                    isArabic,
                    'Show pharmacies on the trip map.',
                    'عرض الصيدليات على خريطة الرحلة.',
                  ),
                  onTap: () {
                    _openServiceInsidePlanner(
                      context: context,
                      ref: ref,
                      serviceType: 'pharmacy',
                    );
                  },
                ),

                Divider(
                  height: 1,
                  color: palette.borderLight,
                ),

                _mapServiceTile(
                  context: context,
                  icon: Icons.local_police_outlined,
                  title: _t(
                    isArabic,
                    'Nearby police stations',
                    'مراكز الشرطة القريبة',
                  ),
                  subtitle: _t(
                    isArabic,
                    'Show police stations on the trip map.',
                    'عرض مراكز الشرطة على خريطة الرحلة.',
                  ),
                  onTap: () {
                    _openServiceInsidePlanner(
                      context: context,
                      ref: ref,
                      serviceType: 'police',
                    );
                  },
                ),
              ],
            ),

            const SizedBox(height: 20),

            _informationCard(
              context: context,
              isArabic: isArabic,
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _warningCard({
    required BuildContext context,
    required bool isArabic,
  }) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(
          0xFFDC2626,
        ).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(
            0xFFDC2626,
          ).withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(
                0xFFDC2626,
              ).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.emergency_rounded,
              color: Color(0xFFDC2626),
              size: 26,
            ),
          ),

          const SizedBox(width: 13),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  _t(
                    isArabic,
                    'Need immediate help?',
                    'تحتاج إلى مساعدة فورية؟',
                  ),
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  _t(
                    isArabic,
                    'Choose the appropriate official service below and call directly.',
                    'اختر خدمة الطوارئ الرسمية المناسبة أدناه واتصل بها مباشرة.',
                  ),
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emergencyCard({
    required BuildContext context,
    required bool isArabic,
    required IconData icon,
    required String title,
    required String description,
    required String number,
    required Color accent,
  }) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: accent.withValues(alpha: 0.30),
        ),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius:
                      BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  color: accent,
                  size: 25,
                ),
              ),

              const SizedBox(width: 13),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      description,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              SelectableText(
                number,
                style: TextStyle(
                  color: accent,
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    _copyNumber(
                      context: context,
                      number: number,
                      isArabic: isArabic,
                    );
                  },
                  icon: const Icon(
                    Icons.copy_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _t(
                      isArabic,
                      'Copy',
                      'نسخ',
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    _callNumber(
                      context: context,
                      number: number,
                      isArabic: isArabic,
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(
                    Icons.call_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _t(
                      isArabic,
                      'Call',
                      'اتصال',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _servicesCard({
    required BuildContext context,
    required List<Widget> children,
  }) {
    final palette = context.palette;

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: palette.borderLight,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Column(
          children: children,
        ),
      ),
    );
  }

  Widget _mapServiceTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final palette = context.palette;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 6,
      ),
      leading: Container(
        width: 43,
        height: 43,
        decoration: BoxDecoration(
          color: palette.primary.withValues(
            alpha: 0.11,
          ),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(
          icon,
          color: palette.primary,
          size: 22,
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: palette.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          color: palette.textSecondary,
          fontSize: 11.5,
        ),
      ),
      trailing: Icon(
        Icons.map_rounded,
        color: palette.primary,
        size: 21,
      ),
      onTap: onTap,
    );
  }

  Widget _informationCard({
    required BuildContext context,
    required bool isArabic,
  }) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: palette.borderLight,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: palette.primary,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Text(
              _t(
                isArabic,
                'Emergency numbers are for urgent situations. Nearby services open directly on the Trip Planner map inside the app.',
                'أرقام الطوارئ مخصصة للحالات العاجلة. يتم عرض الخدمات القريبة مباشرة على خريطة مخطط الرحلة داخل التطبيق.',
              ),
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(
    BuildContext context,
    String title,
  ) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsetsDirectional.only(
        start: 4,
      ),
      child: Text(
        title,
        style: TextStyle(
          color: palette.textMuted,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}