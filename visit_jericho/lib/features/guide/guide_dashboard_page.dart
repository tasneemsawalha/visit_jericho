import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_palette.dart';
import '../../data/auth_service.dart';
import '../../data/guide_service.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/app_top_controls.dart';
import '../auth/auth_locale.dart';

class GuideDashboardPage extends ConsumerStatefulWidget {
  const GuideDashboardPage({super.key});

  @override
  ConsumerState<GuideDashboardPage> createState() =>
      _GuideDashboardPageState();
}

class _GuideDashboardPageState
    extends ConsumerState<GuideDashboardPage> {
  final _auth = AuthService();
  final _guide = GuideService();

  late Future<Map<String, dynamic>?> _future;
  String? _loadingLocationBookingId;

  static const accent = Color(0xFF0F766E);

  bool get isArabic =>
      ref.watch(authLanguageProvider) == AuthLanguage.ar;

  String t(String en, String ar) => isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>?> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');

    if (token == null || token.isEmpty) return null;

    final profileResponse = await _auth.getProfile(token);
    if (profileResponse.statusCode != 200 ||
        profileResponse.data is! Map) {
      return null;
    }

    final guideResponse = await _guide.getGuideProfile(token);
    final bookingsResponse = await _guide.getAssignedBookings(token);
    final availabilityResponse = await _guide.getAvailability(token);

    return {
      'profileData':
          Map<String, dynamic>.from(profileResponse.data as Map),
      'guideData': guideResponse.data,
      'bookingsData': bookingsResponse.data,
      'availabilityData': availabilityResponse.data,
    };
  }

  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    await _future;
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('refresh_token');

    if (mounted) {
      context.go('/signin');
    }
  }

  Future<void> _changeBookingStatus(
    String bookingId, {
    required bool complete,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');

    if (token == null || token.isEmpty) return;

    final response = complete
        ? await _guide.completeBooking(token, bookingId)
        : await _guide.startBooking(token, bookingId);

    if (!mounted) return;

    if (response.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            complete
                ? t('Tour completed successfully.',
                    'تم إنهاء الجولة بنجاح.')
                : t('Tour started successfully.',
                    'تم بدء الجولة بنجاح.'),
          ),
        ),
      );
      await _refresh();
    } else {
      final message = response.data is Map
          ? (response.data['error'] ?? t('Something went wrong.',
              'حدث خطأ ما.'))
          : t('Something went wrong.', 'حدث خطأ ما.');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message.toString())),
      );
    }
  }


  Future<void> _confirmPayment(String bookingId) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) return;

    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('Confirm payment', 'تأكيد الدفع')),
        content: Text(t(
          'Did the visitor pay you for this tour?',
          'هل دفع لك السائح قيمة هذه الجولة؟',
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('No', 'لا'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(t('Yes, paid', 'نعم، دفع'))),
        ],
      ),
    );
    if (answer != true) return;

    final response = await _guide.confirmBookingPayment(token, bookingId);
    if (!mounted) return;
    final message = response.data is Map
        ? (response.data['message'] ?? response.data['error'] ?? '').toString()
        : '';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message.isEmpty ? t('Payment confirmed.', 'تم تأكيد الدفع.') : message),
    ));
    if (response.statusCode == 200) await _refresh();
  }



  String _formatLocationUpdatedAt(dynamic value) {
    final parsed = DateTime.tryParse((value ?? '').toString());
    if (parsed == null) return t('Unknown', 'غير معروف');

    final local = parsed.toLocal();
    final date =
        '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
    final time =
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}:'
        '${local.second.toString().padLeft(2, '0')}';

    return '$date $time';
  }

  Future<void> _showVisitorLocation(
    String bookingId,
    String visitorName,
  ) async {
    if (bookingId.isEmpty || _loadingLocationBookingId != null) return;

    setState(() => _loadingLocationBookingId = bookingId);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('access_token');

      if (token == null || token.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Your session has expired. Please sign in again.',
                'انتهت جلستك. يرجى تسجيل الدخول مرة أخرى.',
              ),
            ),
          ),
        );
        return;
      }

      final response =
          await _guide.getVisitorLiveLocation(token, bookingId);

      if (!mounted) return;

      if (response.statusCode != 200 || response.data is! Map) {
        final message = response.data is Map
            ? (response.data['error'] ??
                    t(
                      'Could not load the visitor location.',
                      'تعذّر تحميل موقع السائح.',
                    ))
                .toString()
            : t(
                'Could not load the visitor location.',
                'تعذّر تحميل موقع السائح.',
              );

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
        return;
      }

      final responseMap =
          Map<String, dynamic>.from(response.data as Map);
      final rawLocation = responseMap['location'];

      if (rawLocation is! Map) {
        final message = (responseMap['message'] ??
                t(
                  'The visitor is not sharing a location now.',
                  'السائح لا يشارك موقعه حاليًا.',
                ))
            .toString();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
        return;
      }

      final location =
          Map<String, dynamic>.from(rawLocation);
      final latitude =
          double.tryParse((location['latitude'] ?? '').toString());
      final longitude =
          double.tryParse((location['longitude'] ?? '').toString());
      final accuracy =
          double.tryParse((location['accuracy_meters'] ?? '').toString());
      final ageSeconds =
          int.tryParse((location['age_seconds'] ?? '').toString());
      final isStale = location['is_stale'] == true;

      if (latitude == null || longitude == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'The received coordinates are invalid.',
                'الإحداثيات المستلمة غير صالحة.',
              ),
            ),
          ),
        );
        return;
      }

      final coordinates =
          '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';
      final mapsText =
          'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          final palette = dialogContext.palette;

          return AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.location_on_rounded, color: accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    t(
                      '$visitorName live location',
                      'الموقع المباشر لـ $visitorName',
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 430,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isStale
                          ? Colors.orange.withValues(alpha: 0.10)
                          : accent.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isStale
                              ? Icons.warning_amber_rounded
                              : Icons.gps_fixed_rounded,
                          color: isStale ? Colors.orange : accent,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            isStale
                                ? t(
                                    'This location may be outdated.',
                                    'قد يكون هذا الموقع قديمًا.',
                                  )
                                : t(
                                    'The visitor location is active.',
                                    'موقع السائح نشط.',
                                  ),
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _locationDialogLine(
                    Icons.pin_drop_outlined,
                    t('Coordinates', 'الإحداثيات'),
                    coordinates,
                  ),
                  const SizedBox(height: 10),
                  _locationDialogLine(
                    Icons.access_time_rounded,
                    t('Last update', 'آخر تحديث'),
                    _formatLocationUpdatedAt(location['updated_at']),
                  ),
                  if (ageSeconds != null) ...[
                    const SizedBox(height: 10),
                    _locationDialogLine(
                      Icons.timelapse_rounded,
                      t('Location age', 'عمر الموقع'),
                      t(
                        '$ageSeconds seconds',
                        '$ageSeconds ثانية',
                      ),
                    ),
                  ],
                  if (accuracy != null) ...[
                    const SizedBox(height: 10),
                    _locationDialogLine(
                      Icons.gps_not_fixed_rounded,
                      t('Accuracy', 'الدقة'),
                      '${accuracy.toStringAsFixed(1)} m',
                    ),
                  ],
                  const SizedBox(height: 14),
                  SelectableText(
                    mapsText,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: coordinates),
                  );
                  if (!dialogContext.mounted) return;
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(
                      content: Text(
                        t(
                          'Coordinates copied.',
                          'تم نسخ الإحداثيات.',
                        ),
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.copy_rounded),
                label: Text(t('Copy coordinates', 'نسخ الإحداثيات')),
              ),
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: mapsText),
                  );
                  if (!dialogContext.mounted) return;
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(
                      content: Text(
                        t(
                          'Google Maps link copied.',
                          'تم نسخ رابط خرائط Google.',
                        ),
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.map_outlined),
                label: Text(t('Copy Maps link', 'نسخ رابط الخريطة')),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                style: FilledButton.styleFrom(backgroundColor: accent),
                child: Text(t('Done', 'تم')),
              ),
            ],
          );
        },
      );
    } finally {
      if (mounted) {
        setState(() => _loadingLocationBookingId = null);
      }
    }
  }

  Widget _locationDialogLine(
    IconData icon,
    String label,
    String value,
  ) {
    final palette = context.palette;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: accent, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 13,
                height: 1.4,
              ),
              children: [
                TextSpan(
                  text: '$label: ',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                TextSpan(text: value),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String _formatTime(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _showAddAvailabilityDialog() async {
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
    TimeOfDay startTime = const TimeOfDay(hour: 9, minute: 0);
    TimeOfDay endTime = const TimeOfDay(hour: 12, minute: 0);
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> pickDate() async {
              final picked = await showDatePicker(
                context: context,
                initialDate: selectedDate,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (picked != null) {
                setDialogState(() => selectedDate = picked);
              }
            }

            Future<void> pickStart() async {
              final picked = await showTimePicker(
                context: context,
                initialTime: startTime,
              );
              if (picked != null) {
                setDialogState(() => startTime = picked);
              }
            }

            Future<void> pickEnd() async {
              final picked = await showTimePicker(
                context: context,
                initialTime: endTime,
              );
              if (picked != null) {
                setDialogState(() => endTime = picked);
              }
            }

            Future<void> save() async {
              final startMinutes = startTime.hour * 60 + startTime.minute;
              final endMinutes = endTime.hour * 60 + endTime.minute;

              if (endMinutes <= startMinutes) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      t(
                        'End time must be after start time.',
                        'يجب أن يكون وقت النهاية بعد وقت البداية.',
                      ),
                    ),
                  ),
                );
                return;
              }

              setDialogState(() => saving = true);

              final prefs = await SharedPreferences.getInstance();
              final token = prefs.getString('access_token');

              if (token == null || token.isEmpty) {
                if (dialogContext.mounted) {
                  setDialogState(() => saving = false);
                }
                return;
              }

              final response = await _guide.addAvailability(
                token,
                availableDate: _formatDate(selectedDate),
                startTime: _formatTime(startTime),
                endTime: _formatTime(endTime),
              );

              if (!mounted) return;

              if (response.statusCode == 200 || response.statusCode == 201) {
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      t(
                        'Availability added successfully.',
                        'تمت إضافة وقت التوفر بنجاح.',
                      ),
                    ),
                  ),
                );
                await _refresh();
              } else {
                if (dialogContext.mounted) {
                  setDialogState(() => saving = false);
                }
                final message = response.data is Map
                    ? (response.data['error'] ??
                            t('Could not save availability.',
                                'تعذر حفظ وقت التوفر.'))
                        .toString()
                    : t('Could not save availability.',
                        'تعذر حفظ وقت التوفر.');

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(message)),
                );
              }
            }

            return AlertDialog(
              title: Text(t('Add availability', 'إضافة وقت متاح')),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.calendar_month_rounded,
                        color: accent,
                      ),
                      title: Text(t('Date', 'التاريخ')),
                      subtitle: Text(_formatDate(selectedDate)),
                      onTap: saving ? null : pickDate,
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.schedule_rounded,
                        color: accent,
                      ),
                      title: Text(t('Start time', 'وقت البداية')),
                      subtitle: Text(startTime.format(context)),
                      onTap: saving ? null : pickStart,
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.schedule_outlined,
                        color: accent,
                      ),
                      title: Text(t('End time', 'وقت النهاية')),
                      subtitle: Text(endTime.format(context)),
                      onTap: saving ? null : pickEnd,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: Text(t('Cancel', 'إلغاء')),
                ),
                FilledButton(
                  onPressed: saving ? null : save,
                  style: FilledButton.styleFrom(backgroundColor: accent),
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(t('Save', 'حفظ')),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deleteAvailability(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');

    if (token == null || token.isEmpty) return;

    final response = await _guide.deleteAvailability(token, id);

    if (!mounted) return;

    if (response.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t(
              'Availability deleted.',
              'تم حذف وقت التوفر.',
            ),
          ),
        ),
      );
      await _refresh();
    } else {
      final message = response.data is Map
          ? (response.data['error'] ??
                  t('Could not delete availability.',
                      'تعذر حذف وقت التوفر.'))
              .toString()
          : t('Could not delete availability.',
              'تعذر حذف وقت التوفر.');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return AppScaffold(
      showHeroGradient: true,
      body: SafeArea(
        child: Directionality(
          textDirection:
              isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: FutureBuilder<Map<String, dynamic>?>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    t('Failed to load guide dashboard.',
                        'فشل تحميل لوحة المرشد.'),
                  ),
                );
              }

              final data = snapshot.data;

              final profileData =
                  data?['profileData'] is Map
                      ? Map<String, dynamic>.from(
                          data!['profileData'] as Map,
                        )
                      : <String, dynamic>{};

              final guideData =
                  data?['guideData'] is Map
                      ? Map<String, dynamic>.from(
                          data!['guideData'] as Map,
                        )
                      : <String, dynamic>{};

              final bookingsData =
                  data?['bookingsData'] is Map
                      ? Map<String, dynamic>.from(
                          data!['bookingsData'] as Map,
                        )
                      : <String, dynamic>{};

              final availabilityData =
                  data?['availabilityData'] is Map
                      ? Map<String, dynamic>.from(
                          data!['availabilityData'] as Map,
                        )
                      : <String, dynamic>{};

              final profile =
                  profileData['profile'] is Map
                      ? Map<String, dynamic>.from(
                          profileData['profile'] as Map,
                        )
                      : <String, dynamic>{};

              final user =
                  profileData['user'] is Map
                      ? Map<String, dynamic>.from(
                          profileData['user'] as Map,
                        )
                      : <String, dynamic>{};

              final guideProfile =
                  guideData['guideProfile'] is Map
                      ? Map<String, dynamic>.from(
                          guideData['guideProfile'] as Map,
                        )
                      : <String, dynamic>{};

              final bookings =
                  bookingsData['bookings'] is List
                      ? List<Map<String, dynamic>>.from(
                          (bookingsData['bookings'] as List).map(
                            (item) => item is Map
                                ? Map<String, dynamic>.from(item)
                                : <String, dynamic>{},
                          ),
                        )
                      : <Map<String, dynamic>>[];

              final availability =
                  availabilityData['availability'] is List
                      ? List<Map<String, dynamic>>.from(
                          (availabilityData['availability'] as List).map(
                            (item) => item is Map
                                ? Map<String, dynamic>.from(item)
                                : <String, dynamic>{},
                          ),
                        )
                      : <Map<String, dynamic>>[];

              final fullName = (profile['full_name'] ??
                      guideProfile['full_name'] ??
                      user['email'] ??
                      t('Tour Guide', 'مرشد سياحي'))
                  .toString();

              final email =
                  (profile['email'] ?? user['email'] ?? '').toString();

              final city =
                  (profile['city'] ?? guideProfile['city'] ?? '')
                      .toString();

              final country =
                  (profile['country'] ??
                          guideProfile['country'] ??
                          '')
                      .toString();

              final location = [city, country]
                  .where((value) => value.trim().isNotEmpty)
                  .join(', ');

              final today = DateTime.now();
              final todayKey =
                  '${today.year.toString().padLeft(4, '0')}-'
                  '${today.month.toString().padLeft(2, '0')}-'
                  '${today.day.toString().padLeft(2, '0')}';

              final todayTours = bookings.where((booking) {
                final date = (booking['booking_date'] ??
                        booking['tour_date'] ??
                        booking['date'] ??
                        '')
                    .toString();
                return date.startsWith(todayKey);
              }).length;

      final upcomingBookings = bookings.where((booking) {
  final status =
      (booking['booking_status'] ??
              booking['status'] ??
              '')
          .toString()
          .toLowerCase();

  if (status == 'cancelled' || status == 'rejected') {
    return false;
  }

  // أبقي الرحلة المكتملة ظاهرة حتى يؤكد المرشد استلام الدفع
  if (status == 'completed') {
    return booking['guide_confirmed_payment'] != true;
  }

  return true;
}).toList();

              final rating = (guideProfile['rating'] ??
                      guideProfile['average_rating'] ??
                      '—')
                  .toString();

              final earnings = (guideProfile['earnings'] ??
                      guideProfile['total_earnings'] ??
                      0)
                  .toString();

              return RefreshIndicator(
                onRefresh: _refresh,
                color: accent,
                child: SingleChildScrollView(
                  physics:
                      const AlwaysScrollableScrollPhysics(),
                  padding:
                      const EdgeInsets.fromLTRB(20, 14, 20, 28),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      LayoutBuilder(
  builder: (context, constraints) {
    final palette = context.palette;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        children: [
          // الجهة اليسار: Settings + Logout
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PopupMenuButton<String>(
                tooltip: t('Settings', 'الإعدادات'),
                icon: Icon(
                  Icons.settings_outlined,
                  color: palette.textPrimary,
                  size: 24,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                onSelected: (value) {
                  if (value == 'notifications') {
                    context.push('/profile/notifications');
                  } else if (value == 'messages') {
                    context.push('/guide/messages');
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem<String>(
                    value: 'notifications',
                    child: Directionality(
                      textDirection: isArabic
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.notifications_none_rounded,
                            color: accent,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            t('Notifications', 'الإشعارات'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'messages',
                    child: Directionality(
                      textDirection: isArabic
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.chat_bubble_outline_rounded,
                            color: accent,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            t('Messages', 'الرسائل'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(width: 4),

              IconButton(
                tooltip: t('Logout', 'تسجيل الخروج'),
                onPressed: _logout,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.logout_rounded,
                  color: palette.textPrimary,
                  size: 22,
                ),
              ),
            ],
          ),

          const Spacer(),

          // الجهة اليمين:
          // About + Language + Dark mode
          const AppTopControls(
            compact: true,
          ),
        ],
      ),
    );
  },
),
                      const SizedBox(height: 12),
                      _hero(fullName, location),
                      const SizedBox(height: 20),
                      _title(
                        t('Today at a glance',
                            'نظرة سريعة على اليوم'),
                      ),
                      const SizedBox(height: 10),
                      LayoutBuilder(
                        builder: (_, constraints) {
                          final width =
                              constraints.maxWidth >= 700
                                  ? (constraints.maxWidth - 36) / 4
                                  : (constraints.maxWidth - 12) / 2;

                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              _stat(
                                width,
                                Icons.calendar_month_rounded,
                                '$todayTours',
                                t('Today tours', 'جولات اليوم'),
                              ),
                              _stat(
                                width,
                                Icons.pending_actions_rounded,
                                '${upcomingBookings.length}',
                                t('Upcoming', 'القادمة'),
                              ),
                              _stat(
                                width,
                                Icons.star_rounded,
                                rating,
                                t('Rating', 'التقييم'),
                              ),
                              _stat(
                                width,
                                Icons.payments_outlined,
                                '\$$earnings',
                                t('Earnings', 'الأرباح'),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                      _availability(availability),
                      const SizedBox(height: 20),
                      _title(
                        t('Upcoming bookings',
                            'الحجوزات القادمة'),
                      ),
                      const SizedBox(height: 10),
                      if (upcomingBookings.isEmpty)
                        _emptyBookings()
                      else
                        ...upcomingBookings.map(_bookingCard),
                      const SizedBox(height: 20),
                      _title(
                        t('Quick actions', 'إجراءات سريعة'),
                      ),
                      const SizedBox(height: 10),
                      _action(
                        Icons.event_available_rounded,
                        t('Add availability',
                            'إضافة وقت متاح'),
                        t(
                          'Choose dates and hours when visitors can book you.',
                          'حددي الأيام والساعات التي يستطيع الزوار حجزك خلالها.',
                        ),
                        _showAddAvailabilityDialog,
                      ),
                      const SizedBox(height: 12),
                      _action(
                        Icons.notifications_none_rounded,
                        t('Notifications', 'الإشعارات'),
                        t(
                          'Manage tour and guide booking notification settings.',
                          'إدارة إعدادات إشعارات الجولات وحجوزات المرشد.',
                        ),
                        () => context.push('/profile/notifications'),
                      ),
                      const SizedBox(height: 12),
                      _action(
                        Icons.chat_bubble_outline_rounded,
                        t('Messages', 'الرسائل'),
                        t(
                          'Chat directly with visitors who contact you.',
                          'تواصل مباشرة مع السياح الذين يرسلون لك رسائل.',
                        ),
                        () => context.push('/guide/messages'),
                      ),
                      const SizedBox(height: 12),
                      _action(
                        Icons.groups_rounded,
                        t('Manage group tours', 'إدارة الرحلات الجماعية'),
                        t(
                          'Create tour plans for groups of up to five visitors.',
                          'أنشئي خطط رحلات جماعية لما يصل إلى خمسة سياح.',
                        ),
                        () => context.push('/guide/group-tours'),
                      ),
                      const SizedBox(height: 12),
                      _action(
                        Icons.person_outline_rounded,
                        t('Edit guide profile',
                            'تعديل ملف المرشد'),
                        t(
                          'Update your contact and profile information.',
                          'حدّثي بيانات التواصل والملف الشخصي.',
                        ),
                        () => context.push('/profile/edit'),
                      ),
                      const SizedBox(height: 20),
                      _profileSummary(
                        email,
                        location,
                        guideProfile,
                      ),
                      if (snapshot.connectionState ==
                          ConnectionState.waiting)
                        Padding(
                          padding:
                              const EdgeInsets.only(top: 14),
                          child: Text(
                            t(
                              'Loading guide profile…',
                              'جاري تحميل ملف المرشد…',
                            ),
                            style: TextStyle(
                              color: palette.textMuted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }


  DateTime? _bookingDateTimeForStart(Map<String, dynamic> booking) {
    final rawDate = (booking['booking_date'] ??
            booking['tour_date'] ??
            booking['date'] ??
            '')
        .toString()
        .split('T')
        .first;

    final rawTime =
        (booking['start_time'] ?? booking['time'] ?? '').toString();
    if (rawDate.isEmpty || rawTime.length < 5) return null;

    final normalizedTime = rawTime.substring(0, 5);
    return DateTime.tryParse('${rawDate}T$normalizedTime:00');
  }

  ({bool allowed, String message}) _startTourEligibility(
    Map<String, dynamic> booking,
  ) {
    final scheduled = _bookingDateTimeForStart(booking);
    if (scheduled == null) {
      return (
        allowed: false,
        message: t(
          'The booking date or time is invalid.',
          'تاريخ الحجز أو وقته غير صالح.',
        ),
      );
    }

    final now = DateTime.now();
    final scheduledDay =
        DateTime(scheduled.year, scheduled.month, scheduled.day);
    final today = DateTime(now.year, now.month, now.day);

    if (today.isBefore(scheduledDay)) {
      return (
        allowed: false,
        message: t(
          'Start Tour will be available on the booking day.',
          'سيصبح زر بدء الجولة متاحًا في يوم الحجز.',
        ),
      );
    }

    if (today.isAfter(scheduledDay)) {
      return (
        allowed: false,
        message: t(
          'This booking date has already passed.',
          'لقد مضى تاريخ هذا الحجز.',
        ),
      );
    }

    final windowStart = scheduled.subtract(const Duration(minutes: 15));
    final windowEnd = scheduled.add(const Duration(minutes: 30));

    if (now.isBefore(windowStart)) {
      return (
        allowed: false,
        message: t(
          'You can start the tour 15 minutes before the scheduled time.',
          'يمكنك بدء الجولة قبل الموعد المحدد بـ15 دقيقة.',
        ),
      );
    }

    if (now.isAfter(windowEnd)) {
      return (
        allowed: false,
        message: t(
          'The 30-minute start window has ended.',
          'انتهت مهلة بدء الجولة البالغة 30 دقيقة بعد الموعد.',
        ),
      );
    }

    return (
      allowed: true,
      message: t(
        'Meet the visitor before starting the tour.',
        'التقِ بالسائح قبل بدء الجولة.',
      ),
    );
  }

  Widget _bookingCard(Map<String, dynamic> booking) {
    final palette = context.palette;

    final id = (booking['id'] ?? '').toString();
    final status =
        (booking['booking_status'] ??
                booking['status'] ??
                'pending')
            .toString()
            .toLowerCase();

    final visitorData = booking['visitor'] is Map
        ? Map<String, dynamic>.from(booking['visitor'] as Map)
        : <String, dynamic>{};

    final visitor = (visitorData['full_name'] ??
            booking['visitor_name'] ??
            booking['customer_name'] ??
            t('Visitor', 'زائر'))
        .toString();

    final visitorPhone = (visitorData['phone'] ?? '').toString();
    final visitorEmail = (visitorData['email'] ?? '').toString();
    final date = (booking['booking_date'] ??
            booking['tour_date'] ??
            booking['date'] ??
            t('Date not set', 'التاريخ غير محدد'))
        .toString();

    final time = (booking['start_time'] ??
            booking['time'] ??
            t('Time not set', 'الوقت غير محدد'))
        .toString();

    final startEligibility = _startTourEligibility(booking);
        
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0x1A0F766E),
                child: Icon(Icons.person_rounded, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  visitor,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
              _statusBadge(status),
            ],
          ),
          const SizedBox(height: 14),
          _bookingLine(Icons.calendar_today_rounded, date),
          const SizedBox(height: 8),
          
          _bookingLine(Icons.schedule_rounded, time),
          if (visitorPhone.isNotEmpty) ...[
            const SizedBox(height: 8),
            _bookingLine(Icons.phone_outlined, visitorPhone),
          ],
          if (visitorEmail.isNotEmpty) ...[
            const SizedBox(height: 8),
            _bookingLine(Icons.email_outlined, visitorEmail),
          ],
          if (status == 'confirmed' || status == 'in_progress') ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: accent.withValues(alpha: 0.18),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.location_searching_rounded,
                        color: accent,
                        size: 21,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          t(
                            'Check the latest location shared by the visitor.',
                            'تحقق من آخر موقع شاركه السائح.',
                          ),
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: id.isEmpty ||
                              _loadingLocationBookingId != null
                          ? null
                          : () => _showVisitorLocation(id, visitor),
                      icon: _loadingLocationBookingId == id
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.my_location_rounded),
                      label: Text(
                        _loadingLocationBookingId == id
                            ? t(
                                'Loading location…',
                                'جاري تحميل الموقع…',
                              )
                            : t(
                                'View visitor location',
                                'عرض موقع السائح',
                              ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: accent,
                        side: BorderSide(
                          color: accent.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (status == 'confirmed') ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: startEligibility.allowed
                    ? accent.withValues(alpha: 0.10)
                    : palette.surfaceMuted,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    startEligibility.allowed
                        ? Icons.info_outline_rounded
                        : Icons.lock_clock_rounded,
                    color: startEligibility.allowed
                        ? accent
                        : palette.textMuted,
                    size: 20,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      startEligibility.message,
                      style: TextStyle(
                        color: startEligibility.allowed
                            ? palette.textPrimary
                            : palette.textSecondary,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: id.isEmpty || !startEligibility.allowed
                    ? null
                    : () => _changeBookingStatus(
                          id,
                          complete: false,
                        ),
                style: FilledButton.styleFrom(backgroundColor: accent),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(t('Start tour', 'بدء الجولة')),
              ),
            ),
          ],
          if (status == 'in_progress')
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: id.isEmpty
                    ? null
                    : () => _changeBookingStatus(
                          id,
                          complete: true,
                        ),
                style:
                    FilledButton.styleFrom(backgroundColor: accent),
                icon: const Icon(Icons.check_rounded),
                label:
                    Text(t('Complete tour', 'إنهاء الجولة')),
              ),
            ),
          if (status == 'completed')
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: id.isEmpty || booking['guide_confirmed_payment'] == true
                    ? null
                    : () => _confirmPayment(id),
                style: FilledButton.styleFrom(backgroundColor: accent),
                icon: const Icon(Icons.payments_rounded),
                label: Text(
                  booking['guide_confirmed_payment'] == true
                      ? t('Payment confirmed', 'تم تأكيد الدفع')
                      : t('Did the visitor pay?', 'هل دفع السائح؟'),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _statusBadge(String status) {
    final label = switch (status) {
      'in_progress' => t('In progress', 'قيد التنفيذ'),
      'completed' => t('Completed', 'مكتملة'),
      'confirmed' => t('Confirmed', 'مؤكدة'),
      'assigned' => t('Assigned', 'مُعيّنة'),
      _ => t('Pending', 'قيد الانتظار'),
    };

    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: accent,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _bookingLine(IconData icon, String value) {
    final palette = context.palette;

    return Row(
      children: [
        Icon(icon, color: accent, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: TextStyle(color: palette.textSecondary),
          ),
        ),
      ],
    );
  }

  Widget _hero(String name, String location) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F766E), Color(0xFF14B8A6)],
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.badge_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('Guide workspace', 'مساحة عمل المرشد'),
                      style:
                          const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (location.isNotEmpty)
                      Text(
                        location,
                        style: const TextStyle(
                          color: Colors.white70,
                        ),
                      ),
                  ],
                ),
              ),
              _badge(t('Approved', 'معتمد')),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            t(
              'Manage availability, bookings, and guided tours from one place.',
              'أدِر أوقات التوفر والحجوزات والجولات من مكان واحد.',
            ),
            style: const TextStyle(
              color: Colors.white,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(String text) => Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.verified_rounded,
              color: Colors.white,
              size: 16,
            ),
            const SizedBox(width: 5),
            Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ],
        ),
      );

  Widget _title(String text) => Text(
        text,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      );

  Widget _stat(
    double width,
    IconData icon,
    String value,
    String label,
  ) {
    final palette = context.palette;

    return Container(
      width: width,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent),
          const SizedBox(height: 14),
          Text(
            value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _availability(
    List<Map<String, dynamic>> availability,
  ) {
    final palette = context.palette;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: accent.withValues(alpha: 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.schedule_rounded,
                color: accent,
                size: 30,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('Availability status', 'حالة التوفر'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      availability.isEmpty
                          ? t(
                              'Add available dates so visitors can book you.',
                              'أضيفي الأيام المتاحة حتى يستطيع الزوار حجزك.',
                            )
                          : t(
                              '${availability.length} available time slots',
                              '${availability.length} أوقات متاحة',
                            ),
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: _showAddAvailabilityDialog,
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                ),
                icon: const Icon(Icons.add_rounded),
                label: Text(t('Add', 'إضافة')),
              ),
            ],
          ),
          if (availability.isNotEmpty) ...[
            const SizedBox(height: 16),
            ...availability.map(_availabilityCard),
          ],
        ],
      ),
    );
  }

  Widget _availabilityCard(Map<String, dynamic> item) {
    final palette = context.palette;

    final id = (item['id'] ?? '').toString();
    final date = (item['available_date'] ??
            item['date'] ??
            t('Date not set', 'التاريخ غير محدد'))
        .toString();
    final start =
        (item['start_time'] ?? t('Not set', 'غير محدد')).toString();
    final end =
        (item['end_time'] ?? t('Not set', 'غير محدد')).toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.event_available_rounded,
            color: accent,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  date,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$start - $end',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: t('Delete', 'حذف'),
            onPressed:
                id.isEmpty ? null : () => _deleteAvailability(id),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
    );
  }

  Widget _emptyBookings() {
    final palette = context.palette;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.event_note_rounded,
            color: accent,
            size: 42,
          ),
          const SizedBox(height: 12),
          Text(
            t('No upcoming bookings',
                'لا توجد حجوزات قادمة'),
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            t(
              'Assigned tours will appear here.',
              'ستظهر الجولات المعيّنة هنا.',
            ),
            style: TextStyle(
              color: palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _action(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    final palette = context.palette;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          children: [
            Icon(icon, color: accent, size: 28),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: palette.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _profileSummary(
    String email,
    String location,
    Map<String, dynamic> guideProfile,
  ) {
    final palette = context.palette;

    final experience =
        (guideProfile['experience_years'] ??
                guideProfile['experience'] ??
                t('Not set', 'غير محددة'))
            .toString();

    final languagesValue = guideProfile['languages'];
    final languages = languagesValue is List
        ? languagesValue.join(', ')
        : (languagesValue ?? t('Not set', 'غير محددة')).toString();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('Guide profile summary',
                'ملخص ملف المرشد'),
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 14),
          _line(
            Icons.email_outlined,
            t('Email', 'البريد الإلكتروني'),
            email.isEmpty
                ? t('Not available', 'غير متوفر')
                : email,
          ),
          const SizedBox(height: 10),
          _line(
            Icons.location_on_outlined,
            t('Location', 'الموقع'),
            location.isEmpty
                ? t('Not set', 'غير محدد')
                : location,
          ),
          const SizedBox(height: 10),
          _line(
            Icons.language_rounded,
            t('Languages', 'اللغات'),
            languages,
          ),
          const SizedBox(height: 10),
          _line(
            Icons.workspace_premium_outlined,
            t('Experience', 'الخبرة'),
            experience,
          ),
        ],
      ),
    );
  }

  Widget _line(
    IconData icon,
    String label,
    String value,
  ) {
    final palette = context.palette;

    return Row(
      children: [
        Icon(icon, color: accent),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: palette.textMuted,
                  fontSize: 11,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
