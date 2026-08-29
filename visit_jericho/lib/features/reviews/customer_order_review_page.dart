import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_palette.dart';
import '../../data/order_service.dart';
import '../../shared/app_scaffold.dart';
import '../auth/auth_locale.dart';

class CustomerOrderReviewPage
    extends ConsumerStatefulWidget {
  final String orderId;
  final String orderNumber;

  const CustomerOrderReviewPage({
    super.key,
    required this.orderId,
    required this.orderNumber,
  });

  @override
  ConsumerState<CustomerOrderReviewPage>
      createState() =>
          _CustomerOrderReviewPageState();
}

class _CustomerOrderReviewPageState
    extends ConsumerState<CustomerOrderReviewPage> {
  final _orderService = OrderService();

  final Map<String, TextEditingController>
      _productCommentControllers = {};

  final Map<String, int> _productRatings = {};
  final Set<String> _deletingReviewIds = {};

  List<Map<String, dynamic>> _products = [];

  bool _loading = true;
  bool _saving = false;
  bool _hasExistingReview = false;

  String? _error;

  bool get _isArabic =>
      ref.read(authLanguageProvider) ==
      AuthLanguage.ar;

  String _t(
    String english,
    String arabic,
  ) {
    return _isArabic ? arabic : english;
  }

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  @override
  void dispose() {
    for (final controller
        in _productCommentControllers.values) {
      controller.dispose();
    }

    super.dispose();
  }

  Future<String?> _token() async {
    final prefs =
        await SharedPreferences.getInstance();

    return prefs.getString(
      'access_token',
    );
  }

  Future<void> _loadReviews() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    final token = await _token();

    if (token == null ||
        token.isEmpty) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = _t(
          'Please sign in again.',
          'يرجى تسجيل الدخول مرة أخرى.',
        );
      });

      return;
    }

    try {
      final response =
          await _orderService
              .getCustomerOrderReviews(
        token,
        widget.orderId,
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
          _loading = false;
          _error = message ??
              _t(
                'Could not load product reviews.',
                'تعذر تحميل تقييمات المنتجات.',
              );
        });

        return;
      }

      final data =
          Map<String, dynamic>.from(
        response.data as Map,
      );

      final rawOrder =
          data['order'];

      final order = rawOrder is Map
          ? Map<String, dynamic>.from(
              rawOrder,
            )
          : <String, dynamic>{};

      if (order['canReview'] != true) {
        setState(() {
          _loading = false;
          _error = _t(
            'Products can be reviewed only after the order is completed.',
            'يمكن تقييم المنتجات فقط بعد اكتمال الطلب.',
          );
        });

        return;
      }

      final rawProducts =
          data['products'];

      final products = rawProducts is List
          ? rawProducts
              .whereType<Map>()
              .map(
                (item) =>
                    Map<String, dynamic>.from(
                  item,
                ),
              )
              .toList()
          : <Map<String, dynamic>>[];

      for (final controller
          in _productCommentControllers.values) {
        controller.dispose();
      }

      _productCommentControllers.clear();
      _productRatings.clear();

      var hasExistingReview = false;

      for (final product in products) {
        final orderItemId =
            _readString(
          product,
          [
            'orderItemId',
            'order_item_id',
          ],
        );

        if (orderItemId.isEmpty) {
          continue;
        }

        final rawReview =
            product['review'];

        var rating = 0;
        var comment = '';

        if (rawReview is Map) {
          final review =
              Map<String, dynamic>.from(
            rawReview,
          );

          rating = _readInt(
            review,
            ['rating'],
          );

          comment = _readString(
            review,
            ['comment'],
          );

          hasExistingReview = true;
        }

        _productRatings[orderItemId] =
            rating;

        _productCommentControllers[
                orderItemId] =
            TextEditingController(
          text: comment,
        );
      }

      setState(() {
        _products = products;
        _hasExistingReview =
            hasExistingReview;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = _t(
          'A network error occurred.',
          'حدث خطأ في الاتصال.',
        );
      });
    }
  }
Future<void> _deleteProductReview(
  Map<String, dynamic> product,
) async {
  final orderItemId = _readString(
    product,
    [
      'orderItemId',
      'order_item_id',
    ],
  );

  if (orderItemId.isEmpty ||
      product['review'] is! Map) {
    return;
  }

  final productName =
      _productName(product);

  final confirmed =
      await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(
          _t(
            'Delete product review?',
            'حذف تقييم المنتج؟',
          ),
        ),
        content: Text(
          _t(
            'Your rating and comment for $productName will be permanently deleted.',
            'سيتم حذف تقييمك وتعليقك على $productName نهائيًا.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(
                dialogContext,
              ).pop(false);
            },
            child: Text(
              _t(
                'Cancel',
                'إلغاء',
              ),
            ),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(
                dialogContext,
              ).pop(true);
            },
            icon: const Icon(
              Icons.delete_outline_rounded,
            ),
            label: Text(
              _t(
                'Delete',
                'حذف',
              ),
            ),
          ),
        ],
      );
    },
  );

  if (confirmed != true ||
      !mounted) {
    return;
  }

  final token = await _token();

  if (token == null ||
      token.isEmpty) {
    _showMessage(
      _t(
        'Please sign in again.',
        'يرجى تسجيل الدخول مرة أخرى.',
      ),
      error: true,
    );

    return;
  }

  setState(() {
    _deletingReviewIds.add(
      orderItemId,
    );
  });

  try {
    final response =
        await _orderService
            .deleteCustomerProductReview(
      token,
      widget.orderId,
      orderItemId,
    );

    if (!mounted) return;

    if (response.statusCode == 200) {
      _productCommentControllers[
              orderItemId]
          ?.clear();

      setState(() {
        _productRatings[orderItemId] = 0;

        product['review'] = null;

        _deletingReviewIds.remove(
          orderItemId,
        );

        _hasExistingReview =
            _products.any(
          (item) =>
              item['review'] is Map,
        );
      });

      _showMessage(
        _t(
          'Product review deleted successfully.',
          'تم حذف تقييم المنتج بنجاح.',
        ),
      );

      return;
    }

    final message =
        response.data is Map
            ? (response.data
                        as Map)['error']
                    ?.toString()
            : null;

    setState(() {
      _deletingReviewIds.remove(
        orderItemId,
      );
    });

    _showMessage(
      message ??
          _t(
            'Could not delete the product review.',
            'تعذر حذف تقييم المنتج.',
          ),
      error: true,
    );
  } catch (_) {
    if (!mounted) return;

    setState(() {
      _deletingReviewIds.remove(
        orderItemId,
      );
    });

    _showMessage(
      _t(
        'A network error occurred.',
        'حدث خطأ في الاتصال.',
      ),
      error: true,
    );
  }
}
  Future<void> _saveReviews() async {
    final productReviews =
        <Map<String, dynamic>>[];

    for (final product in _products) {
      final orderItemId =
          _readString(
        product,
        [
          'orderItemId',
          'order_item_id',
        ],
      );

      if (orderItemId.isEmpty) {
        continue;
      }

      final rating =
          _productRatings[orderItemId] ??
              0;

      /*
       * المنتج الذي لم يختر المستخدم
       * له تقييمًا يتم تجاهله.
       */
      if (rating == 0) {
        continue;
      }

      if (rating < 1 || rating > 5) {
        continue;
      }

      final comment =
          _productCommentControllers[
                  orderItemId]
              ?.text
              .trim();

      productReviews.add({
        'orderItemId':
            orderItemId,

        'rating':
            rating,

        /*
         * نرسل null عندما يحذف المستخدم
         * التعليق السابق.
         */
        'comment':
            comment == null ||
                    comment.isEmpty
                ? null
                : comment,
      });
    }

    /*
     * ليس مطلوبًا تقييم كل المنتجات،
     * لكن يجب تقييم منتج واحد على الأقل.
     */
    if (productReviews.isEmpty) {
      _showMessage(
        _t(
          'Please rate at least one product.',
          'يرجى تقييم منتج واحد على الأقل.',
        ),
        error: true,
      );

      return;
    }

    final token = await _token();

    if (token == null ||
        token.isEmpty) {
      _showMessage(
        _t(
          'Please sign in again.',
          'يرجى تسجيل الدخول مرة أخرى.',
        ),
        error: true,
      );

      return;
    }

    setState(() {
      _saving = true;
    });

    try {
      final response =
          await _orderService
              .saveCustomerProductReviews(
        token,
        widget.orderId,
        productReviews:
            productReviews,
      );

      if (!mounted) return;

      setState(() {
        _saving = false;
      });

      if (response.statusCode == 200) {
        _showMessage(
          _hasExistingReview
              ? _t(
                  'Product reviews updated successfully.',
                  'تم تعديل تقييمات المنتجات بنجاح.',
                )
              : _t(
                  'Product reviews submitted successfully.',
                  'تم إرسال تقييمات المنتجات بنجاح.',
                ),
        );

        Navigator.of(context).pop(true);
        return;
      }

      final message =
          response.data is Map
              ? (response.data
                          as Map)['error']
                      ?.toString()
              : null;

      _showMessage(
        message ??
            _t(
              'Could not save product reviews.',
              'تعذر حفظ تقييمات المنتجات.',
            ),
        error: true,
      );
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _saving = false;
      });

      _showMessage(
        _t(
          'A network error occurred.',
          'حدث خطأ في الاتصال.',
        ),
        error: true,
      );
    }
  }

  String _productName(
    Map<String, dynamic> product,
  ) {
    final nameAr =
        _readString(
      product,
      [
        'productNameAr',
        'product_name_ar',
      ],
    );

    final nameEn =
        _readString(
      product,
      [
        'productNameEn',
        'product_name_en',
      ],
      fallback: _t(
        'Product',
        'منتج',
      ),
    );

    if (_isArabic &&
        nameAr.isNotEmpty) {
      return nameAr;
    }

    return nameEn;
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    ref.watch(
      authLanguageProvider,
    );

    final palette =
        context.palette;

    return AppScaffold(
      appBar: AppBar(
        backgroundColor:
            palette.background,
        foregroundColor:
            palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          _t(
            'Rate products - Order #${widget.orderNumber}',
            'تقييم المنتجات - الطلب #${widget.orderNumber}',
          ),
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(
                child:
                    CircularProgressIndicator(),
              )
            : _error != null
                ? _errorView(context)
                : ListView(
                    padding:
                        const EdgeInsets
                            .fromLTRB(
                      18,
                      12,
                      18,
                      30,
                    ),
                    children: [
                      Container(
                        padding:
                            const EdgeInsets
                                .all(16),
                        decoration:
                            AppSurface
                                .accentCard(
                          context,
                          palette.primary,
                          radius: 20,
                        ),
                        child: Text(
                          _hasExistingReview
                              ? _t(
                                  'You can edit your previous product ratings. Products without a rating will be ignored.',
                                  'يمكنك تعديل تقييمات المنتجات السابقة. المنتجات التي لا تختار لها تقييمًا سيتم تجاهلها.',
                                )
                              : _t(
                                  'Rate one or more products from this order. You do not have to rate every product.',
                                  'قيّم منتجًا واحدًا أو أكثر من هذا الطلب. لست مجبرًا على تقييم كل المنتجات.',
                                ),
                          style: TextStyle(
                            color: palette
                                .textSecondary,
                            fontWeight:
                                FontWeight.w600,
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 18,
                      ),

                      Text(
                        _t(
                          'Product reviews',
                          'تقييم المنتجات',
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
                        height: 6,
                      ),

                      Text(
                        _t(
                          'Select stars only for the products you want to review.',
                          'اختر النجوم فقط للمنتجات التي تريد تقييمها.',
                        ),
                        style: TextStyle(
                          color:
                              palette.textMuted,
                        ),
                      ),

                      const SizedBox(
                        height: 14,
                      ),

                      if (_products.isEmpty)
                        Container(
                          padding:
                              const EdgeInsets
                                  .all(24),
                          decoration:
                              AppSurface.card(
                            context,
                            radius: 20,
                          ),
                          child: Text(
                            _t(
                              'No products are available for review.',
                              'لا توجد منتجات متاحة للتقييم.',
                            ),
                            textAlign:
                                TextAlign.center,
                            style: TextStyle(
                              color: palette
                                  .textSecondary,
                            ),
                          ),
                        )
                      else
                        ..._products.map(
                          (product) {
                            final orderItemId =
                                _readString(
                              product,
                              [
                                'orderItemId',
                                'order_item_id',
                              ],
                            );

                            final quantity =
                                _readInt(
                              product,
                              ['quantity'],
                            );

                            final controller =
                                _productCommentControllers[
                                    orderItemId];

                            final rating =
                                _productRatings[
                                        orderItemId] ??
                                    0;
                                    final hasExistingProductReview =
    product['review'] is Map;

final deletingReview =
    _deletingReviewIds.contains(
  orderItemId,
);

                            return Padding(
                              padding:
                                  const EdgeInsets
                                      .only(
                                bottom: 14,
                              ),
                              child: _reviewCard(
                                context,
                                title:
                                    _productName(
                                  product,
                                ),
                                subtitle:
                                    quantity > 0
                                        ? _t(
                                            'Quantity: $quantity',
                                            'الكمية: $quantity',
                                          )
                                        : null,
                                icon: Icons
                                    .inventory_2_outlined,
                                children: [
                                  _stars(
                                    rating:
                                        rating,
                                    onChanged:
                                        (value) {
                                      setState(() {
                                        _productRatings[
                                                orderItemId] =
                                            value;
                                      });
                                    },
                                  ),

                                  if (rating == 0)
                                    Padding(
                                      padding:
                                          const EdgeInsets
                                              .only(
                                        top: 4,
                                      ),
                                      child: Text(
                                        _t(
                                          'Not rated',
                                          'غير مقيّم',
                                        ),
                                        style:
                                            TextStyle(
                                          color: palette
                                              .textMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),

                                  const SizedBox(
                                    height: 12,
                                  ),

                                  TextField(
                                    controller:
                                        controller,
                                    maxLines: 3,
                                    maxLength:
                                        2000,
                                    decoration:
                                        InputDecoration(
                                      labelText:
                                          _t(
                                        'Comment (optional)',
                                        'التعليق (اختياري)',
                                      ),
                                      hintText:
                                          _t(
                                        'Write your opinion about this product.',
                                        'اكتب رأيك بهذا المنتج.',
                                      ),
                                      border:
                                          const OutlineInputBorder(),
                                    ),
                                  ),


                                  if (hasExistingProductReview) ...[
  const SizedBox(
    height: 8,
  ),

  SizedBox(
    width: double.infinity,
    child: OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor:
            Colors.red,
        side: const BorderSide(
          color: Colors.red,
        ),
      ),
      onPressed:
          deletingReview
              ? null
              : () {
                  _deleteProductReview(
                    product,
                  );
                },
      icon: deletingReview
          ? const SizedBox(
              width: 18,
              height: 18,
              child:
                  CircularProgressIndicator(
                strokeWidth: 2,
              ),
            )
          : const Icon(
              Icons
                  .delete_outline_rounded,
            ),
      label: Text(
        deletingReview
            ? _t(
                'Deleting...',
                'جارٍ الحذف...',
              )
            : _t(
                'Delete review',
                'حذف التقييم',
              ),
      ),
    ),
  ),
],
                                ],
                              ),
                            );
                          },
                        ),

                      const SizedBox(
                        height: 8,
                      ),

                      FilledButton.icon(
                        onPressed:
                            _saving ||
                                    _products
                                        .isEmpty
                                ? null
                                : _saveReviews,
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(
                                  strokeWidth:
                                      2,
                                ),
                              )
                            : const Icon(
                                Icons
                                    .star_rounded,
                              ),
                        label: Text(
                          _hasExistingReview
                              ? _t(
                                  'Save product reviews',
                                  'حفظ تقييمات المنتجات',
                                )
                              : _t(
                                  'Submit product reviews',
                                  'إرسال تقييمات المنتجات',
                                ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _stars({
    required int rating,
    required ValueChanged<int>
        onChanged,
  }) {
    return Wrap(
      spacing: 2,
      children: List.generate(
        5,
        (index) {
          final value =
              index + 1;

          return IconButton(
            tooltip:
                '$value',
            padding:
                EdgeInsets.zero,
            constraints:
                const BoxConstraints(
              minWidth: 42,
              minHeight: 42,
            ),
            onPressed: () {
              onChanged(value);
            },
            icon: Icon(
              value <= rating
                  ? Icons.star_rounded
                  : Icons
                      .star_border_rounded,
              color:
                  Colors.amber,
              size:
                  34,
            ),
          );
        },
      ),
    );
  }

  Widget _reviewCard(
    BuildContext context, {
    required String title,
    String? subtitle,
    required IconData icon,
    required List<Widget> children,
  }) {
    final palette =
        context.palette;

    return Container(
      padding:
          const EdgeInsets.all(
        16,
      ),
      decoration:
          AppSurface.card(
        context,
        radius: 20,
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color:
                    palette.primary,
              ),
              const SizedBox(
                width: 9,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment
                          .start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: palette
                            .textPrimary,
                        fontSize: 17,
                        fontWeight:
                            FontWeight.w800,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: palette
                              .textMuted,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(
            height: 14,
          ),
          ...children,
        ],
      ),
    );
  }

  Widget _errorView(
    BuildContext context,
  ) {
    final palette =
        context.palette;

    return Center(
      child: Padding(
        padding:
            const EdgeInsets.all(
          24,
        ),
        child: Container(
          padding:
              const EdgeInsets.all(
            26,
          ),
          decoration:
              AppSurface.card(
            context,
            radius: 20,
          ),
          child: Column(
            mainAxisSize:
                MainAxisSize.min,
            children: [
              const Icon(
                Icons
                    .error_outline_rounded,
                color:
                    Colors.orange,
                size:
                    45,
              ),
              const SizedBox(
                height: 12,
              ),
              Text(
                _error!,
                textAlign:
                    TextAlign.center,
                style: TextStyle(
                  color: palette
                      .textSecondary,
                ),
              ),
              const SizedBox(
                height: 14,
              ),
              FilledButton(
                onPressed:
                    _loadReviews,
                child: Text(
                  _t(
                    'Try again',
                    'إعادة المحاولة',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMessage(
    String message, {
    bool error = false,
  }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content:
              Text(message),
          backgroundColor:
              error
                  ? Colors.red
                  : null,
        ),
      );
  }

  static String _readString(
    Map<String, dynamic> data,
    List<String> keys, {
    String fallback = '',
  }) {
    for (final key in keys) {
      final value =
          data[key];

      if (value == null) {
        continue;
      }

      final result =
          value
              .toString()
              .trim();

      if (result.isNotEmpty) {
        return result;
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
      final value =
          data[key];

      if (value is int) {
        return value;
      }

      if (value is num) {
        return value.toInt();
      }

      final parsed =
          int.tryParse(
        value?.toString() ??
            '',
      );

      if (parsed != null) {
        return parsed;
      }
    }

    return fallback;
  }
}