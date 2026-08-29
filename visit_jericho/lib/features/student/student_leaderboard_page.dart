import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:printing/printing.dart';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import '../../core/app_palette.dart';
import '../../data/student_learning_service.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/certificate_generator.dart';
import '../auth/auth_locale.dart';

class StudentLeaderboardPage extends ConsumerStatefulWidget {
  const StudentLeaderboardPage({super.key});

  @override
  ConsumerState<StudentLeaderboardPage> createState() =>
      _StudentLeaderboardPageState();
}

class _StudentLeaderboardPageState extends ConsumerState<StudentLeaderboardPage> {
  final _service = StudentLearningService();
  List<Map<String, dynamic>> _board = [];
  Map<String, dynamic>? _myStats;
  bool _loading = true;

  bool get _isArabic => ref.watch(authLanguageProvider) == AuthLanguage.ar;
  String _t(String en, String ar) => _isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null) {
      setState(() => _loading = false);
      return;
    }
    final resp = await _service.getLeaderboard(token);
    if (!mounted) return;
    if (resp.statusCode == 200 && resp.data is Map) {
      final data = Map<String, dynamic>.from(resp.data as Map);
      setState(() {
        _board = (data['leaderboard'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _myStats = data['myStats'] is Map
            ? Map<String, dynamic>.from(data['myStats'] as Map)
            : null;
        _loading = false;
      });
    } else {
      setState(() => _loading = false);
    }
  }

  Future<String> _getLoggedUserName() async {
  // الاسم الحقيقي القادم من حساب الطالب في قاعدة البيانات
  final statsName = _myStats?['name']?.toString().trim();

  if (statsName != null && statsName.isNotEmpty) {
    return statsName;
  }

  // احتياط: البحث في البيانات المحلية
  final prefs = await SharedPreferences.getInstance();

  final savedName = prefs.getString('full_name') ??
      prefs.getString('name') ??
      prefs.getString('user_name') ??
      prefs.getString('username');

  if (savedName != null && savedName.trim().isNotEmpty) {
    return savedName.trim();
  }

  return 'Student';
}

  Future<void> _onGetCertificate() async {
  final stats = _myStats;

  if (stats == null) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _t(
            'Student information is not available yet',
            'معلومات الطالب غير متوفرة حاليًا',
          ),
        ),
      ),
    );

    return;
  }

  final studentName = await _getLoggedUserName();

  final badgesData = stats['badges'];

  final badgesCount =
      badgesData is List ? badgesData.length : 0;

  final bytes = await CertificateGenerator.generate(
    studentName: studentName,
    points: (stats['totalPoints'] as num?)?.toInt() ?? 0,
    rank: (stats['rank'] as num?)?.toInt() ?? 0,
    correct: (stats['correctAttempts'] as num?)?.toInt() ?? 0,
    badges: badgesCount,
    isArabic: _isArabic,
  );

   final safeStudentName = studentName
    .replaceAll(
      RegExp(r'[\\/:*?"<>|]'),
      '_',
    )
    .trim();

final fileName =
    '${safeStudentName.isEmpty ? 'student' : safeStudentName}'
    '_certificate.pdf';

try {
  final savedPath =
      await FilePicker.platform.saveFile(
    dialogTitle: _t(
      'Save certificate',
      'حفظ الشهادة',
    ),
    fileName: fileName,
    type: FileType.custom,
    allowedExtensions: const ['pdf'],

    // مهم: نعطي الملف نفسه للـFilePicker
    // بدل استخدام dart:io وFile(path).
    bytes: bytes,
  );

  if (!mounted) return;

  /*
   * null يعني أن المستخدم أغلق نافذة
   * الحفظ دون اختيار مكان.
   */
  if (savedPath == null) {
    return;
  }

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        _t(
          'Certificate saved successfully',
          'تم حفظ الشهادة بنجاح',
        ),
      ),
      behavior: SnackBarBehavior.floating,
    ),
  );
} catch (error) {
  /*
   * حل احتياطي:
   * على الجوال يفتح نافذة المشاركة،
   * وعلى المنصات المدعومة يسمح بحفظ
   * أو مشاركة أو طباعة الشهادة.
   */
  await Printing.sharePdf(
    bytes: bytes,
    filename: fileName,
  );
}
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const accent = Color(0xFF6366F1);
    return AppScaffold(
      appBar: AppBar(
        title: Text(_t('Student Leaderboard', 'ترتيب الطلاب')),
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        elevation: 0,
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: accent))
          : RefreshIndicator(
              onRefresh: _load,
              color: accent,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (_myStats != null) _myRankCard(palette, accent),
                  if (_myStats != null && ((_myStats?['totalPoints'] as num?)?.toInt() ?? 0) >= 5) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: accent.withValues(alpha: 0.22)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: accent.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
                            child: Icon(Icons.workspace_premium_rounded, color: accent),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_t('Certificate ready!', 'شهادتك جاهزة!'),
                                    style: TextStyle(fontWeight: FontWeight.w800, color: palette.textPrimary)),
                                Text(_t('Download and print your achievement', 'حمّل واطبع إنجازك'),
                                    style: TextStyle(fontSize: 11, color: palette.textMuted)),
                              ],
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: _onGetCertificate,
                            icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                            label: Text(_t('PDF', 'PDF')),
                            style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(_t('Top students', 'أفضل الطلاب'), style: TextStyle(color: palette.textPrimary, fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  if (_board.isEmpty)
                    Padding(padding: const EdgeInsets.symmetric(vertical: 40), child: Center(child: Text(_t('No rankings yet. Be the first!', 'لا يوجد ترتيب بعد. كن الأول!'), style: TextStyle(color: palette.textMuted))))
                  else
                    ..._board.map((row) => _leaderRow(row, palette, accent)),
                ],
              ),
            ),
    );
  }

  Widget _myRankCard(AppPalette palette, Color accent) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: LinearGradient(colors: [accent.withValues(alpha: 0.15), accent.withValues(alpha: 0.05)]), borderRadius: BorderRadius.circular(18), border: Border.all(color: accent.withValues(alpha: 0.25))),
      child: Row(children: [
        Container(width: 52, height: 52, decoration: BoxDecoration(color: accent.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(14)), child: Icon(Icons.school_rounded, color: accent)),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_t('Your rank', 'ترتيبك'), style: TextStyle(color: palette.textMuted, fontSize: 12)), Text('#${_myStats?['rank'] ?? '-'} · ${_myStats?['totalPoints'] ?? 0} ${_t('pts', 'نقطة')}', style: TextStyle(color: palette.textPrimary, fontSize: 20, fontWeight: FontWeight.w800))])),
      ]),
    );
  }

  Widget _leaderRow(Map<String, dynamic> row, AppPalette palette, Color accent) {
    final rank = row['rank'] as num? ?? 0;
    IconData? medal;
    Color medalColor = palette.textMuted;
    if (rank == 1) { medal = Icons.emoji_events_rounded; medalColor = const Color(0xFFFBBF24); }
    else if (rank == 2) { medal = Icons.emoji_events_rounded; medalColor = const Color(0xFF94A3B8); }
    else if (rank == 3) { medal = Icons.emoji_events_rounded; medalColor = const Color(0xFFB45309); }
    return Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), decoration: BoxDecoration(color: palette.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: palette.borderLight)), child: Row(children: [SizedBox(width: 36, child: medal != null ? Icon(medal, color: medalColor, size: 22) : Text('#$rank', style: TextStyle(color: palette.textMuted, fontWeight: FontWeight.w800))), Expanded(child: Text(row['name']?.toString() ?? 'Student', style: TextStyle(color: palette.textPrimary, fontWeight: FontWeight.w700))), Text('${row['points'] ?? 0}', style: TextStyle(color: accent, fontWeight: FontWeight.w800, fontSize: 16))]));
  }
}