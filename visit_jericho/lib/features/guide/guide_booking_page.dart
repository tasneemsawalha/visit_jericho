import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';
import '../../data/guide_service.dart';
import '../../shared/app_scaffold.dart';
import '../auth/auth_locale.dart';

class GuideBookingPage extends ConsumerStatefulWidget {
  const GuideBookingPage({super.key});

  @override
  ConsumerState<GuideBookingPage> createState() => _GuideBookingPageState();
}

class _GuideBookingPageState extends ConsumerState<GuideBookingPage> {
  final _service = GuideService();
  final _meeting = TextEditingController();
  final _notes = TextEditingController();
  List<Map<String, dynamic>> _guides = [];
  List<Map<String, dynamic>> _slots = [];
  List<Map<String, dynamic>> _groupTours = [];
  String _bookingMode = 'individual';
  bool _loadingGroups = false;
  Map<String, dynamic>? _guide;
  DateTime? _date;
  TimeOfDay? _start;
  TimeOfDay? _end;
  String _language = 'arabic';
  bool _loading = true;
  bool _saving = false;
  String? _joiningTourId;
  bool get _ar => ref.watch(authLanguageProvider) == AuthLanguage.ar;
  String t(String en, String ar) => _ar ? ar : en;

  @override
  void initState() {
    super.initState();
    _loadGuides();
  }

  @override
  void dispose() {
    _meeting.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<String?> _token() async =>
      (await SharedPreferences.getInstance()).getString('access_token');

  Future<void> _loadGuides() async {
    final token = await _token();
    if (token == null) return;
    final r = await _service.getBookableGuides(token);
    if (!mounted) return;
    final raw = r.data is Map ? r.data['guides'] : null;
    setState(() {
      _guides = raw is List
          ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : [];
      _loading = false;
    });
  }

  String _dateText(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  String _timeText(TimeOfDay v) =>
      '${v.hour.toString().padLeft(2, '0')}:${v.minute.toString().padLeft(2, '0')}';
  int _minutes(String value) {
    final p = value.split(':');
    return int.parse(p[0]) * 60 + int.parse(p[1]);
  }

  Future<void> _loadGroupTours() async {
    if (_guide == null) return;

    final token = await _token();
    if (token == null || token.isEmpty) {
      if (mounted) {
        setState(() {
          _groupTours = [];
          _loadingGroups = false;
        });
      }
      return;
    }

    setState(() {
      _loadingGroups = true;
      _groupTours = [];
    });

    try {
      final response = await _service.getGuideGroupToursForVisitor(
        token,
        _guide!['id'].toString(),
      );

      if (!mounted) return;

      dynamic raw;
      final data = response.data;

      if (data is List) {
        raw = data;
      } else if (data is Map) {
        raw = data['groupTours'] ??
            data['group_tours'] ??
            data['tours'] ??
            data['data'];
      }

      final tours = raw is List
          ? raw
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .where((tour) {
                final status =
                    (tour['status'] ?? 'open').toString().toLowerCase();
                return status == 'open';
              })
              .toList()
          : <Map<String, dynamic>>[];

      setState(() {
        _groupTours = tours;
        _loadingGroups = false;
      });

      if ((response.statusCode ?? 500) >= 300) {
        final message = data is Map
            ? (data['error'] ?? data['message'] ?? 'Could not load group tours.')
                .toString()
            : 'Could not load group tours.';
        _snack(message);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _groupTours = [];
        _loadingGroups = false;
      });
      _snack(
        t(
          'Could not load group tours. Please try again.',
          'تعذر تحميل الرحلات الجماعية. حاولي مرة أخرى.',
        ),
      );
    }
  }

  Future<void> _joinGroupTour(Map<String, dynamic> tour) async {
    final tourId = (tour['id'] ?? '').toString();
    if (tourId.isEmpty || _joiningTourId != null) return;

    final count = int.tryParse(
          (tour['participant_count'] ??
                  tour['participants_count'] ??
                  tour['member_count'] ??
                  0)
              .toString(),
        ) ??
        0;

    final maxParticipants =
        int.tryParse((tour['max_participants'] ?? 5).toString()) ?? 5;

    final remaining = int.tryParse(
          (tour['remaining_seats'] ?? '').toString(),
        ) ??
        (maxParticipants - count).clamp(0, maxParticipants);

    if (remaining <= 0) {
      _snack(
        t(
          'This group tour is full.',
          'هذه الرحلة الجماعية مكتملة.',
        ),
      );
      return;
    }

    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          t(
            'Join group tour',
            'الانضمام إلى الرحلة الجماعية',
          ),
        ),
        content: Text(
          t(
            'Confirm joining “${tour['title']}” for \$${tour['price_per_person']} per person?',
            'تأكيد الانضمام إلى «${tour['title']}» بسعر \$${tour['price_per_person']} للشخص؟',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(t('Cancel', 'إلغاء')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(t('Join', 'انضمام')),
          ),
        ],
      ),
    );

    if (accepted != true) return;

    final token = await _token();
    if (token == null || token.isEmpty) return;

    setState(() => _joiningTourId = tourId);

    try {
      final response = await _service.joinGroupTour(token, tourId);

      if (!mounted) return;

      if ((response.statusCode ?? 500) < 300) {
        _snack(
          t(
            'You joined the group tour successfully.',
            'تم انضمامك إلى الرحلة الجماعية بنجاح.',
          ),
        );
        context.go('/home');
      } else {
        final data = response.data;
        final message = data is Map
            ? (data['error'] ?? data['message'] ?? 'Error').toString()
            : data?.toString() ?? 'Error';
        _snack(message);
      }
    } catch (_) {
      if (!mounted) return;
      _snack(
        t(
          'Could not join the group tour. Please try again.',
          'تعذر الانضمام إلى الرحلة الجماعية. حاولي مرة أخرى.',
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _joiningTourId = null);
      }
    }
  }

  Future<void> _chooseDate() async {
    if (_guide == null) return;
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
      initialDate: _date ?? now,
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      _start = null;
      _end = null;
      _slots = [];
    });
    final token = await _token();
    if (token == null) return;
    final r = await _service.getGuidePublicAvailability(
      token,
      _guide!['id'].toString(),
      date: _dateText(picked),
    );
    if (!mounted) return;
    final raw = r.data is Map ? r.data['availability'] : null;
    setState(() => _slots = raw is List
        ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : []);
  }

  bool _insideAvailableSlot(TimeOfDay start, TimeOfDay end) {
    final s = start.hour * 60 + start.minute;
    final e = end.hour * 60 + end.minute;
    if (e <= s) return false;
    for (final slot in _slots) {
      final ss = _minutes(slot['start_time'].toString().substring(0, 5));
      final se = _minutes(slot['end_time'].toString().substring(0, 5));
      if (ss <= s && e <= se) {
        final ranges = slot['booked_ranges'];
        final conflict = ranges is List && ranges.whereType<Map>().any((b) {
          final bs = _minutes(b['start_time'].toString().substring(0, 5));
          final be = _minutes(b['end_time'].toString().substring(0, 5));
          return s < be && bs < e;
        });
        if (!conflict) return true;
      }
    }
    return false;
  }

  Future<void> _pickTime({required bool start}) async {
    if (_slots.isEmpty) return;
    final first = _slots.first['start_time'].toString().substring(0, 5).split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.parse(first[0]), minute: int.parse(first[1])),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _start = picked;
      } else {
        _end = picked;
      }
    });
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _book() async {
    if (_guide == null || _date == null || _start == null || _end == null) {
      _snack(t('Choose a guide, date, start time and end time.', 'اختاري المرشد والتاريخ ووقت البداية والنهاية.'));
      return;
    }
    if (!_insideAvailableSlot(_start!, _end!)) {
      _snack(t('This time is unavailable or overlaps another booking.', 'هذا الوقت غير متاح أو يتعارض مع حجز آخر.'));
      return;
    }
    if (_meeting.text.trim().isEmpty) {
      _snack(t('Enter the meeting point.', 'أدخلي نقطة الالتقاء.'));
      return;
    }
    final token = await _token();
    if (token == null) return;
    setState(() => _saving = true);
    final r = await _service.createGuideBooking(
      token,
      guideId: _guide!['id'].toString(),
      language: _language,
      bookingDate: _dateText(_date!),
      startTime: _timeText(_start!),
      endTime: _timeText(_end!),
      meetingPoint: _meeting.text.trim(),
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if ((r.statusCode ?? 500) < 300) {
      _snack(t('Guide booked successfully.', 'تم حجز المرشد بنجاح.'));
      context.go('/home');
    } else {
      _snack(r.data is Map ? (r.data['error'] ?? 'Error').toString() : 'Error');
    }
  }


  String _shortTime(dynamic value) {
    final text = (value ?? '').toString();
    return text.length >= 5 ? text.substring(0, 5) : text;
  }

  int _guideExperienceYears(
    Map<String, dynamic> guide,
    Map<String, dynamic> profile,
  ) {
    final application = guide['application'] is Map
        ? Map<String, dynamic>.from(guide['application'] as Map)
        : <String, dynamic>{};

    final candidates = [
      guide['years_experience'],
      guide['experience_years'],
      guide['experience'],
      profile['years_experience'],
      profile['experience_years'],
      profile['experience'],
      application['years_experience'],
      application['experience_years'],
      application['experience'],
    ];

    for (final value in candidates) {
      if (value == null) continue;

      if (value is num) {
        return value.toInt();
      }

      final parsed = int.tryParse(
        value.toString().replaceAll(RegExp(r'[^0-9-]'), ''),
      );
      if (parsed != null) {
        return parsed;
      }
    }

    return 0;
  }


  Future<void> _openGuideChat(
    Map<String, dynamic> guide,
    Map<String, dynamic> profile,
  ) async {
    final token = await _token();
    if (token == null || token.isEmpty) return;

    final response = await _service.startGuideConversation(
      token,
      guideId: guide['id'].toString(),
    );

    if (!mounted) return;
    if (response.statusCode != 200 || response.data is! Map) {
      final message = response.data is Map
          ? (response.data['error'] ?? t('Could not open chat.', 'تعذر فتح المحادثة.')).toString()
          : t('Could not open chat.', 'تعذر فتح المحادثة.');
      _snack(message);
      return;
    }

    final data = Map<String, dynamic>.from(response.data as Map);
    final conversation = data['conversation'] is Map
        ? Map<String, dynamic>.from(data['conversation'] as Map)
        : <String, dynamic>{};
    final conversationId = (conversation['id'] ?? '').toString();
    if (conversationId.isEmpty) {
      _snack(t('Could not open chat.', 'تعذر فتح المحادثة.'));
      return;
    }

    await context.push('/guide/chat', extra: {
      'conversationId': conversationId,
      'name': (profile['full_name'] ?? t('Tour guide', 'مرشد سياحي')).toString(),
      'avatarUrl': (profile['avatar_url'] ?? '').toString(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: SafeArea(
        child: Directionality(
          textDirection: _ar ? TextDirection.rtl : TextDirection.ltr,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Align(
                      alignment: _ar ? Alignment.centerRight : Alignment.centerLeft,
                      child: IconButton(
                        tooltip: t('Back', 'رجوع'),
                        onPressed: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/home');
                          }
                        },
                        icon: Icon(
                          _ar ? Icons.arrow_forward : Icons.arrow_back,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(t('Choose your tour guide', 'اختاري مرشدك السياحي'),
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(t('Guides are ordered from highest rating to lowest.', 'المرشدون مرتّبون من الأعلى تقييمًا إلى الأقل.')),
                    const SizedBox(height: 16),
                    ..._guides.map((g) {
                      final profile = g['profiles'] is Map
                          ? Map<String, dynamic>.from(g['profiles'] as Map)
                          : <String, dynamic>{};
                      final selected = _guide?['id'] == g['id'];
                      final experienceYears =
                          _guideExperienceYears(g, profile);

                      return Card(
                        child: ListTile(
                          selected: selected,
                          leading: CircleAvatar(child: Text((profile['full_name'] ?? 'G').toString().substring(0, 1))),
                          title: Text((profile['full_name'] ?? t('Tour guide', 'مرشد سياحي')).toString()),
                          subtitle: Text(
                            '${t('Rating', 'التقييم')}: '
                            '${g['rating'] ?? 0} ★  •  '
                            '$experienceYears ${t('years', 'سنوات')}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: t('Message guide', 'مراسلة المرشد'),
                                onPressed: () => _openGuideChat(g, profile),
                                icon: const Icon(Icons.chat_bubble_outline_rounded),
                              ),
                              selected
                                  ? const Icon(Icons.check_circle, color: Colors.green)
                                  : const Icon(Icons.chevron_right),
                            ],
                          ),
                          onTap: () {
                            setState(() {
                              _guide = g;
                              _date = null;
                              _slots = [];
                              _groupTours = [];
                              _start = null;
                              _end = null;
                              _bookingMode = 'individual';
                              final langs = g['languages'];
                              if (langs is List && langs.isNotEmpty) _language = langs.first.toString().toLowerCase();
                            });
                          },
                        ),
                      );
                    }),
                    if (_guide != null) ...[
                      const SizedBox(height: 18),
                      SegmentedButton<String>(
                        segments: [
                          ButtonSegment(value: 'individual', icon: const Icon(Icons.person), label: Text(t('Individual tour', 'رحلة فردية'))),
                          ButtonSegment(value: 'group', icon: const Icon(Icons.groups), label: Text(t('Group tour', 'رحلة جماعية'))),
                        ],
                        selected: {_bookingMode},
                        onSelectionChanged: (values) {
                          final mode = values.first;
                          setState(() => _bookingMode = mode);
                          if (mode == 'group') {
                            _loadGroupTours();
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      if (_bookingMode == 'group') ...[
                        if (_loadingGroups)
                          const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
                        else if (_groupTours.isEmpty)
                          Card(child: Padding(padding: const EdgeInsets.all(24), child: Text(t('No open group tours for this guide.', 'لا توجد رحلات جماعية مفتوحة لهذا المرشد.'))))
                        else
                          ..._groupTours.map((tour) {
                            final rawPlan = tour['plan'];
                            final plan = rawPlan is List
                                ? rawPlan.join(' • ')
                                : (rawPlan ?? '').toString();

                            final count = int.tryParse(
                                  (tour['participant_count'] ??
                                          tour['participants_count'] ??
                                          tour['member_count'] ??
                                          0)
                                      .toString(),
                                ) ??
                                0;

                            final max = int.tryParse(
                                  (tour['max_participants'] ?? 5).toString(),
                                ) ??
                                5;

                            final remaining = int.tryParse(
                                  (tour['remaining_seats'] ?? '').toString(),
                                ) ??
                                (max - count).clamp(0, max);

                            final tourId = (tour['id'] ?? '').toString();
                            final isJoining = _joiningTourId == tourId;

                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Expanded(child: Text((tour['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
                                      Chip(label: Text('$count / $max')),
                                    ]),
                                    if ((tour['description'] ?? '').toString().isNotEmpty) Text(tour['description'].toString()),
                                    const SizedBox(height: 8),
                                    Text(
                                      '${tour['tour_date']} • '
                                      '${_shortTime(tour['start_time'])} - '
                                      '${_shortTime(tour['end_time'])}',
                                    ),
                                    const SizedBox(height: 5),
                                    Text('${t('Meeting point', 'نقطة الالتقاء')}: ${tour['meeting_point']}'),
                                    Text('${t('Language', 'اللغة')}: ${tour['language']}'),
                                    Text('${t('Price per person', 'السعر للشخص')}: \$${tour['price_per_person']}'),
                                    if (plan.isNotEmpty) ...[const SizedBox(height: 8), Text('${t('Plan', 'الخطة')}: $plan')],
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      width: double.infinity,
                                      child: FilledButton.icon(
                                        onPressed: isJoining ||
                                                remaining <= 0 ||
                                                _joiningTourId != null
                                            ? null
                                            : () => _joinGroupTour(tour),
                                        icon: isJoining
                                            ? const SizedBox(
                                                width: 18,
                                                height: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: Colors.white,
                                                ),
                                              )
                                            : Icon(
                                                remaining <= 0
                                                    ? Icons.event_busy
                                                    : Icons.group_add,
                                              ),
                                        label: Text(
                                          isJoining
                                              ? t(
                                                  'Joining...',
                                                  'جاري الانضمام...',
                                                )
                                              : remaining <= 0
                                                  ? t('Full', 'مكتملة')
                                                  : t(
                                                      'Join — $remaining seats left',
                                                      'انضمام — متبقي $remaining مقاعد',
                                                    ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                      ] else ...[
                      DropdownButtonFormField<String>(
                        value: _language,
                        decoration: InputDecoration(labelText: t('Tour language', 'لغة الجولة'), border: const OutlineInputBorder()),
                        items: ((_guide!['languages'] as List?) ?? ['arabic']).map((e) => DropdownMenuItem(value: e.toString().toLowerCase(), child: Text(e.toString()))).toList(),
                        onChanged: (v) => setState(() => _language = v ?? _language),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(onPressed: _chooseDate, icon: const Icon(Icons.calendar_month), label: Text(_date == null ? t('Choose date', 'اختاري التاريخ') : _dateText(_date!))),
                      if (_date != null && _slots.isEmpty)
                        Padding(padding: const EdgeInsets.all(12), child: Text(t('This guide has no available hours on this date.', 'لا توجد ساعات متاحة لهذا المرشد في هذا التاريخ.'))),
                      if (_slots.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text('${t('Available', 'المتاح')}: ${_slots.map((s) => '${s['start_time'].toString().substring(0, 5)} - ${s['end_time'].toString().substring(0, 5)}').join('، ')}'),
                        ),
                        Row(children: [
                          Expanded(child: OutlinedButton(onPressed: () => _pickTime(start: true), child: Text(_start == null ? t('From', 'من') : _timeText(_start!)))),
                          const SizedBox(width: 10),
                          Expanded(child: OutlinedButton(onPressed: () => _pickTime(start: false), child: Text(_end == null ? t('To', 'إلى') : _timeText(_end!)))),
                        ]),
                        const SizedBox(height: 12),
                        TextField(controller: _meeting, decoration: InputDecoration(labelText: t('Meeting point', 'نقطة الالتقاء'), border: const OutlineInputBorder())),
                        const SizedBox(height: 12),
                        TextField(controller: _notes, maxLines: 3, decoration: InputDecoration(labelText: t('Notes (optional)', 'ملاحظات (اختياري)'), border: const OutlineInputBorder())),
                        const SizedBox(height: 16),
                        FilledButton.icon(onPressed: _saving ? null : _book, icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.check), label: Text(t('Book selected guide', 'احجزي المرشد المختار'))),
                      ],
                      ],
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}
