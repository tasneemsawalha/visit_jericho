import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_palette.dart';
import '../../data/favorite_service.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/navigation_helpers.dart';
import '../auth/auth_locale.dart';

class FavoriteLandmarksPage
    extends ConsumerStatefulWidget {
  const FavoriteLandmarksPage({super.key});

  @override
  ConsumerState<FavoriteLandmarksPage> createState() =>
      _FavoriteLandmarksPageState();
}

class _FavoriteLandmarksPageState
    extends ConsumerState<FavoriteLandmarksPage> {
  final FavoriteService _favoriteService =
      FavoriteService();

  late Future<List<Map<String, dynamic>>>
      _favoritesFuture;

  final Set<String> _removingIds = {};

  bool get _isArabic =>
      ref.watch(authLanguageProvider) ==
      AuthLanguage.ar;

  String _t(String en, String ar) =>
      _isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _favoritesFuture = _loadFavorites();
  }

  Future<List<Map<String, dynamic>>>
      _loadFavorites() async {
    final prefs =
        await SharedPreferences.getInstance();

    final token =
        prefs.getString('access_token');

    if (token == null || token.isEmpty) {
      throw Exception('SIGN_IN_REQUIRED');
    }

    final response =
        await _favoriteService.getFavoriteLandmarks(
      token,
    );

    if (response.statusCode != 200 ||
        response.data is! Map) {
      final error = response.data is Map
          ? response.data['error']?.toString()
          : null;

      throw Exception(
        error ?? 'Could not load favorites.',
      );
    }

    final data = Map<String, dynamic>.from(
      response.data as Map,
    );

    return (data['landmarks'] as List? ?? [])
        .whereType<Map>()
        .map(
          (item) =>
              Map<String, dynamic>.from(item),
        )
        .toList();
  }

  Future<void> _refreshFavorites() async {
    final nextFuture = _loadFavorites();

    setState(() {
      _favoritesFuture = nextFuture;
    });

    await nextFuture;
  }

  Future<void> _removeFavorite(
    Map<String, dynamic> landmark,
  ) async {
    final landmarkId =
        landmark['id']?.toString() ?? '';

    if (landmarkId.isEmpty ||
        _removingIds.contains(landmarkId)) {
      return;
    }

    final prefs =
        await SharedPreferences.getInstance();

    final token =
        prefs.getString('access_token');

    if (token == null || token.isEmpty) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t(
              'Sign in to manage favorites.',
              'سجّل الدخول لإدارة المفضلة.',
            ),
          ),
        ),
      );

      return;
    }

    setState(() {
      _removingIds.add(landmarkId);
    });

    try {
      final response = await _favoriteService
          .removeFavoriteLandmark(
        token,
        landmarkId,
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _t(
                'Landmark removed from favorites.',
                'تمت إزالة المعلم من المفضلة.',
              ),
            ),
          ),
        );

        await _refreshFavorites();
        return;
      }

      final error = response.data is Map
          ? response.data['error']?.toString()
          : null;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error ??
                _t(
                  'Could not remove landmark.',
                  'تعذّرت إزالة المعلم.',
                ),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t(
              'Could not remove landmark.',
              'تعذّرت إزالة المعلم.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _removingIds.remove(landmarkId);
        });
      }
    }
  }

  String _resolveImageUrl(String? raw) {
    final value = raw?.trim() ?? '';

    if (value.isEmpty) return '';

    if (value.startsWith('http://') ||
        value.startsWith('https://')) {
      return value;
    }

    final base =
        dotenv.env['API_BASE_URL'] ??
        'http://localhost:3000';

    return '$base${value.startsWith('/') ? '' : '/'}$value';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return AppScaffold(
      showHeroGradient: false,
      body: SafeArea(
        child: Directionality(
          textDirection: _isArabic
              ? TextDirection.rtl
              : TextDirection.ltr,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  8,
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => safeBack(
                        context,
                        fallbackRoute: '/profile',
                      ),
                      icon: Icon(
                        Icons.arrow_back_rounded,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            _t(
                              'Favorite Landmarks',
                              'المعالم المفضلة',
                            ),
                            style: TextStyle(
                              color:
                                  palette.textPrimary,
                              fontSize: 22,
                              fontWeight:
                                  FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _t(
                              'Places you saved for later',
                              'الأماكن التي حفظتها لزيارتها لاحقًا',
                            ),
                            style: TextStyle(
                              color:
                                  palette.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _refreshFavorites,
                      icon: Icon(
                        Icons.refresh_rounded,
                        color: palette.primary,
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: FutureBuilder<
                    List<Map<String, dynamic>>>(
                  future: _favoritesFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState ==
                        ConnectionState.waiting) {
                      return Center(
                        child:
                            CircularProgressIndicator(
                          color: palette.primary,
                        ),
                      );
                    }

                    if (snapshot.hasError) {
                      final needsSignIn = snapshot.error
                          .toString()
                          .contains(
                            'SIGN_IN_REQUIRED',
                          );

                      return Center(
                        child: Padding(
                          padding:
                              const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize:
                                MainAxisSize.min,
                            children: [
                              Icon(
                                needsSignIn
                                    ? Icons
                                        .lock_outline_rounded
                                    : Icons
                                        .error_outline_rounded,
                                size: 54,
                                color:
                                    palette.textMuted,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                needsSignIn
                                    ? _t(
                                        'Sign in to view your favorites.',
                                        'سجّل الدخول لعرض مفضلاتك.',
                                      )
                                    : _t(
                                        'Could not load favorite landmarks.',
                                        'تعذّر تحميل المعالم المفضلة.',
                                      ),
                                textAlign:
                                    TextAlign.center,
                                style: TextStyle(
                                  color: palette
                                      .textSecondary,
                                ),
                              ),
                              const SizedBox(height: 14),
                              FilledButton.icon(
                                onPressed:
                                    _refreshFavorites,
                                icon: const Icon(
                                  Icons
                                      .refresh_rounded,
                                ),
                                label: Text(
                                  _t(
                                    'Try again',
                                    'إعادة المحاولة',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final favorites =
                        snapshot.data ?? [];

                    if (favorites.isEmpty) {
                      return RefreshIndicator(
                        onRefresh: _refreshFavorites,
                        child: ListView(
                          physics:
                              const AlwaysScrollableScrollPhysics(),
                          padding:
                              const EdgeInsets.all(24),
                          children: [
                            const SizedBox(height: 90),
                            Icon(
                              Icons
                                  .favorite_border_rounded,
                              size: 72,
                              color: palette.textMuted,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _t(
                                'No favorite landmarks yet',
                                'لا توجد معالم مفضلة بعد',
                              ),
                              textAlign:
                                  TextAlign.center,
                              style: TextStyle(
                                color:
                                    palette.textPrimary,
                                fontSize: 19,
                                fontWeight:
                                    FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _t(
                                'Open a landmark and tap the heart to save it here.',
                                'افتح أي معلم واضغط على القلب ليظهر هنا.',
                              ),
                              textAlign:
                                  TextAlign.center,
                              style: TextStyle(
                                color: palette
                                    .textSecondary,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Center(
                              child: FilledButton.icon(
                                onPressed: () {
                                  context.push(
                                    '/planner',
                                  );
                                },
                                icon: const Icon(
                                  Icons.map_rounded,
                                ),
                                label: Text(
                                  _t(
                                    'Explore landmarks',
                                    'استكشف المعالم',
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return RefreshIndicator(
                      onRefresh: _refreshFavorites,
                      child: ListView.separated(
                        physics:
                            const AlwaysScrollableScrollPhysics(),
                        padding:
                            const EdgeInsets.fromLTRB(
                          18,
                          12,
                          18,
                          28,
                        ),
                        itemCount: favorites.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: 12),
                        itemBuilder: (
                          context,
                          index,
                        ) {
                          return _favoriteCard(
                            favorites[index],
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
      ),
    );
  }

  Widget _favoriteCard(
    Map<String, dynamic> landmark,
  ) {
    final palette = context.palette;

    final id =
        landmark['id']?.toString() ?? '';

    final slug =
        landmark['slug']?.toString() ?? '';

    final titleEn =
        landmark['title']?.toString() ?? '';

    final titleAr =
        landmark['titleAr']?.toString() ?? '';

    final title =
        _isArabic && titleAr.isNotEmpty
        ? titleAr
        : titleEn;

    final labelEn =
        landmark['label']?.toString() ?? '';

    final labelAr =
        landmark['labelAr']?.toString() ?? '';

    final label =
        _isArabic && labelAr.isNotEmpty
        ? labelAr
        : labelEn;

    final imageUrl = _resolveImageUrl(
      landmark['imageUrl']?.toString(),
    );

    final duration =
        (landmark['typicalDurationMinutes']
                    as num?)
                ?.toInt() ??
            30;

    final favoritedAt =
        landmark['favoritedAt']
                ?.toString()
                .split('T')
                .first ??
            '';

    final removing =
        _removingIds.contains(id);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: slug.isEmpty
            ? null
            : () {
                context.push(
                  '/landmark/slug/$slug',
                );
              },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: AppSurface.card(
            context,
            radius: 20,
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius:
                    BorderRadius.circular(16),
                child: SizedBox(
                  width: 100,
                  height: 100,
                  child: imageUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: imageUrl,
                          fit: BoxFit.cover,
                          placeholder: (_, __) =>
                              Container(
                            color: palette
                                .surfaceMuted,
                          ),
                          errorWidget:
                              (_, __, ___) =>
                                  _imageFallback(),
                        )
                      : _imageFallback(),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    if (label.isNotEmpty)
                      Container(
                        padding:
                            const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.primaryLight,
                          borderRadius:
                              BorderRadius.circular(
                            999,
                          ),
                        ),
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow:
                              TextOverflow.ellipsis,
                          style: TextStyle(
                            color:
                                palette.primaryDark,
                            fontSize: 10,
                            fontWeight:
                                FontWeight.w700,
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      title.isEmpty
                          ? _t(
                              'Landmark',
                              'معلم سياحي',
                            )
                          : title,
                      maxLines: 2,
                      overflow:
                          TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 16,
                        fontWeight:
                            FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons
                              .schedule_rounded,
                          size: 15,
                          color:
                              palette.textMuted,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '$duration ${_t('min', 'دقيقة')}',
                          style: TextStyle(
                            color: palette
                                .textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    if (favoritedAt.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        '${_t('Saved', 'تم الحفظ')} $favoritedAt',
                        style: TextStyle(
                          color: palette.textMuted,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              removing
                  ? SizedBox(
                      width: 42,
                      height: 42,
                      child: Padding(
                        padding:
                            const EdgeInsets.all(
                          10,
                        ),
                        child:
                            CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.primary,
                        ),
                      ),
                    )
                  : IconButton(
                      tooltip: _t(
                        'Remove from favorites',
                        'إزالة من المفضلة',
                      ),
                      onPressed: () {
                        _removeFavorite(
                          landmark,
                        );
                      },
                      icon: const Icon(
                        Icons.favorite_rounded,
                        color: Colors.redAccent,
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _imageFallback() {
    final palette = context.palette;

    return Container(
      color: palette.surfaceMuted,
      alignment: Alignment.center,
      child: Icon(
        Icons.landscape_rounded,
        color: palette.textMuted,
        size: 38,
      ),
    );
  }
}