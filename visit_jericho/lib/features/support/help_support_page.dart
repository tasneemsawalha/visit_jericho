import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_palette.dart';
import '../auth/auth_locale.dart';

class HelpSupportPage extends ConsumerWidget {
  const HelpSupportPage({super.key});

  // استبدلي هذا البريد ببريد المشروع الحقيقي لاحقًا.
  static const String _supportEmail =
      'support@visitjericho.app';

  String _t(
    bool isArabic,
    String en,
    String ar,
  ) {
    return isArabic ? ar : en;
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
          leading: IconButton(
            tooltip: _t(isArabic, 'Back', 'رجوع'),
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                context.go('/visitor');
              }
            },
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(
            _t(
              isArabic,
              'Help & Support',
              'المساعدة والدعم',
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _introCard(
              context: context,
              isArabic: isArabic,
            ),

            const SizedBox(height: 24),

            _sectionTitle(
              context,
              _t(
                isArabic,
                'QUICK HELP',
                'مساعدة سريعة',
              ),
            ),

            const SizedBox(height: 8),

            _supportCard(
              context: context,
              child: Column(
                children: [
                  _helpTile(
                    context: context,
                    icon: Icons.map_outlined,
                    title: _t(
                      isArabic,
                      'Using Trip Planner',
                      'استخدام مخطط الرحلة',
                    ),
                    description: _t(
                      isArabic,
                      'Choose a route, review the stops, then enable day tracking to follow your timeline and location.',
                      'اختر مسارًا، راجع المحطات، ثم فعّل تتبع اليوم لمتابعة الجدول والموقع.',
                    ),
                  ),

                  Divider(
                    height: 1,
                    color: palette.borderLight,
                  ),

                  _helpTile(
                    context: context,
                    icon: Icons.qr_code_scanner_rounded,
                    title: _t(
                      isArabic,
                      'Scanning a QR code',
                      'مسح رمز QR',
                    ),
                    description: _t(
                      isArabic,
                      'Open Scan QR from the menu, allow camera access, then point the camera at the landmark code.',
                      'افتح مسح QR من القائمة، اسمح باستخدام الكاميرا، ثم وجّه الكاميرا نحو رمز المعلم.',
                    ),
                  ),

                  Divider(
                    height: 1,
                    color: palette.borderLight,
                  ),

                  _helpTile(
                    context: context,
                    icon: Icons.auto_awesome_outlined,
                    title: _t(
                      isArabic,
                      'Using the AI Guide',
                      'استخدام مرشد أريحا الذكي',
                    ),
                    description: _t(
                      isArabic,
                      'Ask about landmarks, activities, or request a trip plan. Use Plan mode to create a route for the map.',
                      'اسأل عن المعالم والأنشطة أو اطلب خطة رحلة. استخدم وضع التخطيط لإنشاء مسار على الخريطة.',
                    ),
                  ),

                  Divider(
                    height: 1,
                    color: palette.borderLight,
                  ),

                  _helpTile(
                    context: context,
                    icon: Icons.settings_outlined,
                    title: _t(
                      isArabic,
                      'Language and appearance',
                      'اللغة والمظهر',
                    ),
                    description: _t(
                      isArabic,
                      'Open Settings to change the app language, switch dark mode, edit your profile, or change your password.',
                      'افتح الإعدادات لتغيير اللغة أو الوضع الداكن أو تعديل الملف الشخصي أو تغيير كلمة المرور.',
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            _sectionTitle(
              context,
              _t(
                isArabic,
                'FREQUENTLY ASKED QUESTIONS',
                'الأسئلة الشائعة',
              ),
            ),

            const SizedBox(height: 8),

            _supportCard(
              context: context,
              child: Column(
                children: [
                  _faqTile(
                    context: context,
                    question: _t(
                      isArabic,
                      'Why does the app need my location?',
                      'لماذا يحتاج التطبيق إلى موقعي؟',
                    ),
                    answer: _t(
                      isArabic,
                      'Location is used to display your position on the map, detect arrival at trip stops, and update the trip timeline.',
                      'يُستخدم الموقع لعرض مكانك على الخريطة، واكتشاف وصولك إلى محطات الرحلة، وتحديث الجدول الزمني.',
                    ),
                  ),

                  Divider(
                    height: 1,
                    color: palette.borderLight,
                  ),

                  _faqTile(
                    context: context,
                    question: _t(
                      isArabic,
                      'Why is the map not showing my position?',
                      'لماذا لا تعرض الخريطة موقعي؟',
                    ),
                    answer: _t(
                      isArabic,
                      'Make sure location services are enabled and that the app has permission to access your location.',
                      'تأكد من تشغيل خدمة الموقع ومنح التطبيق صلاحية الوصول إلى موقعك.',
                    ),
                  ),

                  Divider(
                    height: 1,
                    color: palette.borderLight,
                  ),

                  _faqTile(
                    context: context,
                    question: _t(
                      isArabic,
                      'Why is the QR code not scanning?',
                      'لماذا لا يتم مسح رمز QR؟',
                    ),
                    answer: _t(
                      isArabic,
                      'Clean the camera lens, improve the lighting, keep the code fully visible, and confirm that camera permission is enabled.',
                      'نظّف عدسة الكاميرا، وحسّن الإضاءة، واجعل الرمز ظاهرًا بالكامل، وتأكد من تفعيل صلاحية الكاميرا.',
                    ),
                  ),

                  Divider(
                    height: 1,
                    color: palette.borderLight,
                  ),

                  _faqTile(
                    context: context,
                    question: _t(
                      isArabic,
                      'Why is the AI Guide not replying?',
                      'لماذا لا يرد المرشد الذكي؟',
                    ),
                    answer: _t(
                      isArabic,
                      'Check your internet connection. The AI service and updated trip information may require an active connection.',
                      'تحقق من اتصال الإنترنت، فقد تحتاج خدمة المرشد الذكي ومعلومات الرحلات المحدثة إلى اتصال فعال.',
                    ),
                  ),

                  Divider(
                    height: 1,
                    color: palette.borderLight,
                  ),

                  _faqTile(
                    context: context,
                    question: _t(
                      isArabic,
                      'How do I change my password?',
                      'كيف أغير كلمة المرور؟',
                    ),
                    answer: _t(
                      isArabic,
                      'Open Settings, go to Account, then select Change password.',
                      'افتح الإعدادات، ثم قسم الحساب، واختر تغيير كلمة المرور.',
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            _sectionTitle(
              context,
              _t(
                isArabic,
                'CONTACT SUPPORT',
                'التواصل مع الدعم',
              ),
            ),

            const SizedBox(height: 8),

            _supportCard(
              context: context,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: palette.primary.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius:
                                BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.support_agent_rounded,
                            color: palette.primary,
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
                                  'Need more help?',
                                  'تحتاج إلى مساعدة إضافية؟',
                                ),
                                style: TextStyle(
                                  color:
                                      palette.textPrimary,
                                  fontSize: 15,
                                  fontWeight:
                                      FontWeight.w800,
                                ),
                              ),

                              const SizedBox(height: 4),

                              Text(
                                _t(
                                  isArabic,
                                  'Contact the app support team.',
                                  'تواصل مع فريق دعم التطبيق.',
                                ),
                                style: TextStyle(
                                  color:
                                      palette.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => context.push('/support-chat'),
                        icon: const Icon(Icons.chat_bubble_rounded),
                        label: Text(
                          _t(
                            isArabic,
                            'Chat with support',
                            'تحدث مع الدعم',
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surfaceElevated,
                        borderRadius:
                            BorderRadius.circular(14),
                        border: Border.all(
                          color: palette.borderLight,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.email_outlined,
                            color: palette.primary,
                            size: 20,
                          ),

                          const SizedBox(width: 10),

                          Expanded(
                            child: Text(
                              _supportEmail,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 13,
                                fontWeight:
                                    FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(
                            const ClipboardData(
                              text: _supportEmail,
                            ),
                          );

                          if (!context.mounted) return;

                          ScaffoldMessenger.of(context)
                              .showSnackBar(
                            SnackBar(
                              content: Text(
                                _t(
                                  isArabic,
                                  'Support email copied.',
                                  'تم نسخ بريد الدعم.',
                                ),
                              ),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.copy_rounded,
                        ),
                        label: Text(
                          _t(
                            isArabic,
                            'Copy support email',
                            'نسخ بريد الدعم',
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    Text(
                      _t(
                        isArabic,
                        'When reporting a problem, include a screenshot and describe what you were doing when the issue occurred.',
                        'عند الإبلاغ عن مشكلة، أرفق صورة للشاشة واشرح ماذا كنت تفعل عند حدوث المشكلة.',
                      ),
                      style: TextStyle(
                        color: palette.textMuted,
                        fontSize: 11,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _introCard({
    required BuildContext context,
    required bool isArabic,
  }) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: palette.primary.withValues(alpha: 0.22),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: palette.primary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.help_outline_rounded,
              color: palette.primary,
              size: 28,
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t(
                    isArabic,
                    'How can we help?',
                    'كيف يمكننا مساعدتك؟',
                  ),
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  _t(
                    isArabic,
                    'Find answers and instructions for using the app.',
                    'اعثر على الإجابات والتعليمات الخاصة باستخدام التطبيق.',
                  ),
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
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

  Widget _supportCard({
    required BuildContext context,
    required Widget child,
  }) {
    final palette = context.palette;

    return Material(
      color: palette.surface,
      elevation: 2,
      shadowColor: palette.shadowColor,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: palette.borderLight,
        ),
      ),
      child: child,
    );
  }


  Widget _helpTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String description,
  }) {
    final palette = context.palette;

    return ExpansionTile(
      leading: Icon(
        icon,
        color: palette.primary,
      ),
      iconColor: palette.primary,
      collapsedIconColor: palette.textMuted,
      title: Text(
        title,
        style: TextStyle(
          color: palette.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
      childrenPadding:
          const EdgeInsetsDirectional.fromSTEB(
        58,
        0,
        18,
        16,
      ),
      expandedCrossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Text(
          description,
          style: TextStyle(
            color: palette.textSecondary,
            fontSize: 13,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _faqTile({
    required BuildContext context,
    required String question,
    required String answer,
  }) {
    final palette = context.palette;

    return ExpansionTile(
      leading: Icon(
        Icons.help_center_outlined,
        color: palette.primary,
      ),
      iconColor: palette.primary,
      collapsedIconColor: palette.textMuted,
      title: Text(
        question,
        style: TextStyle(
          color: palette.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
      childrenPadding:
          const EdgeInsetsDirectional.fromSTEB(
        58,
        0,
        18,
        16,
      ),
      expandedCrossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Text(
          answer,
          style: TextStyle(
            color: palette.textSecondary,
            fontSize: 12.5,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}