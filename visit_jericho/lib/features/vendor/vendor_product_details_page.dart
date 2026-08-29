import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/app_scaffold.dart';
import '../../core/app_palette.dart';
import '../../data/favorite_service.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/vendor_constants.dart';
import '../auth/auth_locale.dart';
import 'package:go_router/go_router.dart';
import '../../shared/cart_provider.dart';

import '../../data/order_service.dart';
class VendorProductDetailsPage extends ConsumerStatefulWidget {
  final Map<String, dynamic> product;
  final Map<String, dynamic> shop;

  const VendorProductDetailsPage({
    super.key,
    required this.product,
    required this.shop,
  });

  @override
  ConsumerState<VendorProductDetailsPage> createState() =>
      _VendorProductDetailsPageState();
}

class _VendorProductDetailsPageState
    extends ConsumerState<VendorProductDetailsPage> {
  final FavoriteService _favoriteService = FavoriteService();

  final OrderService _orderService =
    OrderService();

List<Map<String, dynamic>>
    _productReviews = [];

Map<String, dynamic>
    _productReviewSummary = {};

bool _loadingProductReviews = true;

String? _productReviewsError;

  bool _isFavorite = false;
  bool _loadingFavorite = true;
  
bool _savingFavorite = false;

int _quantity = 1;
  String get _productId {
    return _readString(
      widget.product,
      ['id'],
    );
  }

  @override
void initState() {
  super.initState();

  _loadFavoriteState();
  _loadProductReviews();
}

  String _message(String english, String arabic) {
    final isArabic =
        ref.read(authLanguageProvider) == AuthLanguage.ar;

    return isArabic ? arabic : english;
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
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

  Future<void> _loadFavoriteState() async {
    final productId = _productId;

    if (productId.isEmpty) {
      if (!mounted) return;

      setState(() {
        _loadingFavorite = false;
      });

      return;
    }

    final token = await _getAccessToken();

    if (token == null) {
      if (!mounted) return;

      setState(() {
        _isFavorite = false;
        _loadingFavorite = false;
      });

      return;
    }

    try {
      final response =
          await _favoriteService.checkFavoriteProduct(
        token,
        productId,
      );

      if (!mounted) return;

      bool isFavorite = false;

      if (response.statusCode == 200 &&
          response.data is Map) {
        final data = Map<String, dynamic>.from(
          response.data as Map,
        );

        isFavorite = data['isFavorite'] == true;
      }

      setState(() {
        _isFavorite = isFavorite;
        _loadingFavorite = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loadingFavorite = false;
      });
    }
  }

  Future<void> _loadProductReviews() async {
  final productId =
      _productId;

  if (productId.isEmpty) {
    if (!mounted) return;

    setState(() {
      _loadingProductReviews =
          false;

      _productReviewsError =
          _message(
        'Product information is unavailable.',
        'بيانات المنتج غير متوفرة.',
      );
    });

    return;
  }

  if (mounted) {
    setState(() {
      _loadingProductReviews =
          true;

      _productReviewsError =
          null;
    });
  }

  try {
    final response =
        await _orderService
            .getPublicProductReviews(
      productId,
      limit: 50,
    );

    if (!mounted) return;

    if (response.statusCode != 200 ||
        response.data is! Map) {
      final message =
          response.data is Map
              ? (response.data
                          as Map)['error']
                      ?.toString()
              : null;

      setState(() {
        _loadingProductReviews =
            false;

        _productReviewsError =
            message ??
                _message(
                  'Could not load product reviews.',
                  'تعذر تحميل تقييمات المنتج.',
                );
      });

      return;
    }

    final data =
        Map<String, dynamic>.from(
      response.data as Map,
    );

    final rawSummary =
        data['summary'];

    final summary =
        rawSummary is Map
            ? Map<String, dynamic>.from(
                rawSummary,
              )
            : <String, dynamic>{};

    final rawReviews =
        data['reviews'];

    final reviews =
        rawReviews is List
            ? rawReviews
                .whereType<Map>()
                .map(
                  (review) =>
                      Map<String, dynamic>.from(
                    review,
                  ),
                )
                .toList()
            : <Map<String, dynamic>>[];

    setState(() {
      _productReviewSummary =
          summary;

      _productReviews =
          reviews;

      _loadingProductReviews =
          false;
    });
  } catch (_) {
    if (!mounted) return;

    setState(() {
      _loadingProductReviews =
          false;

      _productReviewsError =
          _message(
        'A network error occurred.',
        'حدث خطأ في الاتصال.',
      );
    });
  }
}

  Future<void> _toggleFavorite() async {
    if (_savingFavorite) return;

    final productId = _productId;

    if (productId.isEmpty) {
      _showMessage(
        _message(
          'Product information is unavailable.',
          'بيانات المنتج غير متوفرة.',
        ),
      );
      return;
    }

    final token = await _getAccessToken();

    if (token == null) {
      _showMessage(
        _message(
          'Sign in to save favorite products.',
          'سجل الدخول لإضافة المنتجات إلى المفضلة.',
        ),
      );
      return;
    }

    final wasFavorite = _isFavorite;

    setState(() {
      _savingFavorite = true;
    });

    try {
      final response = wasFavorite
          ? await _favoriteService
              .removeFavoriteProduct(
              token,
              productId,
            )
          : await _favoriteService
              .addFavoriteProduct(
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
          _isFavorite = !wasFavorite;
        });

        _showMessage(
          wasFavorite
              ? _message(
                  'Removed from favorites.',
                  'تمت إزالة المنتج من المفضلة.',
                )
              : _message(
                  'Added to favorites.',
                  'تمت إضافة المنتج إلى المفضلة.',
                ),
        );
      } else {
        String errorMessage = _message(
          'Could not update favorites.',
          'تعذر تحديث المفضلة.',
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

        _showMessage(errorMessage);
      }
    } catch (_) {
      _showMessage(
        _message(
          'Could not connect to the server.',
          'تعذر الاتصال بالخادم.',
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _savingFavorite = false;
        });
      }
    }
  }
Future<void> _addProductToCart() async {
  final product = Map<String, dynamic>.from(
    widget.product,
  );

  final shop = Map<String, dynamic>.from(
    widget.shop,
  );

  final result = ref
      .read(cartProvider.notifier)
      .addProduct(
        product: product,
        shop: shop,
        quantity: _quantity,
      );

  if (!mounted) return;

  switch (result) {
    case CartAddResult.added:
      _showMessage(
        _message(
          'Product added to cart.',
          'تمت إضافة المنتج إلى السلة.',
        ),
      );
      break;

    case CartAddResult.updated:
      _showMessage(
        _message(
          'Product quantity updated in the cart.',
          'تم تحديث كمية المنتج في السلة.',
        ),
      );
      break;

    case CartAddResult.differentShop:
      final replaceCart =
          await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            icon: const Icon(
              Icons.shopping_cart_checkout_rounded,
            ),
            title: Text(
              _message(
                'Start a new cart?',
                'بدء سلة جديدة؟',
              ),
            ),
            content: Text(
              _message(
                'Your cart contains products from another shop. Clear it and add this product instead?',
                'تحتوي السلة على منتجات من محل آخر. هل تريد مسحها وإضافة هذا المنتج بدلًا منها؟',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext)
                      .pop(false);
                },
                child: Text(
                  _message(
                    'Cancel',
                    'إلغاء',
                  ),
                ),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(dialogContext)
                      .pop(true);
                },
                child: Text(
                  _message(
                    'Clear and add',
                    'مسح وإضافة',
                  ),
                ),
              ),
            ],
          );
        },
      );

      if (!mounted || replaceCart != true) {
        return;
      }

      final replacementResult = ref
          .read(cartProvider.notifier)
          .clearAndAddProduct(
            product: product,
            shop: shop,
            quantity: _quantity,
          );

      if (!mounted) return;

      if (replacementResult ==
              CartAddResult.added ||
          replacementResult ==
              CartAddResult.updated) {
        _showMessage(
          _message(
            'Cart cleared and product added.',
            'تم مسح السلة وإضافة المنتج.',
          ),
        );
      } else {
        _showCartError(
          replacementResult,
        );
      }
      break;

    default:
      _showCartError(result);
  }
}

void _showCartError(
  CartAddResult result,
) {
  switch (result) {
    case CartAddResult.unavailable:
      _showMessage(
        _message(
          'This product is currently unavailable.',
          'هذا المنتج غير متوفر حاليًا.',
        ),
      );
      break;

    case CartAddResult.outOfStock:
      _showMessage(
        _message(
          'This product is out of stock.',
          'نفدت كمية هذا المنتج.',
        ),
      );
      break;

    case CartAddResult.maxReached:
      _showMessage(
        _message(
          'The maximum allowed quantity has been reached.',
          'تم الوصول إلى الحد الأقصى المسموح به.',
        ),
      );
      break;

    case CartAddResult.invalidProduct:
      _showMessage(
        _message(
          'Product information is incomplete.',
          'بيانات المنتج غير مكتملة.',
        ),
      );
      break;

    case CartAddResult.differentShop:
      _showMessage(
        _message(
          'The cart contains products from another shop.',
          'تحتوي السلة على منتجات من محل آخر.',
        ),
      );
      break;

    case CartAddResult.added:
    case CartAddResult.updated:
      break;
  }
}
  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
final cart = ref.watch(cartProvider);
    final isArabic =
        ref.watch(authLanguageProvider) ==
            AuthLanguage.ar;

    String t(String english, String arabic) {
      return isArabic ? arabic : english;
    }

    final product = widget.product;
    final shop = widget.shop;

    final productNameEn = _readString(
      product,
      ['nameEn', 'name_en'],
    );

    final productNameAr = _readString(
      product,
      ['nameAr', 'name_ar'],
    );

    final productDescriptionEn = _readString(
      product,
      ['descriptionEn', 'description_en'],
    );

    final productDescriptionAr = _readString(
      product,
      ['descriptionAr', 'description_ar'],
    );

    final shopNameEn = _readString(
      shop,
      ['nameEn', 'name_en'],
    );

    final shopNameAr = _readString(
      shop,
      ['nameAr', 'name_ar'],
    );

    final productName =
        isArabic && productNameAr.isNotEmpty
            ? productNameAr
            : productNameEn;

    final productDescription =
        isArabic &&
                productDescriptionAr.isNotEmpty
            ? productDescriptionAr
            : productDescriptionEn;

    final shopName =
        isArabic && shopNameAr.isNotEmpty
            ? shopNameAr
            : shopNameEn;

    final imageUrl = _readString(
      product,
      ['imageUrl', 'image_url'],
    );

    final currency = _readString(
      product,
      ['currency'],
      fallback: 'ILS',
    );

    final shopType = _readString(
      shop,
      ['shopType', 'shop_type'],
      fallback: 'other',
    );

    final price = _formatPrice(
      product['price'],
    );

   final isAvailable = _readBool(
  product,
  [
    'isAvailable',
    'is_available',
  ],
  fallback: true,
);


final acceptsOnlineOrders = _readBool(
  shop,
  [
    'acceptsOnlineOrders',
    'accepts_online_orders',
  ],
);

final supportsPickup = _readBool(
  shop,
  [
    'supportsPickup',
    'supports_pickup',
  ],
  fallback: true,
);

final supportsDelivery = _readBool(
  shop,
  [
    'supportsDelivery',
    'supports_delivery',
  ],
);

final stockQuantity = _readInt(
  product,
  [
    'stockQuantity',
    'stock_quantity',
  ],
);

final maxPerOrder = _readInt(
  product,
  [
    'maxPerOrder',
    'max_per_order',
  ],
  fallback: 10,
);

final maximumAllowedQuantity =
    stockQuantity < maxPerOrder
        ? stockQuantity
        : maxPerOrder;

final hasFulfillmentMethod =
    supportsPickup || supportsDelivery;

final canOrder =
    acceptsOnlineOrders &&
    hasFulfillmentMethod &&
    isAvailable &&
    stockQuantity > 0;

    final String availabilityLabel;
final Color availabilityColor;

if (!isAvailable) {
  availabilityLabel = t(
    'Unavailable',
    'غير متوفر',
  );

  availabilityColor = Colors.grey;
} else if (stockQuantity <= 0) {
  availabilityLabel = t(
    'Out of stock',
    'نفد من المخزون',
  );

  availabilityColor = Colors.orange;
} else if (!acceptsOnlineOrders) {
  availabilityLabel = t(
    'In stock',
    'متوفر في المحل',
  );

  availabilityColor = Colors.green;
} else {
  availabilityLabel = t(
    'Available to order',
    'متوفر للطلب',
  );

  availabilityColor = Colors.green;
}



    final String orderingMessage;

if (!acceptsOnlineOrders) {
  orderingMessage = t(
    'Online ordering is not enabled for this shop.',
    'الطلب أونلاين غير مفعّل لهذا المحل.',
  );
} else if (!hasFulfillmentMethod) {
  orderingMessage = t(
    'Pickup and delivery are currently unavailable.',
    'الاستلام والتوصيل غير متوفرين حاليًا.',
  );
} else if (!isAvailable) {
  orderingMessage = t(
    'This product is currently unavailable.',
    'هذا المنتج غير متوفر حاليًا.',
  );
} else if (stockQuantity <= 0) {
  orderingMessage = t(
    'This product is out of stock.',
    'نفدت كمية هذا المنتج.',
  );
} else {
  orderingMessage = '';
}


    final displayProductName =
        productName.isNotEmpty
            ? productName
            : t(
                'Product',
                'منتج',
              );

    final displayShopName =
        shopName.isNotEmpty
            ? shopName
            : t(
                'Local shop',
                'محل محلي',
              );

    const accent = Color(0xFF0D9488);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
  title: Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Text(
      t(
        'Product details',
        'تفاصيل المنتج',
      ),
    ),

    const SizedBox(width: 6),

    Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          onPressed: () {
            context.push('/cart');
          },
          tooltip: t(
            'Shopping cart',
            'سلة المشتريات',
          ),
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(
            minWidth: 40,
            minHeight: 40,
          ),
          icon: const Icon(
            Icons.shopping_cart_outlined,
          ),
        ),

        if (cart.totalQuantity > 0)
          PositionedDirectional(
            end: -2,
            top: -2,
            child: Container(
              constraints: const BoxConstraints(
                minWidth: 18,
                minHeight: 18,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 4,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.primary,
                shape: BoxShape.circle,
              ),
              child: Text(
                cart.totalQuantity > 99
                    ? '99+'
                    : cart.totalQuantity.toString(),
                style: TextStyle(
                  color: palette.onPrimary,
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
      ],
    ),
  ],
),
),
      body: product.isEmpty
          ? _emptyProductState(
              palette,
              isArabic,
            )
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  20,
                  8,
                  20,
                  30,
                ),
                children: [
                  Stack(
  children: [
    ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: imageUrl.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: imageUrl,
              width: double.infinity,
              height: 320,
              fit: BoxFit.cover,
              placeholder: (
                context,
                url,
              ) {
                return Container(
                  width: double.infinity,
                  height: 320,
                  color: palette.surfaceMuted,
                  alignment: Alignment.center,
                  child: const CircularProgressIndicator(),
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

    Positioned(
      top: 14,
      left: 14,
      child: Material(
        color: palette.background.withValues(
          alpha: 0.92,
        ),
        elevation: 4,
        shape: const CircleBorder(),
        child: _loadingFavorite
            ? const SizedBox(
                width: 52,
                height: 52,
                child: Center(
                  child: SizedBox(
                    width: 21,
                    height: 21,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  ),
                ),
              )
            : IconButton(
                tooltip: _isFavorite
                    ? t(
                        'Remove from favorites',
                        'إزالة من المفضلة',
                      )
                    : t(
                        'Add to favorites',
                        'إضافة إلى المفضلة',
                      ),
                onPressed: _savingFavorite
                    ? null
                    : _toggleFavorite,
                icon: _savingFavorite
                    ? const SizedBox(
                        width: 21,
                        height: 21,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : Icon(
                        _isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: _isFavorite
                            ? Colors.red
                            : palette.textPrimary,
                        size: 28,
                      ),
              ),
      ),
    ),
  ],
),



                  const SizedBox(height: 18),

                  Row(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          displayProductName,
                          style: TextStyle(
                            color:
                                palette.textPrimary,
                            fontSize: 26,
                            fontWeight:
                                FontWeight.w800,
                            height: 1.2,
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),

                      Container(
                        padding:
                            const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: isAvailable
                              ? accent.withValues(
                                  alpha: 0.12,
                                )
                              : Colors.red.withValues(
                                  alpha: 0.10,
                                ),
                          borderRadius:
                              BorderRadius.circular(
                            999,
                          ),
                        ),
                        child: Text(
                          isAvailable
                              ? t(
                                  'Available',
                                  'متوفر',
                                )
                              : t(
                                  'Unavailable',
                                  'غير متوفر',
                                ),
                          style: TextStyle(
                            color: isAvailable
                                ? accent
                                : Colors.red,
                            fontWeight:
                                FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  Container(
                    padding:
                        const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: AppSurface.card(
                      context,
                      radius: 18,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: accent.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius:
                                BorderRadius.circular(
                              13,
                            ),
                          ),
                          child: const Icon(
                            Icons.payments_rounded,
                            color: accent,
                            size: 24,
                          ),
                        ),

                        const SizedBox(width: 12),

                        Text(
                          t(
                            'Price',
                            'السعر',
                          ),
                          style: TextStyle(
                            color:
                                palette.textSecondary,
                            fontWeight:
                                FontWeight.w600,
                          ),
                        ),

                        const Spacer(),

                        Text(
                          '$price $currency',
                          style: const TextStyle(
                            color: accent,
                            fontSize: 20,
                            fontWeight:
                                FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (productDescription.isNotEmpty) ...[
                    const SizedBox(height: 22),

                    Text(
                      t(
                        'Description',
                        'الوصف',
                      ),
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 18,
                        fontWeight:
                            FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Container(
                      width: double.infinity,
                      padding:
                          const EdgeInsets.all(16),
                      decoration: AppSurface.card(
                        context,
                        radius: 18,
                      ),
                      child: Text(
                        productDescription,
                        style: TextStyle(
                          color:
                              palette.textSecondary,
                          fontSize: 15,
                          height: 1.55,
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 22),

                  Text(
                    t(
                      'Available from',
                      'متوفر لدى',
                    ),
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 18,
                      fontWeight:
                          FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Container(
                    padding:
                        const EdgeInsets.all(16),
                    decoration: AppSurface.card(
                      context,
                      radius: 18,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color:
                                vendorShopTypeColor(
                              shopType,
                            ),
                            borderRadius:
                                BorderRadius.circular(
                              15,
                            ),
                          ),
                          child: Icon(
                            vendorShopTypeIcon(
                              shopType,
                            ),
                            color: Colors.white,
                            size: 26,
                          ),
                        ),

                        const SizedBox(width: 13),

                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment
                                    .start,
                            children: [
                              Text(
                                displayShopName,
                                style: TextStyle(
                                  color: palette
                                      .textPrimary,
                                  fontSize: 16,
                                  fontWeight:
                                      FontWeight.w800,
                                ),
                              ),

                              const SizedBox(height: 4),

                              Text(
                                vendorShopTypeLabel(
                                  shopType,
                                  isArabic,
                                ),
                                style: TextStyle(
                                  color:
                                      palette.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  if (canOrder)
  Container(
    padding: const EdgeInsets.all(16),
    decoration: AppSurface.card(
      context,
      radius: 20,
    ),
    child: Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Text(
          t(
            'Choose quantity',
            'اختر الكمية',
          ),
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 12),

        Row(
          children: [
            Container(
              decoration: BoxDecoration(
                color: palette.surfaceMuted,
                borderRadius:
                    BorderRadius.circular(14),
                border: Border.all(
                  color: palette.borderLight,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: t(
                      'Decrease',
                      'تقليل',
                    ),
                    onPressed: _quantity > 1
                        ? () {
                            setState(() {
                              _quantity--;
                            });
                          }
                        : null,
                    icon: const Icon(
                      Icons.remove_rounded,
                    ),
                  ),

                  SizedBox(
                    width: 42,
                    child: Text(
                      '$_quantity',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 17,
                        fontWeight:
                            FontWeight.w800,
                      ),
                    ),
                  ),

                  IconButton(
                    tooltip: t(
                      'Increase',
                      'زيادة',
                    ),
                    onPressed: _quantity <
                            maximumAllowedQuantity
                        ? () {
                            setState(() {
                              _quantity++;
                            });
                          }
                        : null,
                    icon: const Icon(
                      Icons.add_rounded,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 14),

            Expanded(
              child: Text(
                t(
                  '$stockQuantity available · Maximum $maxPerOrder per order',
                  'المتوفر $stockQuantity · الحد الأقصى $maxPerOrder لكل طلب',
                ),
                style: TextStyle(
                  color: palette.textMuted,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _addProductToCart,
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(
                vertical: 15,
              ),
              shape: RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(
              Icons.add_shopping_cart_rounded,
            ),
            label: Text(
              t(
                'Add to cart',
                'إضافة إلى السلة',
              ),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    ),
  )
else
  Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.orange.withValues(
        alpha: 0.08,
      ),
      borderRadius:
          BorderRadius.circular(16),
      border: Border.all(
        color: Colors.orange.withValues(
          alpha: 0.22,
        ),
      ),
    ),
    child: Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.info_outline_rounded,
          color: Colors.orange,
        ),

        const SizedBox(width: 10),

        Expanded(
          child: Text(
            orderingMessage,
            style: TextStyle(
              color: palette.textSecondary,
              height: 1.4,
            ),
          ),
        ),
      ],
    ),
  ),

const SizedBox(
  height: 18,
),

_productReviewsSection(
  context,
  isArabic,
),
  
                ],
              ),
            ),
    );
  }

  Widget _productReviewsSection(
  BuildContext context,
  bool isArabic,
) {
  final palette =
      context.palette;

  String t(
    String english,
    String arabic,
  ) {
    return isArabic
        ? arabic
        : english;
  }

  if (_loadingProductReviews) {
    return Container(
      padding:
          const EdgeInsets.all(28),
      decoration:
          AppSurface.card(
        context,
        radius: 20,
      ),
      child: const Center(
        child:
            CircularProgressIndicator(),
      ),
    );
  }

  if (_productReviewsError != null) {
    return Container(
      padding:
          const EdgeInsets.all(18),
      decoration:
          AppSurface.card(
        context,
        radius: 20,
      ),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Colors.orange,
          ),

          const SizedBox(
            height: 8,
          ),

          Text(
            _productReviewsError!,
            textAlign:
                TextAlign.center,
            style: TextStyle(
              color:
                  palette.textSecondary,
            ),
          ),

          const SizedBox(
            height: 10,
          ),

          TextButton.icon(
            onPressed:
                _loadProductReviews,
            icon: const Icon(
              Icons.refresh_rounded,
            ),
            label: Text(
              t(
                'Try again',
                'إعادة المحاولة',
              ),
            ),
          ),
        ],
      ),
    );
  }

  final averageRating =
      double.tryParse(
        (
          _productReviewSummary[
                  'averageRating'] ??
              0
        ).toString(),
      ) ??
      0;

  final reviewCount =
      _readInt(
    _productReviewSummary,
    [
      'reviewCount',
      'review_count',
    ],
  );

  return Container(
    padding:
        const EdgeInsets.all(18),
    decoration:
        AppSurface.card(
      context,
      radius: 20,
    ),
    child: Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Text(
          t(
            'Product reviews',
            'تقييمات المنتج',
          ),
          style: TextStyle(
            color:
                palette.textPrimary,
            fontSize: 20,
            fontWeight:
                FontWeight.w800,
          ),
        ),

        const SizedBox(
          height: 12,
        ),

        Row(
          children: [
            const Icon(
              Icons.star_rounded,
              color: Colors.amber,
              size: 30,
            ),

            const SizedBox(
              width: 7,
            ),

            Text(
              averageRating
                  .toStringAsFixed(1),
              style: TextStyle(
                color:
                    palette.textPrimary,
                fontSize: 24,
                fontWeight:
                    FontWeight.w900,
              ),
            ),

            const SizedBox(
              width: 8,
            ),

            Text(
              t(
                '($reviewCount reviews)',
                '($reviewCount تقييم)',
              ),
              style: TextStyle(
                color:
                    palette.textMuted,
              ),
            ),
          ],
        ),

        const SizedBox(
          height: 16,
        ),

        if (_productReviews.isEmpty)
          Container(
            width:
                double.infinity,
            padding:
                const EdgeInsets.all(
              18,
            ),
            decoration:
                BoxDecoration(
              color:
                  palette.surfaceMuted,
              borderRadius:
                  BorderRadius.circular(
                16,
              ),
            ),
            child: Text(
              t(
                'No reviews yet.',
                'لا توجد تقييمات بعد.',
              ),
              textAlign:
                  TextAlign.center,
              style: TextStyle(
                color:
                    palette.textSecondary,
              ),
            ),
          )
        else
          ..._productReviews.map(
            (review) {
              final customerName =
                  _readString(
                review,
                [
                  'customerName',
                  'customer_name',
                ],
                fallback:
                    t(
                  'Visitor',
                  'زائر',
                ),
              );

              final rating =
                  _readInt(
                review,
                ['rating'],
              );

              final comment =
                  _readString(
                review,
                ['comment'],
              );

              final vendorReply =
                  _readString(
                review,
                [
                  'vendorReply',
                  'vendor_reply',
                ],
              );

              final createdAt =
                  _readString(
                review,
                [
                  'createdAt',
                  'created_at',
                ],
              );

              return Container(
                width:
                    double.infinity,
                margin:
                    const EdgeInsets.only(
                  bottom: 12,
                ),
                padding:
                    const EdgeInsets.all(
                  14,
                ),
                decoration:
                    BoxDecoration(
                  color:
                      palette.surfaceMuted,
                  borderRadius:
                      BorderRadius.circular(
                    16,
                  ),
                  border:
                      Border.all(
                    color:
                        palette.borderLight,
                  ),
                ),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment
                          .start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          child: Text(
                            customerName
                                    .isNotEmpty
                                ? customerName[
                                    0]
                                    .toUpperCase()
                                : '?',
                          ),
                        ),

                        const SizedBox(
                          width: 10,
                        ),

                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment
                                    .start,
                            children: [
                              Text(
                                customerName,
                                style:
                                    TextStyle(
                                  color: palette
                                      .textPrimary,
                                  fontWeight:
                                      FontWeight
                                          .w800,
                                ),
                              ),

                              if (createdAt
                                  .isNotEmpty)
                                Text(
                                  _formatReviewDate(
                                    createdAt,
                                  ),
                                  style:
                                      TextStyle(
                                    color: palette
                                        .textMuted,
                                    fontSize:
                                        11,
                                  ),
                                ),
                            ],
                          ),
                        ),

                        _reviewStars(
                          rating,
                        ),
                      ],
                    ),

                    if (comment
                        .isNotEmpty) ...[
                      const SizedBox(
                        height: 12,
                      ),

                      Text(
                        comment,
                        style:
                            TextStyle(
                          color: palette
                              .textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ],

                    if (vendorReply
                        .isNotEmpty) ...[
                      const SizedBox(
                        height: 12,
                      ),

                      Container(
                        width:
                            double.infinity,
                        padding:
                            const EdgeInsets.all(
                          12,
                        ),
                        decoration:
                            BoxDecoration(
                          color: palette
                              .primary
                              .withValues(
                            alpha: 0.08,
                          ),
                          borderRadius:
                              BorderRadius.circular(
                            12,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment
                                  .start,
                          children: [
                            Text(
                              t(
                                'Shop reply',
                                'رد المحل',
                              ),
                              style:
                                  TextStyle(
                                color: palette
                                    .primary,
                                fontWeight:
                                    FontWeight
                                        .w800,
                                fontSize:
                                    12,
                              ),
                            ),

                            const SizedBox(
                              height: 5,
                            ),

                            Text(
                              vendorReply,
                              style:
                                  TextStyle(
                                color: palette
                                    .textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
      ],
    ),
  );
}

Widget _reviewStars(
  int rating,
) {
  return Row(
    mainAxisSize:
        MainAxisSize.min,
    children:
        List.generate(
      5,
      (index) => Icon(
        index < rating
            ? Icons.star_rounded
            : Icons.star_border_rounded,
        color:
            Colors.amber,
        size: 17,
      ),
    ),
  );
}

String _formatReviewDate(
  String raw,
) {
  final date =
      DateTime.tryParse(raw);

  if (date == null) {
    return '';
  }

  final local =
      date.toLocal();

  return '${local.day}/${local.month}/${local.year}';
}

  static String _readString(
    Map<String, dynamic> data,
    List<String> keys, {
    String fallback = '',
  }) {
    for (final key in keys) {
      final value = data[key];

      if (value != null &&
          value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }

    return fallback;
  }

static int _readInt(
  Map<String, dynamic> data,
  List<String> keys, {
  int fallback = 0,
}) {
  for (final key in keys) {
    final value = data[key];

    if (value == null) {
      continue;
    }

    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    final parsed = int.tryParse(
      value.toString(),
    );

    if (parsed != null) {
      return parsed;
    }
  }

  return fallback;
}

static bool _readBool(
  Map<String, dynamic> data,
  List<String> keys, {
  bool fallback = false,
}) {
  for (final key in keys) {
    final value = data[key];

    if (value == null) {
      continue;
    }

    if (value is bool) {
      return value;
    }

    if (value is num) {
      return value != 0;
    }

    final normalized =
        value.toString().trim().toLowerCase();

    if (normalized == 'true' ||
        normalized == '1') {
      return true;
    }

    if (normalized == 'false' ||
        normalized == '0') {
      return false;
    }
  }

  return fallback;
}


  static String _formatPrice(dynamic value) {
    if (value == null) {
      return '0';
    }

    if (value is int) {
      return value.toString();
    }

    if (value is double) {
      if (value == value.roundToDouble()) {
        return value.toInt().toString();
      }

      return value.toStringAsFixed(2);
    }

    if (value is num) {
      final number = value.toDouble();

      if (number == number.roundToDouble()) {
        return number.toInt().toString();
      }

      return number.toStringAsFixed(2);
    }

    return value.toString();
  }

  static Widget _imagePlaceholder(
    dynamic palette,
  ) {
    return Container(
      width: double.infinity,
      height: 320,
      color: palette.surfaceMuted,
      alignment: Alignment.center,
      child: Icon(
        Icons.inventory_2_outlined,
        size: 80,
        color: palette.textMuted,
      ),
    );
  }

  static Widget _emptyProductState(
    dynamic palette,
    bool isArabic,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inventory_2_outlined,
              size: 72,
              color: palette.textMuted,
            ),

            const SizedBox(height: 14),

            Text(
              isArabic
                  ? 'بيانات المنتج غير متوفرة'
                  : 'Product data is unavailable',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}