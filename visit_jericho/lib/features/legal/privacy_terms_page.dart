import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_palette.dart';
import '../auth/auth_locale.dart';

class PrivacyTermsPage extends ConsumerWidget {
  const PrivacyTermsPage({super.key});

  static const String _supportEmail =
      'visitjericho.support@gmail.com';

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
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: palette.background,
          appBar: AppBar(
            title: Text(
              _t(
                isArabic,
                'Privacy & Terms',
                'الخصوصية والشروط',
              ),
            ),
            bottom: TabBar(
              labelColor: palette.primary,
              unselectedLabelColor: palette.textMuted,
              indicatorColor: palette.primary,
              indicatorWeight: 3,
              tabs: [
                Tab(
                  icon: const Icon(
                    Icons.privacy_tip_outlined,
                  ),
                  text: _t(
                    isArabic,
                    'Privacy',
                    'الخصوصية',
                  ),
                ),
                Tab(
                  icon: const Icon(
                    Icons.gavel_outlined,
                  ),
                  text: _t(
                    isArabic,
                    'Terms',
                    'الشروط',
                  ),
                ),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              _privacyTab(
                context: context,
                isArabic: isArabic,
              ),
              _termsTab(
                context: context,
                isArabic: isArabic,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _privacyTab({
    required BuildContext context,
    required bool isArabic,
  }) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _introCard(
          context: context,
          icon: Icons.shield_outlined,
          title: _t(
            isArabic,
            'Your privacy matters',
            'خصوصيتك مهمة لنا',
          ),
          description: _t(
  isArabic,
  'These terms explain how to use the app services safely and responsibly while enjoying your travel experience.',
  'توضح هذه الشروط كيفية استخدام خدمات التطبيق بأمان ومسؤولية أثناء الاستمتاع بتجربة رحلتك.',
),
        ),

        const SizedBox(height: 20),

        _legalSection(
          context: context,
          icon: Icons.person_outline_rounded,
          title: _t(
            isArabic,
            'Account information',
            'معلومات الحساب',
          ),
          body: _t(
            isArabic,
            'When you create or update an account, the app may process information such as your name, email address, account role, and profile details. This information is used to provide account features and personalize the app experience.',
            'عند إنشاء الحساب أو تحديثه، قد يعالج التطبيق معلومات مثل الاسم والبريد الإلكتروني ونوع الحساب وتفاصيل الملف الشخصي. تُستخدم هذه المعلومات لتوفير ميزات الحساب وتخصيص تجربة التطبيق.',
          ),
        ),

        _legalSection(
          context: context,
          icon: Icons.location_on_outlined,
          title: _t(
            isArabic,
            'Location information',
            'معلومات الموقع',
          ),
          body: _t(
            isArabic,
            'Location access may be used to show your position on the map, follow trip progress, calculate arrival at stops, and provide location-based guidance. Location features require your device permission.',
            'قد يُستخدم الوصول إلى الموقع لعرض مكانك على الخريطة، ومتابعة تقدم الرحلة، وحساب الوصول إلى المحطات، وتقديم إرشادات تعتمد على الموقع. تحتاج هذه الميزات إلى موافقتك على صلاحية الموقع.',
          ),
        ),

        _legalSection(
          context: context,
          icon: Icons.qr_code_scanner_rounded,
          title: _t(
            isArabic,
            'Camera access',
            'الوصول إلى الكاميرا',
          ),
          body: _t(
            isArabic,
            'The camera is used when you choose to scan a QR code for a landmark or service. The app does not need continuous camera access.',
            'تُستخدم الكاميرا عندما تختار مسح رمز QR خاص بمعلم أو خدمة. لا يحتاج التطبيق إلى استخدام الكاميرا بشكل مستمر.',
          ),
        ),

        _legalSection(
          context: context,
          icon: Icons.auto_awesome_outlined,
          title: _t(
            isArabic,
            'AI Guide messages',
            'رسائل المرشد الذكي',
          ),
          body: _t(
            isArabic,
            'Messages sent to the AI Guide may be processed by the application server or an AI service provider to generate replies and trip suggestions. Avoid entering passwords or sensitive personal information in chat messages.',
            'قد تتم معالجة الرسائل المرسلة إلى المرشد الذكي بواسطة خادم التطبيق أو مزود خدمة ذكاء اصطناعي لإنشاء الردود واقتراحات الرحلات. تجنب كتابة كلمات المرور أو المعلومات الشخصية الحساسة داخل المحادثة.',
          ),
        ),

        _legalSection(
          context: context,
          icon: Icons.bookmark_outline_rounded,
          title: _t(
            isArabic,
            'Saved preferences',
            'التفضيلات المحفوظة',
          ),
          body: _t(
            isArabic,
            'Some preferences, including language, appearance, favorites, and local app settings, may be stored on your device or associated with your account.',
            'قد يتم حفظ بعض التفضيلات مثل اللغة والمظهر والمفضلة وإعدادات التطبيق محليًا على جهازك أو ربطها بحسابك.',
          ),
        ),

      _legalSection(
  context: context,
  icon: Icons.security_rounded,
  title: _t(
    isArabic,
    'Data security',
    'أمان البيانات',
  ),
  body: _t(
    isArabic,
    'We use appropriate security measures to protect your account and application data. You can also help protect your account by keeping your password private and using a secure device.',
    'نستخدم إجراءات أمان مناسبة لحماية حسابك وبيانات التطبيق. ويمكنك أيضًا المساعدة في حماية حسابك من خلال الحفاظ على سرية كلمة المرور واستخدام جهاز آمن.',
  ),
),

        _legalSection(
          context: context,
          icon: Icons.share_outlined,
          title: _t(
            isArabic,
            'Third-party services',
            'خدمات الجهات الخارجية',
          ),
          body: _t(
            isArabic,
            'The app may rely on external services for maps, authentication, media, analytics, or AI features. These services may process limited information needed to provide their functionality.',
            'قد يعتمد التطبيق على خدمات خارجية للخرائط أو تسجيل الدخول أو الوسائط أو التحليلات أو ميزات الذكاء الاصطناعي. وقد تعالج هذه الخدمات معلومات محدودة ضرورية لتقديم وظائفها.',
          ),
        ),

        _contactCard(
          context: context,
          isArabic: isArabic,
        ),

        const SizedBox(height: 24),
      ],
    );
  }

  Widget _termsTab({
    required BuildContext context,
    required bool isArabic,
  }) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _introCard(
          context: context,
          icon: Icons.description_outlined,
          title: _t(
            isArabic,
            'Terms of using the app',
            'شروط استخدام التطبيق',
          ),
          description: _t(
            isArabic,
            'By using the application, you agree to use its services responsibly and lawfully.',
            'باستخدام التطبيق، فإنك توافق على استعمال خدماته بطريقة مسؤولة وقانونية.',
          ),
        ),

        const SizedBox(height: 20),

        _legalSection(
          context: context,
          icon: Icons.travel_explore_rounded,
          title: _t(
            isArabic,
            'Purpose of the application',
            'هدف التطبيق',
          ),
          body: _t(
            isArabic,
            'The app provides tourism information, trip planning tools, maps, saved content, and digital guidance for exploring the selected destination.',
            'يوفر التطبيق معلومات سياحية وأدوات لتخطيط الرحلات وخرائط ومحتوى محفوظًا وإرشادًا رقميًا لاستكشاف الوجهة المختارة.',
          ),
        ),

        _legalSection(
          context: context,
          icon: Icons.manage_accounts_outlined,
          title: _t(
            isArabic,
            'Account responsibility',
            'مسؤولية الحساب',
          ),
          body: _t(
            isArabic,
            'You are responsible for keeping your login details secure and for activity performed through your account. Do not share your password with others.',
            'أنت مسؤول عن الحفاظ على أمان بيانات تسجيل الدخول وعن النشاط الذي يتم من خلال حسابك. لا تشارك كلمة المرور مع الآخرين.',
          ),
        ),

      _legalSection(
  context: context,
  icon: Icons.verified_outlined,
  title: _t(
    isArabic,
    'Accurate and updated information',
    'معلومات دقيقة ومحدثة',
  ),
  body: _t(
    isArabic,
    'We work to provide accurate and up-to-date information about landmarks, routes, opening hours, prices, weather, and available services. Some details may occasionally change, so important visit information can be confirmed with the official location or service provider.',
    'نعمل على توفير معلومات دقيقة ومحدثة عن المعالم والمسارات وأوقات العمل والأسعار والطقس والخدمات المتوفرة. وقد تتغير بعض التفاصيل أحيانًا، لذلك يمكن التأكد من معلومات الزيارة المهمة من الجهة الرسمية أو مزود الخدمة.',
  ),
),

        _legalSection(
          context: context,
          icon: Icons.route_outlined,
          title: _t(
            isArabic,
            'Maps and trip guidance',
            'الخرائط وإرشادات الرحلة',
          ),
          body: _t(
            isArabic,
            'Routes, travel times, distance estimates, and arrival predictions are approximate. Always consider road conditions, official signs, weather, and personal safety.',
            'المسارات وأوقات التنقل والمسافات وتوقعات الوصول تقديرية. يجب دائمًا مراعاة حالة الطرق والإشارات الرسمية والطقس والسلامة الشخصية.',
          ),
        ),

       _legalSection(
  context: context,
  icon: Icons.auto_awesome_rounded,
  title: _t(
    isArabic,
    'AI Guide suggestions',
    'اقتراحات المرشد الذكي',
  ),
  body: _t(
    isArabic,
    'The AI Guide provides helpful answers and trip suggestions based on the available information and your preferences. Important details such as opening hours, prices, and official instructions should be confirmed before making travel decisions.',
    'يقدم المرشد الذكي إجابات واقتراحات مفيدة للرحلات اعتمادًا على المعلومات المتوفرة وتفضيلاتك. ويُفضل التأكد من التفاصيل المهمة مثل أوقات العمل والأسعار والتعليمات الرسمية قبل اتخاذ قرارات الرحلة.',
  ),
),
        _legalSection(
          context: context,
          icon: Icons.emergency_outlined,
          title: _t(
            isArabic,
            'Emergency situations',
            'حالات الطوارئ',
          ),
          body: _t(
            isArabic,
            'The app is not a replacement for police, ambulance, civil defense, medical care, or other official emergency services. Contact the appropriate local authority during an emergency.',
            'لا يُعد التطبيق بديلًا عن الشرطة أو الإسعاف أو الدفاع المدني أو الرعاية الطبية أو خدمات الطوارئ الرسمية. تواصل مع الجهة المحلية المختصة عند حدوث حالة طارئة.',
          ),
        ),

        _legalSection(
          context: context,
          icon: Icons.block_outlined,
          title: _t(
            isArabic,
            'Prohibited use',
            'الاستخدام المحظور',
          ),
          body: _t(
            isArabic,
            'You must not misuse the application, attempt unauthorized access, interfere with its services, submit harmful content, or use it for unlawful activities.',
            'يُمنع إساءة استخدام التطبيق أو محاولة الوصول غير المصرح به أو تعطيل خدماته أو إرسال محتوى ضار أو استخدامه في أنشطة مخالفة للقانون.',
          ),
        ),

        _legalSection(
  context: context,
  icon: Icons.update_rounded,
  title: _t(
    isArabic,
    'Application updates',
    'تحديثات التطبيق',
  ),
  body: _t(
    isArabic,
    'The app may receive updates to improve its features, tourism information, performance, security, and overall user experience. This page may also be updated when new services are added.',
    'قد يحصل التطبيق على تحديثات لتحسين الميزات والمعلومات السياحية والأداء والأمان وتجربة المستخدم بشكل عام. وقد يتم أيضًا تحديث هذه الصفحة عند إضافة خدمات جديدة.',
  ),
),

        _contactCard(
          context: context,
          isArabic: isArabic,
        ),

        const SizedBox(height: 24),
      ],
    );
  }

  Widget _introCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String description,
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: palette.primary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              icon,
              color: palette.primary,
              size: 27,
            ),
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
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 13,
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

  Widget _legalSection({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String body,
  }) {
    final palette = context.palette;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: palette.borderLight,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: palette.primary,
            size: 23,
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
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  body,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12.5,
                    height: 1.55,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _contactCard({
    required BuildContext context,
    required bool isArabic,
  }) {
    final palette = context.palette;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: palette.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.email_outlined,
            color: palette.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t(
                    isArabic,
                    'Privacy or terms questions',
                    'أسئلة الخصوصية أو الشروط',
                  ),
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                SelectableText(
                  _supportEmail,
                  style: TextStyle(
                    color: palette.primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}