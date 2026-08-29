import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../auth/auth_locale.dart';

class AboutAppPage extends ConsumerStatefulWidget {
  const AboutAppPage({super.key});

  @override
  ConsumerState<AboutAppPage> createState() => _AboutAppPageState();
}

class _AboutAppPageState extends ConsumerState<AboutAppPage>
    with TickerProviderStateMixin {
  late AnimationController _bgController;
  late AnimationController _entranceController;

  @override
  void initState() {
    super.initState();

    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..forward();
  }

  @override
  void dispose() {
    _bgController.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  Future<void> _openGithub() async {
    final uri =
        Uri.parse('https://github.com/tasneemsawalha/visit_jericho.git');

    await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
  }

  Future<void> _openEmail(String email) async {
    final uri = Uri(
      scheme: 'mailto',
      path: email,
    );

    await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isArabic =
        ref.watch(authLanguageProvider) == AuthLanguage.ar;

    String t(String en, String ar) => isArabic ? ar : en;

    return Directionality(
      textDirection:
          isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFFFFF7ED),
        body: Stack(
          children: [
            // Background
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFFFF7ED),
                      Color(0xFFFDF2FF),
                      Color(0xFFEFF6FF),
                    ],
                  ),
                ),
              ),
            ),

            // Animated background blobs
            AnimatedBuilder(
              animation: _bgController,
              builder: (_, __) => Stack(
                children: [
                  Positioned(
                    top: -40 + _bgController.value * 20,
                    left: -30,
                    child: Container(
                      width: 200,
                      height: 200,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF8B5CF6)
                            .withOpacity(0.08),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 100 - _bgController.value * 20,
                    right: -40,
                    child: Container(
                      width: 260,
                      height: 260,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFF97316)
                            .withOpacity(0.08),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: SafeArea(
                    child: Padding(
                      padding:
                          const EdgeInsets.fromLTRB(8, 8, 16, 8),
                      child: Row(
                        children: [
                          _circleBtn(
                            icon: Icons.arrow_back_rounded,
                            onTap: () => context.pop(),
                          ),
                          const Spacer(),
                          Text(
                            t('About App', 'حول التطبيق'),
                            style: const TextStyle(
                              color: Color(0xFF1E1B4B),
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          const Spacer(),
                          const SizedBox(width: 40),
                        ],
                      ),
                    ),
                  ),
                ),

                SliverToBoxAdapter(
                  child: _AnimatedItem(
                    index: 0,
                    controller: _entranceController,
                    child: _heroCard(t),
                  ),
                ),

                SliverToBoxAdapter(
                  child: _AnimatedItem(
                    index: 1,
                    controller: _entranceController,
                    child: _storySection(t),
                  ),
                ),

                SliverToBoxAdapter(
                  child: _AnimatedItem(
                    index: 2,
                    controller: _entranceController,
                    child: _featuresSection(t),
                  ),
                ),

                SliverToBoxAdapter(
                  child: _AnimatedItem(
                    index: 3,
                    controller: _entranceController,
                    child: _rolesSection(t),
                  ),
                ),

                SliverToBoxAdapter(
                  child: _AnimatedItem(
                    index: 4,
                    controller: _entranceController,
                    child: _teamSection(t),
                  ),
                ),

                SliverToBoxAdapter(
                  child: _AnimatedItem(
                    index: 5,
                    controller: _entranceController,
                    child: _builtWithSection(t),
                  ),
                ),

                SliverToBoxAdapter(
                  child: _AnimatedItem(
                    index: 6,
                    controller: _entranceController,
                    child: _githubButton(t),
                  ),
                ),

                SliverToBoxAdapter(
                  child: Padding(
                    padding:
                        const EdgeInsets.fromLTRB(20, 16, 20, 40),
                    child: Column(
                      children: [
                        Text(
                          t(
                            'Made with care for Jericho',
                            'صُنع بعناية لأريحا',
                          ),
                          style: const TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          '© 2026 VisitJericho • v0.1.0',
                          style: TextStyle(
                            color: Color(0xFF9CA3AF),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // HERO
  // ==========================================================

  Widget _heroCard(String Function(String, String) t) {
    final isArabic =
        ref.watch(authLanguageProvider) == AuthLanguage.ar;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Container(
          height: 280,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF8B5CF6),
                Color(0xFFEC4899),
                Color(0xFFF97316),
              ],
            ),
          ),
          child: Stack(
            children: [
              AnimatedBuilder(
                animation: _bgController,
                builder: (_, __) => Positioned(
                  top: -20 + _bgController.value * 20,
                  left: -30,
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.15),
                    ),
                  ),
                ),
              ),

              AnimatedBuilder(
                animation: _bgController,
                builder: (_, __) => Positioned(
                  bottom: -30 - _bgController.value * 15,
                  right: -20,
                  child: Container(
                    width: 160,
                    height: 160,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withOpacity(0.1),
                    ),
                  ),
                ),
              ),

              Positioned.fill(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration:
                          const Duration(milliseconds: 800),
                      curve: Curves.elasticOut,
                      builder: (c, v, _) => Transform.scale(
                        scale: v,
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color:
                                Colors.white.withOpacity(0.25),
                            borderRadius:
                                BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white
                                  .withOpacity(0.4),
                            ),
                          ),
                          child: const Icon(
                            Icons.explore_rounded,
                            color: Colors.white,
                            size: 36,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    RichText(
                      textAlign: TextAlign.center,
                      textDirection: isArabic
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 27,
                          fontWeight: FontWeight.w900,
                          height: 1.2,
                        ),
                        children: isArabic
                            ? [
                                const TextSpan(
                                  text: 'أهلاً بك في ',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight:
                                        FontWeight.w600,
                                    fontSize: 22,
                                  ),
                                ),
                                const TextSpan(
                                  text: 'VisitJericho!',
                                  style: TextStyle(
                                    color:
                                        Color(0xFF1E1B4B),
                                    fontWeight:
                                        FontWeight.w900,
                                    fontStyle:
                                        FontStyle.italic,
                                    fontSize: 27,
                                  ),
                                ),
                              ]
                            : [
                                const TextSpan(
                                  text: 'Welcome to ',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight:
                                        FontWeight.w600,
                                    fontSize: 24,
                                  ),
                                ),
                                const TextSpan(
                                  text: 'VisitJericho!',
                                  style: TextStyle(
                                    color:
                                        Color(0xFF1E1B4B),
                                    fontWeight:
                                        FontWeight.w900,
                                    fontStyle:
                                        FontStyle.italic,
                                    fontSize: 28,
                                  ),
                                ),
                              ],
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      t(
                        'Discover Jericho, one of the world’s oldest cities',
                        'اكتشف أريحا، إحدى أقدم مدن العالم',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.95),
                        fontSize: 13.5,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.22),
                        borderRadius:
                            BorderRadius.circular(99),
                      ),
                      child: const Text(
                        'Version 0.1.0',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // STORY
  // ==========================================================

  Widget _storySection(
    String Function(String, String) t,
  ) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: _lightCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xFF8B5CF6)
                          .withOpacity(0.12),
                      borderRadius:
                          BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.auto_stories_rounded,
                      color: Color(0xFF8B5CF6),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    t('Our story', 'قصتنا'),
                    style: const TextStyle(
                      color: Color(0xFF1E1B4B),
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                t(
                  'VisitJericho is a smart tourism platform designed to help visitors, students, families, local vendors, and tour guides explore and experience Jericho. It combines personalized trip planning, landmarks, interactive maps, local shops, AI assistance, educational features, and tour guide services in one application.',
                  'VisitJericho منصة سياحية ذكية صُممت لمساعدة الزوار والطلاب والعائلات والتجار المحليين والمرشدين السياحيين على استكشاف أريحا وتجربتها. يجمع التطبيق بين تخطيط الرحلات المخصص، والمعالم، والخرائط التفاعلية، والمحلات المحلية، والمساعدة بالذكاء الاصطناعي، والميزات التعليمية، وخدمات المرشدين السياحيين في تطبيق واحد.',
                ),
                style: const TextStyle(
                  color: Color(0xFF4B5563),
                  fontSize: 13.5,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      );

  // ==========================================================
  // FEATURES
  // ==========================================================

  Widget _featuresSection(
    String Function(String, String) t,
  ) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: _lightCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF97316)
                          .withOpacity(0.12),
                      borderRadius:
                          BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.stars_rounded,
                      color: Color(0xFFF97316),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    t(
                      'What VisitJericho offers',
                      'ماذا يقدم VisitJericho',
                    ),
                    style: const TextStyle(
                      color: Color(0xFF1E1B4B),
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              _feature(
                Icons.route_rounded,
                t(
                  'Personalized routes',
                  'مسارات مخصصة',
                ),
                t(
                  'Smart trip plans based on your role and preferences',
                  'خطط ذكية حسب دورك وتفضيلاتك',
                ),
              ),

              _feature(
                Icons.place_rounded,
                t(
                  'Landmarks & guidance',
                  'المعالم والإرشاد',
                ),
                t(
                  'Explore Jericho landmarks, maps, audio, and visit information',
                  'استكشف معالم أريحا والخرائط والصوت ومعلومات الزيارة',
                ),
              ),

              _feature(
                Icons.auto_awesome_rounded,
                t(
                  'AI Guide & smart planning',
                  'المرشد الذكي والتخطيط',
                ),
                t(
                  'Ask questions and receive AI-assisted tourism suggestions',
                  'اطرح الأسئلة واحصل على اقتراحات سياحية بالذكاء الاصطناعي',
                ),
              ),

              _feature(
                Icons.storefront_rounded,
                t(
                  'Local marketplace',
                  'السوق المحلي',
                ),
                t(
                  'Discover approved local shops and products',
                  'اكتشف المحلات والمنتجات المحلية المعتمدة',
                ),
              ),

              _feature(
                Icons.tour_rounded,
                t(
                  'Tour guide services',
                  'خدمات المرشد السياحي',
                ),
                t(
                  'Book individual guides or join group tours',
                  'احجز مرشدًا فرديًا أو انضم إلى جولات جماعية',
                ),
              ),

              _feature(
                Icons.payment_rounded,
                t(
                  'Marketplace & payments',
                  'المتجر والدفع',
                ),
                t(
                  'Order local products with supported cash and online payment options',
                  'اطلب المنتجات المحلية مع خيارات الدفع النقدي والإلكتروني',
                ),
                last: true,
              ),
            ],
          ),
        ),
      );

  // ==========================================================
  // ROLES
  // ==========================================================

  Widget _rolesSection(
    String Function(String, String) t,
  ) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: _lightCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xFF22C55E)
                          .withOpacity(0.12),
                      borderRadius:
                          BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.groups_rounded,
                      color: Color(0xFF22C55E),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    t(
                      'Made for everyone',
                      'مصمم للجميع',
                    ),
                    style: const TextStyle(
                      color: Color(0xFF1E1B4B),
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _chip(t('Visitor', 'زائر')),
                  _chip(t('Student', 'طالب')),
                  _chip(t('Family', 'عائلة')),
                  _chip(t('Vendor', 'تاجر')),
                  _chip(
                    t(
                      'Tour Guide',
                      'مرشد سياحي',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

  // ==========================================================
  // TEAM
  // ==========================================================

  Widget _teamSection(
    String Function(String, String) t,
  ) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: _lightCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t(
                  'Development Team',
                  'فريق التطوير',
                ),
                style: const TextStyle(
                  color: Color(0xFF1E1B4B),
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),

              const SizedBox(height: 14),

              _member(
                'Tasneem Yassir Sawalha',
                'Developer',
                's12217242@stu.najah.edu',
                const Color(0xFFF97316),
              ),

              const SizedBox(height: 14),

              _member(
                'Saja Bashar Yaseen',
                'Developer',
                's12217369@stu.najah.edu',
                const Color(0xFF8B5CF6),
              ),

              const SizedBox(height: 14),

              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius:
                      BorderRadius.circular(10),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.school_rounded,
                      color: Color(0xFF6B7280),
                      size: 16,
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'An-Najah National University - Faculty of Engineering and IT',
                        style: TextStyle(
                          color: Color(0xFF6B7280),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  // ==========================================================
  // BUILT WITH
  // ==========================================================

  Widget _builtWithSection(
    String Function(String, String) t,
  ) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: _lightCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t(
                  'Built With & External Services',
                  'التقنيات والخدمات الخارجية',
                ),
                style: const TextStyle(
                  color: Color(0xFF1E1B4B),
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),

              const SizedBox(height: 12),

              _attr(
                Icons.phone_android_rounded,
                'Flutter',
                t(
                  'Cross-platform application framework',
                  'إطار تطوير التطبيق متعدد المنصات',
                ),
                const Color(0xFF0EA5E9),
              ),

              _attr(
                Icons.storage_rounded,
                'Supabase',
                t(
                  'Authentication, PostgreSQL database, and storage',
                  'المصادقة وقاعدة بيانات PostgreSQL والتخزين',
                ),
                const Color(0xFF10B981),
              ),

              _attr(
                Icons.map_rounded,
                'OpenStreetMap & OSRM',
                t(
                  'Interactive maps and route generation',
                  'الخرائط التفاعلية وتوليد المسارات',
                ),
                const Color(0xFF22C55E),
              ),

              _attr(
                Icons.satellite_alt_rounded,
                'Esri ArcGIS World Imagery',
                t(
                  'Satellite map imagery',
                  'صور الأقمار الصناعية للخرائط',
                ),
                const Color(0xFFF59E0B),
              ),

              _attr(
                Icons.wb_sunny_rounded,
                'Open-Meteo',
                t(
                  'Weather information and forecasts',
                  'معلومات الطقس والتوقعات الجوية',
                ),
                const Color(0xFF0EA5E9),
              ),

              _attr(
                Icons.payment_rounded,
                'PayTabs',
                t(
                  'External secure online payment service',
                  'خدمة خارجية آمنة لمعالجة الدفع الإلكتروني',
                ),
                const Color(0xFFEC4899),
              ),

              _attr(
                Icons.smart_toy_rounded,
                'SambaNova',
                t(
                  'AI-powered guide and smart tourism assistance',
                  'تشغيل المرشد الذكي والمساعدة السياحية',
                ),
                const Color(0xFF7C3AED),
              ),

              _attr(
                Icons.auto_awesome_rounded,
                'OpenAI',
                t(
                  'AI-supported quiz generation and historical reconstructions',
                  'دعم توليد الاختبارات وإعادة التصور التاريخية بالذكاء الاصطناعي',
                ),
                const Color(0xFF14B8A6),
                last: true,
              ),
            ],
          ),
        ),
      );

  // ==========================================================
  // GITHUB
  // ==========================================================

  Widget _githubButton(
    String Function(String, String) t,
  ) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: InkWell(
          onTap: _openGithub,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF8B5CF6),
                  Color(0xFFF97316),
                ],
              ),
              borderRadius:
                  BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color:
                      const Color(0xFF8B5CF6)
                          .withOpacity(0.25),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color:
                        Colors.white.withOpacity(0.2),
                    borderRadius:
                        BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.code_rounded,
                    color: Colors.white,
                  ),
                ),

                const SizedBox(width: 12),

                const Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Source Code on GitHub',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight:
                              FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        'tasneemsawalha/visit_jericho',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                const Icon(
                  Icons.open_in_new_rounded,
                  color: Colors.white,
                ),
              ],
            ),
          ),
        ),
      );

  // ==========================================================
  // SHARED WIDGETS
  // ==========================================================

  Widget _lightCard({
    required Widget child,
  }) =>
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius:
              BorderRadius.circular(20),
          border: Border.all(
            color: const Color(0xFFF3F4F6),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: child,
      );

  Widget _feature(
    IconData icon,
    String title,
    String sub, {
    bool last = false,
  }) =>
      Padding(
        padding:
            EdgeInsets.only(bottom: last ? 0 : 12),
        child: Row(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFFF5F3FF),
                borderRadius:
                    BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color:
                    const Color(0xFF8B5CF6),
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color:
                          Color(0xFF1E1B4B),
                      fontSize: 13,
                      fontWeight:
                          FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: const TextStyle(
                      color:
                          Color(0xFF6B7280),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _chip(String label) =>
      Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 7,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F3FF),
          borderRadius:
              BorderRadius.circular(99),
          border: Border.all(
            color: const Color(0xFFE9D5FF),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFF7C3AED),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      );

  Widget _member(
    String name,
    String role,
    String email,
    Color color,
  ) =>
      Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius:
                  BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                name[0],
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color:
                        Color(0xFF1E1B4B),
                    fontSize: 13,
                    fontWeight:
                        FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 2),

                Text(
                  role,
                  style: const TextStyle(
                    color:
                        Color(0xFF6B7280),
                    fontSize: 11,
                  ),
                ),

                const SizedBox(height: 4),

                InkWell(
                  onTap: () =>
                      _openEmail(email),
                  borderRadius:
                      BorderRadius.circular(6),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(
                      vertical: 2,
                    ),
                    child: Row(
                      mainAxisSize:
                          MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.email_outlined,
                          size: 13,
                          color: color,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            email,
                            style: TextStyle(
                              color: color,
                              fontSize: 10.5,
                              fontWeight:
                                  FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );

  Widget _attr(
    IconData icon,
    String title,
    String sub,
    Color color, {
    bool last = false,
  }) =>
      Padding(
        padding:
            EdgeInsets.only(bottom: last ? 0 : 12),
        child: Row(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius:
                    BorderRadius.circular(9),
              ),
              child: Icon(
                icon,
                color: color,
                size: 18,
              ),
            ),

            const SizedBox(width: 10),

            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color:
                          Color(0xFF1E1B4B),
                      fontSize: 13,
                      fontWeight:
                          FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: const TextStyle(
                      color:
                          Color(0xFF6B7280),
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _circleBtn({
    required IconData icon,
    required VoidCallback onTap,
  }) =>
      InkWell(
        onTap: onTap,
        borderRadius:
            BorderRadius.circular(99),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(
              color:
                  const Color(0xFFE5E7EB),
            ),
            boxShadow: [
              BoxShadow(
                color:
                    Colors.black.withOpacity(0.04),
                blurRadius: 8,
              ),
            ],
          ),
          child: Icon(
            icon,
            color:
                const Color(0xFF1E1B4B),
            size: 20,
          ),
        ),
      );
}

class _AnimatedItem extends StatelessWidget {
  final int index;
  final AnimationController controller;
  final Widget child;

  const _AnimatedItem({
    required this.index,
    required this.controller,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final anim = CurvedAnimation(
      parent: controller,
      curve: Interval(
        index * 0.12,
        1.0,
        curve: Curves.easeOutCubic,
      ),
    );

    return AnimatedBuilder(
      animation: anim,
      builder: (_, __) => Opacity(
        opacity: anim.value,
        child: Transform.translate(
          offset:
              Offset(0, 20 * (1 - anim.value)),
          child: child,
        ),
      ),
    );
  }
}