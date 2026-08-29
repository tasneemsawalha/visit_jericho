import 'dart:async';

import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/favorite_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../../core/app_colors.dart';
import '../../core/app_palette.dart';
import '../../data/auth_service.dart';
import '../auth/auth_locale.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../shared/app_scaffold.dart';
import '../../shared/image_pick_helper.dart';
import '../../shared/local_image_preview.dart';
import '../../shared/picked_image.dart';
import '../../shared/landmark_gallery.dart';
import '../../shared/landmark_image_catalog.dart';
import '../../shared/landmark_qr_utils.dart';
import '../../shared/navigation_helpers.dart';
import '../../shared/role_config.dart';
import '../../shared/role_ui_widgets.dart';
import '../student/landmark_quiz_sheet.dart';
import '../student/student_learning_card.dart';
import 'trip_planner_page.dart';
import 'time_travel_page.dart';

class LandmarkDetailsPage extends ConsumerStatefulWidget {
  final LandmarkView landmark;

  const LandmarkDetailsPage({super.key, required this.landmark});

  @override
  ConsumerState<LandmarkDetailsPage> createState() =>
      _LandmarkDetailsPageState();
}

class _LandmarkDetailsPageState extends ConsumerState<LandmarkDetailsPage> {
  final _auth = AuthService();
  final _favoriteService = FavoriteService();

bool _isFavorite = false;
bool _loadingFavorite = true;
bool _savingFavorite = false;
  

  final _reviewController = TextEditingController();
  late Future<_LandmarkDetailData?> _detailFuture;
  int _reviewRating = 5;
  bool _submittingReview = false;
  String _userRole = 'visitor';
  final List<PickedImage> _reviewPhotos = [];

  final AudioPlayer _audioPlayer = AudioPlayer();
  StreamSubscription<PlayerState>? _audioStateSubscription;
  StreamSubscription<void>? _audioCompleteSubscription;

  bool _isAudioPlaying = false;
  bool _audioStarted = false;
  String? _currentAudioUrl;

  bool get _isArabic => ref.watch(authLanguageProvider) == AuthLanguage.ar;
  String _t(String en, String ar) => _isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _detailFuture = _loadDetail();
    _loadUserRole();
unawaited(_loadFavoriteState());
    _audioStateSubscription =
        _audioPlayer.onPlayerStateChanged.listen((state) {
      if (!mounted) return;

      setState(() {
        _isAudioPlaying = state == PlayerState.playing;
      });
    });

    _audioCompleteSubscription = _audioPlayer.onPlayerComplete.listen((_) {
      if (!mounted) return;

      setState(() {
        _isAudioPlaying = false;
        _audioStarted = false;
      });
    });
  }

  @override
  void dispose() {
    _audioStateSubscription?.cancel();
    _audioCompleteSubscription?.cancel();
    _audioPlayer.dispose();
    _reviewController.dispose();
    super.dispose();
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
Future<void> _loadFavoriteState() async {
  final landmarkId = widget.landmark.id.trim();

  if (landmarkId.isEmpty) {
    if (!mounted) return;

    setState(() {
      _loadingFavorite = false;
    });

    return;
  }

  final prefs = await SharedPreferences.getInstance();
  final token = prefs.getString('access_token');

  if (token == null || token.isEmpty) {
    if (!mounted) return;

    setState(() {
      _loadingFavorite = false;
      _isFavorite = false;
    });

    return;
  }

  try {
    final response =
        await _favoriteService.checkFavoriteLandmark(
      token,
      landmarkId,
    );

    if (!mounted) return;

    if (response.statusCode == 200 &&
        response.data is Map) {
      final data = Map<String, dynamic>.from(
        response.data as Map,
      );

      setState(() {
        _isFavorite =
            data['isFavorite'] == true;
        _loadingFavorite = false;
      });

      return;
    }

    setState(() {
      _loadingFavorite = false;
    });
  } catch (_) {
    if (!mounted) return;

    setState(() {
      _loadingFavorite = false;
    });
  }
}

Future<void> _toggleFavoriteLandmark() async {
  if (_savingFavorite) return;

  final landmarkId = widget.landmark.id.trim();

  if (landmarkId.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _t(
            'Landmark information is incomplete.',
            'بيانات المعلم غير مكتملة.',
          ),
        ),
      ),
    );

    return;
  }

  final prefs = await SharedPreferences.getInstance();
  final token = prefs.getString('access_token');

  if (token == null || token.isEmpty) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _t(
            'Sign in to save landmarks.',
            'سجّل الدخول لحفظ المعالم.',
          ),
        ),
      ),
    );

    return;
  }

  final oldValue = _isFavorite;

  setState(() {
    _savingFavorite = true;
    _isFavorite = !oldValue;
  });

  try {
    final response = oldValue
        ? await _favoriteService
            .removeFavoriteLandmark(
            token,
            landmarkId,
          )
        : await _favoriteService
            .addFavoriteLandmark(
            token,
            landmarkId,
          );

    if (!mounted) return;

    final success = oldValue
        ? response.statusCode == 200
        : response.statusCode == 201;

    if (success) {
      setState(() {
        _savingFavorite = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            oldValue
                ? _t(
                    'Landmark removed from favorites.',
                    'تمت إزالة المعلم من المفضلة.',
                  )
                : _t(
                    'Landmark added to favorites.',
                    'تمت إضافة المعلم إلى المفضلة.',
                  ),
          ),
        ),
      );

      return;
    }

    final errorMessage = response.data is Map
        ? response.data['error']?.toString()
        : null;

    setState(() {
      _isFavorite = oldValue;
      _savingFavorite = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          errorMessage ??
              _t(
                'Could not update favorites.',
                'تعذّر تحديث المفضلة.',
              ),
        ),
      ),
    );
  } catch (_) {
    if (!mounted) return;

    setState(() {
      _isFavorite = oldValue;
      _savingFavorite = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _t(
            'Could not update favorites.',
            'تعذّر تحديث المفضلة.',
          ),
        ),
      ),
    );
  }
}
  Future<_LandmarkDetailData?> _loadDetail() async {
    if (widget.landmark.slug.isEmpty) {
      return _LandmarkDetailData(fallback: widget.landmark);
    }

    final results = await Future.wait([
      _auth.getLandmark(widget.landmark.slug),
      _auth.getLandmarkReviews(widget.landmark.slug),
    ]);

    final response = results[0];
    List<Map<String, dynamic>> reviews = const [];
    final reviewsResponse = results[1];
    if (reviewsResponse.statusCode == 200 && reviewsResponse.data is Map) {
      final reviewData = Map<String, dynamic>.from(reviewsResponse.data as Map);
      reviews = (reviewData['reviews'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    if (response.statusCode != 200 || response.data is! Map) {
      return _LandmarkDetailData(fallback: widget.landmark, reviews: reviews);
    }

    final data = Map<String, dynamic>.from(response.data as Map);
    if (data['landmark'] is! Map) {
      return _LandmarkDetailData(fallback: widget.landmark, reviews: reviews);
    }

    return _LandmarkDetailData(
      detail: Map<String, dynamic>.from(data['landmark'] as Map),
      fallback: widget.landmark,
      reviews: reviews,
    );
  }

  Future<void> _pickReviewPhotos() async {
    final remaining = 3 - _reviewPhotos.length;
    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('Maximum 3 photos.', 'الحد الأقصى 3 صور.'))),
      );
      return;
    }

    final images = await ImagePickHelper.pickPickedImages(maxCount: remaining);
    if (images.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t('No photos selected.', 'لم يتم اختيار صور.'),
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      _reviewPhotos.addAll(images);
    });
  }

  List<String> _galleryUrls(Map<String, dynamic>? detail, String? imageUrl, String slug) {
    final urls = <String>{};

    for (final catalogUrl in LandmarkImageCatalog.galleryFor(slug)) {
      urls.add(catalogUrl);
    }

    final raw = detail?['galleryUrls'];
    if (raw is List) {
      for (final item in raw) {
        final value = item.toString().trim();
        if (value.isNotEmpty && !_isBrokenWikimediaThumb(value)) {
          urls.add(value);
        }
      }
    }

    if (imageUrl != null && imageUrl.trim().isNotEmpty) {
      final value = imageUrl.trim();
      if (!_isBrokenWikimediaThumb(value)) {
        urls.add(value);
      }
    }

    return urls.toList();
  }

  bool _isBrokenWikimediaThumb(String url) {
    const brokenFragments = [
      '/thumb/8/8e/Tell_es-Sultan',
      '/thumb/1/1a/Ancient_Jericho',
      '/thumb/4/4a/Jericho_Tell',
      '/thumb/4/4f/Hisham%27s_Palace_mosaic',
      '/thumb/0/0f/Hisham%27s_Palace',
      '/thumb/9/9c/monastery_of_St_George',
      '/thumb/1/1e/Mount_of_Temptation',
      '/thumb/5/5a/Jericho_sycamore',
    ];
    return brokenFragments.any(url.contains);
  }

  String _resolvePhotoUrl(String raw) {
    final base =
        dotenv.env['API_BASE_URL'] ?? 'http://localhost:3000';
    final value = raw.trim();

    if (value.isEmpty) return '';

    if (value.startsWith('http://localhost:3000')) {
      return value.replaceFirst(
        'http://localhost:3000',
        base,
      );
    }

    if (value.startsWith('http://127.0.0.1:3000')) {
      return value.replaceFirst(
        'http://127.0.0.1:3000',
        base,
      );
    }

    if (value.startsWith('http://') ||
        value.startsWith('https://')) {
      return value;
    }

    return '$base${value.startsWith('/') ? '' : '/'}$value';
  }

  Future<void> _toggleAudio(String audioUrl) async {
    final cleanUrl = audioUrl.trim();
    if (cleanUrl.isEmpty) return;

    try {
      final isSameAudio = _currentAudioUrl == cleanUrl;

      if (_isAudioPlaying && isSameAudio) {
        await _audioPlayer.pause();
        return;
      }

      if (_audioStarted && isSameAudio) {
        await _audioPlayer.resume();
        return;
      }

      await _audioPlayer.stop();

      if (mounted) {
        setState(() {
          _currentAudioUrl = cleanUrl;
          _audioStarted = true;
        });
      }

      await _audioPlayer.play(UrlSource(cleanUrl));
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isAudioPlaying = false;
        _audioStarted = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t(
              'Could not play the audio guide.',
              'تعذر تشغيل الدليل الصوتي.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _submitReview() async {
    final slug = widget.landmark.slug;
    if (slug.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('Sign in to leave a review.', 'سجّل الدخول لكتابة تقييم.'))),
      );
      return;
    }

    setState(() => _submittingReview = true);
    final response = await _auth.submitLandmarkReview(
      token,
      slug,
      rating: _reviewRating,
      comment: _reviewController.text.trim(),
      photos: List<PickedImage>.from(_reviewPhotos),
    );
    if (!mounted) return;
    setState(() => _submittingReview = false);

    if (response.statusCode == 201) {
      _reviewController.clear();
      setState(() {
        _detailFuture = _loadDetail();
        _reviewRating = 5;
        _reviewPhotos.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('Review submitted.', 'تم إرسال التقييم.'))),
      );
    } else {
      final err = (response.data is Map ? response.data['error'] : null)?.toString() ??
          _t('Could not submit review.', 'تعذّر إرسال التقييم.');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }


  String _timeTravelPeriodForSlug(String slug) {
    final normalized = slug.toLowerCase();

    if (normalized.contains('hisham') ||
        normalized.contains('khirbat-al-mafjar')) {
      return _t('Umayyad Period', 'العصر الأموي');
    }

    if (normalized.contains('tell') ||
        normalized.contains('sultan')) {
      return _t(
        'Neolithic and Bronze Age Jericho',
        'أريحا في العصر الحجري الحديث والعصر البرونزي',
      );
    }

    if (normalized.contains('temptation') ||
        normalized.contains('qarantal') ||
        normalized.contains('quarantal')) {
      return _t(
        'Byzantine and Early Christian Period',
        'العصر البيزنطي والمسيحي المبكر',
      );
    }

    if (normalized.contains('zacchaeus') ||
        normalized.contains('sycamore')) {
      return _t('Roman-era Jericho', 'أريحا في العصر الروماني');
    }

    if (normalized.contains('st-george') ||
        normalized.contains('wadi-qelt')) {
      return _t('Byzantine Period', 'العصر البيزنطي');
    }

    return _t(
      'Historical period associated with this landmark',
      'الفترة التاريخية المرتبطة بهذا المعلم',
    );
  }

  String _timeTravelContext({
    required String title,
    required String label,
    required String description,
    required String slug,
  }) {
    final normalized = slug.toLowerCase();

    if (normalized.contains('hisham') ||
        normalized.contains('khirbat-al-mafjar')) {
      return 'Hisham Palace is an Umayyad desert palace complex near Jericho, '
          'built in the 8th century. It included courtyards, baths, carved '
          'stone decoration, arches, mosaic floors, gardens, and palm trees. '
          'The reconstruction should preserve known archaeological features '
          'and use historically plausible Umayyad architecture.';
    }

    if (normalized.contains('tell') ||
        normalized.contains('sultan')) {
      return 'Tell es-Sultan is the archaeological mound of ancient Jericho. '
          'Create an educational reconstruction based on early settlement '
          'architecture, defensive walls, towers, mud-brick buildings, water '
          'sources, agriculture, and the oasis environment. Avoid fantasy or '
          'modern structures.';
    }

    if (normalized.contains('temptation') ||
        normalized.contains('qarantal') ||
        normalized.contains('quarantal')) {
      return 'The Mount of Temptation overlooks Jericho and is associated with '
          'early Christian and Byzantine monastic traditions. Reconstruct the '
          'historical landscape with period-appropriate paths, stone religious '
          'structures, desert cliffs, and the Jericho oasis below.';
    }

    final detailText = description.trim().isNotEmpty
        ? description.trim()
        : 'No detailed historical description is available.';

    return 'Landmark: $title. Category: $label. '
        'Available description: $detailText '
        'Create a historically plausible educational reconstruction of this '
        'Jericho landmark using only the available context. Preserve its known '
        'identity and avoid invented fantasy structures or modern elements.';
  }

  Future<void> _openTimeTravel({
    required String slug,
    required String title,
    required String label,
    required String description,
    required String currentImageUrl,
  }) async {
    if (slug.trim().isEmpty || currentImageUrl.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t(
              'Time Travel needs a landmark image first.',
              'يحتاج وضع السفر عبر الزمن إلى صورة حالية للمعلم أولاً.',
            ),
          ),
        ),
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TimeTravelPage(
          landmarkSlug: slug,
          landmarkName: title,
          currentImageUrl: currentImageUrl,
          periodLabel: _timeTravelPeriodForSlug(slug),
          historicalContext: _timeTravelContext(
            title: title,
            label: label,
            description: description,
            slug: slug,
          ),
          isArabic: _isArabic,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.background,
      body: FutureBuilder<_LandmarkDetailData?>(
        future: _detailFuture,
        builder: (context, snapshot) {
          final palette = context.palette;
          if (snapshot.connectionState != ConnectionState.done) {
            return Center(
              child: CircularProgressIndicator(color: palette.primary),
            );
          }

          final data = snapshot.data;
          if (data == null) {
            return Center(
              child: Text(
                _t('Landmark not found', 'المعلم غير موجود'),
                style: TextStyle(color: palette.textSecondary),
              ),
            );
          }

          final detail = data.detail;
          final fallback = data.fallback;

          final title = detail != null
              ? (_isArabic && (detail['titleAr'] ?? '').toString().isNotEmpty
                  ? detail['titleAr'].toString()
                  : detail['title']?.toString() ?? '')
              : fallback.localizedTitle(_isArabic);

          final label = detail != null
              ? (_isArabic && (detail['labelAr'] ?? '').toString().isNotEmpty
                  ? detail['labelAr'].toString()
                  : detail['label']?.toString() ?? '')
              : fallback.localizedLabel(_isArabic);

          final description = detail != null
              ? (_isArabic &&
                      (detail['descriptionAr'] ?? '').toString().isNotEmpty
                  ? detail['descriptionAr'].toString()
                  : detail['description']?.toString() ?? '')
              : fallback.subtitle;

          final durationMinutes = detail?['typicalDurationMinutes'] as int? ??
              fallback.expectedVisitDurationMinutes;
          final duration = '$durationMinutes ${_t('min', 'دقيقة')}';
          final crowd = (detail?['visitEffort'] ?? fallback.expectedCrowd)
              .toString()
              .toUpperCase();
          final imageUrl =
              (detail?['imageUrl'] ?? fallback.imageUrl)?.toString();
          final slug = (detail?['slug'] ?? fallback.slug).toString();
final audioArUrl = (
  detail?['audioArUrl'] ??
  detail?['audioAr'] ??
  detail?['audio_ar_url'] ??
  fallback.audioAr ??
  ''
).toString().trim();

final audioEnUrl = (
  detail?['audioEnUrl'] ??
  detail?['audioEn'] ??
  detail?['audio_en_url'] ??
  fallback.audioEn ??
  ''
).toString().trim();

          final audioUrl = _isArabic
              ? (audioArUrl.isNotEmpty ? audioArUrl : audioEnUrl)
              : (audioEnUrl.isNotEmpty ? audioEnUrl : audioArUrl);
          final galleryUrls = _galleryUrls(detail, imageUrl, slug);
          // استخدم الصورة الرئيسية الرسمية للمعلم أولاً.
          // لا نستخدم أول صورة في المعرض لأنها قد تكون فسيفساء أو تفصيلاً صغيراً.
          final currentTimeTravelImageUrl =
              imageUrl != null && imageUrl.trim().isNotEmpty
                  ? _resolvePhotoUrl(imageUrl)
                  : galleryUrls.isNotEmpty
                      ? _resolvePhotoUrl(galleryUrls.first)
                      : '';
          final reviewCount = (detail?['reviewCount'] as num?)?.toInt() ?? 0;
          final avgRating = detail?['averageRating'];
          final activities = (detail?['activities'] as List? ?? const [])
              .whereType<Map>()
              .map((a) => Map<String, dynamic>.from(a))
              .toList();
          final reviews = data.reviews;
          final roleExp = experienceForRole(_userRole);
          final heroHeight = MediaQuery.of(context).size.height * 0.38;

          return Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: heroHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (galleryUrls.isNotEmpty)
                      LandmarkGallery(
                        imageUrls: galleryUrls,
                        resolveUrl: _resolvePhotoUrl,
                        height: heroHeight,
                      )
                    else
                      _imageFallback(),
                    Container(
                      decoration: const BoxDecoration(
                        gradient: AppColors.imageFade,
                      ),
                    ),
                  ],
                ),
              ),
              SafeArea(
                child: Directionality(
                  textDirection:
                      _isArabic ? TextDirection.rtl : TextDirection.ltr,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                       child: Row(
  children: [
    IconButton(
      onPressed: () => safeBack(
        context,
        fallbackRoute: '/planner',
      ),
      icon: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(
            alpha: 0.3,
          ),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.arrow_back_rounded,
          color: Colors.white,
        ),
      ),
    ),

    const Spacer(),

    Material(
      color: Colors.black.withValues(
        alpha: 0.35,
      ),
      shape: const CircleBorder(),
      child: _loadingFavorite
          ? const SizedBox(
              width: 48,
              height: 48,
              child: Padding(
                padding: EdgeInsets.all(14),
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
            )
          : IconButton(
              tooltip: _isFavorite
                  ? _t(
                      'Remove from favorites',
                      'إزالة من المفضلة',
                    )
                  : _t(
                      'Add to favorites',
                      'إضافة إلى المفضلة',
                    ),
              onPressed: _savingFavorite
                  ? null
                  : _toggleFavoriteLandmark,
              icon: AnimatedSwitcher(
                duration: const Duration(
                  milliseconds: 220,
                ),
                transitionBuilder: (
                  child,
                  animation,
                ) {
                  return ScaleTransition(
                    scale: animation,
                    child: child,
                  );
                },
                child: Icon(
                  _isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  key: ValueKey(_isFavorite),
                  color: _isFavorite
                      ? Colors.redAccent
                      : Colors.white,
                  size: 26,
                ),
              ),
            ),
    ),
  ],
),
   ),                     
                      SizedBox(height: heroHeight * 0.42),
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(32),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: palette.shadowColor,
                                blurRadius: 24,
                                offset: const Offset(0, -4),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              const SizedBox(height: 10),
                              Container(
                                width: 40,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: palette.border,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              Expanded(
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.fromLTRB(
                                      24, 20, 24, 32),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                if (label.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: palette.primaryLight,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      label,
                                      style: TextStyle(
                                        color: palette.primaryDark,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 16),
                                RoleStopBadge(
                                  label: roleExp.stopBadge(_isArabic),
                                  accent: roleExp.accentColor,
                                ),
                                Text(
                                  title,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w900,
                                      ),
                                ),
                                const SizedBox(height: 16),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    onPressed: () => _openTimeTravel(
                                      slug: slug,
                                      title: title,
                                      label: label,
                                      description: description,
                                      currentImageUrl:
                                          currentTimeTravelImageUrl,
                                    ),
                                    icon: const Icon(
                                      Icons.history_edu_rounded,
                                    ),
                                    label: Text(
                                      _t(
                                        'Time Travel Mode',
                                        'وضع السفر عبر الزمن',
                                      ),
                                    ),
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                        horizontal: 18,
                                      ),
                                      backgroundColor:
                                          const Color(0xFF7C3AED),
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(16),
                                      ),
                                    ),
                                  ),
                                ),
                                if (_userRole.toLowerCase() == 'student') ...[
                                  const SizedBox(height: 14),
                                  SizedBox(
                                    width: double.infinity,
                                    child: FilledButton.icon(
                                      onPressed: () async {
                                        await showLandmarkQuizSheet(
                                          context,
                                          landmarkSlug: slug,
                                          landmarkTitle: title,
                                          accent: roleExp.accentColor,
                                        );

                                        studentLearningRefreshNotifier.value++;
                                      },
                                      icon: const Icon(Icons.quiz_rounded),
                                      label: Text(
                                        _t('Quick Quiz', 'اختبار سريع'),
                                      ),
                                      style: FilledButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 16,
                                          horizontal: 18,
                                        ),
                                        backgroundColor: roleExp.accentColor,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 14),
                                if (audioUrl.isNotEmpty) ...[
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton.icon(
                                      onPressed: () => _toggleAudio(audioUrl),
                                      icon: Icon(
                                        _isAudioPlaying &&
                                                _currentAudioUrl == audioUrl
                                            ? Icons.pause_rounded
                                            : Icons.headphones_rounded,
                                      ),
                                      label: Text(
                                        _isAudioPlaying &&
                                                _currentAudioUrl == audioUrl
                                            ? _t(
                                                'Pause audio guide',
                                                'إيقاف الدليل الصوتي مؤقتاً',
                                              )
                                            : _audioStarted &&
                                                    _currentAudioUrl == audioUrl
                                                ? _t(
                                                    'Continue audio guide',
                                                    'متابعة الدليل الصوتي',
                                                  )
                                                : _t(
                                                    'Play audio guide',
                                                    'تشغيل الدليل الصوتي',
                                                  ),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 15,
                                          horizontal: 18,
                                        ),
                                        backgroundColor: palette.primary,
                                        foregroundColor: palette.onPrimary,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                ] else
                                  const SizedBox(height: 24),
                                if (galleryUrls.isNotEmpty) ...[
                                  _buildLandmarkPhotosSection(galleryUrls),
                                  const SizedBox(height: 28),
                                ],
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildInfoCard(
                                        Icons.hourglass_empty_rounded,
                                        _t('Duration', 'المدة'),
                                        duration,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _buildInfoCard(
                                        Icons.directions_walk_rounded,
                                        _t('Effort', 'الجهد'),
                                        crowd,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _buildInfoCard(
                                        Icons.star_rounded,
                                        _t('Rating', 'التقييم'),
                                        avgRating != null
                                            ? '$avgRating ($reviewCount)'
                                            : reviewCount > 0
                                                ? reviewCount.toString()
                                                : _t('N/A', 'غ/م'),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 28),
                                Text(
                                  _t('About this Landmark', 'عن هذا المعلم'),
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  description.isNotEmpty
                                      ? description
                                      : _t(
                                          'No description available yet.',
                                          'لا يوجد وصف متاح بعد.',
                                        ),
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 14,
                                    height: 1.6,
                                  ),
                                ),
                                if (slug.isNotEmpty) ...[
                                  const SizedBox(height: 28),
                                  Text(
                                    _t('Landmark QR', 'رمز QR للمعلم'),
                                    style: Theme.of(context).textTheme.titleLarge,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _t(
                                      'Scan at the site to open this landmark instantly.',
                                      'امسح الرمز في الموقع لفتح تفاصيل المعلم فوراً.',
                                    ),
                                    style: TextStyle(
                                      color: palette.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Center(
                                    child: Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(20),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: 0.2),
                                            blurRadius: 18,
                                            offset: const Offset(0, 8),
                                          ),
                                        ],
                                      ),
                                      child: QrImageView(
                                        data: LandmarkQr.encode(slug),
                                        version: QrVersions.auto,
                                        size: 168,
                                        eyeStyle: QrEyeStyle(
                                          eyeShape: QrEyeShape.square,
                                          color: palette.textPrimary,
                                        ),
                                        dataModuleStyle: QrDataModuleStyle(
                                          dataModuleShape: QrDataModuleShape.square,
                                          color: palette.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Center(
                                    child: Text(
                                      slug,
                                      style: TextStyle(
                                        color: palette.textMuted,
                                        fontSize: 12,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ),
                                ],
                                if (activities.isNotEmpty) ...[
                                  const SizedBox(height: 28),
                                  Text(
                                    _t('Activities', 'الأنشطة'),
                                    style: Theme.of(context).textTheme.titleLarge,
                                  ),
                                  const SizedBox(height: 12),
                                  ...activities.map((activity) {
                                    final actTitle = _isArabic &&
                                            (activity['titleAr'] ?? '')
                                                .toString()
                                                .isNotEmpty
                                        ? activity['titleAr'].toString()
                                        : activity['title']?.toString() ?? '';
                                    final actDuration =
                                        '${activity['durationMinutes'] ?? ''} ${_t('min', 'د')}'
                                            .trim();
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 10),
                                      child: Row(
                                        children: [
                                          Icon(Icons.check_circle_outline,
                                              color: palette.primary,
                                              size: 18),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              actTitle,
                                              style: TextStyle(
                                                color: palette.textPrimary,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            actDuration,
                                            style: TextStyle(
                                              color: palette.textMuted,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                ],
                                const SizedBox(height: 28),
                                Text(
                                  _t('Reviews', 'التقييمات'),
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 12),
                                if (reviews.isEmpty)
                                  Text(
                                    _t('No reviews yet. Be the first!',
                                        'لا توجد تقييمات بعد. كن الأول!'),
                                    style: TextStyle(
                                      color: palette.textMuted,
                                      fontSize: 13,
                                    ),
                                  )
                                else
                                  ...reviews.map((review) => _reviewTile(review)),
                                const SizedBox(height: 20),
                                Text(
                                  _t('Write a review', 'اكتب تقييماً'),
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: List.generate(5, (index) {
                                    final star = index + 1;
                                    return IconButton(
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      onPressed: () =>
                                          setState(() => _reviewRating = star),
                                      icon: Icon(
                                        star <= _reviewRating
                                            ? Icons.star_rounded
                                            : Icons.star_outline_rounded,
                                        color: palette.primary,
                                      ),
                                    );
                                  }),
                                ),
                                const SizedBox(height: 8),
                                TextField(
                                  controller: _reviewController,
                                  maxLines: 3,
                                  decoration: InputDecoration(
                                    hintText: _t(
                                        'Share your experience…',
                                        'شارك تجربتك…'),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: _reviewPhotos.length >= 3
                                          ? null
                                          : _pickReviewPhotos,
                                      icon: const Icon(Icons.add_photo_alternate_outlined,
                                          size: 18),
                                      label: Text(_t('Add photos', 'إضافة صور')),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      '${_reviewPhotos.length}/3',
                                      style: TextStyle(
                                        color: palette.textMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                                if (_reviewPhotos.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  SizedBox(
                                    height: 84,
                                    child: ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      itemCount: _reviewPhotos.length,
                                      separatorBuilder: (_, __) =>
                                          const SizedBox(width: 8),
                                      itemBuilder: (context, index) {
                                        final photo = _reviewPhotos[index];
                                        return Stack(
                                          children: [
                                            ClipRRect(
                                              borderRadius: BorderRadius.circular(12),
                                              child: LocalImagePreview.picked(
                                                photo,
                                                width: 84,
                                                height: 84,
                                              ),
                                            ),
                                            Positioned(
                                              top: 4,
                                              right: 4,
                                              child: GestureDetector(
                                                onTap: () => setState(
                                                  () => _reviewPhotos
                                                      .removeAt(index),
                                                ),
                                                child: Container(
                                                  padding: const EdgeInsets.all(2),
                                                  decoration: const BoxDecoration(
                                                    color: Colors.black54,
                                                    shape: BoxShape.circle,
                                                  ),
                                                  child: const Icon(
                                                    Icons.close_rounded,
                                                    size: 14,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton(
                                    onPressed:
                                        _submittingReview ? null : _submitReview,
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 14),
                                      backgroundColor: palette.primary,
                                      foregroundColor: palette.onPrimary,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: _submittingReview
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : Text(_t('Submit review', 'إرسال التقييم')),
                                  ),
                                ),
                                const SizedBox(height: 24),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    onPressed: () => context.push('/planner'),
                                    icon: const Icon(Icons.map_rounded),
                                    label: Text(
                                        _t('View on Map', 'عرض على الخريطة')),
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 16),
                                      backgroundColor: palette.primary,
                                      foregroundColor: palette.onPrimary,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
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
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLandmarkPhotosSection(List<String> urls) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.photo_library_rounded, color: palette.primary, size: 20),
            const SizedBox(width: 8),
            Text(
              _t('Landmark photos', 'صور المعلم'),
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Text(
              '${urls.length} ${_t('photos', 'صور')}',
              style: TextStyle(
                color: palette.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LandmarkGallery(
            imageUrls: urls,
            resolveUrl: _resolvePhotoUrl,
            height: 220,
          ),
        ),
        if (urls.length > 1) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: urls.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final url = _resolvePhotoUrl(urls[index]);
                return ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 76,
                    height: 76,
                    child: CachedNetworkImage(
                      imageUrl: url,
                      fit: BoxFit.cover,
                      httpHeaders: LandmarkGallery.wikiHeaders,
                      placeholder: (_, __) => Container(color: palette.surfaceMuted),
                      errorWidget: (_, __, ___) => Container(
                        color: palette.surfaceMuted,
                        child: Icon(Icons.broken_image_outlined, color: palette.textMuted),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 6),
        Text(
          _t('Swipe the gallery or tap a photo to view full size.',
              'مرّر المعرض أو اضغط على صورة لعرضها بالحجم الكامل.'),
          style: TextStyle(
            color: palette.textMuted,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _imageFallback() {
    final palette = context.palette;
    return Container(
      color: palette.surfaceMuted,
      child: Center(
        child: Icon(Icons.landscape_rounded, color: palette.textMuted, size: 64),
      ),
    );
  }

  Widget _reviewTile(Map<String, dynamic> review) {
    final palette = context.palette;
    final rating = (review['rating'] as num?)?.toInt() ?? 0;
    final comment = review['comment']?.toString() ?? '';
    final author = review['authorName']?.toString() ?? _t('Visitor', 'زائر');
    final createdAt = review['createdAt']?.toString().split('T').first ?? '';
    final photoUrls = (review['photoUrls'] as List? ?? const [])
        .map((e) => e.toString())
        .where((u) => u.isNotEmpty)
        .toList();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: AppSurface.card(context,radius: 14, shadow: false),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  author,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Row(
                children: List.generate(
                  5,
                  (i) => Icon(
                    i < rating ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: palette.primary,
                    size: 16,
                  ),
                ),
              ),
            ],
          ),
          if (comment.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              comment,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
          if (photoUrls.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 88,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: photoUrls.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final url = _resolvePhotoUrl(photoUrls[index]);
                  return GestureDetector(
                    onTap: () => showDialog(
                      context: context,
                      builder: (_) => Dialog(
                        backgroundColor: Colors.black,
                        insetPadding: const EdgeInsets.all(20),
                        child: InteractiveViewer(
                          child: CachedNetworkImage(imageUrl: url, fit: BoxFit.contain),
                        ),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: CachedNetworkImage(
                        imageUrl: url,
                        width: 88,
                        height: 88,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => Container(
                          color: Colors.white.withValues(alpha: 0.1),
                          child: const Center(
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                        errorWidget: (_, __, ___) => Container(
                          color: Colors.white.withValues(alpha: 0.1),
                          child: const Icon(Icons.broken_image_outlined, color: Colors.white54),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          if (createdAt.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              createdAt,
              style: TextStyle(
                color: palette.textMuted,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoCard(IconData icon, String title, String value) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: AppSurface.card(context,radius: 16, shadow: false),
      child: Column(
        children: [
          Icon(icon, color: palette.primary, size: 24),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              color: palette.textMuted,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _LandmarkDetailData {
  final Map<String, dynamic>? detail;
  final LandmarkView fallback;
  final List<Map<String, dynamic>> reviews;

  const _LandmarkDetailData({
    this.detail,
    required this.fallback,
    this.reviews = const [],
  });
}
