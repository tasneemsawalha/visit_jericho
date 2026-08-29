import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_palette.dart';
import '../../data/student_learning_service.dart';
import '../auth/auth_locale.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> showLandmarkQuizSheet(
  BuildContext context, {
  required String landmarkSlug,
  required String landmarkTitle,
  required Color accent,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _LandmarkQuizSheet(
      landmarkSlug: landmarkSlug,
      landmarkTitle: landmarkTitle,
      accent: accent,
    ),
  );
}

class _LandmarkQuizSheet extends ConsumerStatefulWidget {
  final String landmarkSlug;
  final String landmarkTitle;
  final Color accent;

  const _LandmarkQuizSheet({
    required this.landmarkSlug,
    required this.landmarkTitle,
    required this.accent,
  });

  @override
  ConsumerState<_LandmarkQuizSheet> createState() => _LandmarkQuizSheetState();
}

class _LandmarkQuizSheetState extends ConsumerState<_LandmarkQuizSheet> {
  final _service = StudentLearningService();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _questions = [];
  Map<String, dynamic>? _progress;
  int _index = 0;
  String? _selected;
  bool _submitting = false;

  bool get _isArabic => ref.watch(authLanguageProvider) == AuthLanguage.ar;
  String _t(String en, String ar) => _isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<String?> _token() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('access_token');
  }

  Future<void> _load({bool preserveIndex = false}) async {
    final currentIndex = _index;
    setState(() {
      _loading = true;
      _error = null;
    });
    final token = await _token();
    if (token == null) {
      if (mounted) {
        setState(() {
          _error = _t(
            'Please sign in again.',
            'يرجى تسجيل الدخول مرة أخرى.',
          );
          _loading = false;
        });
      }
      return;
    }
    final resp = await _service.getLandmarkQuiz(token, widget.landmarkSlug);
    if (!mounted) return;
    if (resp.statusCode == 200 && resp.data is Map) {
      final data = Map<String, dynamic>.from(resp.data as Map);
      setState(() {
        _questions = (data['questions'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _progress = data['progress'] is Map
            ? Map<String, dynamic>.from(data['progress'] as Map)
            : null;
        if (preserveIndex) {
          _index = currentIndex.clamp(0, _questions.length - 1);
        } else {
          final next = _questions.indexWhere((q) => q['attempted'] != true);
          _index = next >= 0 ? next : 0;
        }
        _selected = null;
        _loading = false;
      });
    } else {
      setState(() {
        _error = _t('Quiz not available for this landmark.',
            'لا يوجد اختبار لهذا المعلم.');
        _loading = false;
      });
    }
  }

  Future<void> _submit() async {
    if (_selected == null || _questions.isEmpty) return;
    final token = await _token();
    if (token == null) return;
    final question = _questions[_index];
    setState(() => _submitting = true);
    final resp = await _service.submitAnswer(
      token,
      questionId: question['id'].toString(),
      selectedOption: _selected!,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (resp.statusCode == 200 && resp.data is Map) {
      final data = Map<String, dynamic>.from(resp.data as Map);
      setState(() {
        question['attempted'] = true;
        question['previousAnswer'] = {
          'selectedOption': _selected,
          'isCorrect': data['isCorrect'],
          'pointsEarned': data['pointsEarned'],
          'correctOption': data['correctOption'],
          'explanationEn': data['explanationEn'],
          'explanationAr': data['explanationAr'],
          'bonusEarned': data['bonusEarned'],
        };
        _selected = null;
        if (_progress != null) {
          _progress!['answered'] =
              ((_progress!['answered'] as num?)?.toInt() ?? 0) + 1;
          if (data['isCorrect'] == true) {
            _progress!['correct'] =
                ((_progress!['correct'] as num?)?.toInt() ?? 0) + 1;
          }
          final earnedNow =
              (data['pointsEarned'] as num?)?.toInt() ?? 0;
          final bonusNow =
              (data['bonusEarned'] as num?)?.toInt() ?? 0;

          _progress!['pointsEarnedHere'] =
              ((_progress!['pointsEarnedHere'] as num?)?.toInt() ?? 0) +
                  earnedNow +
                  bonusNow;

          if (_questions.every((q) => q['attempted'] == true)) {
            _progress!['completed'] = true;
          }
        }
      });
    }
  }

  void _nextQuestion() {
    setState(() {
      _selected = null;
      if (_index < _questions.length - 1) {
        _index += 1;
      }
    });
  }

  String _optionText(Map<String, dynamic> question, String key) {
    final options = question['options'] is Map
        ? Map<String, dynamic>.from(question['options'] as Map)
        : <String, dynamic>{};
    final opt = options[key] is Map
        ? Map<String, dynamic>.from(options[key] as Map)
        : <String, dynamic>{};
    final text = _isArabic && (opt['ar'] ?? '').toString().isNotEmpty
        ? opt['ar'].toString()
        : opt['en']?.toString() ?? '';
    return text;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final completed = _progress?['completed'] == true;
    final allDone = _questions.isNotEmpty &&
        _questions.every((q) => q['attempted'] == true);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: _loading
                ? Center(child: CircularProgressIndicator(color: widget.accent))
                : _error != null
                    ? Center(child: Text(_error!))
                    : _questions.isEmpty
                        ? Center(
                            child: Text(_t(
                              'No questions yet. Ask admin to add a quiz.',
                              'لا توجد أسئلة بعد. اطلب من الإدارة إضافة اختبار.',
                            )),
                          )
                        : ListView(
                            controller: scrollController,
                            children: [
                              Center(
                                child: Container(
                                  width: 48,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: palette.border,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Icon(Icons.quiz_rounded, color: widget.accent),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _t('Quick Quiz', 'اختبار سريع'),
                                          style: TextStyle(
                                            color: palette.textPrimary,
                                            fontSize: 20,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          widget.landmarkTitle,
                                          style: TextStyle(
                                            color: palette.textMuted,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              LinearProgressIndicator(
                                value: _questions.isEmpty
                                    ? 0
                                    : (_index + (allDone ? 1 : 0)) /
                                        _questions.length,
                                backgroundColor: palette.surfaceMuted,
                                color: widget.accent,
                                minHeight: 6,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${_progress?['answered'] ?? 0}/${_progress?['total'] ?? _questions.length} ${_t('answered', 'تمت الإجابة')}',
                                style: TextStyle(
                                  color: palette.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                              if (allDone || completed) ...[
                                const SizedBox(height: 20),
                                _completionCard(palette),
                              ] else ...[
                                const SizedBox(height: 20),
                                _questionCard(palette),
                              ],
                            ],
                          ),
          ),
        );
      },
    );
  }

  Widget _questionCard(AppPalette palette) {
    final question = _questions[_index];
    final answer = question['previousAnswer'] is Map
        ? Map<String, dynamic>.from(question['previousAnswer'] as Map)
        : null;
    final showingResult = answer != null;
    final questionText = _isArabic &&
            (question['questionAr'] ?? '').toString().isNotEmpty
        ? question['questionAr'].toString()
        : question['questionEn'].toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${_t('Question', 'سؤال')} ${_index + 1}/${_questions.length}',
          style: TextStyle(
            color: palette.textMuted,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          questionText,
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 16),
        ...['a', 'b', 'c', 'd'].map((key) {
          final label = _optionText(question, key);
          if (label.isEmpty) return const SizedBox.shrink();
          final selected = _selected == key;
          final correctOption = answer?['correctOption']?.toString();
          final isCorrectAnswer =
              showingResult && correctOption == key;
          final isWrongSelected = showingResult &&
              answer['selectedOption'] == key &&
              answer['isCorrect'] != true;

          Color border = palette.border;
          Color fill = palette.surfaceElevated;
          if (isCorrectAnswer) {
            border = Colors.green;
            fill = Colors.green.withValues(alpha: 0.12);
          } else if (isWrongSelected) {
            border = Colors.red;
            fill = Colors.red.withValues(alpha: 0.1);
          } else if (selected) {
            border = widget.accent;
            fill = widget.accent.withValues(alpha: 0.12);
          }

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: showingResult || _submitting
                    ? null
                    : () => setState(() => _selected = key),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
        if (showingResult) ...[
          const SizedBox(height: 12),
          Builder(
            builder: (context) {
              final result = answer;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: (result['isCorrect'] == true
                              ? Colors.green
                              : Colors.orange)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      _isArabic &&
                              (result['explanationAr'] ?? '')
                                  .toString()
                                  .isNotEmpty
                          ? result['explanationAr'].toString()
                          : (result['explanationEn'] ?? '').toString(),
                      style: TextStyle(
                        color: palette.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ),
                  if ((result['bonusEarned'] as num? ?? 0) > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _t(
                          '+${result['bonusEarned']} bonus for completing this landmark!',
                          '+${result['bonusEarned']} نقاط إضافية لإكمال المعلم!',
                        ),
                        style: TextStyle(
                          color: widget.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _index >= _questions.length - 1 ? () => Navigator.pop(context) : _nextQuestion,
            style: FilledButton.styleFrom(
              backgroundColor: widget.accent,
              foregroundColor: Colors.white,
            ),
            child: Text(_index >= _questions.length - 1
                ? _t('Done', 'تم')
                : _t('Next question', 'السؤال التالي')),
          ),
        ] else
          FilledButton(
            onPressed: _selected == null || _submitting ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: widget.accent,
              foregroundColor: Colors.white,
            ),
            child: _submitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(_t('Submit answer', 'إرسال الإجابة')),
          ),
      ],
    );
  }

  Widget _completionCard(AppPalette palette) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: widget.accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: widget.accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Icon(Icons.emoji_events_rounded, color: widget.accent, size: 48),
          const SizedBox(height: 12),
          Text(
            _t('Landmark quiz completed!', 'أكملت اختبار المعلم!'),
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _t(
              'You earned ${_progress?['pointsEarnedHere'] ?? 0} points here.',
              'جمعت ${_progress?['pointsEarnedHere'] ?? 0} نقطة في هذا المعلم.',
            ),
            style: TextStyle(color: palette.textSecondary),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            style: FilledButton.styleFrom(
              backgroundColor: widget.accent,
              foregroundColor: Colors.white,
            ),
            child: Text(_t('Close', 'إغلاق')),
          ),
        ],
      ),
    );
  }
}
