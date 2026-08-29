import 'package:flutter/material.dart';

import '../../../data/admin_service.dart';
import '../admin_theme.dart';
import '../widgets/admin_widgets.dart';
import 'admin_quiz_editor_page.dart';

class AdminQuizzesSection extends StatefulWidget {
  final String token;
  final String destinationSlug;

  const AdminQuizzesSection({super.key, required this.token, required this.destinationSlug});

  @override
  State<AdminQuizzesSection> createState() => _AdminQuizzesSectionState();
}

class _AdminQuizzesSectionState extends State<AdminQuizzesSection> {
  final _admin = AdminService();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminQuizzesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.destinationSlug != widget.destinationSlug) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final resp = await _admin.listQuizzes(widget.token, destinationSlug: widget.destinationSlug);
    if (!mounted) return;
    if (resp.statusCode == 200 && resp.data is Map) {
      setState(() {
        _items = (resp.data['quizzes'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
      });
    } else {
      setState(() {
        _error = (resp.data is Map ? resp.data['error'] : null)?.toString() ??
            'Load failed';
        _loading = false;
      });
    }
  }

  Future<void> _openEditor(Map<String, dynamic> item) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AdminQuizEditorPage(
          token: widget.token,
          landmarkSlug: item['landmarkSlug'].toString(),
          landmarkTitle: item['landmarkTitleEn']?.toString() ?? '',
        ),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffoldBody(
      title: 'Student quizzes',
      subtitle:
          'Add Quick Quiz questions per landmark. Students earn points and appear on the leaderboard.',
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AdminTheme.accent),
            )
          : Column(
              children: [
                if (_error != null) AdminErrorBanner(message: _error!),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    color: AdminTheme.accent,
                    child: ListView.builder(
                      itemCount: _items.length,
                      itemBuilder: (_, i) => _row(_items[i]),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _row(Map<String, dynamic> item) {
    final count = item['questionCount'] ?? 0;
    final hasQuiz = item['quizId'] != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AdminTheme.glassPanel(
        child: ListTile(
          onTap: () => _openEditor(item),
          title: Text(
            item['landmarkTitleEn']?.toString() ?? '',
            style: const TextStyle(
              color: AdminTheme.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Text(
            '${item['landmarkSlug']} · $count question${count == 1 ? '' : 's'}',
            style: const TextStyle(color: AdminTheme.textMuted, fontSize: 12),
          ),
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: (hasQuiz && count > 0 ? AdminTheme.success : AdminTheme.warning)
                  .withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              hasQuiz && count > 0 ? 'Active' : 'Setup',
              style: TextStyle(
                color: hasQuiz && count > 0
                    ? AdminTheme.success
                    : AdminTheme.warning,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
