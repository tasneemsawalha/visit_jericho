import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_palette.dart';
import '../../data/favorite_service.dart';
import '../../shared/app_scaffold.dart';
import '../auth/auth_locale.dart';

class FavoriteProductsPage extends ConsumerStatefulWidget {
  const FavoriteProductsPage({
    super.key,
  });

  @override
  ConsumerState<FavoriteProductsPage> createState() =>
      _FavoriteProductsPageState();
}

class _FavoriteProductsPageState
    extends ConsumerState<FavoriteProductsPage> {
  final FavoriteService _favoriteService = FavoriteService();

  List<Map<String, dynamic>> _products = [];

  bool _loading = true;
  String? _error;
  String? _removingProductId;

  bool get _isArabic =>
      ref.watch(authLanguageProvider) == AuthLanguage.ar;

  String _t(String english, String arabic) {
    return _isArabic ? arabic : english;
  }

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  Future<String?> _getAccessToken() async {
    final preferences =
        await SharedPreferences.getInstance();

    final token =
        preferences.getString('access_token');

    if (token == null || token.trim().isEmpty) {
      return null;
    }

    return token.trim();
  }

  Future<void> _loadFavorites() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    final token = await _getAccessToken();

    if (!mounted) return;

    if (token == null) {
      setState(() {
        _loading = false;
        _error = _t(
          'Please sign in to view your favorite products.',
          'سجل الدخول لعرض المنتجات المفضلة.',
        );
      });

      return;
    }

    try {
      final response =
          await _favoriteService.getFavoriteProducts(
        token,
      );

      if (!mounted) return;

      if (response.statusCode == 200 &&
          response.data is Map) {
        final data = Map<String, dynamic>.from(
          response.data as Map,
        );

        final products =
            (data['products'] as List? ?? const [])
                .whereType<Map>()
                .map(
                  (product) =>
                      Map<String, dynamic>.from(
                    product,
                  ),
                )
                .toList();

        setState(() {
          _products = products;
          _loading = false;
        });

        return;
      }

      String errorMessage = _t(
        'Could not load favorite products.',
        'تعذر تحميل المنتجات المفضلة.',
      );

      if (response.data is Map) {
        final data = Map<String, dynamic>.from(
          response.data as Map,
        );

        final backendError =
            (data['error'] ?? '').toString();

        if (backendError.isNotEmpty) {
          errorMessage = backendError;
        }
      }

      setState(() {
        _loading = false;
        _error = errorMessage;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = _t(
          'Could not connect to the server.',
          'تعذر الاتصال بالخادم.',
        );
      });
    }
  }

  Future<void> _removeFavorite(
    Map<String, dynamic> product,
  ) async {
    final productId =
        (product['id'] ?? '').toString();

    if (productId.isEmpty ||
        _removingProductId != null) {
      return;
    }

    final token = await _getAccessToken();

    if (token == null) {
      _showMessage(
        _t(
          'Please sign in again.',
          'يرجى تسجيل الدخول مرة أخرى.',
        ),
      );

      return;
    }

    setState(() {
      _removingProductId = productId;
    });

    try {
      final response =
          await _favoriteService.removeFavoriteProduct(
        token,
        productId,
      );

      if (!mounted) return;

      final succeeded =
          response.statusCode != null &&
              response.statusCode! >= 200 &&
              response.statusCode! < 300;

      if (succeeded) {
        setState(() {
          _products.removeWhere(
            (item) =>
                (item['id'] ?? '').toString() ==
                productId,
          );
        });

        _showMessage(
          _t(
            'Removed from favorites.',
            'تمت إزالة المنتج من المفضلة.',
          ),
        );
      } else {
        _showMessage(
          _t(
            'Could not remove the product.',
            'تعذر إزالة المنتج من المفضلة.',
          ),
        );
      }
    } catch (_) {
      _showMessage(
        _t(
          'Could not connect to the server.',
          'تعذر الاتصال بالخادم.',
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _removingProductId = null;
        });
      }
    }
  }

  Future<void> _openProduct(
    Map<String, dynamic> product,
  ) async {
    final shopData = product['shop'];

    final shop = shopData is Map
        ? Map<String, dynamic>.from(shopData)
        : <String, dynamic>{
            'id': product['shopId'],
          };

    await context.push(
      '/vendor-product',
      extra: {
        'product': product,
        'shop': shop,
      },
    );

    if (!mounted) return;

    // يعيد التحميل لو المستخدم حذف المنتج من
    // المفضلة داخل صفحة التفاصيل.
    await _loadFavorites();
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: Text(
          _t(
            'Favorite Products',
            'المنتجات المفضلة',
          ),
        ),
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            onPressed: _loading
                ? null
                : _loadFavorites,
            tooltip: _t(
              'Refresh',
              'تحديث',
            ),
            icon: const Icon(
              Icons.refresh_rounded,
            ),
          ),
        ],
      ),
      body: _buildBody(
        context,
        palette,
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    dynamic palette,
  ) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 64,
                color: palette.textMuted,
              ),
              const SizedBox(height: 14),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loadFavorites,
                icon: const Icon(
                  Icons.refresh_rounded,
                ),
                label: Text(
                  _t(
                    'Try again',
                    'حاول مرة أخرى',
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_products.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.favorite_border_rounded,
                size: 76,
                color: palette.textMuted,
              ),
              const SizedBox(height: 14),
              Text(
                _t(
                  'No favorite products yet',
                  'لا توجد منتجات مفضلة بعد',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                _t(
                  'Open a local shop and tap the heart on a product to save it here.',
                  'افتح أي محل محلي واضغط على القلب لحفظ المنتج هنا.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.textSecondary,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadFavorites,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          20,
          12,
          20,
          28,
        ),
        itemCount: _products.length,
        separatorBuilder: (context, index) =>
            const SizedBox(height: 12),
        itemBuilder: (context, index) {
          return _productCard(
            context,
            palette,
            _products[index],
          );
        },
      ),
    );
  }

  Widget _productCard(
    BuildContext context,
    dynamic palette,
    Map<String, dynamic> product,
  ) {
    final productId =
        (product['id'] ?? '').toString();

    final nameEn =
        (product['nameEn'] ?? '').toString();

    final nameAr =
        (product['nameAr'] ?? '').toString();

    final name =
        _isArabic && nameAr.isNotEmpty
            ? nameAr
            : nameEn;

    final imageUrl =
        (product['imageUrl'] ?? '').toString();

    final price =
        (product['price'] ?? 0).toString();

    final currency =
        (product['currency'] ?? 'ILS').toString();

    final shopData = product['shop'];

    final shop = shopData is Map
        ? Map<String, dynamic>.from(shopData)
        : <String, dynamic>{};

    final shopNameEn =
        (shop['nameEn'] ?? '').toString();

    final shopNameAr =
        (shop['nameAr'] ?? '').toString();

    final shopName =
        _isArabic && shopNameAr.isNotEmpty
            ? shopNameAr
            : shopNameEn;

    final removing =
        _removingProductId == productId;

    const accent = Color(0xFF0D9488);

    return InkWell(
      onTap: removing
          ? null
          : () => _openProduct(product),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: AppSurface.card(
          context,
          radius: 18,
        ),
        child: Row(
          crossAxisAlignment:
              CrossAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: imageUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: imageUrl,
                      width: 76,
                      height: 76,
                      fit: BoxFit.cover,
                      placeholder: (
                        context,
                        url,
                      ) {
                        return _imagePlaceholder(
                          palette,
                        );
                      },
                      errorWidget: (
                        context,
                        url,
                        error,
                      ) {
                        return _imagePlaceholder(
                          palette,
                        );
                      },
                    )
                  : _imagePlaceholder(
                      palette,
                    ),
            ),

            const SizedBox(width: 13),

            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    name.isNotEmpty
                        ? name
                        : _t(
                            'Product',
                            'منتج',
                          ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  if (shopName.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(
                          Icons.storefront_rounded,
                          size: 15,
                          color: palette.textMuted,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            shopName,
                            maxLines: 1,
                            overflow:
                                TextOverflow.ellipsis,
                            style: TextStyle(
                              color:
                                  palette.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 8),

                  Text(
                    '$price $currency',
                    style: const TextStyle(
                      color: accent,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 6),

            removing
                ? const SizedBox(
                    width: 40,
                    height: 40,
                    child: Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child:
                            CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      ),
                    ),
                  )
                : IconButton(
                    onPressed: () =>
                        _removeFavorite(product),
                    tooltip: _t(
                      'Remove from favorites',
                      'إزالة من المفضلة',
                    ),
                    icon: const Icon(
                      Icons.favorite_rounded,
                      color: Colors.red,
                    ),
                  ),
          ],
        ),
      ),
    );
  }

  Widget _imagePlaceholder(
    dynamic palette,
  ) {
    return Container(
      width: 76,
      height: 76,
      color: palette.surfaceMuted,
      alignment: Alignment.center,
      child: Icon(
        Icons.inventory_2_outlined,
        color: palette.textMuted,
        size: 32,
      ),
    );
  }
}