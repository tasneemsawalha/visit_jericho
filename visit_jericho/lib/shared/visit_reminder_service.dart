import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class VisitReminderService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static final Map<int, Timer> _timers = <int, Timer>{};

  static bool _ready = false;

  static const int _waterReminderId = 2201;

  static Future<void> init() async {
    if (_ready) return;

    tz.initializeTimeZones();

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwin = DarwinInitializationSettings();

    const settings = InitializationSettings(
      android: android,
      iOS: darwin,
      macOS: darwin,
    );

    await _plugin.initialize(settings);
    _ready = true;
  }

  static NotificationDetails _details({
    bool isArabic = false,
    bool high = true,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        'visit_reminders',
        isArabic ? 'تذكيرات الزيارة' : 'Visit reminders',
        channelDescription: isArabic
            ? 'تذكيرات لبدء الجولة والمعالم القريبة'
            : 'Reminders to start tours and nearby landmarks',
        importance:
            high ? Importance.high : Importance.defaultImportance,
        priority: high ? Priority.high : Priority.defaultPriority,
      ),
      iOS: const DarwinNotificationDetails(),
      macOS: const DarwinNotificationDetails(),
    );
  }

  static Future<void> _requestNotificationPermission() async {
    if (kIsWeb) return;

    if (Platform.isAndroid) {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    }

    if (Platform.isIOS) {
      await _plugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          );
    }

    if (Platform.isMacOS) {
      await _plugin
          .resolvePlatformSpecificImplementation<
              MacOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          );
    }
  }

  static Future<bool> scheduleTourStart({
    required Duration after,
    required String title,
    bool isArabic = false,
  }) async {
    if (kIsWeb) return false;

    await init();
    await _requestNotificationPermission();

    final id = DateTime.now().millisecondsSinceEpoch.remainder(100000);

    final heading = isArabic
        ? 'حان وقت جولتك'
        : 'Time to start your tour';

    final details = _details(isArabic: isArabic);

    if (Platform.isAndroid || Platform.isIOS) {
      try {
        final when = DateTime.now().add(after);

        await _plugin.zonedSchedule(
          id,
          heading,
          title,
          tz.TZDateTime.from(when, tz.local),
          details,
          androidScheduleMode:
              AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );

        return true;
      } catch (_) {
        // استخدام Timer إذا فشلت الجدولة الأصلية.
      }
    }

    _timers[id]?.cancel();

    _timers[id] = Timer(after, () async {
      try {
        await _plugin.show(
          id,
          heading,
          title,
          details,
        );
      } catch (_) {
        // تجاهل خطأ عرض الإشعار.
      }

      _timers.remove(id);
    });

    return true;
  }

  static Future<bool> scheduleNearbyLandmark({
    required String landmarkName,
    bool isArabic = false,
  }) async {
    if (kIsWeb) return false;

    await init();
    await _requestNotificationPermission();

    final id =
        DateTime.now().millisecondsSinceEpoch.remainder(100000) + 1;

    final heading =
        isArabic ? 'معلم قريب منك' : 'Landmark nearby';

    final body = isArabic
        ? 'أنت قريب من $landmarkName — وقت ممتاز للزيارة!'
        : 'You are near $landmarkName — great time to visit!';

    const after = Duration(minutes: 30);

    final details = _details(
      isArabic: isArabic,
      high: false,
    );

    if (Platform.isAndroid || Platform.isIOS) {
      try {
        final when = DateTime.now().add(after);

        await _plugin.zonedSchedule(
          id,
          heading,
          body,
          tz.TZDateTime.from(when, tz.local),
          details,
          androidScheduleMode:
              AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );

        return true;
      } catch (_) {
        // استخدام Timer إذا فشلت الجدولة الأصلية.
      }
    }

    _timers[id]?.cancel();

    _timers[id] = Timer(after, () async {
      try {
        await _plugin.show(
          id,
          heading,
          body,
          details,
        );
      } catch (_) {
        // تجاهل خطأ عرض الإشعار.
      }

      _timers.remove(id);
    });

    return true;
  }

  static Future<bool> startWaterReminder({
    bool isArabic = false,
  }) async {
    if (kIsWeb) return false;

    await init();
    await _requestNotificationPermission();

    final heading =
        isArabic ? 'وقت شرب الماء 💧' : 'Time to hydrate 💧';

    final body = isArabic
        ? 'خذ استراحة قصيرة واشرب بعض الماء لتكمل جولتك بنشاط.'
        : 'Take a short break and drink some water to continue your tour refreshed.';

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'water_reminders_v2',
        isArabic ? 'تذكيرات شرب الماء' : 'Water reminders',
        channelDescription: isArabic
            ? 'تذكيرات لطيفة لشرب الماء أثناء الجولة'
            : 'Friendly hydration reminders during the tour',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.reminder,
        enableVibration: true,
        playSound: true,
        styleInformation: BigTextStyleInformation(
          body,
          contentTitle: heading,
        ),
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        presentBadge: true,
      ),
      macOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        presentBadge: true,
      ),
    );

    try {
      await _plugin.show(
        _waterReminderId,
        heading,
        body,
        details,
        payload: 'water_reminder',
      );

      debugPrint('Water notification displayed successfully');
      return true;
    } catch (error, stackTrace) {
      debugPrint('Water notification error: $error');
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }



  static Future<bool> showNextStopReminder({
  required String stopName,
  required String stopTime,
  bool isArabic = false,
}) async {
  if (kIsWeb) return false;

  await init();
  await _requestNotificationPermission();

  final id =
      DateTime.now().millisecondsSinceEpoch.remainder(100000) + 20;

  final heading =
      isArabic ? 'المحطة القادمة 📍' : 'Next stop 📍';

  final body = isArabic
      ? '$stopName — موعد الزيارة الساعة $stopTime.'
      : '$stopName — scheduled for $stopTime.';

  final details = _details(
    isArabic: isArabic,
    high: true,
  );

  try {
    await _plugin.show(
      id,
      heading,
      body,
      details,
      payload: 'next_stop',
    );

    debugPrint(
      'Next stop notification displayed: $stopName',
    );

    return true;
  } catch (error, stackTrace) {
    debugPrint(
      'Next stop notification error: $error',
    );
    debugPrintStack(
      stackTrace: stackTrace,
    );

    return false;
  }
}


static Future<bool> showArrivalReminder({
  required String stopName,
  bool isArabic = false,
}) async {
  if (kIsWeb) return false;

  await init();
  await _requestNotificationPermission();

  final id =
      DateTime.now().millisecondsSinceEpoch.remainder(100000) + 40;

  final heading =
      isArabic ? 'وصلت إلى المحطة ✅' : 'You arrived ✅';

  final body = isArabic
      ? 'وصلت إلى $stopName. يمكنك الآن بدء استكشاف المعلم.'
      : 'You arrived at $stopName. You can now start exploring the landmark.';

  final details = _details(
    isArabic: isArabic,
    high: true,
  );

  try {
    await _plugin.show(
      id,
      heading,
      body,
      details,
      payload: 'arrival',
    );

    debugPrint(
      'Arrival notification displayed: $stopName',
    );

    return true;
  } catch (error, stackTrace) {
    debugPrint(
      'Arrival notification error: $error',
    );

    debugPrintStack(
      stackTrace: stackTrace,
    );

    return false;
  }
}


static Future<bool> showWeatherAlert({
  required double temperature,
  bool isArabic = false,
}) async {
  if (kIsWeb) return false;

  await init();
  await _requestNotificationPermission();

  String heading;
  String body;

  if (temperature >= 35) {
  heading = isArabic
      ? 'طقس حار اليوم ☀️'
      : 'Hot weather today ☀️';

  body = isArabic
      ? 'درجة الحرارة الآن ${temperature.round()}°C. احرص على شرب الماء وأخذ فترات راحة في الظل.'
      : 'It is ${temperature.round()}°C now. Stay hydrated and take breaks in the shade.';
} else if (temperature <= 15) {
  heading = isArabic
      ? 'الجو بارد اليوم 🧥'
      : 'Cool weather today 🧥';

  body = isArabic
      ? 'درجة الحرارة الآن ${temperature.round()}°C. يفضل اصطحاب ملابس دافئة أثناء جولتك.'
      : 'It is ${temperature.round()}°C now. Consider taking something warm for your tour.';
} else {
  heading = isArabic
      ? 'تحديث الطقس اليوم 🌤️'
      : 'Weather update today 🌤️';

  body = isArabic
      ? 'درجة الحرارة الآن ${temperature.round()}°C. الطقس مناسب للجولة، استمتع بزيارتك.'
      : 'It is ${temperature.round()}°C now. The weather looks good for your tour.';
}

  final id =
      DateTime.now().millisecondsSinceEpoch.remainder(100000) + 60;

  final details = _details(
    isArabic: isArabic,
    high: true,
  );

  try {
    await _plugin.show(
      id,
      heading,
      body,
      details,
      payload: 'weather_alert',
    );

    debugPrint(
      'Weather notification displayed: $temperature°C',
    );

    return true;
  } catch (error, stackTrace) {
    debugPrint(
      'Weather notification error: $error',
    );

    debugPrintStack(
      stackTrace: stackTrace,
    );

    return false;
  }
}


static Future<bool> showPushNotification({
  required String title,
  required String body,
}) async {
  if (kIsWeb) return false;

  await init();
  await _requestNotificationPermission();

  final id =
      DateTime.now().millisecondsSinceEpoch.remainder(100000) + 80;

  final details = NotificationDetails(
    android: AndroidNotificationDetails(
      'push_notifications',
      'Push Notifications',
      channelDescription:
          'Order and account notifications from VisitJericho',
      importance: Importance.max,
      priority: Priority.max,
      enableVibration: true,
      playSound: true,
      styleInformation: BigTextStyleInformation(
        body,
        contentTitle: title,
      ),
    ),
    iOS: const DarwinNotificationDetails(
      presentAlert: true,
      presentSound: true,
      presentBadge: true,
    ),
    macOS: const DarwinNotificationDetails(
      presentAlert: true,
      presentSound: true,
      presentBadge: true,
    ),
  );

  try {
    await _plugin.show(
      id,
      title,
      body,
      details,
      payload: 'push_notification',
    );

    debugPrint(
      'Foreground push notification displayed',
    );

    return true;
  } catch (error, stackTrace) {
    debugPrint(
      'Foreground push notification error: $error',
    );

    debugPrintStack(
      stackTrace: stackTrace,
    );

    return false;
  }
}


  static Future<void> cancelWaterReminder() async {
    if (kIsWeb) return;

    await init();
    await _plugin.cancel(_waterReminderId);
  }

  static Future<void> cancelAllReminders() async {
    if (kIsWeb) return;

    for (final timer in _timers.values) {
      timer.cancel();
    }

    _timers.clear();

    await init();
    await _plugin.cancelAll();
  }
}