import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/app_theme.dart';
import 'core/app_router.dart';
import 'features/auth/auth_locale.dart';
import 'shared/theme_mode_provider.dart';
import 'shared/visit_reminder_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'package:firebase_messaging/firebase_messaging.dart';
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

 if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
  await Firebase.initializeApp();

  await FirebaseMessaging.instance.requestPermission(
    alert: true,
    badge: true,
    sound: true,
  );



  FirebaseMessaging.onMessage.listen(
  (RemoteMessage message) async {
    final notification = message.notification;

    final title =
        notification?.title ??
        message.data['title']?.toString() ??
        'VisitJericho';

    final body =
        notification?.body ??
        message.data['body']?.toString() ??
        '';

    if (title.trim().isEmpty &&
        body.trim().isEmpty) {
      return;
    }

    await VisitReminderService.showPushNotification(
      title: title,
      body: body,
    );
  },
);

  final fcmToken = await FirebaseMessaging.instance.getToken();

  debugPrint('FCM TOKEN: $fcmToken');
}

  await dotenv.load();
  await VisitReminderService.init();

  final prefs = await SharedPreferences.getInstance();

  final savedLanguage = prefs.getString(
    'app_language',
  );

  

  final initialLanguage =
      savedLanguage == AuthLanguage.ar.name
          ? AuthLanguage.ar
          : AuthLanguage.en;

  

  runApp(
    ProviderScope(
      overrides: [
        authLanguageProvider.overrideWith(
          (ref) => initialLanguage,
        ),
       
      ],
      child: const VisitJerichoApp(),
    ),
  );
}

class VisitJerichoApp extends ConsumerWidget {
  const VisitJerichoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = ref.watch(authLanguageProvider) == AuthLanguage.ar;
    final themeMode = ref.watch(themeModeProvider);
    final isDark = themeMode == AppThemeMode.dark;

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Visit Jericho',
      theme: AppTheme.light(isArabic: isArabic),
      darkTheme: AppTheme.dark(isArabic: isArabic),
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      routerConfig: AppRouter.router,
      builder: (context, child) {
        return Theme(
          data: isDark ? AppTheme.dark(isArabic: isArabic) : AppTheme.light(isArabic: isArabic),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
