import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_palette.dart';
import '../../data/auth_service.dart';
import '../auth/auth_locale.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/landmark_qr_utils.dart';
import '../../shared/plan_qr_utils.dart';
import '../../shared/navigation_helpers.dart';
import '../../shared/qr_image_decoder.dart';

class QrScanPage extends ConsumerStatefulWidget {
  const QrScanPage({super.key});

  @override
  ConsumerState<QrScanPage> createState() => _QrScanPageState();
}

class _LandmarkSearchHit {
  final String slug;
  final String titleEn;
  final String titleAr;
  final String? imageUrl;

  const _LandmarkSearchHit({
    required this.slug,
    required this.titleEn,
    required this.titleAr,
    this.imageUrl,
  });

  factory _LandmarkSearchHit.fromJson(Map<String, dynamic> json) {
    return _LandmarkSearchHit(
      slug: json['slug']?.toString() ?? '',
      titleEn: json['title_en']?.toString() ?? '',
      titleAr: json['title_ar']?.toString() ?? '',
      imageUrl: json['image_url']?.toString(),
    );
  }

  String localizedTitle(bool isArabic) {
    if (isArabic && titleAr.isNotEmpty) return titleAr;
    return titleEn.isNotEmpty ? titleEn : slug;
  }
}

class _QrScanPageState extends ConsumerState<QrScanPage> {
  final _auth = AuthService();
  final _queryController = TextEditingController();
  final _focusNode = FocusNode();
  MobileScannerController? _scanner;
  Timer? _debounce;
  bool _handled = false;
  bool _searching = false;
  bool _scanningImage = false;
  List<_LandmarkSearchHit> _results = [];
  String _cityNameEn = 'your city';
  String _cityNameAr = 'مدينتك';

  bool get _isArabic => ref.watch(authLanguageProvider) == AuthLanguage.ar;
  String _t(String en, String ar) => _isArabic ? ar : en;

  bool get _liveCameraSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  bool get _imageScanSupported => !kIsWeb;

  @override
  void initState() {
    super.initState();
    _queryController.addListener(_onQueryChanged);
    _loadCityName();
    if (_liveCameraSupported) {
      _scanner = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _queryController.removeListener(_onQueryChanged);
    _queryController.dispose();
    _focusNode.dispose();
    _scanner?.dispose();
    super.dispose();
  }


  Future<void> _loadCityName() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) return;

    final response = await _auth.getProfile(token);
    if (!mounted || response.statusCode != 200 || response.data is! Map) return;

    final body = Map<String, dynamic>.from(response.data as Map);
    final profile = body['profile'] is Map
        ? Map<String, dynamic>.from(body['profile'] as Map)
        : <String, dynamic>{};
    final destination = body['destination'] is Map
        ? Map<String, dynamic>.from(body['destination'] as Map)
        : <String, dynamic>{};

    final cityEn = (destination['title_en'] ?? profile['city'] ?? '').toString().trim();
    final cityAr = (destination['title_ar'] ?? '').toString().trim();

    setState(() {
      if (cityEn.isNotEmpty) _cityNameEn = cityEn;
      if (cityAr.isNotEmpty) {
        _cityNameAr = cityAr;
      } else if (cityEn.isNotEmpty) {
        _cityNameAr = cityEn;
      }
    });
  }

  void _onQueryChanged() {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 320), _runSearch);
  }

  Future<void> _runSearch() async {
    final q = _queryController.text.trim();
    if (q.length < 2) {
      if (mounted) setState(() => _results = []);
      return;
    }

    setState(() => _searching = true);
    final resp = await _auth.searchLandmarks(q);
    if (!mounted) return;

    if (resp.statusCode == 200 && resp.data is Map) {
      final rows = (resp.data['landmarks'] as List? ?? [])
          .whereType<Map>()
          .map((e) => _LandmarkSearchHit.fromJson(Map<String, dynamic>.from(e)))
          .where((e) => e.slug.isNotEmpty)
          .toList();
      setState(() {
        _results = rows;
        _searching = false;
      });
      return;
    }

    setState(() {
      _results = [];
      _searching = false;
    });
  }

  Future<void> _openLandmark(String slug) async {
    if (_handled || slug.isEmpty) return;
    setState(() => _handled = true);
    await context.push('/landmark/slug/$slug');
    if (mounted) setState(() => _handled = false);
  }

  Future<void> _openPlan(PlanQrPayload payload) async {
    if (_handled) return;
    setState(() => _handled = true);
    final uri = Uri(
      path: '/planner',
      queryParameters: {
        'slugs': payload.slugs.join(','),
        if (payload.routeId != null && payload.routeId!.isNotEmpty)
          'routeId': payload.routeId!,
        if (payload.title != null && payload.title!.isNotEmpty)
          'title': payload.title!,
      },
    );
    await context.push(uri.toString());
    if (mounted) setState(() => _handled = false);
  }

  void _handleScan(String raw) {
    final plan = PlanQr.parse(raw);
    if (plan != null) {
      _openPlan(plan);
      return;
    }
    final slug = LandmarkQr.parseSlug(raw);
    if (slug != null) {
      _openLandmark(slug);
      return;
    }
    _openFromSearch(raw);
  }

  Future<void> _openFromSearch(String raw) async {
    final q = raw.trim();
    if (q.isEmpty) return;

    setState(() => _searching = true);
    final resp = await _auth.searchLandmarks(q);
    if (!mounted) return;
    setState(() => _searching = false);

    if (resp.statusCode != 200 || resp.data is! Map) {
      _showMessage(_t('Could not search landmarks.', 'تعذّر البحث عن المعالم.'));
      return;
    }

    final hits = (resp.data['landmarks'] as List? ?? [])
        .whereType<Map>()
        .map((e) => _LandmarkSearchHit.fromJson(Map<String, dynamic>.from(e)))
        .where((e) => e.slug.isNotEmpty)
        .toList();

    if (hits.isEmpty) {
      final query = q;
      if (query.length < 2) {
        _showMessage(_t(
          'Type at least 2 letters to search in $_cityNameEn.',
          'اكتب حرفين على الأقل للبحث في $_cityNameAr.',
        ));
      } else {
        _showMessage(_t(
          'No matching landmark found in $_cityNameEn.',
          'لم يتم العثور على معلم مطابق في $_cityNameAr.',
        ));
      }
      return;
    }

    if (hits.length == 1) {
      await _openLandmark(hits.first.slug);
      return;
    }

    setState(() => _results = hits);
    _showMessage(
      _t('Several matches found — pick one below.', 'عدة نتائج — اختر من القائمة أدناه.'),
    );
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _onDetect(BarcodeCapture capture) {
    final raw =
        capture.barcodes.isEmpty ? null : capture.barcodes.first.rawValue;
    if (raw == null) return;
    _handleScan(raw);
  }

  Future<void> _scanFromImage() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    final file = picked.files.first;

    setState(() => _scanningImage = true);
    try {
      String? raw;
      if (file.bytes != null && file.bytes!.isNotEmpty) {
        raw = QrImageDecoder.decodeBytes(file.bytes!);
      } else if (file.path != null && file.path!.isNotEmpty) {
        raw = await QrImageDecoder.decodeFile(file.path!);
      }

      if (!mounted) return;
      setState(() => _scanningImage = false);

      if (raw == null || raw.isEmpty) {
        _showMessage(_t(
          'No QR code found. Try a clearer image or search by landmark name.',
          'لم يُعثر على QR. جرّب صورة أوضح أو ابحث باسم المعلم.',
        ));
        return;
      }
      _handleScan(raw);
    } catch (_) {
      if (!mounted) return;
      setState(() => _scanningImage = false);
      _showMessage(_t(
        'Could not read this image. Try another file or search below.',
        'تعذّر قراءة الصورة. جرّب ملفاً آخر أو ابحث أدناه.',
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AppScaffold(
      showHeroGradient: true,
      body: SafeArea(
        child: Directionality(
          textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () =>
                          safeBack(context, fallbackRoute: '/visits'),
                      icon: Icon(Icons.arrow_back_rounded,
                          color: palette.textPrimary),
                    ),
                    Expanded(
                      child: Text(
                        _t('Scan Landmark QR', 'مسح QR للمعلم'),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_liveCameraSupported) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Container(
                            height: 280,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              border: Border.all(color: palette.border),
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: AppSurface.softShadow(context),
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                MobileScanner(
                                  controller: _scanner,
                                  onDetect: _onDetect,
                                ),
                                IgnorePointer(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: palette.primary
                                            .withValues(alpha: 0.75),
                                        width: 2,
                                      ),
                                      borderRadius: BorderRadius.circular(24),
                                    ),
                                    margin: const EdgeInsets.all(24),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _t(
                            'Point your camera at a $_cityNameEn landmark or plan QR code.',
                            'وجّه الكاميرا نحو رمز QR لمعالم أو خطط $_cityNameAr.',
                          ),
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 20),
                      ] else ...[
                        _infoCard(
                          icon: Icons.qr_code_scanner_rounded,
                          title: _t('Live camera on mobile', 'الكاميرا المباشرة على الجوال'),
                          body: _t(
                            'Use the search below or upload a QR image file.',
                            'استخدم البحث أدناه أو ارفع صورة QR.',
                          ),
                        ),
                        if (_imageScanSupported) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: (_handled || _scanningImage)
                                  ? null
                                  : _scanFromImage,
                              icon: _scanningImage
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.image_search_rounded),
                              label: Text(_t(
                                'Scan QR from image file',
                                'مسح QR من ملف صورة',
                              )),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: palette.primary,
                                side: BorderSide(
                                  color: palette.primary.withValues(alpha: 0.35),
                                ),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                      ],
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: AppSurface.card(context,radius: 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _t('Search landmark', 'ابحث عن معلم'),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _t(
                                'Type a name in English or Arabic — suggestions appear automatically.',
                                'اكتب الاسم بالإنجليزية أو العربية — الاقتراحات تظهر تلقائياً.',
                              ),
                              style: TextStyle(
                                color: palette.textMuted,
                                fontSize: 12,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _queryController,
                              focusNode: _focusNode,
                              decoration: InputDecoration(
                                hintText: _t(
                                  'Search landmarks in $_cityNameEn',
                                  'ابحث عن معالم في $_cityNameAr',
                                ),
                                prefixIcon: const Icon(Icons.search_rounded),
                                suffixIcon: _searching
                                    ? const Padding(
                                        padding: EdgeInsets.all(12),
                                        child: SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        ),
                                      )
                                    : (_queryController.text.isNotEmpty
                                        ? IconButton(
                                            onPressed: () {
                                              _queryController.clear();
                                              setState(() => _results = []);
                                            },
                                            icon: const Icon(Icons.close_rounded),
                                          )
                                        : null),
                              ),
                              textInputAction: TextInputAction.search,
                              onSubmitted: _handleScan,
                            ),
                            if (_results.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              ..._results.map(_resultTile),
                            ],
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: (_handled || _searching)
                                    ? null
                                    : () => _handleScan(_queryController.text),
                                icon: _handled
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.open_in_new_rounded),
                                label: Text(_t('Open landmark', 'فتح المعلم')),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: palette.primary,
                                  foregroundColor: palette.onPrimary,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _resultTile(_LandmarkSearchHit hit) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _handled ? null : () => _openLandmark(hit.slug),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: palette.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.borderLight),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: palette.primaryLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.place_rounded, color: palette.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hit.localizedTitle(_isArabic),
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hit.slug,
                        style: TextStyle(
                          color: palette.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: palette.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoCard({
    required IconData icon,
    required String title,
    required String body,
  }) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: AppSurface.accentCard(context, palette.primary, radius: 22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: palette.primaryLight,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: palette.primary, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  body,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
