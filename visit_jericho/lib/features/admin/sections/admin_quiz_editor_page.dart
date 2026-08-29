import 'package:flutter/material.dart';

import '../../../data/admin_service.dart';
import '../admin_theme.dart';
import '../widgets/admin_widgets.dart';

class AdminQuizEditorPage extends StatefulWidget {
  final String token;
  final String landmarkSlug;
  final String landmarkTitle;

  const AdminQuizEditorPage({
    super.key,
    required this.token,
    required this.landmarkSlug,
    required this.landmarkTitle,
  });

  @override
  State<AdminQuizEditorPage> createState() => _AdminQuizEditorPageState();
}

class _AdminQuizEditorPageState extends State<AdminQuizEditorPage> {
  final _admin = AdminService();
  String? _quizId;
  List<Map<String, dynamic>> _questions = [];
  bool _loading = true;
  bool _saving = false;
  bool _generatingAi = false;

  final _questionEn = TextEditingController();
  final _questionAr = TextEditingController();
  final _aEn = TextEditingController();
  final _bEn = TextEditingController();
  final _cEn = TextEditingController();
  final _dEn = TextEditingController();
  final _explEn = TextEditingController();
  String _correct = 'a';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _questionEn.dispose();
    _questionAr.dispose();
    _aEn.dispose();
    _bEn.dispose();
    _cEn.dispose();
    _dEn.dispose();
    _explEn.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    await _admin.upsertQuizForLandmark(widget.token, widget.landmarkSlug, {
      'titleEn': 'Quick Quiz',
      'titleAr': 'اختبار سريع',
      'isActive': true,
    });
    final resp = await _admin.getQuizForLandmark(widget.token, widget.landmarkSlug);
    if (!mounted) return;
    if (resp.statusCode == 200 && resp.data is Map) {
      final data = Map<String, dynamic>.from(resp.data as Map);
      setState(() {
        _quizId = data['quiz'] is Map
            ? (data['quiz'] as Map)['id']?.toString()
            : null;
        _questions = (data['questions'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
      });
    } else {
      setState(() => _loading = false);
    }
  }

  Future<void> _addQuestion() async {
    if (_quizId == null) return;
    if (_questionEn.text.trim().isEmpty ||
        _aEn.text.trim().isEmpty ||
        _bEn.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Question and at least options A & B required')),
      );
      return;
    }
    setState(() => _saving = true);
    final resp = await _admin.createQuizQuestion(widget.token, _quizId!, {
      'questionEn': _questionEn.text.trim(),
      'questionAr': _questionAr.text.trim(),
      'optionAEn': _aEn.text.trim(),
      'optionBEn': _bEn.text.trim(),
      'optionCEn': _cEn.text.trim(),
      'optionDEn': _dEn.text.trim(),
      'correctOption': _correct,
      'explanationEn': _explEn.text.trim(),
      'points': 10,
      'sortOrder': _questions.length + 1,
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (resp.statusCode == 201) {
      _questionEn.clear();
      _questionAr.clear();
      _aEn.clear();
      _bEn.clear();
      _cEn.clear();
      _dEn.clear();
      _explEn.clear();
      _correct = 'a';
      _load();
    }
  }


  Future<void> _generateWithAi() async {
    setState(() => _generatingAi = true);

    try {
      final resp = await _admin.generateQuizWithAi(
        widget.token,
        widget.landmarkSlug,
        questionCount: 5,
      );

      if (!mounted) return;

      if (resp.statusCode == 201) {
        await _load();

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('MCQ questions generated successfully'),
          ),
        );
      } else {
        final message = resp.data is Map
            ? resp.data['error']?.toString()
            : null;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message ?? 'AI question generation failed'),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('AI question generation failed: $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _generatingAi = false);
      }
    }
  }

  Future<void> _deleteQuestion(String id) async {
    await _admin.deleteQuizQuestion(widget.token, id);
    _load();
  }


  Widget _optionLine(
    String letter,
    String text,
    String? correctOption,
  ) {
    final isCorrect =
        letter.toLowerCase() == (correctOption ?? '').toLowerCase();

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$letter. ',
            style: TextStyle(
              color: isCorrect
                  ? AdminTheme.success
                  : AdminTheme.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          Expanded(
            child: Text(
              text.isEmpty ? '—' : text,
              style: TextStyle(
                color: isCorrect
                    ? AdminTheme.success
                    : AdminTheme.textPrimary,
                fontWeight:
                    isCorrect ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          if (isCorrect)
            const Padding(
              padding: EdgeInsets.only(left: 6),
              child: Icon(
                Icons.check_circle_rounded,
                size: 16,
                color: AdminTheme.success,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdminFormScaffold(
      title: widget.landmarkTitle,
      loading: _loading,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Landmark: ${widget.landmarkSlug}',
            style: const TextStyle(color: AdminTheme.textMuted),
          ),
          const SizedBox(height: 16),
          const Text(
            'Questions',
            style: TextStyle(
              color: AdminTheme.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          if (_questions.isEmpty)
            const Text('No questions yet.', style: TextStyle(color: AdminTheme.textMuted))
          else
            ..._questions.map((q) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AdminTheme.glassPanel(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                q['questionEn']?.toString() ?? '',
                                style: const TextStyle(
                                  color: AdminTheme.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _optionLine(
                                'A',
                                q['optionAEn']?.toString() ?? '',
                                q['correctOption']?.toString(),
                              ),
                              _optionLine(
                                'B',
                                q['optionBEn']?.toString() ?? '',
                                q['correctOption']?.toString(),
                              ),
                              _optionLine(
                                'C',
                                q['optionCEn']?.toString() ?? '',
                                q['correctOption']?.toString(),
                              ),
                              _optionLine(
                                'D',
                                q['optionDEn']?.toString() ?? '',
                                q['correctOption']?.toString(),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Correct answer: ${q['correctOption']?.toString().toUpperCase() ?? '-'} · ${q['points']} pts',
                                style: const TextStyle(
                                  color: AdminTheme.success,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => _deleteQuestion(q['id'].toString()),
                          icon: const Icon(Icons.delete_outline_rounded,
                              color: AdminTheme.danger),
                        ),
                      ],
                    ),
                  ),
                )),
          const SizedBox(height: 20),
          AdminPrimaryButton(
            label: _generatingAi
                ? 'Generating MCQ questions...'
                : 'Generate MCQ questions with AI',
            loading: _generatingAi,
            onPressed: _generatingAi ? null : _generateWithAi,
          ),
          const SizedBox(height: 20),
          const Text(
            'Add question',
            style: TextStyle(
              color: AdminTheme.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _questionEn,
            decoration: const InputDecoration(labelText: 'Question (EN) *'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _questionAr,
            decoration: const InputDecoration(labelText: 'Question (AR)'),
          ),
          const SizedBox(height: 8),
          TextField(controller: _aEn, decoration: const InputDecoration(labelText: 'Option A *')),
          const SizedBox(height: 8),
          TextField(controller: _bEn, decoration: const InputDecoration(labelText: 'Option B *')),
          const SizedBox(height: 8),
          TextField(controller: _cEn, decoration: const InputDecoration(labelText: 'Option C')),
          const SizedBox(height: 8),
          TextField(controller: _dEn, decoration: const InputDecoration(labelText: 'Option D')),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _correct,
            decoration: const InputDecoration(labelText: 'Correct answer'),
            items: const [
              DropdownMenuItem(value: 'a', child: Text('A')),
              DropdownMenuItem(value: 'b', child: Text('B')),
              DropdownMenuItem(value: 'c', child: Text('C')),
              DropdownMenuItem(value: 'd', child: Text('D')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _correct = v);
            },
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _explEn,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Explanation after answer'),
          ),
          const SizedBox(height: 16),
          AdminPrimaryButton(
            label: _saving ? 'Saving...' : 'Add question',
            loading: _saving,
            onPressed: _saving ? null : _addQuestion,
          ),
        ],
      ),
    );
  }
}
