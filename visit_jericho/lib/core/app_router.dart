import 'package:go_router/go_router.dart';
import '../features/about/about_app_page.dart';
import '../features/vendor/vendor_product_details_page.dart';
import '../features/auth/splash_page.dart';
import '../features/auth/sign_in_page.dart';
import '../features/auth/sign_up_page.dart';
import '../features/home/visitor_home.dart';
import '../features/home/student_home.dart';
import '../features/home/family_home.dart';
import '../features/family/family_day_planner_page.dart';
import '../features/home/admin_home.dart';
import '../features/vendor/vendor_home.dart';
import '../features/visits/trip_planner_page.dart'; // LandmarkView
import '../features/visits/visit_hub_page.dart';
import '../features/profile/change_password_page.dart';
import '../features/profile/edit_profile_page.dart';
import '../features/profile/profile_page.dart';
import '../features/visits/landmark_details_page.dart';
import '../features/visits/landmark_slug_loader_page.dart';
import '../features/visits/plan_preferences_page.dart';
import '../features/visits/qr_scan_page.dart';
import '../features/vendor/vendor_shop_details_page.dart';
import '../features/chat/ai_chat_page.dart';
import '../features/profile/favorite_landmarks_page.dart';
import '../features/profile/favorite_products_page.dart';
import '../features/student/student_leaderboard_page.dart';
import '../features/legal/privacy_terms_page.dart';
import '../features/support/help_support_page.dart';
import '../features/support/support_chat_page.dart';
import '../features/support/support_conversation_page.dart';
import '../features/settings/settings_page.dart';
import '../features/orders/checkout_page.dart';
import '../features/orders/cart_page.dart';
import '../features/orders/my_orders_page.dart';
import '../features/emergency/emergency_services_page.dart';
import '../features/vendor/vendor_verification_page.dart';
import '../features/guide/guide_dashboard_page.dart';
import '../features/guide/guide_booking_page.dart';
import '../features/guide/guide_group_tours_page.dart';
import '../features/guide/guide_messages_page.dart';
import '../features/guide/guide_conversation_page.dart';
import '../features/profile/notifications_page.dart';
import '../features/vendor/vendor_analytics_page.dart';

class AppRouter {
  static final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const SplashPage(),
      ),
      GoRoute(
        path: '/signin',
        builder: (context, state) => const SignInPage(),
      ),
      GoRoute(
        path: '/signup',
        builder: (context, state) => const SignUpPage(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => VisitorHome(
          initialTab: int.tryParse(state.queryParams['tab'] ?? '') ?? 0,
        ),
      ),
      GoRoute(
        path: '/visitor',
        builder: (context, state) => VisitorHome(
          initialTab: int.tryParse(state.queryParams['tab'] ?? '') ?? 0,
        ),
      ),
      GoRoute(
        path: '/student',
        builder: (context, state) => StudentHome(
          initialTab: int.tryParse(state.queryParams['tab'] ?? '') ?? 0,
        ),
      ),
      GoRoute(
        path: '/student/leaderboard',
        builder: (context, state) => const StudentLeaderboardPage(),
      ),
      GoRoute(
        path: '/family',
        builder: (context, state) => FamilyHome(
          initialTab: int.tryParse(state.queryParams['tab'] ?? '') ?? 0,
        ),
      ),
      GoRoute(
        path: '/family/planner',
        builder: (context, state) => const FamilyDayPlannerPage(),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminHome(),
      ),
      GoRoute(
        path: '/vendor',
        builder: (context, state) => VendorHome(
          initialTab: int.tryParse(state.queryParams['tab'] ?? '') ?? 0,
        ),
      ),
      GoRoute(
        path: '/guide-booking',
        builder: (context, state) => const GuideBookingPage(),
      ),
      GoRoute(
        path: '/guide',
        builder: (context, state) => const GuideDashboardPage(),
      ),
      GoRoute(
        path: '/guide/group-tours',
        builder: (context, state) => const GuideGroupToursPage(),
      ),

      GoRoute(
        path: '/guide/messages',
        builder: (context, state) => const GuideMessagesPage(),
      ),
      GoRoute(
        path: '/guide/chat',
        builder: (context, state) {
          final extra = state.extra is Map
              ? Map<String, dynamic>.from(state.extra as Map)
              : <String, dynamic>{};
          return GuideConversationPage(
            conversationId: (extra['conversationId'] ?? '').toString(),
            name: (extra['name'] ?? 'Chat').toString(),
            avatarUrl: (extra['avatarUrl'] ?? '').toString(),
          );
        },
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfilePage(),
      ),
      GoRoute(
        path: '/profile/edit',
        builder: (context, state) => const EditProfilePage(),
      ),
      GoRoute(
        path: '/profile/password',
        builder: (context, state) => const ChangePasswordPage(),
      ),

      GoRoute(
  path: '/profile/notifications',
  builder: (context, state) => const NotificationsPage(),
),
      GoRoute(
        path: '/visits',
        builder: (context, state) => const VisitHubPage(),
      ),
      GoRoute(
        path: '/planner',
        builder: (context, state) {
          final slugsRaw = state.queryParams['slugs'];
          bool readBool(String key) =>
              state.queryParams[key]?.toLowerCase() == 'true';

          return TripPlannerPage(
            launchRouteId: state.queryParams['routeId'],
            launchSlugs: slugsRaw != null && slugsRaw.isNotEmpty
                ? slugsRaw.split(',').where((s) => s.trim().isNotEmpty).toList()
                : null,
            launchTitle: state.queryParams['title'],
            familyMode: readBool('familyMode'),
            familyAdults:
                int.tryParse(state.queryParams['adults'] ?? ''),
            familyChildren:
                int.tryParse(state.queryParams['children'] ?? ''),
            youngestChildAge:
                int.tryParse(state.queryParams['youngestAge'] ?? ''),
            familyHasStroller: readBool('stroller'),
            familyWalkingTolerance:
                state.queryParams['walkingTolerance'],
            familyRestBreaks: readBool('restBreaks'),
            familyKidsInterest:
                state.queryParams['kidsInterest'],
            launchTripType: state.queryParams['tripType'],
            launchPace: state.queryParams['pace'],
          );
        },
      ),
      GoRoute(
        path: '/visits/preferences',
        builder: (context, state) => const PlanPreferencesPage(),
      ),

      GoRoute(
  path: '/vendor/verification',
  builder: (context, state) =>
      const VendorVerificationPage(),
),

GoRoute(
  path: '/vendor/analytics',
  builder: (context, state) =>
      const VendorAnalyticsPage(),
),
      GoRoute(
        path: '/landmark',
        builder: (context, state) {
          final landmark = state.extra as LandmarkView;
          return LandmarkDetailsPage(landmark: landmark);
        },
      ),
      GoRoute(
        path: '/landmark/slug/:slug',
        builder: (context, state) {
          final slug = state.params['slug'] ?? '';
          return LandmarkSlugLoaderPage(slug: slug);
        },
      ),
      GoRoute(
        path: '/qr-scan',
        builder: (context, state) => const QrScanPage(),
      ),
      GoRoute(
        path: '/vendor-shop/:id',
        builder: (context, state) {
          final id = state.params['id'] ?? '';
          return VendorShopDetailsPage(shopId: id);
        },
      ),
      GoRoute(
        path: '/favorites/products',
        builder: (context, state) => const FavoriteProductsPage(),
      ),
      GoRoute(
        path: '/favorite-landmarks',
        builder: (context, state) => const FavoriteLandmarksPage(),
      ),
      GoRoute(
        path: '/about',
        builder: (context, state) => const AboutAppPage(),
      ),
      GoRoute(
        path: '/vendor-product',
        builder: (context, state) {
          final extra = state.extra;

          final data = extra is Map
              ? Map<String, dynamic>.from(extra)
              : <String, dynamic>{};

          final productData = data['product'];
          final shopData = data['shop'];

          final product = productData is Map
              ? Map<String, dynamic>.from(productData)
              : <String, dynamic>{};

          final shop = shopData is Map
              ? Map<String, dynamic>.from(shopData)
              : <String, dynamic>{};

          return VendorProductDetailsPage(
            product: product,
            shop: shop,
          );
        },
      ),
      GoRoute(
        path: '/ai-chat',
        builder: (context, state) => const AiChatPage(),
      ),
      GoRoute(
        path: '/help-support',
        builder: (context, state) => const HelpSupportPage(),
      ),
      GoRoute(
        path: '/support-chat',
        builder: (context, state) => const SupportChatPage(),
      ),
      GoRoute(
        path: '/support/chat/:id',
        builder: (context, state) {
          final extra = state.extra is Map
              ? Map<String, dynamic>.from(state.extra as Map)
              : <String, dynamic>{};
          return SupportConversationPage(
            conversationId: state.params['id'] ?? '',
            title: (extra['title'] ?? 'Support').toString(),
            avatarUrl: (extra['avatarUrl'] ?? '').toString(),
          );
        },
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsPage(),
      ),
      GoRoute(
        path: '/privacy-terms',
        builder: (context, state) => const PrivacyTermsPage(),
      ),
      GoRoute(
        path: '/emergency-services',
        builder: (context, state) => const EmergencyServicesPage(),
      ),
      GoRoute(
        path: '/cart',
        builder: (context, state) => const CartPage(),
      ),
      GoRoute(
        path: '/checkout',
        builder: (context, state) => const CheckoutPage(),
      ),
      GoRoute(
        path: '/my-orders',
        builder: (context, state) => const MyOrdersPage(),
      ),
    ],
  );
}
