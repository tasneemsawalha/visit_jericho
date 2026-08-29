import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_palette.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/cart_provider.dart';
import '../../shared/navigation_helpers.dart';
import '../auth/auth_locale.dart';

class CartPage extends ConsumerWidget {
  const CartPage({
    super.key,
  });

  String _t(
    bool isArabic,
    String english,
    String arabic,
  ) {
    return isArabic ? arabic : english;
  }

  String _formatPrice(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }

    return value.toStringAsFixed(2);
  }

  void _showMessage(
    BuildContext context,
    String message,
  ) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
  }

  Future<void> _confirmClearCart(
    BuildContext context,
    WidgetRef ref,
    bool isArabic,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(
            Icons.remove_shopping_cart_rounded,
          ),
          title: Text(
            _t(
              isArabic,
              'Clear cart?',
              'مسح السلة؟',
            ),
          ),
          content: Text(
            _t(
              isArabic,
              'All products will be removed from your cart.',
              'سيتم حذف جميع المنتجات من السلة.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: Text(
                _t(
                  isArabic,
                  'Cancel',
                  'إلغاء',
                ),
              ),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: Text(
                _t(
                  isArabic,
                  'Clear cart',
                  'مسح السلة',
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    ref.read(cartProvider.notifier).clear();

    if (!context.mounted) {
      return;
    }

    _showMessage(
      context,
      _t(
        isArabic,
        'Cart cleared.',
        'تم مسح السلة.',
      ),
    );
  }

  @override
  Widget build(
    BuildContext context,
    WidgetRef ref,
  ) {
    final palette = context.palette;

    final isArabic =
        ref.watch(authLanguageProvider) ==
            AuthLanguage.ar;

    final cart = ref.watch(cartProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () {
            safeBack(
              context,
              fallbackRoute: '/home',
            );
          },
          tooltip: _t(
            isArabic,
            'Back',
            'رجوع',
          ),
          icon: const Icon(
            Icons.arrow_back_rounded,
          ),
        ),
        title: Text(
          _t(
            isArabic,
            'Shopping cart',
            'سلة المشتريات',
          ),
        ),
        actions: [
          if (cart.isNotEmpty)
            IconButton(
              onPressed: () {
                _confirmClearCart(
                  context,
                  ref,
                  isArabic,
                );
              },
              tooltip: _t(
                isArabic,
                'Clear cart',
                'مسح السلة',
              ),
              icon: const Icon(
                Icons.delete_sweep_outlined,
              ),
            ),
        ],
      ),
      body: cart.isEmpty
          ? _emptyCart(
              context,
              isArabic,
            )
          : SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding:
                          const EdgeInsets.fromLTRB(
                        16,
                        8,
                        16,
                        18,
                      ),
                      children: [
                        _shopCard(
                          context,
                          cart,
                          isArabic,
                        ),
                        const SizedBox(height: 14),
                        ...cart.items.map(
                          (item) => Padding(
                            padding:
                                const EdgeInsets.only(
                              bottom: 12,
                            ),
                            child: _cartItemCard(
                              context,
                              ref,
                              item,
                              isArabic,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _cartSummary(
                    context,
                    cart,
                    isArabic,
                  ),
                ],
              ),
            ),
    );
  }

  Widget _emptyCart(
    BuildContext context,
    bool isArabic,
  ) {
    final palette = context.palette;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                color: palette.primary.withValues(
                  alpha: 0.10,
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.shopping_cart_outlined,
                color: palette.primary,
                size: 44,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _t(
                isArabic,
                'Your cart is empty',
                'سلة المشتريات فارغة',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _t(
                isArabic,
                'Add products from a local shop to start your order.',
                'أضف منتجات من أحد المحلات المحلية لبدء طلبك.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 14,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () {
                safeBack(
                  context,
                  fallbackRoute: '/home',
                );
              },
              icon: const Icon(
                Icons.storefront_rounded,
              ),
              label: Text(
                _t(
                  isArabic,
                  'Continue shopping',
                  'متابعة التسوق',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _shopCard(
    BuildContext context,
    CartState cart,
    bool isArabic,
  ) {
    final palette = context.palette;

    final shopName =
        isArabic && cart.shopNameAr.isNotEmpty
            ? cart.shopNameAr
            : cart.shopNameEn;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppSurface.card(
        context,
        radius: 18,
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: cart.shopCoverImageUrl.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl:
                        cart.shopCoverImageUrl,
                    width: 58,
                    height: 58,
                    fit: BoxFit.cover,
                    errorWidget: (
                      context,
                      url,
                      error,
                    ) {
                      return _shopPlaceholder(
                        context,
                      );
                    },
                  )
                : _shopPlaceholder(
                    context,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  _t(
                    isArabic,
                    'Ordering from',
                    'الطلب من',
                  ),
                  style: TextStyle(
                    color: palette.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  shopName.isNotEmpty
                      ? shopName
                      : _t(
                          isArabic,
                          'Local shop',
                          'محل محلي',
                        ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.storefront_rounded,
            color: palette.primary,
          ),
        ],
      ),
    );
  }

  Widget _shopPlaceholder(
    BuildContext context,
  ) {
    final palette = context.palette;

    return Container(
      width: 58,
      height: 58,
      color: palette.surfaceMuted,
      alignment: Alignment.center,
      child: Icon(
        Icons.storefront_rounded,
        color: palette.primary,
      ),
    );
  }

  Widget _cartItemCard(
    BuildContext context,
    WidgetRef ref,
    CartItem item,
    bool isArabic,
  ) {
    final palette = context.palette;

    final productName =
        isArabic && item.nameAr.isNotEmpty
            ? item.nameAr
            : item.nameEn;

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: AppSurface.card(
        context,
        radius: 18,
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: item.imageUrl.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: item.imageUrl,
                    width: 82,
                    height: 82,
                    fit: BoxFit.cover,
                    errorWidget: (
                      context,
                      url,
                      error,
                    ) {
                      return _productPlaceholder(
                        context,
                      );
                    },
                  )
                : _productPlaceholder(
                    context,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        productName.isNotEmpty
                            ? productName
                            : _t(
                                isArabic,
                                'Product',
                                'منتج',
                              ),
                        maxLines: 2,
                        overflow:
                            TextOverflow.ellipsis,
                        style: TextStyle(
                          color:
                              palette.textPrimary,
                          fontSize: 15,
                          fontWeight:
                              FontWeight.w800,
                          height: 1.3,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        ref
                            .read(
                              cartProvider.notifier,
                            )
                            .removeProduct(
                              item.productId,
                            );
                      },
                      tooltip: _t(
                        isArabic,
                        'Remove',
                        'حذف',
                      ),
                      visualDensity:
                          VisualDensity.compact,
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                Text(
                  '${_formatPrice(item.unitPrice)} '
                  '${item.currency}',
                  style: TextStyle(
                    color: palette.primary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: palette.surfaceMuted,
                        borderRadius:
                            BorderRadius.circular(
                          12,
                        ),
                        border: Border.all(
                          color:
                              palette.borderLight,
                        ),
                      ),
                      child: Row(
                        mainAxisSize:
                            MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: () {
                              ref
                                  .read(
                                    cartProvider
                                        .notifier,
                                  )
                                  .decrementProduct(
                                    item.productId,
                                  );
                            },
                            visualDensity:
                                VisualDensity.compact,
                            tooltip: _t(
                              isArabic,
                              'Decrease',
                              'تقليل',
                            ),
                            icon: const Icon(
                              Icons.remove_rounded,
                              size: 18,
                            ),
                          ),
                          SizedBox(
                            width: 34,
                            child: Text(
                              '${item.quantity}',
                              textAlign:
                                  TextAlign.center,
                              style: TextStyle(
                                color: palette
                                    .textPrimary,
                                fontWeight:
                                    FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              final increased = ref
                                  .read(
                                    cartProvider
                                        .notifier,
                                  )
                                  .incrementProduct(
                                    item.productId,
                                  );

                              if (!increased) {
                                _showMessage(
                                  context,
                                  _t(
                                    isArabic,
                                    'Maximum available quantity reached.',
                                    'تم الوصول إلى أقصى كمية متوفرة.',
                                  ),
                                );
                              }
                            },
                            visualDensity:
                                VisualDensity.compact,
                            tooltip: _t(
                              isArabic,
                              'Increase',
                              'زيادة',
                            ),
                            icon: const Icon(
                              Icons.add_rounded,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${_formatPrice(item.lineTotal)} '
                      '${item.currency}',
                      style: TextStyle(
                        color:
                            palette.textPrimary,
                        fontSize: 15,
                        fontWeight:
                            FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _productPlaceholder(
    BuildContext context,
  ) {
    final palette = context.palette;

    return Container(
      width: 82,
      height: 82,
      color: palette.surfaceMuted,
      alignment: Alignment.center,
      child: Icon(
        Icons.inventory_2_outlined,
        color: palette.textMuted,
        size: 30,
      ),
    );
  }

  Widget _cartSummary(
    BuildContext context,
    CartState cart,
    bool isArabic,
  ) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        18,
        14,
        18,
        18,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(
          top: BorderSide(
            color: palette.borderLight,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 18,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(
                  _t(
                    isArabic,
                    'Subtotal',
                    'المجموع الفرعي',
                  ),
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  '${_formatPrice(cart.subtotal)} '
                  '${cart.currency}',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                _t(
                  isArabic,
                  '${cart.totalQuantity} item(s)',
                  '${cart.totalQuantity} منتج',
                ),
                style: TextStyle(
                  color: palette.textMuted,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
             onPressed: () {
  context.push('/checkout');
},
                style: FilledButton.styleFrom(
                  backgroundColor:
                      palette.primary,
                  foregroundColor:
                      palette.onPrimary,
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
                  Icons.shopping_cart_checkout_rounded,
                ),
                label: Text(
                  _t(
                    isArabic,
                    'Continue to checkout',
                    'متابعة لإتمام الطلب',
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
      ),
    );
  }
}