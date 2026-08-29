import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../data/guide_service.dart';
import '../../shared/app_scaffold.dart';
import '../auth/auth_locale.dart';

class GuideGroupToursPage extends ConsumerStatefulWidget {
  const GuideGroupToursPage({super.key});

  @override
  ConsumerState<GuideGroupToursPage> createState() =>
      _GuideGroupToursPageState();
}

class _GuideGroupToursPageState
    extends ConsumerState<GuideGroupToursPage> {
  final _service = GuideService();

  List<Map<String, dynamic>> _tours = [];

  bool _loading = true;
  String? _loadingLocationMemberId;

  bool get _ar =>
      ref.watch(authLanguageProvider) == AuthLanguage.ar;

  String t(String en, String ar) => _ar ? ar : en;

void _goBack() {
  context.go('/guide');
}

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<String?> _token() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('access_token');
  }

  Future<void> _load() async {
    final token = await _token();

    if (token == null) return;

    final response =
        await _service.getGuideGroupTours(token);

    if (!mounted) return;

    final raw = response.data is Map
        ? response.data['groupTours']
        : null;

    setState(() {
      _tours = raw is List
          ? raw
              .whereType<Map>()
              .map(
                (item) => Map<String, dynamic>.from(item),
              )
              .where((tour) {
                final status =
                    (tour['status'] ?? '')
                        .toString()
                        .toLowerCase();

                return status != 'expired' &&
                    status != 'cancelled';
              })
              .toList()
          : [];

      _loading = false;
    });
  }

  String _date(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String _time(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
  }

  Future<void> _create() async {
    final title = TextEditingController();
    final description = TextEditingController();
    final plan = TextEditingController();
    final meeting = TextEditingController();
    final price = TextEditingController(text: '20');
    final language = TextEditingController(text: 'english');

    var date = DateTime.now().add(
      const Duration(days: 1),
    );

    var start = const TimeOfDay(
      hour: 9,
      minute: 0,
    );

    var end = const TimeOfDay(
      hour: 12,
      minute: 0,
    );

    var capacity = 5;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Text(
              t(
                'Create group tour',
                'إنشاء رحلة جماعية',
              ),
            ),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: title,
                      decoration: InputDecoration(
                        labelText: t(
                          'Tour title',
                          'اسم الرحلة',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: description,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: t(
                          'Description',
                          'الوصف',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: plan,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: t(
                          'Plan / places (comma separated)',
                          'الخطة / الأماكن مفصولة بفواصل',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: meeting,
                      decoration: InputDecoration(
                        labelText: t(
                          'Meeting point',
                          'نقطة الالتقاء',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: language,
                      decoration: InputDecoration(
                        labelText: t(
                          'Language',
                          'اللغة',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: price,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: t(
                          'Price per person',
                          'السعر للشخص',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ListTile(
                      leading: const Icon(
                        Icons.calendar_month,
                      ),
                      title: Text(
                        t(
                          'Date',
                          'التاريخ',
                        ),
                      ),
                      subtitle: Text(_date(date)),
                      onTap: () async {
                        final picked =
                            await showDatePicker(
                          context: context,
                          firstDate: DateTime.now(),
                          lastDate:
                              DateTime.now().add(
                            const Duration(days: 730),
                          ),
                          initialDate: date,
                        );

                        if (picked != null) {
                          setDialogState(() {
                            date = picked;
                          });
                        }
                      },
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: ListTile(
                            title: Text(
                              t(
                                'From',
                                'من',
                              ),
                            ),
                            subtitle: Text(
                              _time(start),
                            ),
                            onTap: () async {
                              final picked =
                                  await showTimePicker(
                                context: context,
                                initialTime: start,
                              );

                              if (picked != null) {
                                setDialogState(() {
                                  start = picked;
                                });
                              }
                            },
                          ),
                        ),
                        Expanded(
                          child: ListTile(
                            title: Text(
                              t(
                                'To',
                                'إلى',
                              ),
                            ),
                            subtitle: Text(
                              _time(end),
                            ),
                            onTap: () async {
                              final picked =
                                  await showTimePicker(
                                context: context,
                                initialTime: end,
                              );

                              if (picked != null) {
                                setDialogState(() {
                                  end = picked;
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    DropdownButtonFormField<int>(
                      value: capacity,
                      decoration: InputDecoration(
                        labelText: t(
                          'Maximum participants',
                          'الحد الأقصى للمشاركين',
                        ),
                      ),
                      items: [2, 3, 4, 5]
                          .map(
                            (value) =>
                                DropdownMenuItem(
                              value: value,
                              child: Text('$value'),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        setDialogState(() {
                          capacity = value ?? 5;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving
                    ? null
                    : () => Navigator.pop(
                          dialogContext,
                        ),
                child: Text(
                  t(
                    'Cancel',
                    'إلغاء',
                  ),
                ),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (title.text
                                .trim()
                                .isEmpty ||
                            meeting.text
                                .trim()
                                .isEmpty) {
                          _snack(
                            t(
                              'Enter the tour title and meeting point.',
                              'أدخلي اسم الرحلة ونقطة الالتقاء.',
                            ),
                          );
                          return;
                        }

                        setDialogState(() {
                          saving = true;
                        });

                        final token = await _token();

                        if (token == null) return;

                        final response =
                            await _service
                                .createGroupTour(
                          token,
                          title: title.text.trim(),
                          description:
                              description.text
                                      .trim()
                                      .isEmpty
                                  ? null
                                  : description.text
                                      .trim(),
                          plan: plan.text
                              .split(',')
                              .map(
                                (item) => item.trim(),
                              )
                              .where(
                                (item) =>
                                    item.isNotEmpty,
                              )
                              .toList(),
                          tourDate: _date(date),
                          startTime: _time(start),
                          endTime: _time(end),
                          meetingPoint:
                              meeting.text.trim(),
                          language:
                              language.text
                                  .trim()
                                  .toLowerCase(),
                          pricePerPerson:
                              double.tryParse(
                                    price.text.trim(),
                                  ) ??
                                  0,
                          maxParticipants: capacity,
                        );

                        if (!mounted) return;

                        if ((response.statusCode ??
                                500) <
                            300) {
                          if (dialogContext.mounted) {
                            Navigator.pop(
                              dialogContext,
                            );
                          }

                          _snack(
                            t(
                              'Group tour created.',
                              'تم إنشاء الرحلة الجماعية.',
                            ),
                          );

                          await _load();
                        } else {
                          setDialogState(() {
                            saving = false;
                          });

                          _snack(
                            response.data is Map
                                ? (response.data[
                                            'error'] ??
                                        'Error')
                                    .toString()
                                : 'Error',
                          );
                        }
                      },
                child: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child:
                            CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        t(
                          'Create',
                          'إنشاء',
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _changeStatus(
    String id,
    String status,
  ) async {
    final token = await _token();

    if (token == null) return;

    final response =
        await _service.updateGroupTourStatus(
      token,
      id,
      status,
    );

    if (!mounted) return;

    if ((response.statusCode ?? 500) < 300) {
      await _load();
    } else {
      _snack(
        response.data is Map
            ? (response.data['error'] ?? 'Error')
                .toString()
            : 'Error',
      );
    }
  }

  Future<void> _confirmPayment(
    String tourId,
    String memberId,
  ) async {
    final token = await _token();

    if (token == null) return;

    final response =
        await _service.confirmGroupMemberPayment(
      token,
      tourId,
      memberId,
    );

    if (!mounted) return;

    _snack(
      response.data is Map
          ? (response.data['message'] ??
                  response.data['error'] ??
                  '')
              .toString()
          : '',
    );

    if ((response.statusCode ?? 500) < 300) {
      await _load();
    }
  }

  DateTime? _scheduledStart(
    Map<String, dynamic> tour,
  ) {
    final date = (tour['tour_date'] ?? '')
        .toString()
        .split('T')
        .first;

    final time = (tour['start_time'] ?? '')
        .toString();

    if (date.isEmpty || time.length < 5) {
      return null;
    }

    return DateTime.tryParse(
      '${date}T${time.substring(0, 5)}:00',
    );
  }

  ({bool allowed, String message})
      _startEligibility(
    Map<String, dynamic> tour,
  ) {
    final scheduled = _scheduledStart(tour);

    if (scheduled == null) {
      return (
        allowed: false,
        message: t(
          'Invalid tour date or time.',
          'تاريخ الرحلة أو وقتها غير صالح.',
        ),
      );
    }

    final now = DateTime.now();

    final tourDay = DateTime(
      scheduled.year,
      scheduled.month,
      scheduled.day,
    );

    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    if (today.isBefore(tourDay)) {
      return (
        allowed: false,
        message: t(
          'Start becomes available on the tour date.',
          'يتاح البدء في يوم الرحلة.',
        ),
      );
    }

    if (today.isAfter(tourDay)) {
      return (
        allowed: false,
        message: t(
          'This tour date has passed.',
          'لقد مضى تاريخ هذه الرحلة.',
        ),
      );
    }

    final windowStart = scheduled.subtract(
      const Duration(minutes: 15),
    );

    final windowEnd = scheduled.add(
      const Duration(minutes: 30),
    );

    if (now.isBefore(windowStart)) {
      return (
        allowed: false,
        message: t(
          'You can start 15 minutes before the scheduled time.',
          'يمكن البدء قبل الموعد بـ15 دقيقة.',
        ),
      );
    }

    if (now.isAfter(windowEnd)) {
      return (
        allowed: false,
        message: t(
          'The 30-minute start window has ended.',
          'انتهت مهلة البدء بعد الموعد بـ30 دقيقة.',
        ),
      );
    }

    return (
      allowed: true,
      message: t(
        'The group tour can be started now.',
        'يمكن بدء الرحلة الجماعية الآن.',
      ),
    );
  }

  String _shortTime(dynamic value) {
    final text = (value ?? '').toString();

    return text.length >= 5
        ? text.substring(0, 5)
        : text;
  }

  String _cleanPlan(dynamic value) {
    if (value is List) {
      return value
          .map((item) => item.toString())
          .where(
            (item) => item.trim().isNotEmpty,
          )
          .join(' • ');
    }

    final text =
        (value ?? '').toString().trim();

    if (text.startsWith('[') &&
        text.endsWith(']')) {
      return text
          .substring(
            1,
            text.length - 1,
          )
          .replaceAll('"', '')
          .split(',')
          .map((item) => item.trim())
          .where(
            (item) => item.isNotEmpty,
          )
          .join(' • ');
    }

    return text;
  }

  Future<void> _showMemberLocation(
    String tourId,
    String memberId,
    String visitorName,
  ) async {
    if (_loadingLocationMemberId != null) {
      return;
    }

    setState(() {
      _loadingLocationMemberId = memberId;
    });

    try {
      final token = await _token();

      if (token == null) return;

      final locationService = GuideService();

      final response =
          await locationService
              .getGroupMemberLiveLocation(
        token,
        tourId,
        memberId,
      );

      if (!mounted) return;

      final data = response.data is Map
          ? Map<String, dynamic>.from(
              response.data as Map,
            )
          : <String, dynamic>{};

      if ((response.statusCode ?? 500) >=
          300) {
        _snack(
          (data['error'] ??
                  t(
                    'Could not load location.',
                    'تعذر تحميل الموقع.',
                  ))
              .toString(),
        );
        return;
      }

      final raw = data['location'];

      if (raw is! Map) {
        _snack(
          (data['message'] ??
                  t(
                    'This participant is not sharing a location.',
                    'هذا المشارك لا يشارك موقعه حاليًا.',
                  ))
              .toString(),
        );
        return;
      }

      final location =
          Map<String, dynamic>.from(raw);

      final latitude = double.tryParse(
        (location['latitude'] ?? '')
            .toString(),
      );

      final longitude = double.tryParse(
        (location['longitude'] ?? '')
            .toString(),
      );

      if (latitude == null ||
          longitude == null) {
        _snack(
          t(
            'Invalid coordinates.',
            'الإحداثيات غير صالحة.',
          ),
        );
        return;
      }

      final coordinates =
          '${latitude.toStringAsFixed(6)}, '
          '${longitude.toStringAsFixed(6)}';

      final mapsLink =
          'https://www.google.com/maps/search/'
          '?api=1&query=$latitude,$longitude';

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) =>
            AlertDialog(
          title: Text(
            t(
              '$visitorName live location',
              'الموقع المباشر لـ $visitorName',
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(coordinates),
              const SizedBox(height: 10),
              SelectableText(mapsLink),
              const SizedBox(height: 10),
              Text(
                location['is_stale'] == true
                    ? t(
                        'This location may be outdated.',
                        'قد يكون هذا الموقع قديمًا.',
                      )
                    : t(
                        'Location is active.',
                        'الموقع نشط.',
                      ),
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(
                    text: mapsLink,
                  ),
                );

                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
              },
              icon: const Icon(Icons.copy),
              label: Text(
                t(
                  'Copy Maps link',
                  'نسخ رابط الخريطة',
                ),
              ),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext),
              child: Text(
                t(
                  'Done',
                  'تم',
                ),
              ),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _loadingLocationMemberId = null;
        });
      }
    }
  }

  Widget _header() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: 0.55),
        borderRadius:
            BorderRadius.circular(22),
        border: Border.all(
          color: Theme.of(context)
              .colorScheme
              .outlineVariant,
        ),
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          IconButton.filledTonal(
            onPressed: _goBack,
            tooltip: t(
              'Back',
              'رجوع',
            ),
            icon: Icon(
              _ar
                  ? Icons.arrow_forward_rounded
                  : Icons.arrow_back_rounded,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  t(
                    'Group tours',
                    'الرحلات الجماعية',
                  ),
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(
                        fontWeight:
                            FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 5),
                Text(
                  t(
                    'Create real tour plans for up to five visitors.',
                    'أنشئي خطط رحلات حقيقية لما يصل إلى خمسة سياح.',
                  ),
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.icon(
            onPressed: _create,
            icon: const Icon(
              Icons.add_rounded,
            ),
            label: Text(
              t(
                'Create',
                'إنشاء',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius:
            BorderRadius.circular(20),
        side: BorderSide(
          color: Theme.of(context)
              .colorScheme
              .outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 40,
        ),
        child: Column(
          children: [
            Icon(
              Icons.groups_2_outlined,
              size: 44,
              color: Theme.of(context)
                  .colorScheme
                  .primary,
            ),
            const SizedBox(height: 12),
            Text(
              t(
                'No group tours yet.',
                'لا توجد رحلات جماعية بعد.',
              ),
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(
                    fontWeight:
                        FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 5),
            Text(
              t(
                'Create your first group tour.',
                'أنشئي أول رحلة جماعية.',
              ),
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tourCard(
    Map<String, dynamic> tour,
  ) {
    final members = tour['members'] is List
        ? tour['members'] as List
        : const [];

    final status =
        (tour['status'] ?? 'open')
            .toString();

    final count =
        tour['participant_count'] ??
            members.length;

    final max =
        tour['max_participants'] ?? 5;

    final plan = _cleanPlan(
      tour['plan'],
    );

    final startEligibility =
        _startEligibility(tour);

    return Card(
      elevation: 0,
      margin:
          const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius:
            BorderRadius.circular(20),
        side: BorderSide(
          color: Theme.of(context)
              .colorScheme
              .outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    (tour['title'] ?? '')
                        .toString(),
                    style: const TextStyle(
                      fontWeight:
                          FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                ),
                Chip(
                  avatar: Icon(
                    status == 'completed'
                        ? Icons
                            .check_circle_outline
                        : status ==
                                'in_progress'
                            ? Icons
                                .timelapse_rounded
                            : Icons
                                .event_available_outlined,
                    size: 17,
                  ),
                  label: Text(
                    status.replaceAll(
                      '_',
                      ' ',
                    ),
                  ),
                ),
              ],
            ),
            Text(
              '${tour['tour_date']} • '
              '${_shortTime(tour['start_time'])} - '
              '${_shortTime(tour['end_time'])}',
            ),
            const SizedBox(height: 7),
            Text(
              '${t('Seats', 'المقاعد')}: '
              '$count / $max   •   '
              '${t('Price', 'السعر')}: '
              '\$${tour['price_per_person']}',
            ),
            if (plan.isNotEmpty) ...[
              const SizedBox(height: 7),
              Text(plan),
            ],
            if (members.isNotEmpty) ...[
              const Divider(height: 26),
              Text(
                t(
                  'Participants',
                  'المشاركون',
                ),
                style: const TextStyle(
                  fontWeight:
                      FontWeight.w800,
                ),
              ),
              ...members
                  .whereType<Map>()
                  .map((raw) {
                final member =
                    Map<String, dynamic>.from(
                  raw,
                );

                final visitor =
                    member['visitor'] is Map
                        ? Map<String,
                            dynamic>.from(
                            member['visitor']
                                as Map,
                          )
                        : <String, dynamic>{};

                final paid =
                    member['payment_status'] ==
                        'paid';

                final memberId =
                    member['id'].toString();

                return ListTile(
                  contentPadding:
                      EdgeInsets.zero,
                  leading:
                      const CircleAvatar(
                    child: Icon(
                      Icons.person,
                    ),
                  ),
                  title: Text(
                    (visitor['full_name'] ??
                            t(
                              'Visitor',
                              'سائح',
                            ))
                        .toString(),
                  ),
                  subtitle: Text(
                    (visitor['phone'] ??
                            visitor['email'] ??
                            '')
                        .toString(),
                  ),
                  trailing:
                      status == 'completed'
                          ? TextButton(
                              onPressed: paid
                                  ? null
                                  : () =>
                                      _confirmPayment(
                                    tour['id']
                                        .toString(),
                                    memberId,
                                  ),
                              child: Text(
                                paid
                                    ? t(
                                        'Paid',
                                        'مدفوع',
                                      )
                                    : t(
                                        'Confirm payment',
                                        'تأكيد الدفع',
                                      ),
                              ),
                            )
                          : OutlinedButton.icon(
                              onPressed:
                                  _loadingLocationMemberId !=
                                          null
                                      ? null
                                      : () =>
                                          _showMemberLocation(
                                        tour['id']
                                            .toString(),
                                        memberId,
                                        (visitor['full_name'] ??
                                                t(
                                                  'Visitor',
                                                  'سائح',
                                                ))
                                            .toString(),
                                      ),
                              icon:
                                  _loadingLocationMemberId ==
                                          memberId
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child:
                                              CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.my_location,
                                          size: 18,
                                        ),
                              label: Text(
                                t(
                                  'Location',
                                  'الموقع',
                                ),
                              ),
                            ),
                );
              }),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (status == 'open' ||
                    status == 'full') ...[
                  FilledButton.icon(
                    onPressed:
                        startEligibility.allowed
                            ? () =>
                                _changeStatus(
                                  tour['id']
                                      .toString(),
                                  'in_progress',
                                )
                            : null,
                    icon: const Icon(
                      Icons.play_arrow,
                    ),
                    label: Text(
                      t(
                        'Start',
                        'بدء',
                      ),
                    ),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(
                      vertical: 10,
                    ),
                    child: Text(
                      startEligibility.message,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall,
                    ),
                  ),
                ],
                if (status == 'in_progress')
                  FilledButton.icon(
                    onPressed: () =>
                        _changeStatus(
                      tour['id'].toString(),
                      'completed',
                    ),
                    icon: const Icon(
                      Icons.check,
                    ),
                    label: Text(
                      t(
                        'Complete',
                        'إنهاء',
                      ),
                    ),
                  ),
                if (status == 'open')
                  OutlinedButton(
                    onPressed: () =>
                        _changeStatus(
                      tour['id'].toString(),
                      'cancelled',
                    ),
                    child: Text(
                      t(
                        'Cancel tour',
                        'إلغاء الرحلة',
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

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: SafeArea(
        child: Directionality(
          textDirection: _ar
              ? TextDirection.rtl
              : TextDirection.ltr,
          child: _loading
              ? const Center(
                  child:
                      CircularProgressIndicator(),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding:
                        const EdgeInsets.all(18),
                    children: [
                      _header(),
                      const SizedBox(height: 18),
                      if (_tours.isEmpty)
                        _emptyState()
                      else
                        ..._tours.map(_tourCard),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}