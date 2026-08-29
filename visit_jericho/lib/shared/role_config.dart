import 'package:flutter/material.dart';

import '../core/app_colors.dart';

/// Core app roles: visitor, student, family (+ admin via DB only).
const kSignupRoles = ['visitor', 'student', 'family', 'vendor', 'guide'];

const kRoleLabelsEn = {
  'visitor': 'Visitor',
  'student': 'Student',
  'family': 'Family',
  'vendor': 'Vendor',
  'guide': 'Tour Guide',
  'admin': 'Admin',
};

const kRoleLabelsAr = {
  'visitor': 'زائر',
  'student': 'طالب',
  'family': 'عائلة',
  'vendor': 'صاحب محل',
  'guide': 'مرشد سياحي',
  'admin': 'إدارة',
};

class RoleExperience {
  final String role;
  final Color accentColor;
  final IconData icon;
  final IconData hubIcon;

  final String dashboardTitleEn;
  final String dashboardTitleAr;
  final String dashboardSubtitleEn;
  final String dashboardSubtitleAr;

  final String hubTitleEn;
  final String hubTitleAr;
  final String hubFallbackSummaryEn;
  final String hubFallbackSummaryAr;

  final String plannerTitleEn;
  final String plannerTitleAr;
  final String timelineTitleEn;
  final String timelineTitleAr;
  final String stopBadgeEn;
  final String stopBadgeAr;

  final String preferencesSubtitleEn;
  final String preferencesSubtitleAr;

  final List<RoleTip> tips;

  const RoleExperience({
    required this.role,
    required this.accentColor,
    required this.icon,
    required this.hubIcon,
    required this.dashboardTitleEn,
    required this.dashboardTitleAr,
    required this.dashboardSubtitleEn,
    required this.dashboardSubtitleAr,
    required this.hubTitleEn,
    required this.hubTitleAr,
    required this.hubFallbackSummaryEn,
    required this.hubFallbackSummaryAr,
    required this.plannerTitleEn,
    required this.plannerTitleAr,
    required this.timelineTitleEn,
    required this.timelineTitleAr,
    required this.stopBadgeEn,
    required this.stopBadgeAr,
    required this.preferencesSubtitleEn,
    required this.preferencesSubtitleAr,
    required this.tips,
  });

  String dashboardTitle(bool isArabic) =>
      isArabic ? dashboardTitleAr : dashboardTitleEn;

  String dashboardSubtitle(bool isArabic) =>
      isArabic ? dashboardSubtitleAr : dashboardSubtitleEn;

  String hubTitle(bool isArabic) => isArabic ? hubTitleAr : hubTitleEn;

  String hubFallbackSummary(bool isArabic) =>
      isArabic ? hubFallbackSummaryAr : hubFallbackSummaryEn;

  String plannerTitle(bool isArabic) =>
      isArabic ? plannerTitleAr : plannerTitleEn;

  String timelineTitle(bool isArabic) =>
      isArabic ? timelineTitleAr : timelineTitleEn;

  String stopBadge(bool isArabic) => isArabic ? stopBadgeAr : stopBadgeEn;

  String preferencesSubtitle(bool isArabic) =>
      isArabic ? preferencesSubtitleAr : preferencesSubtitleEn;
}

class RoleTip {
  final String titleEn;
  final String titleAr;
  final String bodyEn;
  final String bodyAr;
  final IconData icon;

  const RoleTip({
    required this.titleEn,
    required this.titleAr,
    required this.bodyEn,
    required this.bodyAr,
    required this.icon,
  });

  String title(bool isArabic) => isArabic ? titleAr : titleEn;
  String body(bool isArabic) => isArabic ? bodyAr : bodyEn;
}

RoleExperience experienceForRole(String role) {
  switch (role.toLowerCase()) {
    case 'student':
      return const RoleExperience(
        role: 'student',
        accentColor: AppColors.studentAccent,
        icon: Icons.school_rounded,
        hubIcon: Icons.menu_book_rounded,
        dashboardTitleEn: 'Student Hub',
        dashboardTitleAr: 'مركز الطالب',
        dashboardSubtitleEn:
            'Learn through historical routes, cultural notes, and guided visits.',
        dashboardSubtitleAr:
            'تعلّم عبر مسارات تاريخية وملاحظات ثقافية وزيارات إرشادية.',
        hubTitleEn: 'Study Visit Hub',
        hubTitleAr: 'مركز الزيارة الدراسية',
        hubFallbackSummaryEn:
            'Plan study visits, learning stops, and guided heritage routes.',
        hubFallbackSummaryAr:
            'خطط للزيارات الدراسية ومحطات التعلّم والمسارات التراثية.',
        plannerTitleEn: 'Study Route Planner',
        plannerTitleAr: 'مخطط المسار الدراسي',
        timelineTitleEn: 'Learning Schedule',
        timelineTitleAr: 'جدول التعلّم',
        stopBadgeEn: 'Learning stop',
        stopBadgeAr: 'محطة تعليمية',
        preferencesSubtitleEn: 'Duration, budget, pace & interests',
        preferencesSubtitleAr: 'المدة والميزانية والإيقاع والاهتمامات',
        tips: [
          RoleTip(
            titleEn: 'Student account',
            titleAr: 'حساب طالب',
            bodyEn:
                'Your account unlocks student routes (heritage, learning stops). Preferences customize the details.',
            bodyAr:
                'حسابك يفتح مسارات الطلاب (تراث، محطات تعليمية). التفضيلات تخصّص التفاصيل.',
            icon: Icons.school_rounded,
          ),
          RoleTip(
            titleEn: 'Heritage focus',
            titleAr: 'تركيز تراثي',
            bodyEn: 'Routes prioritize archaeological and historical landmarks.',
            bodyAr: 'المسارات تعطي أولوية للمعالم الأثرية والتاريخية.',
            icon: Icons.account_balance_rounded,
          ),
          RoleTip(
            titleEn: 'Deeper context',
            titleAr: 'سياق أعمق',
            bodyEn: 'Each stop includes activities suited for school visits.',
            bodyAr: 'كل محطة تتضمن أنشطة مناسبة للزيارات المدرسية.',
            icon: Icons.lightbulb_outline_rounded,
          ),
          RoleTip(
            titleEn: 'Moderate pace',
            titleAr: 'وتيرة متوسطة',
            bodyEn: 'Default plan leaves time for notes and guided learning.',
            bodyAr: 'الخطة الافتراضية تترك وقتاً للملاحظات والتعلّم الإرشادي.',
            icon: Icons.schedule_rounded,
          ),
        ],
      );
    case 'family':
      return const RoleExperience(
        role: 'family',
        accentColor: AppColors.familyAccent,
        icon: Icons.family_restroom_rounded,
        hubIcon: Icons.favorite_rounded,
        dashboardTitleEn: 'Family Hub',
        dashboardTitleAr: 'مركز العائلة',
        dashboardSubtitleEn:
            'Discover safe, comfortable routes and family-friendly stops in your selected city.',
        dashboardSubtitleAr:
            'اكتشف مسارات آمنة ومريحة ومحطات مناسبة للعائلة في أريحا.',
        hubTitleEn: 'Family Visit Hub',
        hubTitleAr: 'مركز الزيارة العائلية',
        hubFallbackSummaryEn:
            'Plan safe family routes with easy-paced stops and kid-friendly landmarks.',
        hubFallbackSummaryAr:
            'خطط لمسارات عائلية آمنة بمحطات مريحة ومعالم مناسبة للأطفال.',
        plannerTitleEn: 'Family Day Planner',
        plannerTitleAr: 'مخطط اليوم العائلي',
        timelineTitleEn: 'Family Day Schedule',
        timelineTitleAr: 'جدول اليوم العائلي',
        stopBadgeEn: 'Family friendly',
        stopBadgeAr: 'مناسب للعائلة',
        preferencesSubtitleEn: 'Duration, budget, pace & interests',
        preferencesSubtitleAr: 'المدة والميزانية والإيقاع والاهتمامات',
        tips: [
          RoleTip(
            titleEn: 'Family account',
            titleAr: 'حساب عائلة',
            bodyEn:
                'Your account unlocks family routes (safe, easy-paced). Preferences customize the details.',
            bodyAr:
                'حسابك يفتح مسارات العائلة (آمنة ومريحة). التفضيلات تخصّص التفاصيل.',
            icon: Icons.family_restroom_rounded,
          ),
          RoleTip(
            titleEn: 'Easy pace',
            titleAr: 'وتيرة مريحة',
            bodyEn: 'Shorter walks and lower-effort stops are prioritized.',
            bodyAr: 'تُفضَّل المشي الأقصر والمحطات ذات الجهد المنخفض.',
            icon: Icons.directions_walk_rounded,
          ),
          RoleTip(
            titleEn: 'Safe routes',
            titleAr: 'مسارات آمنة',
            bodyEn: 'Family routes avoid long climbs and crowded peak hours.',
            bodyAr: 'مسارات العائلة تتجنب التسلق الطويل وذروة الازدحام.',
            icon: Icons.shield_rounded,
          ),
          RoleTip(
            titleEn: 'Shared experiences',
            titleAr: 'تجارب مشتركة',
            bodyEn: 'Markets, old city walks, and open heritage sites are highlighted.',
            bodyAr: 'الأسواق والمدينة القديمة والمواقع التراثية المفتوحة بارزة.',
            icon: Icons.groups_rounded,
          ),
        ],
      );
    case 'vendor':
      return const RoleExperience(
        role: 'vendor',
        accentColor: Color(0xFF0D9488),
        icon: Icons.storefront_rounded,
        hubIcon: Icons.inventory_2_rounded,
        dashboardTitleEn: 'Vendor Dashboard',
        dashboardTitleAr: 'لوحة صاحب المحل',
        dashboardSubtitleEn:
            'Manage your shop location, approval status, and product catalog.',
        dashboardSubtitleAr:
            'أدِر موقع محلك وحالة الموافقة وقائمة المنتجات.',
        hubTitleEn: 'My Shop',
        hubTitleAr: 'محلي',
        hubFallbackSummaryEn:
            'Set your map pin, shop details, and opening hours for visitors.',
        hubFallbackSummaryAr:
            'حدّد موقعك على الخريطة وتفاصيل المحل وساعات العمل للزوار.',
        plannerTitleEn: 'Shop Preview',
        plannerTitleAr: 'معاينة المحل',
        timelineTitleEn: 'Products',
        timelineTitleAr: 'المنتجات',
        stopBadgeEn: 'Local shop',
        stopBadgeAr: 'محل محلي',
        preferencesSubtitleEn: 'Shop profile & catalog',
        preferencesSubtitleAr: 'ملف المحل والمنتجات',
        tips: [
          RoleTip(
            titleEn: 'Admin approval',
            titleAr: 'موافقة الإدارة',
            bodyEn:
                'Your shop appears on visitor maps only after admin approval.',
            bodyAr:
                'يظهر محلك على خريطة الزوار بعد موافقة الإدارة فقط.',
            icon: Icons.verified_rounded,
          ),
          RoleTip(
            titleEn: 'Map location',
            titleAr: 'موقع الخريطة',
            bodyEn: 'Pin your shop accurately so travelers can find you easily.',
            bodyAr: 'ثبّت موقع محلك بدقة ليجدك المسافرون بسهولة.',
            icon: Icons.location_on_rounded,
          ),
          RoleTip(
            titleEn: 'Product catalog',
            titleAr: 'قائمة المنتجات',
            bodyEn: 'Add prices and availability — visitors browse only, no checkout.',
            bodyAr: 'أضف الأسعار والتوفر — الزوار يتصفحون فقط بدون شراء.',
            icon: Icons.sell_rounded,
          ),
        ],
      );
    default:
      return const RoleExperience(
        role: 'visitor',
        accentColor: AppColors.visitorAccent,
        icon: Icons.explore_rounded,
        hubIcon: Icons.route_rounded,
        dashboardTitleEn: 'Visitor Dashboard',
        dashboardTitleAr: 'لوحة الزائر',
        dashboardSubtitleEn:
            'Discover your selected city with curated routes, landmarks, and travel tips.',
        dashboardSubtitleAr:
            'اكتشف أريحا عبر مسارات منسقة ومعالم ونصائح سفر.',
        hubTitleEn: 'Visit Hub',
        hubTitleAr: 'مركز الزيارات',
        hubFallbackSummaryEn:
            'Plan guided routes, iconic stops, and memorable local experiences.',
        hubFallbackSummaryAr:
            'خطط للجولات الإرشادية والمعالم البارزة والتجارب المحلية المميزة.',
        plannerTitleEn: 'Trip Planner',
        plannerTitleAr: 'مخطط الرحلة',
        timelineTitleEn: 'Day Timeline',
        timelineTitleAr: 'الجدول الزمني',
        stopBadgeEn: 'Must-see stop',
        stopBadgeAr: 'محطة مميزة',
        preferencesSubtitleEn: 'Duration, budget, pace & interests',
        preferencesSubtitleAr: 'المدة والميزانية والإيقاع والاهتمامات',
        tips: [
          RoleTip(
            titleEn: 'Visitor account',
            titleAr: 'حساب زائر',
            bodyEn:
                'Your account unlocks visitor routes. Preferences customize duration, budget, and interests.',
            bodyAr:
                'حسابك يفتح مسارات الزوار. التفضيلات تخصّص المدة والميزانية والاهتمامات.',
            icon: Icons.explore_rounded,
          ),
          RoleTip(
            titleEn: 'Balanced routes',
            titleAr: 'مسارات متوازنة',
            bodyEn: 'Mix heritage, scenery, and local culture in one day.',
            bodyAr: 'امزج التراث والمناظر والثقافة المحلية في يوم واحد.',
            icon: Icons.route_rounded,
          ),
          RoleTip(
            titleEn: 'Save your plan',
            titleAr: 'احفظ خطتك',
            bodyEn: 'Bookmark routes from the planner for quick access later.',
            bodyAr: 'احفظ المسارات من المخطط للوصول السريع لاحقاً.',
            icon: Icons.bookmark_add_outlined,
          ),
          RoleTip(
            titleEn: 'Explore landmarks',
            titleAr: 'استكشف المعالم',
            bodyEn: 'Tap map markers for photos, audio, and visitor reviews.',
            bodyAr: 'اضغط على الخريطة للصور والصوت وتقييمات الزوار.',
            icon: Icons.place_rounded,
          ),
        ],
      );
  }
}

String homeRouteForRole(String role) {
  switch (role.toLowerCase()) {
    case 'student':
      return '/student';

    case 'family':
      return '/family';

    case 'vendor':
      return '/vendor';

    case 'guide':
      return '/guide';

    case 'admin':
      return '/admin';

    default:
      return '/visitor';
  }
}

String localizedRoleLabel(String role, bool isArabic) {
  final key = role.toLowerCase();
  if (isArabic) {
    return kRoleLabelsAr[key] ?? key;
  }
  return kRoleLabelsEn[key] ?? key;
}

Map<String, String> defaultPlanPrefsForRole(String role) {
  switch (role.toLowerCase()) {
    case 'student':
      return {
        'tripType': 'educational',
        'pace': 'moderate',
        'duration': 'half_day',
        'budget': 'medium',
      };
    case 'family':
      return {
        'tripType': 'family',
        'pace': 'easy',
        'duration': 'half_day',
        'budget': 'medium',
      };
    default:
      return {
        'tripType': 'balanced',
        'pace': 'easy',
        'duration': 'half_day',
        'budget': 'medium',
      };
  }
}

List<String> defaultInterestSlugsForRole(String role) {
  switch (role.toLowerCase()) {
    case 'student':
      return ['education', 'history', 'archaeology'];
    case 'family':
      return ['family', 'local-culture'];
    default:
      return [];
  }
}
