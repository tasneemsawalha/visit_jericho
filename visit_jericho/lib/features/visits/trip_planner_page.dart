import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;
import '../../shared/essential_service_map_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';

import '../../data/auth_service.dart';
import '../../services/route_navigation_service.dart';
import '../../services/voice_navigation_service.dart';
import '../auth/auth_locale.dart';
import '../../shared/navigation_helpers.dart';
import '../../shared/offline_cache_service.dart';
import '../../shared/plan_share_sheet.dart';
import '../../shared/visit_reminder_service.dart';
import '../../shared/planner_launch_provider.dart';
import '../../shared/planner_weather_banner.dart';
import '../../shared/role_config.dart';
import '../../shared/timeline_tracking_helper.dart';
import '../../shared/role_ui_widgets.dart';
import '../../shared/vendor_shop_marker.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/app_top_controls.dart';
import '../../core/app_colors.dart';
import '../../core/app_palette.dart';

class TripPlannerPage extends ConsumerStatefulWidget {
  final String? launchRouteId;
  final List<String>? launchSlugs;
  final String? launchTitle;
  final bool embedInShell;

  final bool familyMode;
  final int? familyAdults;
  final int? familyChildren;
  final int? youngestChildAge;
  final bool familyHasStroller;
  final String? familyWalkingTolerance;
  final bool familyRestBreaks;
  final String? familyKidsInterest;
  final String? launchTripType;
  final String? launchPace;

  const TripPlannerPage({
    super.key,
    this.launchRouteId,
    this.launchSlugs,
    this.launchTitle,
    this.embedInShell = false,
    this.familyMode = false,
    this.familyAdults,
    this.familyChildren,
    this.youngestChildAge,
    this.familyHasStroller = false,
    this.familyWalkingTolerance,
    this.familyRestBreaks = false,
    this.familyKidsInterest,
    this.launchTripType,
    this.launchPace,
  });

  @override
  ConsumerState<TripPlannerPage> createState() => _TripPlannerPageState();
}

class _TripPlannerPageState extends ConsumerState<TripPlannerPage> {
Future<void> _checkNextStopReminder(
  List<VisitStopView> stops,
) async {
  if (!_timelineTracking || stops.isEmpty) {
    return;
  }

  final now = DateTime.now();

  final currentMinutes =
      now.hour * 60 + now.minute;

  for (final stop in stops) {
    final stopMinutes =
        _clockTextToMinutes(stop.time);

    if (stopMinutes == null) {
      continue;
    }

    final remainingMinutes =
        stopMinutes - currentMinutes;

    if (remainingMinutes < 0) {
      continue;
    }

    if (remainingMinutes >
        _nextStopReminderMinutes) {
      continue;
    }

    final notificationKey =
        '${stop.time}|${stop.title}';

    if (_nextStopNotificationsShown
        .contains(notificationKey)) {
      return;
    }

    _nextStopNotificationsShown.add(
      notificationKey,
    );

    final stopName =
        _isArabic &&
                stop.titleAr.trim().isNotEmpty
            ? stop.titleAr
            : stop.title;

    final notificationShown =
        await VisitReminderService
            .showNextStopReminder(
      stopName: stopName,
      stopTime: stop.time,
      isArabic: _isArabic,
    );

    if (mounted && notificationShown) {
      setState(() {
        _inAppNotifications.insert(
          0,
         {
  'type': 'next_stop',
  'title': _t(
    'Next stop 📍',
    'المحطة القادمة 📍',
  ),
            'body': _t(
              '$stopName — scheduled for ${stop.time}.',
              '$stopName — موعد الزيارة الساعة ${stop.time}.',
            ),
          },
        );
      });
    }

    return;
  }
}


Future<void> _checkArrivalReminders(
  List<VisitStopView> stops,
  List<TimelineStopStatus> statuses,
) async {
  if (!_timelineTracking ||
      stops.isEmpty ||
      statuses.isEmpty) {
    return;
  }

  final count = stops.length < statuses.length
      ? stops.length
      : statuses.length;

  for (var i = 0; i < count; i++) {
    if (statuses[i] !=
        TimelineStopStatus.arrived) {
      continue;
    }

    final stop = stops[i];

    final notificationKey =
        '$i|${stop.title}|${stop.lat}|${stop.lng}';

    if (_arrivalNotificationsShown
        .contains(notificationKey)) {
      continue;
    }

    // نسجلها قبل await حتى لا تتكرر
    // إذا وصل تحديث GPS آخر بسرعة.
    _arrivalNotificationsShown.add(
      notificationKey,
    );

    final stopName =
        _isArabic &&
                stop.titleAr.trim().isNotEmpty
            ? stop.titleAr
            : stop.title;

    final notificationShown =
        await VisitReminderService
            .showArrivalReminder(
      stopName: stopName,
      isArabic: _isArabic,
    );

    if (mounted && notificationShown) {
      setState(() {
        _inAppNotifications.insert(
          0,
          {
            'type': 'arrival',
            'title': _t(
              'You arrived ✅',
              'وصلت إلى المحطة ✅',
            ),
            'body': _t(
              'You arrived at $stopName. You can now start exploring the landmark.',
              'وصلت إلى $stopName. يمكنك الآن بدء استكشاف المعلم.',
            ),
          },
        );
      });
    }
  }
}


Future<void> _maybeShowWeatherAlert(
  Map<String, dynamic>? weather,
) async {
  if (weather == null) {
    return;
  }

  final currentRaw = weather['current'];

  if (currentRaw is! Map) {
    return;
  }

  final current =
      Map<String, dynamic>.from(currentRaw);

  final temperatureRaw =
      current['temperature'];

  final double? temperature =
      temperatureRaw is num
          ? temperatureRaw.toDouble()
          : double.tryParse(
              temperatureRaw?.toString() ?? '',
            );

  if (temperature == null) {
    return;
  }

  // لا يوجد داعي لإشعار إذا كان الجو طبيعيًا.
 

  final prefs =
      await SharedPreferences.getInstance();

  final now = DateTime.now();

  final today =
      '${now.year}-'
      '${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';

  const notificationDateKey =
      'trip_planner_weather_alert_date';

  final lastShownDate =
      prefs.getString(
    notificationDateKey,
  );

  // أخذ إشعار Weather اليوم بالفعل.
  if (lastShownDate == today) {
    return;
  }

  final isArabic =
      ref.read(authLanguageProvider) ==
          AuthLanguage.ar;

  final notificationShown =
      await VisitReminderService
          .showWeatherAlert(
    temperature: temperature,
    isArabic: isArabic,
  );

  if (!notificationShown) {
    return;
  }

  // لا نعيده مرة ثانية خلال نفس اليوم.
  await prefs.setString(
    notificationDateKey,
    today,
  );

  if (!mounted) {
    return;
  }

  final isHot = temperature >= 35;
final isCool = temperature <= 15;

setState(() {
  _inAppNotifications.insert(
    0,
    {
      'type': 'weather',

      'title': isArabic
          ? isHot
              ? 'طقس حار اليوم ☀️'
              : isCool
                  ? 'الجو بارد اليوم 🧥'
                  : 'تحديث الطقس اليوم 🌤️'
          : isHot
              ? 'Hot weather today ☀️'
              : isCool
                  ? 'Cool weather today 🧥'
                  : 'Weather update today 🌤️',

      'body': isArabic
          ? isHot
              ? 'درجة الحرارة الآن ${temperature.round()}°C. احرص على شرب الماء وأخذ فترات راحة في الظل.'
              : isCool
                  ? 'درجة الحرارة الآن ${temperature.round()}°C. يفضل اصطحاب ملابس دافئة أثناء جولتك.'
                  : 'درجة الحرارة الآن ${temperature.round()}°C. الطقس مناسب للجولة، استمتع بزيارتك.'
          : isHot
              ? 'It is ${temperature.round()}°C now. Stay hydrated and take breaks in the shade.'
              : isCool
                  ? 'It is ${temperature.round()}°C now. Consider taking something warm for your tour.'
                  : 'It is ${temperature.round()}°C now. The weather looks good for your tour.',
    },
  );
});
}


  final _auth = AuthService();
  final _cache = OfflineCacheService();

  final GlobalKey _mapSectionKey = GlobalKey();

String? _focusedServiceType;
int _focusedServiceNonce = 0;
  late Future<VisitPlanView?> _visitPlanFuture;
  String? _selectedRouteId;
  String _userRole = 'visitor';
  List<String>? _savedSlugs;
  String? _savedPlanTitle;
  bool _timelineTracking = false;
  LatLng? _trackingPosition;
bool _demoTimelineActive = false;

final Set<String> _demoArrivalNotificationsShown =
    <String>{};

final Set<String> _demoNextStopNotificationsShown =
    <String>{};

static const int _delayGraceMinutes = 10;

// مقدار الدقائق التي أُضيفت إلى مواعيد الجدول.
int _timelineShiftMinutes = 0;

// حتى لا يظهر سؤال التأخير أكثر من مرة خلال نفس الجولة.
bool _delayDecisionHandled = false;

  
  StreamSubscription<Position>? _positionSub;
  Timer? _trackingClock;
  List<TimelineStopStatus> _timelineStatuses = const [];
  final List<Map<String, String>> _inAppNotifications = [];

 final Set<String> _nextStopNotificationsShown = <String>{};

final Set<String> _arrivalNotificationsShown = <String>{};

static const int _nextStopReminderMinutes = 10;
  bool get _isSavedPlanView =>
      (_savedSlugs != null && _savedSlugs!.isNotEmpty) ||
      (_savedPlanTitle != null && _savedPlanTitle!.isNotEmpty);

  @override
  void initState() {
    super.initState();
    _selectedRouteId = widget.launchRouteId;
    _savedSlugs = widget.launchSlugs;
    _savedPlanTitle = widget.launchTitle;
    _visitPlanFuture = _loadVisitPlan();
    _loadUserRole();
  }

  @override
  void dispose() {
    _stopTimelineTracking();
    super.dispose();
  }

 void _updateTimelineStatuses(
  List<VisitStopView> stops,
) {
  final result = resolveTimelineStatuses(
    stopCoords: stops
        .map(
          (s) => LatLng(
            s.lat,
            s.lng,
          ),
        )
        .toList(),
    stopTimes: stops
        .map(
          (s) => s.time,
        )
        .toList(),
    userPosition: _trackingPosition,
  );

  if (!mounted) return;

  setState(() {
    _timelineStatuses =
        result.statuses;
  });

  if (_timelineTracking) {
    unawaited(
      _checkArrivalReminders(
        stops,
        result.statuses,
      ),
    );
  }
}



void _startDemoTimeline() {
  if (!mounted) return;

  setState(() {
    _demoTimelineActive = true;
    _demoArrivalNotificationsShown.clear();
    _demoNextStopNotificationsShown.clear();
  });
}

void _updateDemoTimeline(
  LatLng position,
  List<VisitStopView> stops,
) {
  if (!_demoTimelineActive ||
      stops.isEmpty ||
      !mounted) {
    return;
  }

  final result = resolveTimelineStatuses(
    stopCoords: stops
        .map(
          (s) => LatLng(
            s.lat,
            s.lng,
          ),
        )
        .toList(),
    stopTimes: stops
        .map((s) => s.time)
        .toList(),
    userPosition: position,
  );

  

 setState(() {
  _timelineStatuses = result.statuses;
});



unawaited(
  _checkDemoNextStopReminder(
    stops,
  ),
);

unawaited(
  _checkDemoArrivalReminders(
    stops,
    result.statuses,
  ),
);

}

Future<void> _checkDemoNextStopReminder(
  List<VisitStopView> stops,
) async {
  if (!_demoTimelineActive || stops.isEmpty) {
    return;
  }

  for (var i = 0; i < stops.length; i++) {
    final stop = stops[i];

    // نفس المفتاح المستخدم في Arrived.
    final arrivalKey =
        '$i|${stop.title}|${stop.lat}|${stop.lng}';

    // إذا وصلنا لهذه المحطة، ننتقل للي بعدها.
    if (_demoArrivalNotificationsShown.contains(arrivalKey)) {
      continue;
    }

    // هذه أول محطة لم نصل إليها = المحطة القادمة.
    final nextKey =
        '$i|${stop.title}|${stop.lat}|${stop.lng}';

    // إذا أرسلنا Next لهذه المحطة من قبل،
    // لا نكرر الإشعار.
    if (_demoNextStopNotificationsShown.contains(nextKey)) {
      return;
    }

    _demoNextStopNotificationsShown.add(nextKey);

    final stopName =
        _isArabic &&
                stop.titleAr.trim().isNotEmpty
            ? stop.titleAr
            : stop.title;

    final shown =
        await VisitReminderService.showNextStopReminder(
      stopName: stopName,
      stopTime: stop.time,
      isArabic: _isArabic,
    );

    if (!mounted || !shown) {
      return;
    }

    setState(() {
      _inAppNotifications.insert(
        0,
        {
          'type': 'next_stop',
          'title': _t(
            'Next stop 📍',
            'المحطة القادمة 📍',
          ),
          'body': _t(
            '$stopName — scheduled for ${stop.time}.',
            '$stopName — موعد الزيارة الساعة ${stop.time}.',
          ),
        },
      );
    });

    return;
  }
}

Future<void> _checkDemoArrivalReminders(
  List<VisitStopView> stops,
  List<TimelineStopStatus> statuses,
) async {
  final count =
      stops.length < statuses.length
          ? stops.length
          : statuses.length;

  for (var i = 0; i < count; i++) {
    if (statuses[i] !=
        TimelineStopStatus.arrived) {
      continue;
    }

    final stop = stops[i];

    final key =
        '$i|${stop.title}|${stop.lat}|${stop.lng}';

    if (_demoArrivalNotificationsShown
        .contains(key)) {
      continue;
    }

    _demoArrivalNotificationsShown.add(key);

    final stopName =
        _isArabic &&
                stop.titleAr.trim().isNotEmpty
            ? stop.titleAr
            : stop.title;

    final shown =
        await VisitReminderService
            .showArrivalReminder(
      stopName: stopName,
      isArabic: _isArabic,
    );

    if (!mounted || !shown)  continue;

    setState(() {
      _inAppNotifications.insert(
        0,
        {
          'type': 'arrival',
          'title': _t(
            'You arrived ✅',
            'وصلت إلى المحطة ✅',
          ),
          'body': _t(
            'You arrived at $stopName.',
            'وصلت إلى $stopName.',
          ),
        },
      );
    });
  }
}

void _finishDemoTimeline(
  List<VisitStopView> stops,
) {
  if (!mounted) return;

  setState(() {
  _demoTimelineActive = false;
  _demoArrivalNotificationsShown.clear();
  _demoNextStopNotificationsShown.clear();
});

  // نرجع مباشرة لحساب الـTimeline الحقيقي.
  _updateTimelineStatuses(stops);
}

 Future<void> _toggleTimelineTracking(
  List<VisitStopView> stops,
) async {
  // إيقاف التتبع إذا كان يعمل.
  if (_timelineTracking) {
    _stopTimelineTracking();

    setState(() {
      _timelineTracking = false;
    });

    _updateTimelineStatuses(stops);
    return;
  }

  if (stops.isEmpty) {
    return;
  }

  // فحص إذن الموقع.
  var permission =
      await Geolocator.checkPermission();

  if (permission ==
      LocationPermission.denied) {
    permission =
        await Geolocator.requestPermission();
  }

  if (permission ==
          LocationPermission.denied ||
      permission ==
          LocationPermission.deniedForever) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _t(
            'Location permission is required for timeline tracking.',
            'إذن الموقع مطلوب لتتبع الجدول الزمني.',
          ),
        ),
      ),
    );

    return;
  }

  Position? currentPosition;
  var roadMinutes = 0;

  // الحصول على موقع المستخدم وحساب مدة الطريق.
  try {
    currentPosition =
        await Geolocator.getCurrentPosition(
      desiredAccuracy:
          LocationAccuracy.medium,
    );

    roadMinutes =
        await _getRoadMinutesToFirstStop(
      currentPosition: currentPosition,
      firstStop: stops.first,
    );
  } catch (_) {
    // إذا فشل الموقع أو الطريق،
    // يبقى roadMinutes = 0.
  }

  if (!mounted) return;

  var effectiveStops = stops;

  final delayMinutes =
      _calculateExpectedArrivalDelayMinutes(
    stops,
    roadMinutes,
  );

  // إظهار السؤال إذا تجاوز التأخير مدة السماح.
  if (!_delayDecisionHandled &&
      delayMinutes >
          _delayGraceMinutes) {
    final shouldUpdateTimes =
    await _showDelayDialog(
  delayMinutes,
  roadMinutes,
);

await Future.delayed(
  const Duration(milliseconds: 250),
);

if (!mounted) return;

    setState(() {
      _delayDecisionHandled = true;

      if (shouldUpdateTimes) {
        _timelineShiftMinutes =
            delayMinutes;
      }
    });

    if (shouldUpdateTimes) {
      effectiveStops =
          _shiftTimelineStops(
        stops,
        delayMinutes,
      );

      final expectedStart =
          effectiveStops.first.time;

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text(
            _t(
              'Schedule updated. '
              'The first stop now starts at '
              '$expectedStart. ',
              
              'تم تحديث الجدول. '
              'تبدأ المحطة الأولى الآن الساعة '
              '$expectedStart   .',
            ),
          ),
        ),
      );
    }
  }

  setState(() {
    _timelineTracking = true;

    if (currentPosition != null) {
      _trackingPosition = LatLng(
        currentPosition.latitude,
        currentPosition.longitude,
      );
    }
  });

  _updateTimelineStatuses(
    effectiveStops,
  );

  unawaited(
  _checkNextStopReminder(
    effectiveStops,
  ),
);

  final notificationShown =
      await VisitReminderService
          .startWaterReminder(
    isArabic: _isArabic,
  );

  if (mounted && notificationShown) {
    setState(() {
      _inAppNotifications.insert(
        0,
      {
  'type': 'water',
  'title': _t(
    'Time to hydrate 💧',
    'وقت شرب الماء 💧',
  ),
          'body': _t(
            'Take a short break and drink some water to continue your tour refreshed.',
            'خذ استراحة قصيرة واشرب بعض الماء لتكمل جولتك بنشاط.',
          ),
        },
      );
    });
  }

  _positionSub =
      Geolocator.getPositionStream(
    locationSettings:
        const LocationSettings(
      accuracy: LocationAccuracy.medium,
      distanceFilter: 30,
    ),
  ).listen((position) {
    if (!mounted) return;

    setState(() {
      _trackingPosition = LatLng(
        position.latitude,
        position.longitude,
      );
    });

    _updateTimelineStatuses(
      effectiveStops,
    );
  });

  _trackingClock = Timer.periodic(
  const Duration(minutes: 1),
  (_) {
    if (!mounted ||
        !_timelineTracking) {
      return;
    }

    _updateTimelineStatuses(
      effectiveStops,
    );

    unawaited(
      _checkNextStopReminder(
        effectiveStops,
      ),
    );
  },
);
}

 void _stopTimelineTracking() {
  _positionSub?.cancel();
  _positionSub = null;

  _trackingClock?.cancel();
  _trackingClock = null;

  _nextStopNotificationsShown.clear();
  _arrivalNotificationsShown.clear();

  unawaited(
    VisitReminderService.cancelWaterReminder(),
  );
}

  Widget _familyProfileBanner() {
    if (!widget.familyMode) {
      return const SizedBox.shrink();
    }

    final palette = context.palette;
    final accent = AppColors.familyAccent;
    final adults = widget.familyAdults ?? 2;
    final children = widget.familyChildren ?? 0;

    String walkingLabel() {
      switch (widget.familyWalkingTolerance) {
        case 'low':
          return _t('Very easy walking', 'مشي سهل جداً');
        case 'moderate':
          return _t('Moderate walking', 'مشي متوسط');
        default:
          return _t('Easy walking', 'مشي مريح');
      }
    }

    String kidsInterestLabel() {
      switch (widget.familyKidsInterest) {
        case 'nature':
          return _t('Nature', 'طبيعة');
        case 'history':
          return _t('History', 'تاريخ');
        case 'fun':
          return _t('Fun & light', 'مرح وخفيف');
        default:
          return _t('Mixed interests', 'اهتمامات متنوعة');
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: accent.withValues(alpha: 0.24),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.family_restroom_rounded,
                color: accent,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  _t(
                    'Family profile applied',
                    'تم تطبيق بيانات العائلة',
                  ),
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
              ),
              TextButton(
                onPressed: () =>
                    context.push('/family/planner'),
                child: Text(
                  _t('Edit', 'تعديل'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _pill(
                _t('Adults', 'بالغون'),
                '$adults',
                accent,
              ),
              _pill(
                _t('Children', 'أطفال'),
                '$children',
                accent,
              ),
              if (children > 0 &&
                  widget.youngestChildAge != null)
                _pill(
                  _t('Youngest', 'الأصغر'),
                  _t(
                    '${widget.youngestChildAge}y',
                    '${widget.youngestChildAge} سنة',
                  ),
                  accent,
                ),
              _pill(
                _t('Walking', 'المشي'),
                walkingLabel(),
                accent,
              ),
              _pill(
                _t('Kids', 'الأطفال'),
                kidsInterestLabel(),
                accent,
              ),
              if (widget.familyHasStroller)
                _pill(
                  _t('Stroller', 'عربة'),
                  _t('Yes', 'نعم'),
                  accent,
                ),
              if (widget.familyRestBreaks)
                _pill(
                  _t('Breaks', 'استراحات'),
                  _t('Preferred', 'مفضلة'),
                  accent,
                ),
            ],
          ),
        ],
      ),
    );
  }


  Future<void> _loadUserRole() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) return;
    final response = await _auth.getProfile(token);
    if (!mounted) return;
    if (response.statusCode == 200 && response.data is Map) {
      final data = Map<String, dynamic>.from(response.data as Map);
      final profile = data['profile'] as Map<String, dynamic>?;
      setState(() {
        _userRole = (profile?['role'] ?? 'visitor').toString();
      });
    }
  }

  Future<VisitPlanView?> _loadVisitPlan({String? routeId}) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) return null;

    // Fetch the plan and the current weather together so the Hub and
    // Trip Planner always display the same live temperature.
    final responses = await Future.wait([
      _auth.getVisitPlan(
        token,
        routeId: routeId ?? _selectedRouteId,
        tripType: widget.launchTripType,
        pace: widget.launchPace,
        familyMode: widget.familyMode,
        familyAdults: widget.familyAdults,
        familyChildren: widget.familyChildren,
        youngestChildAge: widget.youngestChildAge,
        familyHasStroller: widget.familyHasStroller,
        familyWalkingTolerance: widget.familyWalkingTolerance,
        familyRestBreaks: widget.familyRestBreaks,
        familyKidsInterest: widget.familyKidsInterest,
      ),
      _auth.getWeather(token),
    ]);

    final response = responses[0];
    final weatherResponse = responses[1];

    if (response.statusCode == 200 && response.data is Map) {
      final data = Map<String, dynamic>.from(response.data as Map);

      if (data['plan'] is Map &&
          weatherResponse.statusCode == 200 &&
          weatherResponse.data is Map) {
        final planData =
            Map<String, dynamic>.from(data['plan'] as Map);
        final weatherEnvelope =
            Map<String, dynamic>.from(weatherResponse.data as Map);

        if (weatherEnvelope['weather'] is Map) {
          final freshWeather = Map<String, dynamic>.from(
            weatherEnvelope['weather'] as Map,
          );

          // PlannerWeatherBanner expects planNote. Use the fresh travel
          // insight so its text and temperature are from the same request.
          if (freshWeather['travelInsight'] is Map) {
            final planNote = Map<String, dynamic>.from(
              freshWeather['travelInsight'] as Map,
            );
            planNote['outdoorScore'] = freshWeather['outdoorScore'];
            if (freshWeather['current'] is Map) {
              final current = Map<String, dynamic>.from(
                freshWeather['current'] as Map,
              );
              planNote['icon'] = current['icon'];
              planNote['temperature'] = current['temperature'];
            }
            freshWeather['planNote'] = planNote;
          }

          planData['weather'] = freshWeather;
          data['plan'] = planData;
        }
      }

     await _cache.cacheVisitPlan(data);

final plan =
    VisitPlanView.fromJson(data);

_selectedRouteId ??=
    plan.selectedRouteId;

// فحص الطقس عند فتح Trip Planner.
unawaited(
  _maybeShowWeatherAlert(
    plan.weather,
  ),
);

return plan;
    }

    final cached = await _cache.getVisitPlan();
    if (cached != null) {
      final plan = VisitPlanView.fromJson(cached);
      _selectedRouteId ??= plan.selectedRouteId;
      return plan;
    }
    return null;
  }

Future<void> _refresh() async {
  // إيقاف GPS والمؤقت وتذكير الماء.
  _stopTimelineTracking();

  if (!mounted) return;

  setState(() {

    _focusedServiceType = null;
_focusedServiceNonce = 0;
    // إرجاع التتبع إلى وضعه الأصلي.
    _timelineTracking = false;
    _trackingPosition = null;
    _timelineStatuses = const [];

    // إرجاع مواعيد الجدول الأصلية.
    _timelineShiftMinutes = 0;

    // السماح بظهور سؤال التأخير من جديد.
    _delayDecisionHandled = false;

    // مسح إشعارات الجولة الحالية.
    _inAppNotifications.clear();

    // إعادة تحميل الخطة.
    _visitPlanFuture = _loadVisitPlan(
      routeId: _selectedRouteId,
    );
  });

  await _visitPlanFuture;
}

  bool get _isArabic => ref.watch(authLanguageProvider) == AuthLanguage.ar;
  String _t(String en, String ar) => _isArabic ? ar : en;
  RoleExperience get _roleExp => experienceForRole(_userRole);


  String _serviceTypeLabel(
  String serviceType,
) {
  switch (serviceType) {
    case 'hospital':
      return _t(
        'nearby hospitals',
        'المستشفيات القريبة',
      );

    case 'pharmacy':
      return _t(
        'nearby pharmacies',
        'الصيدليات القريبة',
      );

    case 'police':
      return _t(
        'nearby police stations',
        'مراكز الشرطة القريبة',
      );

    default:
      return _t(
        'essential services',
        'الخدمات الأساسية',
      );
  }
}

  RouteVariantView? _resolveSelectedRoute(VisitPlanView plan) {
    var selected = plan.selectedRoute(_selectedRouteId) ??
        plan.defaultRoute ??
        (plan.routeOptions.isNotEmpty ? plan.routeOptions.first : null);

    if (_savedSlugs != null && _savedSlugs!.isNotEmpty) {
      selected = _buildSavedRoute(
        plan,
        selected,
        _savedSlugs!,
        _savedPlanTitle ?? '',
      );
    }
    return selected;
  }

  RouteVariantView _buildSavedRoute(
    VisitPlanView plan,
    RouteVariantView? base,
    List<String> slugs,
    String title,
  ) {
    final pool = <LandmarkView>[
      ...plan.landmarks,
      for (final route in plan.routeOptions) ...route.landmarks,
    ];
    final seen = <String>{};
    final ordered = <LandmarkView>[];
    for (final slug in slugs) {
      LandmarkView? match;
      for (final lm in pool) {
        if (lm.slug == slug) {
          match = lm;
          break;
        }
      }
      if (match != null && seen.add(match.id)) {
        ordered.add(match);
      }
    }

    if (ordered.isEmpty && base != null) {
      final slugSet = slugs.toSet();
      ordered.addAll(base.landmarks.where((lm) => slugSet.contains(lm.slug)));
    }

    final points = ordered.map((lm) => LatLng(lm.lat, lm.lng)).toList();
    final accent = base?.accent ?? const Color(0xFF4FD1C5);
    final displayTitle = title.isNotEmpty
        ? title
        : (base != null ? base.localizedTitle(_isArabic) : _t('Saved plan', 'خطة محفوظة'));

    return RouteVariantView(
      id: base?.id ?? 'saved-plan',
      title: displayTitle,
      titleAr: displayTitle,
      summary: base?.localizedSummary(_isArabic) ?? plan.summary,
      summaryAr: base?.summaryAr ?? plan.summaryAr,
      accent: accent,
      points: base != null && base.points.length >= 2 ? base.points : points,
      landmarks: ordered.isNotEmpty ? ordered : (base?.landmarks ?? const []),
     itinerary: base?.itinerary.isNotEmpty == true
    ? base!.itinerary
    : plan.itinerary,
experiences: base?.experiences.isNotEmpty == true
    ? base!.experiences
    : plan.experiences,
durationLabel: base?.durationLabel ?? plan.durationLabel,
      budgetLabel: base?.budgetLabel ?? plan.budgetLabel,
      paceLabel: base?.paceLabel ?? plan.paceLabel,
      isDefault: true,
    );
  }

  Widget _savedPlanBanner() {
    if (!_isSavedPlanView) return const SizedBox.shrink();
    final palette = context.palette;
    final label = _savedPlanTitle?.isNotEmpty == true
        ? _savedPlanTitle!
        : _t('Saved plan', 'خطة محفوظة');
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: AppSurface.accentCard(context, palette.primary, radius: 16),
      child: Row(
        children: [
          Icon(Icons.bookmark_rounded, color: palette.primary, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t('Viewing saved plan', 'عرض خطة محفوظة'),
                  style: TextStyle(
                    color: palette.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.map_rounded, color: palette.primary, size: 20),
        ],
      ),
    );
  }

  Future<void> _savePlan(VisitPlanView plan, RouteVariantView? selected) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('Sign in to save plans.', 'سجّل الدخول لحفظ الخطط.'))),
      );
      return;
    }

    final slugs = (selected?.landmarks ?? const <LandmarkView>[])
        .map((l) => l.slug)
        .where((s) => s.isNotEmpty)
        .toList();
    if (slugs.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('No landmarks to save.', 'لا توجد معالم للحفظ.'))),
      );
      return;
    }

    final title = _isArabic && plan.titleAr.isNotEmpty ? plan.titleAr : plan.title;
    String? savedNotes;

    if (widget.familyMode) {
      final familyPayload = <String, dynamic>{
        'familyMode': true,
        'adults': widget.familyAdults ?? 2,
        'children': widget.familyChildren ?? 0,
        'youngestAge': widget.youngestChildAge ?? 18,
        'stroller': widget.familyHasStroller,
        'walkingTolerance':
            widget.familyWalkingTolerance ?? 'easy',
        'restBreaks': widget.familyRestBreaks,
        'kidsInterest':
            widget.familyKidsInterest ?? 'mixed',
        'tripType': widget.launchTripType ?? 'family',
        'pace': widget.launchPace ?? 'easy',
      };

      final encoded = base64Url.encode(
        utf8.encode(jsonEncode(familyPayload)),
      );

      savedNotes = 'family-json:$encoded';
    }

    final response = await _auth.saveTripPlan(
      token,
      title: title,
      landmarkSlugs: slugs,
      routeId: selected?.id,
      notes: savedNotes,
    );

    if (!mounted) return;
    if (response.statusCode == 201) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('Plan saved.', 'تم حفظ الخطة.'))),
      );
    } else {
      final err = (response.data is Map ? response.data['error'] : null)?.toString() ??
          _t('Could not save plan.', 'تعذّر حفظ الخطة.');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PlannerLaunchRequest?>(plannerLaunchProvider, (previous, next) {
      if (next == null) return;
      setState(() {
        _selectedRouteId = next.routeId ?? _selectedRouteId;
        if (next.slugs != null && next.slugs!.isNotEmpty) {
          _savedSlugs = next.slugs;
          _savedPlanTitle = next.title;
        } else {
          _savedSlugs = null;
          _savedPlanTitle = next.title;
        }
      });
      _refresh();
    });



    ref.listen<EssentialServiceMapRequest?>(
  essentialServiceMapRequestProvider,
  (previous, next) {
    if (next == null || !mounted) {
      return;
    }

    setState(() {
      _focusedServiceType =
          next.serviceType;

      _focusedServiceNonce =
          next.nonce;
    });

    WidgetsBinding.instance
        .addPostFrameCallback((_) {
      if (!mounted) return;

      final mapContext =
          _mapSectionKey.currentContext;

      if (mapContext != null) {
        Scrollable.ensureVisible(
          mapContext,
          duration:
              const Duration(milliseconds: 650),
          curve: Curves.easeInOut,
          alignment: 0.05,
        );
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _t(
                'Showing ${_serviceTypeLabel(next.serviceType)} on the map.',
                'تم عرض ${_serviceTypeLabel(next.serviceType)} على الخريطة.',
              ),
            ),
          ),
        );
    });
  },
);

    return FutureBuilder<VisitPlanView?>(
        future: _visitPlanFuture,
        builder: (context, snapshot) {
          final palette = context.palette;
          if (snapshot.connectionState != ConnectionState.done) {
            return Scaffold(
              backgroundColor: palette.background,
              body: const Center(child: CircularProgressIndicator()),
            );
          }
          final plan = snapshot.data;
          if (plan == null) {
            return Scaffold(
              backgroundColor: palette.background,
              appBar: _plannerAppBar(context),
              body: _emptyState(
                _t('Sign in to view your visit plan.', 'سجّل الدخول لعرض خطة زيارتك.'),
              ),
            );
          }
          if (plan.isEmpty) {
            return Scaffold(
              backgroundColor: palette.background,
              appBar: _plannerAppBar(context),
              body: _emptyState(
                plan.summary.isNotEmpty
                    ? plan.summary
                    : _t(
                        'No landmarks found for your location. Add data in the database.',
                        'لا توجد معالم لموقعك. أضف البيانات في قاعدة البيانات.',
                      ),
              ),
            );
          }

          final selected = _resolveSelectedRoute(plan);

final baseTimelineStops = selected == null
    ? plan.itinerary
    : (selected.itinerary.isNotEmpty
        ? selected.itinerary
        : plan.itinerary);

final timelineStops = _shiftTimelineStops(
  baseTimelineStops,
  _timelineShiftMinutes,
);


final totalDuration =
    _calculateTimelineDuration(timelineStops, _isArabic);

final totalCost =
    _calculateTimelineCost(timelineStops, _isArabic);




final selectedExperiences =
    selected == null ? plan.experiences : selected.experiences;

          return Scaffold(
            backgroundColor: palette.background,
            appBar: _plannerAppBar(
              context,
              plan: plan,
              selected: selected,
            ),
            body: RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              children: [
                _savedPlanBanner(),
                if (widget.familyMode) ...[
                  _familyProfileBanner(),
                  const SizedBox(height: 14),
                ],
                _glassCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isArabic && plan.titleAr.isNotEmpty
                            ? plan.titleAr
                            : plan.title,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _isArabic && plan.summaryAr.isNotEmpty
                            ? plan.summaryAr
                            : plan.summary,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                      if (plan.hasMeta) ...[
                        const SizedBox(height: 14),
                        _statsRow(plan, selected?.accent ?? palette.primary),
                      ],
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _pill(
                            _t('Duration', 'المدة'),
                            _isArabic && plan.durationLabelAr.isNotEmpty
                                ? plan.durationLabelAr
                                : plan.durationLabel,
                            selected?.accent ?? palette.primary,
                          ),
                          _pill(
                            _t('Budget', 'الميزانية'),
                            _isArabic && plan.budgetLabelAr.isNotEmpty
                                ? plan.budgetLabelAr
                                : plan.budgetLabel,
                            selected?.accent ?? palette.primary,
                          ),
                          _pill(
                            _t('Pace', 'الإيقاع'),
                            _isArabic && plan.paceLabelAr.isNotEmpty
                                ? plan.paceLabelAr
                                : plan.paceLabel,
                            selected?.accent ?? palette.primary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (plan.weather != null) ...[
                  const SizedBox(height: 14),
                  PlannerWeatherBanner(
                    weather: plan.weather!,
                    isArabic: _isArabic,
                    accent: selected?.accent ?? palette.primary,
                  ),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  height: 170,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: plan.routeOptions.length,
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final route = plan.routeOptions[index];
                      final selectedFlag =
                          selected != null && route.id == selected.id;
                      return _routeChip(
                        route: route,
                        selected: selectedFlag,
onTap: () {
  // إيقاف GPS والمؤقت الخاص بالراوت السابق.
  _stopTimelineTracking();

  setState(() {
    // اختيار الراوت الجديد.
    _selectedRouteId = route.id;

    // التتبع غير مفعّل في الراوت الجديد.
    _timelineTracking = false;
    _trackingPosition = null;

    // مسح حالات الراوت السابق حتى تُحسب حالات الراوت الجديد.
    _timelineStatuses = const [];

    // إرجاع مواعيد الراوت الجديد الأصلية.
    _timelineShiftMinutes = 0;
    _delayDecisionHandled = false;

    // إلغاء فلترة خدمات الطوارئ عند تغيير الراوت.
    _focusedServiceType = null;
    _focusedServiceNonce = 0;
  });
},
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
               SizedBox(
  key: _mapSectionKey,
  height: 560,
  child: selected == null
                      ? _glassCard(
                          child: Center(
                            child: Text(
                              _t('No route options available.',
                                  'لا توجد مسارات متاحة.'),
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        )
                      : _ProfessionalRouteMap(
                          route: selected,
                          fallbackCenter: plan.mapCenter,
                          tripStart: plan.tripStart,
                          essentialServices: plan.essentialServices,
                          vendorShops: plan.vendorShops,
                          isArabic: _isArabic,
onDemoStarted: () {
  _startDemoTimeline();
},

onDemoPositionChanged: (position) {
  _updateDemoTimeline(
    position,
    timelineStops,
  );
},

onDemoFinished: () {
  _finishDemoTimeline(
    timelineStops,
  );
},

                          focusServiceType:
    _focusedServiceType,
focusNonce:
    _focusedServiceNonce,
                          onLandmarkTap: (landmark) {
                            if (landmark.slug.isNotEmpty) {
                              context.push('/landmark', extra: landmark);
                            }
                          },
                          onVendorShopTap: (shop) {
                            context.push('/vendor-shop/${shop.id}');
                          },
                        ),
                ),
                const SizedBox(height: 12),
                if (selectedExperiences.isNotEmpty) ...[
  _experiencesCard(selectedExperiences, _isArabic),
  const SizedBox(height: 12),
],
                RoleTipsCard(
                  experience: _roleExp,
                  isArabic: _isArabic,
                  sectionTitle: _t('Planner tips', 'نصائح المخطط'),
                ),
                const SizedBox(height: 12),
               _timelineCard(
  timelineStops,
  _isArabic,
  _roleExp,
  totalDuration: totalDuration,
  totalCost: totalCost,
  onToggleTracking: () => _toggleTimelineTracking(timelineStops),
),
              ],
            ),
            ),
          );
        },
      );
  }

  PreferredSizeWidget _plannerAppBar(
    BuildContext context, {
    VisitPlanView? plan,
    RouteVariantView? selected,
  }) {
    final palette = context.palette;
    final isMobile = MediaQuery.sizeOf(context).width < 700;

    Future<void> setReminder() async {
      if (plan == null) return;

      await VisitReminderService.scheduleTourStart(
        after: const Duration(hours: 1),
        title: _isArabic && plan.titleAr.isNotEmpty
            ? plan.titleAr
            : plan.title,
        isArabic: _isArabic,
      );

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t(
              'Reminder set for 1 hour.',
              'تم ضبط التذكير بعد ساعة.',
            ),
          ),
        ),
      );
    }

    Future<void> openPreferences() async {
      await context.push('/visits/preferences');
      await _refresh();
    }

    void sharePlan() {
      if (plan == null || selected == null) return;

      final slugs = selected.landmarks
          .map((landmark) => landmark.slug)
          .where((slug) => slug.isNotEmpty)
          .toList();

      PlanShareSheet.show(
        context,
        title: _isArabic && plan.titleAr.isNotEmpty
            ? plan.titleAr
            : plan.title,
        slugs: slugs,
        routeId: selected.id,
        isArabic: _isArabic,
      );
    }

    void toggleLanguage() {
      ref.read(authLanguageProvider.notifier).state =
          _isArabic ? AuthLanguage.en : AuthLanguage.ar;
    }

    return AppBar(
      backgroundColor: palette.background,
      foregroundColor: palette.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      automaticallyImplyLeading: !widget.embedInShell,
      leading: widget.embedInShell
          ? null
          : IconButton(
              onPressed: () =>
                  safeBack(context, fallbackRoute: '/visits'),
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: _t('Back', 'رجوع'),
            ),
      titleSpacing: widget.embedInShell
          ? (isMobile ? 56 : 72)
          : NavigationToolbar.kMiddleSpacing,
      title: isMobile
          ? null
          : Text(
              _roleExp.plannerTitle(_isArabic),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
      actions: [
        if (plan != null && isMobile)
          Padding(
            padding: EdgeInsetsDirectional.only(
              end: widget.embedInShell ? 54 : 6,
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.qr_code_2_rounded),
                    tooltip: _t(
                      'Share plan link / QR',
                      'مشاركة رابط الخطة / QR',
                    ),
                    onPressed: selected == null ? null : sharePlan,
                  ),
                  IconButton(
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    tooltip: _t('Scan QR', 'مسح QR'),
                    onPressed: () => context.push('/qr-scan'),
                  ),
                  PopupMenuButton<String>(
                    tooltip: _t('More options', 'خيارات إضافية'),
                    icon: const Icon(Icons.settings_rounded),
                    onSelected: (value) async {
                      switch (value) {
                        case 'language':
                          toggleLanguage();
                          break;
                        case 'reminder':
                          await setReminder();
                          break;
                        case 'preferences':
                          await openPreferences();
                          break;
                        case 'save':
                          await _savePlan(plan, selected);
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem<String>(
                        value: 'language',
                        child: ListTile(
                          dense: true,
                          leading: const Icon(Icons.language_rounded),
                          title: Text(
                            _isArabic ? 'English' : 'العربية',
                          ),
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'reminder',
                        child: ListTile(
                          dense: true,
                          leading: const Icon(Icons.alarm_rounded),
                          title: Text(
                            _t('Tour reminder', 'تذكير الجولة'),
                          ),
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'preferences',
                        child: ListTile(
                          dense: true,
                          leading: const Icon(Icons.tune_rounded),
                          title: Text(
                            _t('Preferences', 'التفضيلات'),
                          ),
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'save',
                        child: ListTile(
                          dense: true,
                          leading: const Icon(Icons.bookmark_add_outlined),
                          title: Text(
                            _t('Save plan', 'حفظ الخطة'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          )
        else if (plan != null) ...[
          IconButton(
            icon: const Icon(Icons.qr_code_2_rounded),
            tooltip: _t(
              'Share plan link / QR',
              'مشاركة رابط الخطة / QR',
            ),
            onPressed: selected == null ? null : sharePlan,
          ),
          IconButton(
            icon: const Icon(Icons.alarm_rounded),
            tooltip: _t('Tour reminder', 'تذكير الجولة'),
            onPressed: setReminder,
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_scanner_rounded),
            tooltip: _t('Scan QR', 'مسح QR'),
            onPressed: () => context.push('/qr-scan'),
          ),
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: _t('Preferences', 'التفضيلات'),
            onPressed: openPreferences,
          ),
          IconButton(
            icon: const Icon(Icons.bookmark_add_outlined),
            tooltip: _t('Save plan', 'حفظ الخطة'),
            onPressed: () => _savePlan(plan, selected),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 4),
            child: AppTopControls(compact: true),
          ),
        ] else if (!isMobile)
          const Padding(
            padding: EdgeInsets.only(right: 4),
            child: AppTopControls(compact: true),
          ),
      ],
    );
  }

  Widget _glassCard(
      {required Widget child,
      EdgeInsetsGeometry padding = const EdgeInsets.all(18)}) {
    return Container(
      padding: padding,
      decoration: AppSurface.card(context,radius: 24),
      child: child,
    );
  }

  Widget _routeChip({
    required RouteVariantView route,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final palette = context.palette;
    final accent = route.accent;
    final title = route.localizedTitle(_isArabic);
    final summary = route.localizedSummary(_isArabic);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        width: 258,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.12)
              : palette.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
              color: selected
                  ? accent.withValues(alpha: 0.45)
                  : palette.borderLight),
          boxShadow: selected ? AppSurface.softShadow(context) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                    width: 16,
                    height: 16,
                    decoration:
                        BoxDecoration(color: accent, shape: BoxShape.circle)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700),
                  ),
                ),
                if (selected)
                  Icon(Icons.check_circle_rounded,
                      color: accent, size: 18),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              summary,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 12,
                  height: 1.35),
            ),
            const Spacer(),
            Row(
              children: [
                _miniTag(route.landmarks.length.toString(),
                    _t('Landmarks', 'معالم')),
                const SizedBox(width: 8),
                _miniTag(
                    route.landmarks.length.toString(), _t('Stops', 'محطات')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniTag(String value, String label) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.borderLight),
      ),
      child: Text(
        '$value $label',
        style: TextStyle(
            color: palette.textPrimary, fontSize: 10, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _emptyState(String message) {
    final palette = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: palette.textSecondary,
            fontSize: 14,
            height: 1.5,
          ),
        ),
      ),
    );
  }

  Widget _statsRow(VisitPlanView plan, Color accent) {
    return Row(
      children: [
        _miniStat(
          plan.metaLandmarkCount.toString(),
          _t('Landmarks', 'معالم'),
          accent,
        ),
        const SizedBox(width: 8),
        _miniStat(
          plan.metaActivityCount.toString(),
          _t('Activities', 'أنشطة'),
          accent,
        ),
        const SizedBox(width: 8),
        _miniStat(
          plan.routeOptions.length.toString(),
          _t('Routes', 'مسارات'),
          accent,
        ),
      ],
    );
  }

  Widget _miniStat(String value, String label, Color accent) {
    final palette = context.palette;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withValues(alpha: 0.22)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _experiencesCard(List<VisitExperienceView> experiences, bool isArabic) {
    final palette = context.palette;
    return _glassCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t('Experiences', 'تجارب'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 8),
          ...experiences.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Icon(item.icon, color: palette.primary, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isArabic && item.titleAr.isNotEmpty
                              ? item.titleAr
                              : item.title,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          isArabic && item.subtitleAr.isNotEmpty
                              ? item.subtitleAr
                              : item.subtitle,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    item.label,
                    style: TextStyle(
                      color: palette.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Text(
        '$label · $value',
        style: TextStyle(
            color: accent, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _compactNotificationBell() {
    final count = _inAppNotifications.length;
    final palette = context.palette;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          onPressed: _showNotificationsSheet,
          tooltip: _t('Notifications', 'الإشعارات'),
          icon: Icon(
            count > 0
                ? Icons.notifications_rounded
                : Icons.notifications_none_rounded,
            color: count > 0 ? palette.primary : palette.textSecondary,
            size: 22,
          ),
        ),
        if (count > 0)
          Positioned(
            right: 3,
            top: 3,
            child: Container(
              constraints: const BoxConstraints(
                minWidth: 17,
                minHeight: 17,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
              child: Text(
                count > 9 ? '9+' : count.toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _showNotificationsSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final palette = context.palette;

            void refreshBoth(VoidCallback change) {
              setState(change);
              setSheetState(() {});
            }

            return SafeArea(
              child: SizedBox(
                height: 420,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.notifications_rounded,
                            color: palette.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _t('Notifications', 'الإشعارات'),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (_inAppNotifications.isNotEmpty)
                            TextButton(
                              onPressed: () {
                                refreshBoth(_inAppNotifications.clear);
                              },
                              child: Text(_t('Clear all', 'مسح الكل')),
                            ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: _inAppNotifications.isEmpty
                          ? Center(
                              child: Text(
                                _t(
                                  'No notifications yet.',
                                  'لا توجد إشعارات حتى الآن.',
                                ),
                                style: TextStyle(
                                  color: palette.textSecondary,
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(14),
                              itemCount: _inAppNotifications.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                final item = _inAppNotifications[index];
                                IconData notificationIcon;

switch (item['type']) {
  case 'next_stop':
    notificationIcon =
        Icons.place_rounded;
    break;

  case 'arrival':
    notificationIcon =
        Icons.check_circle_rounded;
    break;
    case 'weather':
  notificationIcon =
      Icons.wb_sunny_rounded;
  break;

  case 'water':
  default:
    notificationIcon =
        Icons.water_drop_rounded;
    break;
}

                                return ListTile(
                                  tileColor: palette.surfaceMuted,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  leading: CircleAvatar(
                                    backgroundColor: palette.primary
                                        .withValues(alpha: 0.14),
                                    child: Icon(
                                    notificationIcon,
                                      color: palette.primary,
                                    ),
                                  ),
                                  title: Text(
                                    item['title'] ?? '',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  subtitle: Text(item['body'] ?? ''),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () {
                                      refreshBoth(
                                        () => _inAppNotifications.removeAt(index),
                                      );
                                    },
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }


Future<int> _getRoadMinutesToFirstStop({
  required Position currentPosition,
  required VisitStopView firstStop,
}) async {
  try {
    final coordinates =
        '${currentPosition.longitude},${currentPosition.latitude};'
        '${firstStop.lng},${firstStop.lat}';

    final dio = Dio(
  BaseOptions(
    connectTimeout: const Duration(seconds: 5),
    receiveTimeout: const Duration(seconds: 5),
    sendTimeout: const Duration(seconds: 5),
  ),
);

final response = await dio.get(
  'https://router.project-osrm.org/route/v1/driving/$coordinates',
  queryParameters: {
    'overview': 'false',
    'steps': 'false',
    'alternatives': 'false',
  },
);

    final data = response.data;

    if (data is! Map) {
      return 0;
    }

    final routes = data['routes'];

    if (routes is! List || routes.isEmpty) {
      return 0;
    }

    final firstRoute = routes.first;

    if (firstRoute is! Map) {
      return 0;
    }

    // OSRM يرجع المدة بالثواني.
    final durationSeconds =
        (firstRoute['duration'] as num?)?.toDouble();

    if (durationSeconds == null ||
        durationSeconds <= 0) {
      return 0;
    }

    // نحولها إلى دقائق ونقرب للأعلى.
    return (durationSeconds / 60).ceil();
  } catch (_) {
    // في حال انقطاع الإنترنت أو فشل OSRM.
    return 0;
  }
}




int _calculateExpectedArrivalDelayMinutes(
  List<VisitStopView> stops,
  int roadMinutes,
) {
  if (stops.isEmpty) {
    return 0;
  }

  final plannedStart =
      _clockTextToMinutes(stops.first.time);

  if (plannedStart == null) {
    return 0;
  }

  final now = DateTime.now();

  final currentMinutes =
      now.hour * 60 + now.minute;

  // وقت الوصول المتوقع =
  // الوقت الحالي + مدة الطريق لأول محطة.
  final expectedArrivalMinutes =
      currentMinutes + roadMinutes;

  final delayMinutes =
      expectedArrivalMinutes - plannedStart;

  return delayMinutes > 0
      ? delayMinutes
      : 0;
}

int? _clockTextToMinutes(String value) {
  final match = RegExp(
    r'^(\d{1,2}):(\d{2})$',
  ).firstMatch(value.trim());

  if (match == null) {
    return null;
  }

  final hour = int.tryParse(
    match.group(1) ?? '',
  );

  final minute = int.tryParse(
    match.group(2) ?? '',
  );

  if (hour == null ||
      minute == null ||
      hour < 0 ||
      hour > 23 ||
      minute < 0 ||
      minute > 59) {
    return null;
  }

  return hour * 60 + minute;
}

String _minutesToClockText(int totalMinutes) {
  final normalized =
      totalMinutes % (24 * 60);

  final hour = normalized ~/ 60;
  final minute = normalized % 60;

  return '${hour.toString().padLeft(2, '0')}:'
      '${minute.toString().padLeft(2, '0')}';
}

List<VisitStopView> _shiftTimelineStops(
  List<VisitStopView> stops,
  int delayMinutes,
) {
  if (delayMinutes <= 0) {
    return stops;
  }

  return stops.map((stop) {
    final originalTime =
        _clockTextToMinutes(stop.time);

    if (originalTime == null) {
      return stop;
    }

    return VisitStopView(
      time: _minutesToClockText(
        originalTime + delayMinutes,
      ),
      title: stop.title,
      titleAr: stop.titleAr,
      subtitle: stop.subtitle,
      subtitleAr: stop.subtitleAr,
      cost: stop.cost,
      effort: stop.effort,
      duration: stop.duration,
      lat: stop.lat,
      lng: stop.lng,
      travelFromPrevMeters:
          stop.travelFromPrevMeters,
      travelFromPrevMinutes:
          stop.travelFromPrevMinutes,
      breakAfterMinutes: stop.breakAfterMinutes,
      breakTitle: stop.breakTitle,
      breakTitleAr: stop.breakTitleAr,
    );
  }).toList();
}

Future<bool> _showDelayDialog(
  int delayMinutes,
  int roadMinutes,
) async {
  final now = DateTime.now();

  final expectedArrival = now.add(
    Duration(minutes: roadMinutes),
  );

  final expectedArrivalText =
      '${expectedArrival.hour.toString().padLeft(2, '0')}:'
      '${expectedArrival.minute.toString().padLeft(2, '0')}';

  final roadDetails = roadMinutes > 0
      ? _t(
          'Estimated road time to the first stop: '
          '$roadMinutes minutes.\n'
          'Expected arrival: $expectedArrivalText.',
          'مدة الطريق المتوقعة إلى أول محطة: '
          '$roadMinutes دقيقة.\n'
          'وقت الوصول المتوقع: $expectedArrivalText.',
        )
      : _t(
          'Road time could not be calculated. '
          'The current time will be used instead.',
          'تعذّر حساب مدة الطريق. '
          'سيتم استخدام الوقت الحالي بدلًا منها.',
        );

  final updateTimes =
      await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return AlertDialog(
        icon: const Icon(
          Icons.route_rounded,
          size: 34,
        ),
        title: Text(
          _t(
           'Expected schedule delay',
'تأخير متوقع في الجدول',
          ),
        ),
        content: Text(
          _t(
            '$roadDetails\n\n'
           'You are expected to arrive '
'$delayMinutes minutes late.\n\n'
            'Would you like to update the remaining schedule?\n',
          
            '$roadDetails\n\n'
            'التأخير على الجدول هو '
            '$delayMinutes دقيقة.\n\n'
            'هل تريد تحديث مواعيد المحطات المتبقية؟\n',
            
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(
                dialogContext,
              ).pop(false);
            },
            child: Text(
              _t(
                'Keep original schedule',
                'الاحتفاظ بالجدول الأصلي',
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(
                dialogContext,
              ).pop(true);
            },
            icon: const Icon(
              Icons.update_rounded,
            ),
            label: Text(
              _t(
                'Update times',
                'تحديث المواعيد',
              ),
            ),
          ),
        ],
      );
    },
  );

  return updateTimes ?? false;
}




String _calculateTimelineDuration(
  List<VisitStopView> stops,
  bool isArabic,
) {
  if (stops.isEmpty) {
    return '-';
  }

  final firstStartTime = _timeToMinutes(
    stops.first.time,
  );

  final lastStartTime = _timeToMinutes(
    stops.last.time,
  );

  final lastStopDuration = _durationToMinutes(
    stops.last.duration,
  );

  // الحساب من بداية أول محطة إلى نهاية آخر محطة.
  if (firstStartTime != null &&
      lastStartTime != null &&
      lastStopDuration > 0) {
    var totalMinutes =
        (lastStartTime + lastStopDuration) -
        firstStartTime;

    // احتياط إذا امتدت الرحلة لما بعد منتصف الليل.
    if (totalMinutes < 0) {
      totalMinutes += 24 * 60;
    }

    return _formatTimelineDuration(
      totalMinutes,
      isArabic,
    );
  }

  // حل احتياطي إذا كانت صيغة وقت المحطات غير صحيحة.
  var totalMinutes = 0;

  for (final stop in stops) {
    totalMinutes += _durationToMinutes(
      stop.duration,
    );

    totalMinutes +=
        stop.travelFromPrevMinutes ?? 0;
  }

  return _formatTimelineDuration(
    totalMinutes,
    isArabic,
  );
}




int? _timeToMinutes(String value) {
  final match = RegExp(
    r'^(\d{1,2}):(\d{2})$',
  ).firstMatch(value.trim());

  if (match == null) {
    return null;
  }

  final hour = int.tryParse(
    match.group(1) ?? '',
  );

  final minute = int.tryParse(
    match.group(2) ?? '',
  );

  if (hour == null ||
      minute == null ||
      hour < 0 ||
      hour > 23 ||
      minute < 0 ||
      minute > 59) {
    return null;
  }

  return hour * 60 + minute;
}

String _formatTimelineDuration(
  int totalMinutes,
  bool isArabic,
) {
  if (totalMinutes <= 0) {
    return '-';
  }

  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;

  if (isArabic) {
    if (hours > 0 && minutes > 0) {
      return '$hours ساعة و$minutes دقيقة';
    }

    if (hours > 0) {
      return '$hours ساعة';
    }

    return '$minutes دقيقة';
  }

  if (hours > 0 && minutes > 0) {
    return '${hours}h ${minutes}min';
  }

  if (hours > 0) {
    return '${hours}h';
  }

  return '${minutes}min';
}



int _durationToMinutes(String value) {
  final text = value.toLowerCase().trim();

  if (text.isEmpty) {
    return 0;
  }

  var total = 0;

  final hoursMatch = RegExp(
    r'(\d+(?:\.\d+)?)\s*(?:h|hr|hrs|hour|hours|ساعة|ساعات)',
  ).firstMatch(text);

  if (hoursMatch != null) {
    final hours =
        double.tryParse(hoursMatch.group(1) ?? '') ?? 0;

    total += (hours * 60).round();
  }

  final minutesMatch = RegExp(
    r'(\d+)\s*(?:m|min|mins|minute|minutes|دقيقة|دقائق)',
  ).firstMatch(text);

  if (minutesMatch != null) {
    total += int.tryParse(
          minutesMatch.group(1) ?? '',
        ) ??
        0;
  }

  // احتياط إذا وصلت القيمة رقمًا فقط
  if (total == 0) {
    final numberMatch = RegExp(r'\d+').firstMatch(text);

    if (numberMatch != null) {
      total = int.tryParse(numberMatch.group(0) ?? '') ?? 0;
    }
  }

  return total;
}

String _calculateTimelineCost(
  List<VisitStopView> stops,
  bool isArabic,
) {
  var minimumTotal = 0.0;
  var maximumTotal = 0.0;
  var hasNumericCost = false;
  var currency = '\$';

  for (final stop in stops) {
    final text = stop.cost.trim();

    if (text.isEmpty ||
        text.toLowerCase() == 'free' ||
        text == 'مجاني') {
      continue;
    }

    if (text.contains('₪')) {
      currency = '₪';
    } else if (text.toUpperCase().contains('ILS')) {
      currency = 'ILS ';
    } else if (text.contains(r'$')) {
      currency = '\$';
    }

    final numbers = RegExp(r'\d+(?:\.\d+)?')
        .allMatches(text)
        .map(
          (match) =>
              double.tryParse(match.group(0) ?? ''),
        )
        .whereType<double>()
        .toList();

    if (numbers.isEmpty) {
      continue;
    }

    hasNumericCost = true;

    minimumTotal += numbers.first;

    maximumTotal +=
        numbers.length >= 2 ? numbers[1] : numbers.first;
  }

  if (!hasNumericCost ||
      (minimumTotal == 0 && maximumTotal == 0)) {
    return isArabic ? 'مجاني' : 'Free';
  }

  final minimum = _formatCostNumber(minimumTotal);
  final maximum = _formatCostNumber(maximumTotal);

  if (minimumTotal == maximumTotal) {
    return '$currency$minimum';
  }

  return '$currency$minimum - $currency$maximum';
}

String _formatCostNumber(double value) {
  if (value == value.roundToDouble()) {
    return value.toInt().toString();
  }

  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}



  Widget _familyBreakRow(
    VisitStopView stop,
    bool isArabic,
  ) {
    if (!widget.familyMode ||
        stop.breakAfterMinutes <= 0) {
      return const SizedBox.shrink();
    }

    final palette = context.palette;
    final start = _clockTextToMinutes(stop.time);
    final visitMinutes = _durationToMinutes(stop.duration);

    final breakTime = start == null
        ? ''
        : _minutesToClockText(start + visitMinutes);

    final title = isArabic && stop.breakTitleAr.isNotEmpty
        ? stop.breakTitleAr
        : (stop.breakTitle.isNotEmpty
            ? stop.breakTitle
            : _t(
                'Family comfort break',
                'استراحة عائلية مريحة',
              ));

    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: AppColors.familyAccent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppColors.familyAccent.withValues(alpha: 0.22),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.familyAccent.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.free_breakfast_rounded,
                size: 18,
                color: AppColors.familyAccent,
              ),
            ),
            const SizedBox(width: 10),
            if (breakTime.isNotEmpty) ...[
              Text(
                breakTime,
                style: const TextStyle(
                  color: AppColors.familyAccent,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _t(
                      '${stop.breakAfterMinutes} min to rest, hydrate, or have a snack.',
                      '${stop.breakAfterMinutes} دقيقة للراحة أو شرب الماء أو تناول وجبة خفيفة.',
                    ),
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _strollerPreferenceHint(
    VisitStopView stop,
  ) {
    if (!widget.familyMode ||
        !widget.familyHasStroller) {
      return const SizedBox.shrink();
    }

    final effort = stop.effort
        .trim()
        .toLowerCase();

    final lowerEffort =
        effort == 'low' ||
        effort == 'easy';

    if (!lowerEffort) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 9,
          vertical: 5,
        ),
        decoration: BoxDecoration(
          color: AppColors.familyAccent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: AppColors.familyAccent.withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.child_friendly_rounded,
              size: 14,
              color: AppColors.familyAccent,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                _t(
                  'Lower-effort stop selected for your stroller preference',
                  'محطة أقل جهداً اختيرت بما يناسب تفضيل عربة الأطفال',
                ),
                style: const TextStyle(
                  color: AppColors.familyAccent,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }


 Widget _timelineCard(
  List<VisitStopView> stops,
  bool isArabic,
  RoleExperience roleExp, {
  required String totalDuration,
  required String totalCost,
  required VoidCallback onToggleTracking,
}) {
    if (stops.isEmpty) return const SizedBox.shrink();
    final palette = context.palette;

    if (_timelineStatuses.length != stops.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _updateTimelineStatuses(stops);
      });
    }

    return _glassCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  roleExp.timelineTitle(isArabic),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              TextButton.icon(
                onPressed: onToggleTracking,
                icon: Icon(
                  _timelineTracking
                      ? Icons.gps_fixed_rounded
                      : Icons.gps_not_fixed_rounded,
                  size: 18,
                ),
                label: Text(
                  _timelineTracking
                      ? _t('Tracking on', 'التتبع مفعّل')
                      : _t('Track day', 'تتبع اليوم'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _compactNotificationBell(),
            ],
          ),
          if (_timelineTracking) ...[
            const SizedBox(height: 4),
            Text(
              _trackingPosition != null
                  ? _t(
                      'GPS active — stops update when you arrive (≈150 m).',
                      'GPS مفعّل — المحطات تتحدّث عند وصولك (≈150 م).',
                    )
                  : _t(
                      'Waiting for GPS signal…',
                      'بانتظار إشارة GPS…',
                    ),
              style: TextStyle(color: palette.textMuted, fontSize: 11),
            ),
          ],
          const SizedBox(height: 8),
          Column(
            children: stops.asMap().entries.map((entry) {
              final idx = entry.key;
              final stop = entry.value;
              final status = idx < _timelineStatuses.length
                  ? _timelineStatuses[idx]
                  : TimelineStopStatus.pending;
              return Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        children: [
                          Text(
                            stop.time,
                            style: TextStyle(
                              color: roleExp.accentColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _timelineStatusChip(status, roleExp.accentColor),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RoleStopBadge(
                              label: roleExp.stopBadge(isArabic),
                              accent: roleExp.accentColor,
                            ),
                            Text(
                              isArabic && stop.titleAr.isNotEmpty
                                  ? stop.titleAr
                                  : stop.title,
                              style: TextStyle(
                                color: status == TimelineStopStatus.arrived
                                    ? palette.textMuted
                                    : palette.textPrimary,
                                fontWeight: FontWeight.w800,
                                decoration: status == TimelineStopStatus.arrived
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isArabic && stop.subtitleAr.isNotEmpty
                                  ? stop.subtitleAr
                                  : stop.subtitle,
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            _strollerPreferenceHint(stop),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Text(
                                  '${stop.duration} · ${stop.cost}',
                                  style: TextStyle(
                                    color: palette.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                                const Spacer(),
                                if (idx > 0 && stop.travelFromPrevMinutes != null)
                                  Text(
                                    '${stop.travelFromPrevMinutes} ${_t('min', 'د')}',
                                    style: TextStyle(
                                      color: palette.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                if (idx > 0 && stop.travelFromPrevMeters != null)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 8.0),
                                    child: Text(
                                      '${(stop.travelFromPrevMeters! / 1000).toStringAsFixed(2)} km',
                                      style: TextStyle(
                                        color: palette.textMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (idx != stops.length - 1 &&
                      stop.breakAfterMinutes > 0)
                    _familyBreakRow(
                      stop,
                      isArabic,
                    ),
                  if (idx != stops.length - 1)
                    Divider(color: palette.borderLight),
                ],
              );
            }).toList(),
          ),


const SizedBox(height: 12),

Divider(
  color: palette.borderLight,
  height: 1,
),

const SizedBox(height: 12),

Row(
  children: [
    Expanded(
      child: _timelineTotalItem(
        icon: Icons.schedule_rounded,
        label: _t(
          'Total trip duration',
          'المدة الكلية',
        ),
        value: totalDuration,
        accent: roleExp.accentColor,
      ),
    ),
    const SizedBox(width: 10),
    Expanded(
      child: _timelineTotalItem(
        icon: Icons.payments_outlined,
        label: _t(
          'Total cost',
          'التكلفة الكلية',
        ),
        value: totalCost,
        accent: roleExp.accentColor,
      ),
    ),
  ],
),



        ],
      ),
    );
  }



Widget _timelineTotalItem({
  required IconData icon,
  required String label,
  required String value,
  required Color accent,
}) {
  final palette = context.palette;

  return Container(
    padding: const EdgeInsets.symmetric(
      horizontal: 14,
      vertical: 12,
    ),
    decoration: BoxDecoration(
      color: palette.surfaceMuted,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color: palette.borderLight,
      ),
    ),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: accent,
            size: 20,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: palette.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value.isNotEmpty ? value : '-',
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}






  Widget _timelineStatusChip(TimelineStopStatus status, Color accent) {
    final palette = context.palette;
    late final String label;
    late final Color color;
    late final IconData icon;

    switch (status) {
      case TimelineStopStatus.arrived:
        label = _t('Arrived', 'وصلت');
        color = AppColors.success;
        icon = Icons.check_circle_rounded;
        break;
      case TimelineStopStatus.late:
        label = _t('Late', 'متأخر');
        color = AppColors.error;
        icon = Icons.schedule_rounded;
        break;
      case TimelineStopStatus.next:
        label = _t('Next', 'التالي');
        color = accent;
        icon = Icons.navigation_rounded;
        break;
      case TimelineStopStatus.pending:
        label = _t('Upcoming', 'قادم');
        color = palette.textMuted;
        icon = Icons.radio_button_unchecked_rounded;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _ProfessionalRouteMap extends StatefulWidget {
  final RouteVariantView route;
  final LatLng fallbackCenter;
  final LatLng? tripStart;
  final List<EssentialServiceView> essentialServices;
  final List<VendorShopMapView> vendorShops;
  final bool isArabic;

  final String? focusServiceType;
final int focusNonce;
  final void Function(LandmarkView landmark)? onLandmarkTap;
  final void Function(VendorShopMapView shop)? onVendorShopTap;
// Demo callbacks.
final VoidCallback? onDemoStarted;
final ValueChanged<LatLng>? onDemoPositionChanged;
final VoidCallback? onDemoFinished;
 const _ProfessionalRouteMap({
  required this.route,
  required this.fallbackCenter,
  this.tripStart,
  this.essentialServices = const [],
  this.vendorShops = const [],
  required this.isArabic,
  this.focusServiceType,
  this.focusNonce = 0,
  this.onLandmarkTap,
  this.onVendorShopTap,
  this.onDemoStarted,
this.onDemoPositionChanged,
this.onDemoFinished,
});

  @override
  State<_ProfessionalRouteMap> createState() => _ProfessionalRouteMapState();
}

class _ProfessionalRouteMapState
    extends State<_ProfessionalRouteMap>
    with AutomaticKeepAliveClientMixin<_ProfessionalRouteMap> {

      @override
bool get wantKeepAlive => true;
 final MapController _mapController =
    MapController();
  final Distance _distance = const Distance();
  final RouteNavigationService _routeNavigation =
      RouteNavigationService();
  final VoiceNavigationService _voiceNavigation =
      VoiceNavigationService();

  StreamSubscription<Position>? _navigationPositionSub;
  List<LatLng> _navigationGeometry = const [];
  List<RouteNavigationStep> _navigationSteps = const [];
  final Set<String> _spokenNavigationAlerts = <String>{};
  int _navigationStepIndex = 0;
  bool _navigationLoading = false;
  bool _navigationActive = false;
  bool _navigationMuted = false;

  // Demo navigation for testing without real GPS.
Timer? _demoNavigationTimer;
bool _demoNavigationActive = false;

List<LatLng> _demoNavigationPath = const [];
int _demoNavigationIndex = 0;

bool _demoVoiceUpdateBusy = false;
bool _demoVoiceFinished = false;
  bool get _useArabicNavigationVoice {
    if (!widget.isArabic || kIsWeb) return false;

    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  String? _navigationInstruction;
  String? _navigationInstructionAr;
  String? _navigationDestination;
  LatLng? _userLocation;
  List<LatLng> _approachRoute = const [];
  String? _approachLabel;
  late Set<String> _visibleServiceTypes;
  String? _selectedServiceSlug;
  String? _selectedVendorShopId;

  static const _allServiceTypes = [
    'hospital',
    'pharmacy',
    'supermarket',
    'mall',
    'atm',
    'restaurant',
    'police',
    'mosque',
  ];

 @override
void initState() {
  super.initState();

  _visibleServiceTypes =
      Set<String>.from(
    _allServiceTypes,
  );

  _applyServiceFocus();

  _loadUserApproachRoute();
}


@override
void dispose() {
  _demoNavigationTimer?.cancel();
  _navigationPositionSub?.cancel();
  unawaited(_voiceNavigation.stop());
  super.dispose();
}

Future<bool> _ensureNavigationPermission() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isArabic
                ? 'فعّل خدمة الموقع لبدء الملاحة.'
                : 'Enable location services to start navigation.',
          ),
        ),
      );
    }
    return false;
  }

  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }

  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isArabic
                ? 'إذن الموقع مطلوب للملاحة الصوتية.'
                : 'Location permission is required for voice navigation.',
          ),
        ),
      );
    }
    return false;
  }

  return true;
}
List<LatLng> _buildDemoPath(
  List<LatLng> source,
) {
  if (source.length < 2) {
    return source;
  }

  final result = <LatLng>[source.first];

  for (var i = 0; i < source.length - 1; i++) {
    final from = source[i];
    final to = source[i + 1];

    final segmentDistance = _distance(
      from,
      to,
    );

    // Create intermediate points to make movement smooth.
    var pieces = (segmentDistance / 8).ceil();

    if (pieces < 1) {
      pieces = 1;
    }

    // Avoid creating an unnecessarily huge demo path.
    if (pieces > 120) {
      pieces = 120;
    }

    for (var step = 1; step <= pieces; step++) {
      final progress = step / pieces;

      result.add(
        LatLng(
          from.latitude +
              ((to.latitude - from.latitude) * progress),
          from.longitude +
              ((to.longitude - from.longitude) * progress),
        ),
      );
    }
  }

  return result;
}



Future<void> _startDemoNavigation() async {
  if (_demoNavigationActive || _navigationLoading) {
    return;
  }

  // إذا كانت الملاحة الحقيقية شغالة نوقفها أولاً.
  if (_navigationActive) {
    await _stopVoiceNavigation(
      announce: false,
    );
  }

  final landmarks = widget.route.landmarks;
  final routePoints = widget.route.points;

  if (landmarks.isEmpty || routePoints.length < 2) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.isArabic
              ? 'لا توجد نقاط كافية لتشغيل الملاحة التجريبية.'
              : 'There are not enough route points for demo navigation.',
        ),
      ),
    );

    return;
  }

  setState(() {
    _navigationLoading = true;
  });

  try {
    // بداية الديمو من بداية المسار نفسه،
    // وليس من GPS الحقيقي.
    final start = routePoints.first;

    final destinations = landmarks
        .map(
          (landmark) => LatLng(
            landmark.lat,
            landmark.lng,
          ),
        )
        .toList();

    final names = landmarks
        .map(
          (landmark) =>
              landmark.title.isNotEmpty
                  ? landmark.title
                  : landmark.localizedTitle(false),
        )
        .toList();

    // نفس RouteNavigationService المستخدم
    // في الملاحة الحقيقية.
    final result =
        await _routeNavigation.buildRoute(
      start: start,
      destinations: destinations,
      destinationNames: names,
    );

    if (!mounted) return;

    if (result.steps.isEmpty ||
        result.geometry.length < 2) {
      throw StateError(
        'The demo navigation route has no steps.',
      );
    }

    // مهم:
    // النقطة التجريبية ستمشي على نفس geometry
    // الذي بُنيت عليه تعليمات الـVoice.
    final demoPath =
        _buildDemoPath(result.geometry);

    if (demoPath.length < 2) {
      throw StateError(
        'The demo path has no usable points.',
      );
    }

    final firstInstruction =
        _routeNavigation.instructionFor(
      result.steps.first,
      arabic: false,
      immediate: true,
    );

    final firstInstructionAr =
        _routeNavigation.instructionFor(
      result.steps.first,
      arabic: true,
      immediate: true,
    );

    _demoNavigationTimer?.cancel();

    setState(() {
      _demoNavigationPath = demoPath;
      _demoNavigationIndex = 0;
      _demoNavigationActive = true;

      _demoVoiceUpdateBusy = false;
      _demoVoiceFinished = false;

      _userLocation = demoPath.first;

      _approachRoute = const [];
      _approachLabel = null;

      // نفس بيانات الملاحة الحقيقية،
      // لكن مصدر الموقع سيكون الـDemo.
      _navigationGeometry = result.geometry;
      _navigationSteps = result.steps;
      _navigationStepIndex = 0;

      _spokenNavigationAlerts.clear();

      _navigationInstruction =
          firstInstruction;

      _navigationInstructionAr =
          firstInstructionAr;

      _navigationDestination =
          result.steps.first.destinationName;

      _navigationLoading = false;
    });

    // شغل Timeline + Notifications للديمو.
    widget.onDemoStarted?.call();

    widget.onDemoPositionChanged?.call(
      demoPath.first,
    );

    try {
      _mapController.move(
        demoPath.first,
        16,
      );
    } catch (_) {}

    // أول جملة صوتية.
    if (!_navigationMuted) {
      final spokenStart =
          _useArabicNavigationVoice
              ? 'بدأت الملاحة الصوتية التجريبية. $firstInstructionAr'
              : 'Demo voice navigation started. $firstInstruction';

      await _voiceNavigation.speak(
        spokenStart,
        arabic:
            _useArabicNavigationVoice,
      );
    }

    // نخلي الديمو أبطأ وما يقفز كثير
    // حتى لا يفوّت نقاط الـturn-by-turn.
    const int indexJump = 1;

    _demoNavigationTimer =
        Timer.periodic(
      const Duration(
        milliseconds: 180,
      ),
      (timer) {
       if (!mounted ||
    !_demoNavigationActive) {
  timer.cancel();
  return;
}

// إذا الـVoice يعالج تعليمة حالياً، لا نحرك
// نقطة الديمو حتى لا نتجاوز الـnavigation step.
if (_demoVoiceUpdateBusy) {
  return;
}

        var nextIndex =
            _demoNavigationIndex +
                indexJump;

        if (nextIndex >=
            _demoNavigationPath.length) {
          nextIndex =
              _demoNavigationPath.length -
                  1;
        }

        final nextPosition =
            _demoNavigationPath[nextIndex];

        setState(() {
          _demoNavigationIndex =
              nextIndex;

          _userLocation =
              nextPosition;
        });

        // Timeline:
        // Next stop + Arrived.
        widget.onDemoPositionChanged
            ?.call(
          nextPosition,
        );

        // Voice navigation للديمو.
        unawaited(
          _handleDemoVoicePosition(
            nextPosition,
          ),
        );

        // تحريك الخريطة مع النقطة.
        if (nextIndex %
                (indexJump * 8) ==
            0) {
          try {
            _mapController.move(
              nextPosition,
              16,
            );
          } catch (_) {}
        }

        if (nextIndex >=
            _demoNavigationPath.length -
                1) {
          timer.cancel();

          setState(() {
            _demoNavigationActive =
                false;
          });

          widget.onDemoFinished?.call();

          unawaited(
            _finishDemoVoiceNavigation(),
          );

          ScaffoldMessenger.of(context)
              .showSnackBar(
            SnackBar(
              content: Text(
                widget.isArabic
                    ? 'اكتملت الملاحة التجريبية.'
                    : 'Demo navigation completed.',
              ),
            ),
          );
        }
      },
    );
  } catch (error) {
    if (!mounted) return;

    setState(() {
      _navigationLoading = false;
      _demoNavigationActive = false;
    });

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(
          widget.isArabic
              ? 'تعذر تشغيل الملاحة الصوتية التجريبية.'
              : 'Could not start demo voice navigation.',
        ),
      ),
    );
  }
}

void _stopDemoNavigation() {
  final wasActive =
      _demoNavigationActive;

  _demoNavigationTimer?.cancel();
  _demoNavigationTimer = null;

  if (!mounted) {
    return;
  }

  unawaited(
  _voiceNavigation.stop(),
);

setState(() {
  _demoNavigationActive = false;
  _demoNavigationPath = const [];
  _demoNavigationIndex = 0;

  _demoVoiceFinished = true;
  _demoVoiceUpdateBusy = false;

  _navigationGeometry = const [];
  _navigationSteps = const [];
  _navigationStepIndex = 0;

  _navigationInstruction = null;
  _navigationInstructionAr = null;
  _navigationDestination = null;

  _spokenNavigationAlerts.clear();
});

  if (wasActive) {
    widget.onDemoFinished?.call();
  }

  // Restore the real current-location approach route.
  unawaited(
    _loadUserApproachRoute(),
  );
}


Future<void> _handleDemoVoicePosition(
  LatLng userPoint,
) async {
  if (!mounted ||
      !_demoNavigationActive ||
      _navigationSteps.isEmpty ||
      _demoVoiceUpdateBusy ||
      _demoVoiceFinished) {
    return;
  }

  _demoVoiceUpdateBusy = true;

  try {
    if (_navigationStepIndex >=
        _navigationSteps.length) {
      await _finishDemoVoiceNavigation();
      return;
    }

    final step =
        _navigationSteps[
            _navigationStepIndex];

    final distance =
        _distance(
      userPoint,
      step.point,
    );

    final roundedDistance =
        distance.round();

    final instruction =
        _routeNavigation.instructionFor(
      step,
      arabic: false,
      distanceMeters:
          roundedDistance,
      immediate: distance <= 35,
    );

    final instructionAr =
        _routeNavigation.instructionFor(
      step,
      arabic: true,
      distanceMeters:
          roundedDistance,
      immediate: distance <= 35,
    );

    if (mounted) {
      setState(() {
        _navigationInstruction =
            instruction;

        _navigationInstructionAr =
            instructionAr;

        _navigationDestination =
            step.destinationName;
      });
    }

    // قبل الحركة / الانعطاف.
    if (distance <= 110 &&
        distance > 35) {
      await _speakNavigationOnce(
        '${step.index}-demo-advance',
        instruction,
        arabicText:
            instructionAr,
      );
    }

    // قريب جداً من نقطة التعليمات.
    if (distance <= 35 &&
        distance > 18) {
      final immediateInstruction =
          _routeNavigation
              .instructionFor(
        step,
        arabic: false,
        immediate: true,
      );

      final immediateInstructionAr =
          _routeNavigation
              .instructionFor(
        step,
        arabic: true,
        immediate: true,
      );

      await _speakNavigationOnce(
        '${step.index}-demo-now',
        immediateInstruction,
        arabicText:
            immediateInstructionAr,
      );
    }

    // وصلنا إلى نقطة الـNavigation step.
    if (distance <= 18) {
      final immediateInstruction =
          _routeNavigation
              .instructionFor(
        step,
        arabic: false,
        immediate: true,
      );

      final immediateInstructionAr =
          _routeNavigation
              .instructionFor(
        step,
        arabic: true,
        immediate: true,
      );

      await _speakNavigationOnce(
        step.isArrival
            ? '${step.index}-demo-arrive'
            : '${step.index}-demo-now',
        immediateInstruction,
        arabicText:
            immediateInstructionAr,
      );

      _navigationStepIndex++;

      if (_navigationStepIndex >=
          _navigationSteps.length) {
        await _finishDemoVoiceNavigation();
        return;
      }

      final next =
          _navigationSteps[
              _navigationStepIndex];

      if (mounted) {
        setState(() {
          _navigationDestination =
              next.destinationName;

          _navigationInstruction =
              _routeNavigation
                  .instructionFor(
            next,
            arabic: false,
            distanceMeters:
                next.distanceMeters
                    .round(),
          );

          _navigationInstructionAr =
              _routeNavigation
                  .instructionFor(
            next,
            arabic: true,
            distanceMeters:
                next.distanceMeters
                    .round(),
          );
        });
      }
    }
  } finally {
    _demoVoiceUpdateBusy = false;
  }
}


Future<void>
    _finishDemoVoiceNavigation() async {
  if (_demoVoiceFinished) {
    return;
  }

  _demoVoiceFinished = true;

  if (!_navigationMuted) {
    await _voiceNavigation.speak(
      _useArabicNavigationVoice
          ? 'لقد أكملت جميع محطات الخطة. نتمنى لك جولة ممتعة.'
          : 'You have completed all stops in the plan. Enjoy your visit.',
      arabic:
          _useArabicNavigationVoice,
    );
  }

  await _voiceNavigation.stop();

  if (!mounted) return;

  setState(() {
    _navigationGeometry =
        const [];

    _navigationSteps =
        const [];

    _navigationStepIndex = 0;

    _navigationInstruction = null;
    _navigationInstructionAr = null;
    _navigationDestination = null;

    _spokenNavigationAlerts.clear();
  });
}

Future<void> _startVoiceNavigation() async {
  if (_navigationLoading || _navigationActive) return;

  final landmarks = widget.route.landmarks;
  if (landmarks.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.isArabic
              ? 'لا توجد محطات في هذه الخطة.'
              : 'This plan has no navigation stops.',
        ),
      ),
    );
    return;
  }

  if (!await _ensureNavigationPermission()) return;

  setState(() => _navigationLoading = true);

  try {
    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
    final start = LatLng(position.latitude, position.longitude);
    final destinations = landmarks
        .map((landmark) => LatLng(landmark.lat, landmark.lng))
        .toList();
    final names = landmarks
        .map(
          (landmark) => landmark.title.isNotEmpty
              ? landmark.title
              : landmark.localizedTitle(false),
        )
        .toList();

    final result = await _routeNavigation.buildRoute(
      start: start,
      destinations: destinations,
      destinationNames: names,
    );

    if (!mounted) return;
    if (result.steps.isEmpty) {
      throw StateError('The route has no navigation steps.');
    }

    // Do not present the first OSRM step length as the distance to the
    // landmark. That value is only the length of the first road segment.
    // Live GPS updates below will calculate and announce the real distance
    // to each maneuver point.
    final firstInstruction = _routeNavigation.instructionFor(
      result.steps.first,
      arabic: false,
      immediate: true,
    );

    final firstInstructionAr = _routeNavigation.instructionFor(
      result.steps.first,
      arabic: true,
      immediate: true,
    );

    setState(() {
      _userLocation = start;
      _navigationGeometry = result.geometry;
      _navigationSteps = result.steps;
      _navigationStepIndex = 0;
      _spokenNavigationAlerts.clear();
      _navigationActive = true;
      _navigationInstruction = firstInstruction;
      _navigationInstructionAr = firstInstructionAr;
      _navigationDestination = result.steps.first.destinationName;
      _navigationLoading = false;
    });

    try {
      _mapController.move(start, 16);
    } catch (_) {}

    if (!_navigationMuted) {
      final spokenStart = _useArabicNavigationVoice
          ? 'بدأت الملاحة الصوتية للخطة المختارة. $firstInstructionAr'
          : 'Voice navigation started for the selected plan. $firstInstruction';

      await _voiceNavigation.speak(
        spokenStart,
        arabic: _useArabicNavigationVoice,
      );
    }

    await _navigationPositionSub?.cancel();
    _navigationPositionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).listen(_handleNavigationPosition);
  } catch (error) {
    if (!mounted) return;
    setState(() {
      _navigationLoading = false;
      _navigationActive = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.isArabic
              ? 'تعذر حساب طريق الملاحة. تأكد من الإنترنت والموقع.'
              : 'Could not calculate the route. Check internet and location.',
        ),
      ),
    );
  }
}

Future<void> _stopVoiceNavigation({bool announce = true}) async {
  await _navigationPositionSub?.cancel();
  _navigationPositionSub = null;
  await _voiceNavigation.stop();

  if (!mounted) return;
  setState(() {
    _navigationActive = false;
    _navigationLoading = false;
    _navigationGeometry = const [];
    _navigationSteps = const [];
    _navigationStepIndex = 0;
    _navigationInstruction = null;
    _navigationInstructionAr = null;
    _navigationDestination = null;
    _spokenNavigationAlerts.clear();
  });

  if (announce) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.isArabic
              ? 'تم إيقاف الملاحة الصوتية.'
              : 'Voice navigation stopped.',
        ),
      ),
    );
  }
}

Future<void> _toggleNavigationMute() async {
  final nextMuted = !_navigationMuted;
  if (nextMuted) await _voiceNavigation.stop();

  if (!mounted) return;
  setState(() => _navigationMuted = nextMuted);

  if (!nextMuted && _navigationInstruction != null) {
    final spokenInstruction = _useArabicNavigationVoice
        ? (_navigationInstructionAr ?? _navigationInstruction!)
        : _navigationInstruction!;

    await _voiceNavigation.speak(
      spokenInstruction,
      arabic: _useArabicNavigationVoice,
    );
  }
}

Future<void> _handleNavigationPosition(Position position) async {
  if (!mounted || !_navigationActive || _navigationSteps.isEmpty) return;

  final userPoint = LatLng(position.latitude, position.longitude);
  setState(() => _userLocation = userPoint);

  if (_navigationStepIndex >= _navigationSteps.length) {
    await _finishVoiceNavigation();
    return;
  }

  final step = _navigationSteps[_navigationStepIndex];
  final distance = Geolocator.distanceBetween(
    position.latitude,
    position.longitude,
    step.point.latitude,
    step.point.longitude,
  );
  final roundedDistance = distance.round();

  final instruction = _routeNavigation.instructionFor(
    step,
    arabic: false,
    distanceMeters: roundedDistance,
    immediate: distance <= 25,
  );

  final instructionAr = _routeNavigation.instructionFor(
    step,
    arabic: true,
    distanceMeters: roundedDistance,
    immediate: distance <= 25,
  );

  if (mounted) {
    setState(() {
      _navigationInstruction = instruction;
      _navigationInstructionAr = instructionAr;
      _navigationDestination = step.destinationName;
    });
  }

  if (distance <= 110 && distance > 25) {
    await _speakNavigationOnce(
      '${step.index}-advance',
      instruction,
      arabicText: instructionAr,
    );
  }

  if (distance <= 25 && distance > 10) {
    final immediateInstruction = _routeNavigation.instructionFor(
      step,
      arabic: false,
      immediate: true,
    );

    final immediateInstructionAr = _routeNavigation.instructionFor(
      step,
      arabic: true,
      immediate: true,
    );

    await _speakNavigationOnce(
      '${step.index}-now',
      immediateInstruction,
      arabicText: immediateInstructionAr,
    );
  }

  if (distance <= 10) {
    if (step.isArrival) {
      final arrivalEnglish = _routeNavigation.instructionFor(
        step,
        arabic: false,
        immediate: true,
      );

      final arrivalArabic = _routeNavigation.instructionFor(
        step,
        arabic: true,
        immediate: true,
      );

      await _speakNavigationOnce(
        '${step.index}-arrive',
        arrivalEnglish,
        arabicText: arrivalArabic,
      );
    }

    _navigationStepIndex++;
    if (_navigationStepIndex >= _navigationSteps.length) {
      await _finishVoiceNavigation();
      return;
    }

    final next = _navigationSteps[_navigationStepIndex];
    if (mounted) {
      setState(() {
        _navigationDestination = next.destinationName;
        _navigationInstruction = _routeNavigation.instructionFor(
          next,
          arabic: false,
          distanceMeters: next.distanceMeters.round(),
        );

        _navigationInstructionAr = _routeNavigation.instructionFor(
          next,
          arabic: true,
          distanceMeters: next.distanceMeters.round(),
        );
      });
    }
  }
}

Future<void> _speakNavigationOnce(
  String key,
  String englishText, {
  String? arabicText,
}) async {
  if (_navigationMuted || _spokenNavigationAlerts.contains(key)) return;

  _spokenNavigationAlerts.add(key);

  await _voiceNavigation.speak(
    _useArabicNavigationVoice
        ? (arabicText ?? englishText)
        : englishText,
    arabic: _useArabicNavigationVoice,
  );
}

Future<void> _finishVoiceNavigation() async {
  if (!_navigationActive) return;

  if (!_navigationMuted) {
    await _voiceNavigation.speak(
      _useArabicNavigationVoice
          ? 'لقد أكملت جميع محطات الخطة. نتمنى لك جولة ممتعة.'
          : 'You have completed all stops in the plan. Enjoy your visit.',
      arabic: _useArabicNavigationVoice,
    );
  }

  await _stopVoiceNavigation(announce: false);
}

Widget _voiceNavigationPanel(Color accent) {
  if (!_navigationActive) {
  if (_demoNavigationActive) {
    final progress =
        _demoNavigationPath.isEmpty
            ? 0
            : ((_demoNavigationIndex /
                        (_demoNavigationPath.length - 1)) *
                    100)
                .round();

    return ClipRRect(
      borderRadius:
          BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(
          sigmaX: 14,
          sigmaY: 14,
        ),
        child: Container(
          padding:
              const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color:
                const Color(0xE6101824),
            borderRadius:
                BorderRadius.circular(18),
            border: Border.all(
              color: Colors.white24,
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.directions_walk_rounded,
                color:
                    Color(0xFF22D3EE),
              ),
              const SizedBox(width: 9),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.isArabic
                          ? 'ملاحة تجريبية'
                          : 'Demo navigation',
                      style:
                          const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight:
                            FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.isArabic
                          ? 'تقدم الرحلة: $progress%'
                          : 'Route progress: $progress%',
                      style: TextStyle(
                        color: Colors.white
                            .withValues(
                                alpha: 0.72),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),

              IconButton(
                tooltip:
                    widget.isArabic
                        ? 'إيقاف التجربة'
                        : 'Stop demo',
                onPressed:
                    _stopDemoNavigation,
                icon: const Icon(
                  Icons.stop_circle_rounded,
                  color: Colors.redAccent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  return Align(
    alignment: Alignment.centerLeft,
    child: Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        FilledButton.icon(
          onPressed:
              _navigationLoading
                  ? null
                  : _startVoiceNavigation,
          style: FilledButton.styleFrom(
            backgroundColor: accent,
            foregroundColor:
                Colors.white,
            padding:
                const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 13,
            ),
          ),
          icon: _navigationLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child:
                      CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(
                  Icons.navigation_rounded,
                ),
          label: Text(
            _navigationLoading
                ? (widget.isArabic
                    ? 'جارٍ حساب الطريق...'
                    : 'Calculating route...')
                : (widget.isArabic
                    ? 'ابدأ الملاحة الصوتية'
                    : 'Start voice navigation'),
          ),
        ),

        OutlinedButton.icon(
          onPressed:
              _navigationLoading
                  ? null
                  : _startDemoNavigation,
          style:
              OutlinedButton.styleFrom(
            foregroundColor:
                Colors.white,
            side: BorderSide(
              color: Colors.white
                  .withValues(
                      alpha: 0.55),
            ),
            backgroundColor:
                Colors.black
                    .withValues(
                        alpha: 0.38),
            padding:
                const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 13,
            ),
          ),
          icon: const Icon(
            Icons.directions_walk_rounded,
          ),
          label: Text(
            widget.isArabic
                ? 'تجربة المسار'
                : 'Demo route',
          ),
        ),
      ],
    ),
  );
}

  return ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xE6101824),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.navigation_rounded, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _navigationDestination == null
                        ? (widget.isArabic ? 'الملاحة الصوتية' : 'Voice navigation')
                        : widget.isArabic
                            ? 'المحطة التالية: $_navigationDestination'
                            : 'Next stop: $_navigationDestination',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: widget.isArabic
                      ? (_navigationMuted ? 'تشغيل الصوت' : 'كتم الصوت')
                      : (_navigationMuted ? 'Unmute' : 'Mute'),
                  onPressed: _toggleNavigationMute,
                  icon: Icon(
                    _navigationMuted
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                    color: Colors.white,
                  ),
                ),
                IconButton(
                  tooltip: widget.isArabic ? 'إيقاف' : 'Stop',
                  onPressed: _stopVoiceNavigation,
                  icon: const Icon(Icons.stop_circle_outlined, color: Colors.redAccent),
                ),
              ],
            ),
            if (_navigationInstruction != null) ...[
              const SizedBox(height: 5),
              Text(
                widget.isArabic && _useArabicNavigationVoice
                    ? (_navigationInstructionAr ?? _navigationInstruction!)
                    : _navigationInstruction!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (widget.isArabic &&
                  !_useArabicNavigationVoice &&
                  _navigationInstructionAr != null) ...[
                const SizedBox(height: 4),
                Text(
                  _navigationInstructionAr!,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    ),
  );
}

double _distanceFromServiceToRoute(
  EssentialServiceView service,
) {
  final servicePoint = LatLng(
    service.lat,
    service.lng,
  );

  // نقاط الراوت الحالي.
  final routePoints =
      widget.route.points.isNotEmpty
          ? widget.route.points
          : <LatLng>[
              widget.route.routeCenter,
            ];

  var nearestDistance =
      double.infinity;

  // نحسب مسافة الخدمة من كل نقطة في الراوت،
  // ونحتفظ بأقصر مسافة.
  for (final routePoint in routePoints) {
    final distanceInMeters =
        _distance(
      routePoint,
      servicePoint,
    );

    if (distanceInMeters <
        nearestDistance) {
      nearestDistance =
          distanceInMeters;
    }
  }

  return nearestDistance;
}
void _applyServiceFocus() {
  final type = widget.focusServiceType;

  // عند إلغاء طلب الطوارئ، نرجّع الخريطة
  // إلى عرض جميع الخدمات مثلما كانت سابقًا.
  if (type == null || type.isEmpty) {
    _visibleServiceTypes =
        Set<String>.from(_allServiceTypes);

    _selectedServiceSlug = null;
    _selectedVendorShopId = null;
    return;
  }

  // إظهار نوع الخدمة المختار فقط.
  _visibleServiceTypes = {
    type,
  };

  final matches =
      widget.essentialServices
          .where(
            (service) =>
                service.serviceType ==
                type,
          )
          .toList();

  // لا توجد خدمات من هذا النوع.
  if (matches.isEmpty) {
    _selectedServiceSlug = null;
    _selectedVendorShopId = null;
    return;
  }

  // ترتيب الخدمات من الأقرب للراوت
  // إلى الأبعد.
  matches.sort(
    (first, second) {
      final firstDistance =
          _distanceFromServiceToRoute(
        first,
      );

      final secondDistance =
          _distanceFromServiceToRoute(
        second,
      );

      return firstDistance.compareTo(
        secondDistance,
      );
    },
  );

  // أول عنصر بعد الترتيب هو الأقرب.
  final selectedService =
      matches.first;

  // فتح بطاقة معلومات أقرب خدمة.
  _selectedServiceSlug =
      selectedService.slug;

  _selectedVendorShopId = null;

  // تحريك الخريطة إلى أقرب خدمة.
  WidgetsBinding.instance
      .addPostFrameCallback((_) {
    if (!mounted) return;

    try {
      _mapController.move(
        LatLng(
          selectedService.lat,
          selectedService.lng,
        ),
        16,
      );
    } catch (_) {
      // الخريطة لم تصبح جاهزة بعد.
    }
  });
}



@override
void didUpdateWidget(
  covariant _ProfessionalRouteMap oldWidget,
) {
  super.didUpdateWidget(oldWidget);

  if (widget.focusNonce != oldWidget.focusNonce) {
    setState(() {
      _applyServiceFocus();
    });
  }

  if (widget.route.id != oldWidget.route.id ||
      widget.isArabic != oldWidget.isArabic) {
    _stopDemoNavigation();

    unawaited(
      _stopVoiceNavigation(
        announce: false,
      ),
    );
  }
}

  void _toggleServiceType(String type) {
    setState(() {
      if (_visibleServiceTypes.contains(type)) {
        _visibleServiceTypes.remove(type);
      } else {
        _visibleServiceTypes.add(type);
      }
    });
  }

  List<EssentialServiceView> get _filteredServices => widget.essentialServices
      .where((s) => _visibleServiceTypes.contains(s.serviceType))
      .toList();

  Future<void> _loadUserApproachRoute() async {
    final tripStart = widget.tripStart ??
        (widget.route.landmarks.isNotEmpty
            ? LatLng(
                widget.route.landmarks.first.lat,
                widget.route.landmarks.first.lng,
              )
            : null);
    if (tripStart == null) return;

    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
      );
      final userPoint = LatLng(position.latitude, position.longitude);
      final approach = await _fetchDrivingRoute(userPoint, tripStart);
      if (!mounted) return;
      setState(() {
        _userLocation = userPoint;
        _approachRoute = approach;
        _approachLabel = approach.length >= 2
            ? '${_distance(userPoint, tripStart).round()} m'
            : null;
      });
    } catch (_) {
      // Location unavailable — walking route inside Jericho still works.
    }
  }

  Future<List<LatLng>> _fetchDrivingRoute(LatLng from, LatLng to) async {
    try {
      final dio = Dio();
      final coords =
          '${from.longitude},${from.latitude};${to.longitude},${to.latitude}';
      final response = await dio.get(
        'https://router.project-osrm.org/route/v1/driving/$coords',
        queryParameters: {
          'overview': 'full',
          'geometries': 'geojson',
          'steps': 'false',
        },
      );
      final data = response.data;
      final geometry = data?['routes']?[0]?['geometry']?['coordinates'] as List?;
      if (geometry == null) return const [];
      return geometry
          .whereType<List>()
          .map((pair) => LatLng(
                (pair[1] as num).toDouble(),
                (pair[0] as num).toDouble(),
              ))
          .toList();
    } catch (_) {
      return [from, to];
    }
  }

  

 @override
Widget build(BuildContext context) {
  super.build(context);

  final route = widget.route;
    final points =
        route.points.isNotEmpty ? route.points : [widget.fallbackCenter];

        final demoCompletedPoints =
    _demoNavigationPath.isNotEmpty &&
            _demoNavigationIndex > 0
        ? _demoNavigationPath.sublist(
            0,
            _demoNavigationIndex + 1,
          )
        : const <LatLng>[];
    final landmarks =
        route.landmarks.isNotEmpty ? route.landmarks : const <LandmarkView>[];
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              route.accent.withValues(alpha: 0.18),
              const Color(0xFF0B1624),
              const Color(0xFF071018),
            ],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
             options: MapOptions(
  center: route.routeCenter,
  zoom: route.zoom,
  maxZoom: 18,
  minZoom: 12,
  interactiveFlags: InteractiveFlag.drag |
      InteractiveFlag.doubleTapZoom |
      InteractiveFlag.pinchZoom |
      InteractiveFlag.flingAnimation,
),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
                  userAgentPackageName: 'visit_jericho',
                ),
                if (_navigationGeometry.length >= 2)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _navigationGeometry,
                        color: const Color(0xFF22D3EE),
                        strokeWidth: 6,
                      ),
                    ],
                  ),
                if (_approachRoute.length >= 2 && !_navigationActive)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _approachRoute,
                        color: const Color(0xFF60A5FA),
                        strokeWidth: 4,
                      ),
                    ],
                  ),
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: points,
                      color: route.accent,
                      strokeWidth: 5,
                    ),
                  ],
                ),


                if (demoCompletedPoints.length >= 2)
  PolylineLayer(
    polylines: [
      Polyline(
        points:
            demoCompletedPoints,
        color:
            const Color(0xFF22D3EE),
        strokeWidth: 7,
      ),
    ],
  ),
                MarkerLayer(
                  markers: [
                    if (_userLocation != null)
                      Marker(
                        width: 44,
                        height: 44,
                        point: _userLocation!,
                        builder: (context) => Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF3B82F6),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF3B82F6).withValues(alpha: 0.5),
                                blurRadius: 12,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: const Icon(Icons.person_pin_circle,
                              color: Colors.white, size: 22),
                        ),
                      ),
                    if (widget.tripStart != null)
                      Marker(
                        width: 44,
                        height: 44,
                        point: widget.tripStart!,
                        builder: (context) => Container(
                          decoration: BoxDecoration(
                            color: route.accent,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                          ),
                          child: const Icon(Icons.flag_rounded,
                              color: Colors.white, size: 20),
                        ),
                      ),
                    ...landmarks
                      .map(
                        (landmark) => Marker(
                          width: 152,
                          height: 86,
                          point: LatLng(landmark.lat, landmark.lng),
                         builder: (context) => GestureDetector(
  onTap: () {
    widget.onLandmarkTap?.call(landmark);
  },
  child: _MapPinMarker(
    accent: route.accent,
    title: landmark.localizedTitle(widget.isArabic),
    label: landmark.localizedLabel(widget.isArabic),
  ),
),
                        ),
                      ),
                    ..._filteredServices.map(
                      (service) => Marker(
                        width: 120,
                        height: 72,
                        point: LatLng(service.lat, service.lng),
                        builder: (context) => GestureDetector(
                          onTap: () => setState(
                            () => _selectedServiceSlug =
                                _selectedServiceSlug == service.slug
                                    ? null
                                    : service.slug,
                          ),
                          child: _EssentialServiceMarker(
                            service: service,
                            isArabic: widget.isArabic,
                            selected: _selectedServiceSlug == service.slug,
                          ),
                        ),
                      ),
                    ),
                    ...widget.vendorShops.map(
                      (shop) => Marker(
                        width: 44,
                        height: 44,
                        point: LatLng(shop.lat, shop.lng),
                        builder: (context) => GestureDetector(
                          onTap: () {
                            widget.onVendorShopTap?.call(shop);
                          },
                          child: VendorShopMapMarker(
                            shopType: shop.shopType,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (_approachRoute.length >= 2 && !_navigationActive)
              Positioned(
                left: 18,
                top: 135,
                child: _approachLegend(widget.isArabic, _approachLabel),
              ),
            Positioned(
              left: 18,
              top: 18,
              child: _glassCaption(
                route.localizedTitle(widget.isArabic),
                route.localizedSummary(widget.isArabic),
                route.accent,
              ),
            ),
            Positioned(
              right: 18,
              top: 18,
              child: _routeLegend(route, widget.isArabic),
            ),
            if (widget.essentialServices.isNotEmpty)
              Positioned(
                right: 18,
                top: 72,
                child: _essentialServicesLegend(
                  widget.isArabic,
                  _visibleServiceTypes,
                  _toggleServiceType,
                ),
              ),
            if (_selectedServiceSlug != null)
              Positioned(
                left: 18,
                right: 18,
                bottom: _navigationActive ? 235 : 145,
                child: _serviceDetailCard(
                  widget.essentialServices.firstWhere(
                    (s) => s.slug == _selectedServiceSlug,
                  ),
                  widget.isArabic,
                  onClose: () => setState(() => _selectedServiceSlug = null),
                ),
              ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 78,
              child: _voiceNavigationPanel(route.accent),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 18,
              child: _routeFooter(route, points.length, widget.isArabic),
            ),
          ],
        ),
      ),
    );
  }

  Widget _approachLegend(bool isArabic, String? distanceLabel) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF60A5FA).withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 22,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF60A5FA),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                isArabic ? 'طريقك → بداية الجولة' : 'You → trip start',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (distanceLabel != null) ...[
                const SizedBox(width: 6),
                Text(
                  '· $distanceLabel',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 10,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _glassCaption(String title, String summary, Color accent) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 260),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.32),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withValues(alpha: 0.30)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                summary,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.74),
                  fontSize: 11,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _routeLegend(RouteVariantView route, bool isArabic) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.34),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: route.accent.withValues(alpha: 0.28)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: route.accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                isArabic ? 'خريطة حقيقية' : 'Real map',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _essentialServicesLegend(
    bool isArabic,
    Set<String> visibleTypes,
    void Function(String type) onToggle,
  ) {
    final types = _allServiceTypes
        .where((t) =>
            widget.essentialServices.any((s) => s.serviceType == t))
        .toList();
    if (types.isEmpty) return const SizedBox.shrink();

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 168),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.48),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isArabic ? 'خدمات أساسية' : 'Essential services',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: types.map((type) {
                  final sample = widget.essentialServices
                      .firstWhere((s) => s.serviceType == type);
                  final active = visibleTypes.contains(type);
                  return GestureDetector(
                    onTap: () => onToggle(type),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? sample.color.withValues(alpha: 0.28)
                            : Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: active
                              ? sample.color.withValues(alpha: 0.65)
                              : Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            sample.icon,
                            size: 11,
                            color: active ? sample.color : Colors.white54,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            sample.localizedTypeLabel(isArabic),
                            style: TextStyle(
                              color: active ? Colors.white : Colors.white54,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _serviceDetailCard(
    EssentialServiceView service,
    bool isArabic, {
    required VoidCallback onClose,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: service.color.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: service.color.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: service.color.withValues(alpha: 0.5)),
                ),
                child: Icon(service.icon, color: service.color, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      service.localizedTitle(isArabic),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      service.localizedTypeLabel(isArabic),
                      style: TextStyle(
                        color: service.color,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (service.addressHint.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        service.addressHint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.68),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _routeFooter(RouteVariantView route, int pointCount, bool isArabic) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  route.localizedSummary(isArabic),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: route.accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: route.accent.withValues(alpha: 0.32),
                  ),
                ),
                child: Text(
                  '${route.landmarks.length.toString()} ${isArabic ? 'محطات' : 'Stops'}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapPinMarker extends StatelessWidget {
  final Color accent;
  final String title;
  final String label;

  const _MapPinMarker(
      {required this.accent, required this.title, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          constraints: const BoxConstraints(maxWidth: 140),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.76),
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: accent,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.40),
                blurRadius: 16,
                spreadRadius: 2,
              )
            ],
          ),
          child: const Icon(Icons.place_rounded, color: Colors.white, size: 16),
        ),
      ],
    );
  }
}

class _EssentialServiceMarker extends StatelessWidget {
  final EssentialServiceView service;
  final bool isArabic;
  final bool selected;

  const _EssentialServiceMarker({
    required this.service,
    required this.isArabic,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final glow = selected ? 18.0 : 10.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (selected)
          Container(
            constraints: const BoxConstraints(maxWidth: 108),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.82),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: service.color.withValues(alpha: 0.55)),
            ),
            child: Text(
              service.localizedTitle(isArabic),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        if (selected) const SizedBox(height: 4),
        Container(
          width: selected ? 34 : 30,
          height: selected ? 34 : 30,
          decoration: BoxDecoration(
            color: service.color,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Colors.white,
              width: selected ? 2.5 : 2,
            ),
            boxShadow: [
              BoxShadow(
                color: service.color.withValues(alpha: 0.55),
                blurRadius: glow,
                spreadRadius: selected ? 2 : 1,
              ),
            ],
          ),
          child: Icon(service.icon, color: Colors.white, size: selected ? 18 : 15),
        ),
      ],
    );
  }
}

class EssentialServiceView {
  final String slug;
  final String title;
  final String titleAr;
  final String serviceType;
  final String typeLabel;
  final String typeLabelAr;
  final Color color;
  final double lat;
  final double lng;
  final String addressHint;

  EssentialServiceView({
    required this.slug,
    required this.title,
    required this.titleAr,
    required this.serviceType,
    required this.typeLabel,
    required this.typeLabelAr,
    required this.color,
    required this.lat,
    required this.lng,
    required this.addressHint,
  });

  factory EssentialServiceView.fromJson(Map<String, dynamic> json) {
    Color parseColor(String? hex) {
      final raw = (hex ?? '#94A3B8').replaceAll('#', '');
      final value = int.tryParse(raw, radix: 16) ?? 0x94A3B8;
      return Color(0xFF000000 | value);
    }

    return EssentialServiceView(
      slug: (json['slug'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      titleAr: (json['titleAr'] ?? json['title_ar'] ?? '').toString(),
      serviceType: (json['serviceType'] ?? json['service_type'] ?? '').toString(),
      typeLabel: (json['typeLabel'] ?? json['type_label'] ?? '').toString(),
      typeLabelAr:
          (json['typeLabelAr'] ?? json['type_label_ar'] ?? '').toString(),
      color: parseColor((json['color'] ?? '').toString()),
      lat: (json['lat'] as num?)?.toDouble() ?? 0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0,
      addressHint: (json['addressHint'] ?? json['address_hint'] ?? '').toString(),
    );
  }

  String localizedTitle(bool isArabic) =>
      isArabic && titleAr.isNotEmpty ? titleAr : title;

  String localizedTypeLabel(bool isArabic) =>
      isArabic && typeLabelAr.isNotEmpty ? typeLabelAr : typeLabel;

  IconData get icon {
    switch (serviceType) {
      case 'hospital':
        return Icons.local_hospital_rounded;
      case 'pharmacy':
        return Icons.medical_services_rounded;
      case 'supermarket':
        return Icons.shopping_cart_rounded;
      case 'mall':
        return Icons.store_mall_directory_rounded;
      case 'atm':
        return Icons.atm_rounded;
      case 'restaurant':
        return Icons.restaurant_rounded;
      case 'police':
        return Icons.local_police_rounded;
      case 'mosque':
        return Icons.mosque_rounded;
      default:
        return Icons.place_rounded;
    }
  }
}

class VendorShopMapView {
  final String id;
  final String title;
  final String titleAr;
  final String shopType;
  final double lat;
  final double lng;

  VendorShopMapView({
    required this.id,
    required this.title,
    required this.titleAr,
    required this.shopType,
    required this.lat,
    required this.lng,
  });

  factory VendorShopMapView.fromJson(Map<String, dynamic> json) {
    return VendorShopMapView(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? json['nameEn'] ?? json['name_en'] ?? '').toString(),
      titleAr: (json['titleAr'] ?? json['nameAr'] ?? json['name_ar'] ?? '').toString(),
      shopType: (json['shopType'] ?? json['shop_type'] ?? 'other').toString(),
      lat: (json['lat'] as num?)?.toDouble() ?? 0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0,
    );
  }

  String localizedTitle(bool isArabic) =>
      isArabic && titleAr.isNotEmpty ? titleAr : title;
}

class VisitPlanView {
  final String title;
  final String titleAr;
  final String summary;
  final String summaryAr;
  final String selectedRouteId;
  final String durationLabel;
  final String durationLabelAr;
  final String budgetLabel;
  final String budgetLabelAr;
  final String paceLabel;
  final String paceLabelAr;
  final LatLng mapCenter;
  final double mapZoom;
  final List<RouteVariantView> routeOptions;
  final List<LandmarkView> landmarks;
  final List<EssentialServiceView> essentialServices;
  final List<VendorShopMapView> vendorShops;
  final List<VisitStopView> itinerary;
  final List<VisitExperienceView> experiences;
  final int metaLandmarkCount;
  final int metaActivityCount;
  final bool isEmpty;
  final LatLng? tripStart;
  final Map<String, dynamic>? weather;

  VisitPlanView({
    required this.title,
    required this.titleAr,
    required this.summary,
    required this.summaryAr,
    required this.selectedRouteId,
    required this.durationLabel,
    required this.durationLabelAr,
    required this.budgetLabel,
    required this.budgetLabelAr,
    required this.paceLabel,
    required this.paceLabelAr,
    required this.mapCenter,
    required this.mapZoom,
    required this.routeOptions,
    required this.landmarks,
    this.essentialServices = const [],
    this.vendorShops = const [],
    required this.itinerary,
    required this.experiences,
    this.metaLandmarkCount = 0,
    this.metaActivityCount = 0,
    this.isEmpty = false,
    this.tripStart,
    this.weather,
  });

  bool get hasMeta => metaLandmarkCount > 0 || metaActivityCount > 0;

  factory VisitPlanView.fromJson(Map<String, dynamic> json) {
    final plan = json['plan'] is Map
        ? Map<String, dynamic>.from(json['plan'] as Map)
        : <String, dynamic>{};
    final map = plan['map'] is Map
        ? Map<String, dynamic>.from(plan['map'] as Map)
        : <String, dynamic>{};

    LatLng parseLatLng(Map<String, dynamic> data) {
      final lat = (data['lat'] as num?)?.toDouble() ?? 31.8664;
      final lng = (data['lng'] as num?)?.toDouble() ?? 35.4533;
      return LatLng(lat, lng);
    }

    final rawRoutes =
        plan['routeOptions'] as List? ?? map['routes'] as List? ?? const [];
    final routeOptions = rawRoutes
        .whereType<Map>()
        .map((route) =>
            RouteVariantView.fromJson(Map<String, dynamic>.from(route)))
        .toList();

    final landmarks = (map['landmarks'] as List? ?? const [])
        .whereType<Map>()
        .map((marker) =>
            LandmarkView.fromJson(Map<String, dynamic>.from(marker)))
        .toList();

    final essentialServices = (map['essentialServices'] as List? ?? const [])
        .whereType<Map>()
        .map((item) =>
            EssentialServiceView.fromJson(Map<String, dynamic>.from(item)))
        .toList();

    final vendorShops = (map['vendorShops'] as List? ?? const [])
        .whereType<Map>()
        .map((item) =>
            VendorShopMapView.fromJson(Map<String, dynamic>.from(item)))
        .toList();

    final itinerary = (plan['itinerary'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => VisitStopView.fromJson(Map<String, dynamic>.from(item)))
        .toList();

    final experiences = (plan['experiences'] as List? ?? const [])
        .whereType<Map>()
        .map((item) =>
            VisitExperienceView.fromJson(Map<String, dynamic>.from(item)))
        .toList();

    final defaultRouteId = (plan['selectedRouteId'] ?? 'auto').toString();
    if (routeOptions.isNotEmpty) {
      for (var index = 0; index < routeOptions.length; index++) {
        routeOptions[index] = routeOptions[index]
            .copyWith(isDefault: routeOptions[index].id == defaultRouteId);
      }
    }

    final meta = plan['meta'] is Map
        ? Map<String, dynamic>.from(plan['meta'] as Map)
        : <String, dynamic>{};

    LatLng? tripStart;
    if (plan['tripStart'] is Map) {
      final ts = Map<String, dynamic>.from(plan['tripStart'] as Map);
      final lat = (ts['lat'] as num?)?.toDouble();
      final lng = (ts['lng'] as num?)?.toDouble();
      if (lat != null && lng != null) tripStart = LatLng(lat, lng);
    }

    Map<String, dynamic>? weather;
    if (plan['weather'] is Map) {
      weather = Map<String, dynamic>.from(plan['weather'] as Map);
    }

    return VisitPlanView(
      title: (plan['title'] ?? '          Trip Planner').toString(),
      titleAr: (plan['titleAr'] ?? plan['title_ar'] ?? '').toString(),
      summary: (plan['summary'] ?? '').toString(),
      summaryAr: (plan['summaryAr'] ?? plan['summary_ar'] ?? '').toString(),
      selectedRouteId: defaultRouteId,
      durationLabel: (plan['durationLabel'] ?? '').toString(),
      durationLabelAr: (plan['durationLabelAr'] ?? plan['duration_label_ar'] ?? '').toString(),
      budgetLabel: (plan['budgetLabel'] ?? '').toString(),
      budgetLabelAr: (plan['budgetLabelAr'] ?? plan['budget_label_ar'] ?? '').toString(),
      paceLabel: (plan['paceLabel'] ?? '').toString(),
      paceLabelAr: (plan['paceLabelAr'] ?? plan['pace_label_ar'] ?? '').toString(),
      mapCenter: map['center'] is Map
          ? parseLatLng(Map<String, dynamic>.from(map['center'] as Map))
          : LatLng(31.868, 35.45),
      mapZoom: (map['zoom'] as num?)?.toDouble() ?? 14.0,
      routeOptions: routeOptions,
      landmarks: landmarks,
      essentialServices: essentialServices,
      vendorShops: vendorShops,
      itinerary: itinerary,
      experiences: experiences,
      metaLandmarkCount: (meta['landmarkCount'] as num?)?.toInt() ?? 0,
      metaActivityCount: (meta['activityCount'] as num?)?.toInt() ?? 0,
      isEmpty: meta['empty'] == true || routeOptions.isEmpty,
      tripStart: tripStart,
      weather: weather,
    );
  }

  RouteVariantView? selectedRoute(String? forcedId) {
    if (routeOptions.isEmpty) return null;
    final routeId = forcedId ?? selectedRouteId;
    return routeOptions.firstWhere(
      (route) => route.id == routeId,
      orElse: () => routeOptions.first,
    );
  }

  RouteVariantView? get defaultRoute {
    if (routeOptions.isEmpty) return null;
    return routeOptions.firstWhere(
      (route) => route.isDefault,
      orElse: () => routeOptions.first,
    );
  }
}

class RouteVariantView {
  final String id;
  final String title;
  final String titleAr;
  final String summary;
  final String summaryAr;
  final Color accent;
  final List<LatLng> points;
  final List<LandmarkView> landmarks;
  final List<VisitStopView> itinerary;
  final List<VisitExperienceView> experiences;
  final String durationLabel;
  final String budgetLabel;
  final String paceLabel;
  final bool isDefault;

  RouteVariantView({
    required this.id,
    required this.title,
    required this.titleAr,
    required this.summary,
    required this.summaryAr,
    required this.accent,
    required this.points,
    required this.landmarks,
    this.itinerary = const [],
    this.experiences = const [],
    required this.durationLabel,
    required this.budgetLabel,
    required this.paceLabel,
    required this.isDefault,
  });

  factory RouteVariantView.fromJson(Map<String, dynamic> json) {
    LatLng parseLatLng(Map<String, dynamic> data) {
      final lat = (data['lat'] as num?)?.toDouble() ?? 31.8664;
      final lng = (data['lng'] as num?)?.toDouble() ?? 35.4533;
      return LatLng(lat, lng);
    }

    final landmarks = (json['landmarks'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => LandmarkView.fromJson(Map<String, dynamic>.from(item)))
        .toList();
final itinerary = (json['itinerary'] as List? ?? const [])
    .whereType<Map>()
    .map(
      (item) => VisitStopView.fromJson(
        Map<String, dynamic>.from(item),
      ),
    )
    .toList();

final experiences = (json['experiences'] as List? ?? const [])
    .whereType<Map>()
    .map(
      (item) => VisitExperienceView.fromJson(
        Map<String, dynamic>.from(item),
      ),
    )
    .toList();

return RouteVariantView(
      id: (json['id'] ?? 'auto').toString(),
      title: (json['title'] ?? '').toString(),
      titleAr: (json['titleAr'] ?? json['title_ar'] ?? '').toString(),
      summary: (json['summary'] ?? '').toString(),
      summaryAr: (json['summaryAr'] ?? json['summary_ar'] ?? '').toString(),
      accent: Color(_colorFromHex((json['accent'] ?? '#4FD1C5').toString())),
      points: (json['points'] as List? ?? const [])
          .whereType<Map>()
          .map((point) => parseLatLng(Map<String, dynamic>.from(point)))
          .toList(),
      landmarks: landmarks,
      itinerary: itinerary,
      experiences: experiences,
      durationLabel: (json['durationLabel'] ?? '').toString(),
      budgetLabel: (json['budgetLabel'] ?? '').toString(),
      paceLabel: (json['paceLabel'] ?? '').toString(),
      isDefault: json['isDefault'] == true,
    );
  }

  RouteVariantView copyWith({bool? isDefault}) {
    return RouteVariantView(
      id: id,
      title: title,
      titleAr: titleAr,
      summary: summary,
      summaryAr: summaryAr,
      accent: accent,
      points: points,
      landmarks: landmarks,
      itinerary: itinerary,
      experiences: experiences,
      durationLabel: durationLabel,
      budgetLabel: budgetLabel,
      paceLabel: paceLabel,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  LatLng get center =>
      points.isNotEmpty ? points.first : LatLng(31.8664, 35.4533);
  double get zoom => 15.0;

  LatLng get routeCenter {
    if (points.isEmpty) return LatLng(31.8664, 35.4533);
    var sumLat = 0.0;
    var sumLng = 0.0;
    for (final point in points) {
      sumLat += point.latitude;
      sumLng += point.longitude;
    }
    return LatLng(sumLat / points.length, sumLng / points.length);
  }

  String localizedTitle(bool isArabic) {
    return isArabic && titleAr.isNotEmpty ? titleAr : title;
  }

  String localizedSummary(bool isArabic) {
    return isArabic && summaryAr.isNotEmpty ? summaryAr : summary;
  }

}

class LandmarkView {
  final String id;
  final String slug;
  final String title;
  final String titleAr;
  final String subtitle;
  final String labelAr;
  final String label;
  final double lat;
  final double lng;
  final Color accent;
  final String? audioEn;
  final String? audioAr;
  final String? bestVisitTime;
  final int expectedVisitDurationMinutes;
  final String expectedCrowd;
  final String? imageUrl;
  final String entryCost;

  LandmarkView({
    required this.id,
    this.slug = '',
    required this.title,
    required this.titleAr,
    required this.subtitle,
    required this.labelAr,
    required this.label,
    required this.lat,
    required this.lng,
    required this.accent,
    this.audioEn,
    this.audioAr,
    this.bestVisitTime,
    this.expectedVisitDurationMinutes = 20,
    this.expectedCrowd = 'low',
    this.imageUrl,
    this.entryCost = '',
  });

  factory LandmarkView.fromJson(Map<String, dynamic> json) {
    return LandmarkView(
      id: (json['id'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      titleAr: (json['titleAr'] ?? json['title_ar'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      labelAr: (json['labelAr'] ?? json['label_ar'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      lat: (json['lat'] as num?)?.toDouble() ?? 31.8664,
      lng: (json['lng'] as num?)?.toDouble() ?? 35.4533,
      accent: Color(_colorFromHex((json['accent'] ?? '#4FD1C5').toString())),
      audioEn: (json['audioEn'] ?? json['audio_en'] ?? null)?.toString(),
      audioAr: (json['audioAr'] ?? json['audio_ar'] ?? null)?.toString(),
      bestVisitTime: (json['bestVisitTime'] ?? json['best_visit_time'] ?? null)
          ?.toString(),
      expectedVisitDurationMinutes: (json['expectedVisitDurationMinutes'] ??
              json['expected_visit_duration_minutes'] ??
              20) is int
          ? (json['expectedVisitDurationMinutes'] ??
              json['expected_visit_duration_minutes'] ??
              20)
          : int.tryParse((json['expectedVisitDurationMinutes'] ??
                      json['expected_visit_duration_minutes'] ??
                      '20')
                  .toString()) ??
              20,
      expectedCrowd:
          (json['expectedCrowd'] ?? json['expected_crowd'] ?? 'low').toString(),
      imageUrl: (json['imageUrl'] ?? json['image_url'])?.toString(),
      entryCost: (json['entryCost'] ?? json['entry_cost'] ?? '').toString(),
    );
  }

  String localizedTitle(bool isArabic) {
    return isArabic && titleAr.isNotEmpty ? titleAr : title;
  }

  String localizedLabel(bool isArabic) {
    return isArabic && labelAr.isNotEmpty ? labelAr : label;
  }
}

class VisitStopView {
  final String time;
  final String title;
  final String titleAr;
  final String subtitle;
  final String subtitleAr;
  final String cost;
  final String effort;
  final String duration;
  final double lat;
  final double lng;
  final int? travelFromPrevMeters;
  final int? travelFromPrevMinutes;
  final int breakAfterMinutes;
  final String breakTitle;
  final String breakTitleAr;

  VisitStopView({
    required this.time,
    required this.title,
    required this.titleAr,
    required this.subtitle,
    required this.subtitleAr,
    required this.cost,
    required this.effort,
    required this.duration,
    required this.lat,
    required this.lng,
    this.travelFromPrevMeters,
    this.travelFromPrevMinutes,
    this.breakAfterMinutes = 0,
    this.breakTitle = '',
    this.breakTitleAr = '',
  });

  factory VisitStopView.fromJson(Map<String, dynamic> json) {
    return VisitStopView(
      time: (json['time'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      titleAr: (json['titleAr'] ?? json['title_ar'] ?? json['title'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      subtitleAr: (json['subtitleAr'] ?? json['subtitle_ar'] ?? json['subtitle'] ?? '').toString(),
      cost: (json['cost'] ?? '').toString(),
      effort: (json['effort'] ?? '').toString(),
      duration: (json['duration'] ?? '').toString(),
      lat: (json['lat'] as num?)?.toDouble() ?? 31.8664,
      lng: (json['lng'] as num?)?.toDouble() ?? 35.4533,
      travelFromPrevMeters: (json['travelFromPrevMeters'] ??
              json['travel_from_prev_meters']) is int
          ? (json['travelFromPrevMeters'] ?? json['travel_from_prev_meters'])
          : int.tryParse((json['travelFromPrevMeters'] ??
                  json['travel_from_prev_meters'] ??
                  '')
              .toString()),
      travelFromPrevMinutes: (json['travelFromPrevMinutes'] ??
              json['travel_from_prev_minutes']) is int
          ? (json['travelFromPrevMinutes'] ?? json['travel_from_prev_minutes'])
          : int.tryParse((json['travelFromPrevMinutes'] ??
                  json['travel_from_prev_minutes'] ??
                  '')
              .toString()),
      breakAfterMinutes: (json['breakAfterMinutes'] ??
              json['break_after_minutes']) is int
          ? (json['breakAfterMinutes'] ?? json['break_after_minutes'])
          : int.tryParse((json['breakAfterMinutes'] ??
                      json['break_after_minutes'] ??
                      '0')
                  .toString()) ??
              0,
      breakTitle:
          (json['breakTitle'] ?? json['break_title'] ?? '').toString(),
      breakTitleAr:
          (json['breakTitleAr'] ?? json['break_title_ar'] ?? '').toString(),
    );
  }
}

class VisitExperienceView {
  final String title;
  final String titleAr;
  final String subtitle;
  final String subtitleAr;
  final String label;
  final IconData icon;

  VisitExperienceView({
    required this.title,
    required this.titleAr,
    required this.subtitle,
    required this.subtitleAr,
    required this.label,
    required this.icon,
  });

  factory VisitExperienceView.fromJson(Map<String, dynamic> json) {
    return VisitExperienceView(
      title: (json['title'] ?? '').toString(),
      titleAr: (json['titleAr'] ?? json['title_ar'] ?? json['title'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      subtitleAr: (json['subtitleAr'] ?? json['subtitle_ar'] ?? json['subtitle'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      icon: _iconFromName((json['icon'] ?? '').toString()),
    );
  }
}

IconData _iconFromName(String name) {
  switch (name) {
    case 'school':
      return Icons.school_rounded;
    case 'auto_stories':
      return Icons.auto_stories_rounded;
    case 'account_balance':
      return Icons.account_balance_rounded;
    case 'explore':
      return Icons.explore_rounded;
    case 'landscape':
      return Icons.landscape_rounded;
    case 'restaurant':
      return Icons.restaurant_rounded;
    case 'menu_book':
      return Icons.menu_book_rounded;
    case 'handyman':
      return Icons.handyman_rounded;
    case 'agriculture':
      return Icons.agriculture_rounded;
    case 'ramen_dining':
      return Icons.ramen_dining_rounded;
    case 'family_restroom':
      return Icons.family_restroom_rounded;
    case 'store':
      return Icons.store_rounded;
    default:
      return Icons.place_rounded;
  }
}

int _colorFromHex(String hex) {
  final normalized = hex.replaceAll('#', '').padLeft(6, '0');
  return int.parse('FF$normalized', radix: 16);
}