import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/app_scaffold.dart';
import '../../core/app_palette.dart';
import '../../data/vendor_review_service.dart';
import '../../shared/app_top_controls.dart';
import '../auth/auth_locale.dart';
import 'vendor_page_header.dart';
class VendorReviewsPage
    extends ConsumerStatefulWidget {
  const VendorReviewsPage({
    super.key,
  });

  @override
  ConsumerState<VendorReviewsPage>
      createState() =>
          _VendorReviewsPageState();
}

class _VendorReviewsPageState
    extends ConsumerState<VendorReviewsPage> {
  final _reviewService =
      VendorReviewService();

  Map<String, dynamic> _summary = {};

  List<Map<String, dynamic>>
      _shopReviews = [];

  List<Map<String, dynamic>>
      _productReviews = [];

  bool _loading = true;
  String? _error;

  String _type = 'all';
  int? _rating;

  String? _replyingReviewId;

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
    _load();
  }

  Future<String?> _token() async {
    final prefs =
        await SharedPreferences.getInstance();

    return prefs.getString(
      'access_token',
    );
  }

  Future<void> _load() async {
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
      final summaryResponse =
          await _reviewService
              .getReviewsSummary(
        token,
      );

      final reviewsResponse =
          await _reviewService.listReviews(
        token,
        type: _type,
        rating: _rating,
      );

      if (!mounted) return;

      if (summaryResponse.statusCode != 200 ||
          summaryResponse.data is! Map) {
        final message =
            summaryResponse.data is Map
                ? (summaryResponse.data
                            as Map)['error']
                        ?.toString()
                : null;

        setState(() {
          _loading = false;
          _error = message ??
              _t(
                'Could not load reviews summary.',
                'تعذر تحميل ملخص التقييمات.',
              );
        });

        return;
      }

      if (reviewsResponse.statusCode != 200 ||
          reviewsResponse.data is! Map) {
        final message =
            reviewsResponse.data is Map
                ? (reviewsResponse.data
                            as Map)['error']
                        ?.toString()
                : null;

        setState(() {
          _loading = false;
          _error = message ??
              _t(
                'Could not load reviews.',
                'تعذر تحميل التقييمات.',
              );
        });

        return;
      }

      final summaryData =
          Map<String, dynamic>.from(
        summaryResponse.data as Map,
      );

      final reviewsData =
          Map<String, dynamic>.from(
        reviewsResponse.data as Map,
      );

      final rawSummary =
          summaryData['summary'];

      final rawShopReviews =
          reviewsData['shopReviews'];

      final rawProductReviews =
          reviewsData['productReviews'];

      setState(() {
        _summary = rawSummary is Map
            ? Map<String, dynamic>.from(
                rawSummary,
              )
            : {};

        _shopReviews =
            _readMapList(rawShopReviews);

        _productReviews =
            _readMapList(
          rawProductReviews,
        );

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

  List<Map<String, dynamic>>
      get _visibleReviews {
    final reviews =
        <Map<String, dynamic>>[];

    for (final review
        in _shopReviews) {
      reviews.add({
        ...review,
        '_reviewType': 'shop',
      });
    }

    for (final review
        in _productReviews) {
      reviews.add({
        ...review,
        '_reviewType': 'product',
      });
    }

    reviews.sort(
      (a, b) {
        final aDate = DateTime.tryParse(
          _readString(
            a,
            [
              'createdAt',
              'created_at',
            ],
          ),
        );

        final bDate = DateTime.tryParse(
          _readString(
            b,
            [
              'createdAt',
              'created_at',
            ],
          ),
        );

        if (aDate == null ||
            bDate == null) {
          return 0;
        }

        return bDate.compareTo(aDate);
      },
    );

    return reviews;
  }

  Future<void> _changeType(
    String type,
  ) async {
    if (_type == type) {
      return;
    }

    setState(() {
      _type = type;
    });

    await _load();
  }

  Future<void> _changeRating(
    int? rating,
  ) async {
    if (_rating == rating) {
      return;
    }

    setState(() {
      _rating = rating;
    });

    await _load();
  }

  Future<void> _replyToReview(
    Map<String, dynamic> review,
  ) async {
    final reviewId = _readString(
      review,
      ['id'],
    );

    final reviewType = _readString(
      review,
      ['_reviewType'],
    );

    final existingReply = _readString(
      review,
      [
        'vendorReply',
        'vendor_reply',
      ],
    );

    if (reviewId.isEmpty) {
      return;
    }

    final controller =
        TextEditingController(
      text: existingReply,
    );

    final confirmed =
        await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(
            Icons.reply_rounded,
          ),
          title: Text(
            existingReply.isEmpty
                ? _t(
                    'Reply to review',
                    'الرد على التقييم',
                  )
                : _t(
                    'Edit reply',
                    'تعديل الرد',
                  ),
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLines: 4,
            maxLength: 2000,
            decoration: InputDecoration(
              labelText: _t(
                'Vendor reply',
                'رد الفندور',
              ),
              hintText: _t(
                'Leave empty to remove the reply.',
                'اتركه فارغًا لحذف الرد.',
              ),
              border:
                  const OutlineInputBorder(),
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
            FilledButton(
              onPressed: () {
                Navigator.of(
                  dialogContext,
                ).pop(true);
              },
              child: Text(
                _t(
                  'Save',
                  'حفظ',
                ),
              ),
            ),
          ],
        );
      },
    );

    final reply =
        controller.text.trim();

    controller.dispose();

    if (confirmed != true) {
      return;
    }

    final token = await _token();

    if (token == null ||
        token.isEmpty) {
      return;
    }

    setState(() {
      _replyingReviewId =
          reviewId;
    });

    try {
      final response =
          reviewType == 'product'
              ? await _reviewService
                  .replyToProductReview(
                  token,
                  reviewId,
                  reply: reply,
                )
              : await _reviewService
                  .replyToShopReview(
                  token,
                  reviewId,
                  reply: reply,
                );

      if (!mounted) return;

      setState(() {
        _replyingReviewId =
            null;
      });

      if (response.statusCode == 200) {
        _showMessage(
          reply.isEmpty
              ? _t(
                  'Reply removed.',
                  'تم حذف الرد.',
                )
              : _t(
                  'Reply saved successfully.',
                  'تم حفظ الرد بنجاح.',
                ),
        );

        await _load();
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
              'Could not save the reply.',
              'تعذر حفظ الرد.',
            ),
        error: true,
      );
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _replyingReviewId =
            null;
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

  @override
  Widget build(
    BuildContext context,
  ) {
    ref.watch(
      authLanguageProvider,
    );

    final palette =
        context.palette;

    final reviews =
        _visibleReviews;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding:
              const EdgeInsets.fromLTRB(
            20,
            14,
            20,
            100,
          ),
          children: [
           VendorPageHeader(
  title: _t(
    'Reviews',
    'التقييمات',
  ),
  isArabic: _isArabic,
),

            const SizedBox(
              height: 16,
            ),

            if (_loading)
              const Padding(
                padding:
                    EdgeInsets.all(50),
                child: Center(
                  child:
                      CircularProgressIndicator(),
                ),
              )
            else if (_error != null)
              _errorCard(context)
            else ...[
              _summarySection(context),

              const SizedBox(
                height: 18,
              ),

              _typeFilters(context),

              const SizedBox(
                height: 12,
              ),

              _ratingFilters(context),

              const SizedBox(
                height: 18,
              ),

              if (reviews.isEmpty)
                _emptyCard(context)
              else
                ...reviews.map(
                  (review) => Padding(
                    padding:
                        const EdgeInsets
                            .only(
                      bottom: 14,
                    ),
                    child: _reviewCard(
                      context,
                      review,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _summarySection(
    BuildContext context,
  ) {
    final shop = _readMap(
      _summary['shop'],
    );

    final products = _readMap(
      _summary['products'],
    );

    final totalReviews = _readInt(
      _summary,
      ['totalReviews'],
    );

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding:
              const EdgeInsets.all(18),
          decoration:
              AppSurface.accentCard(
            context,
            context.palette.primary,
            radius: 22,
          ),
          child: Column(
            children: [
              Text(
                totalReviews.toString(),
                style: TextStyle(
                  color: context
                      .palette.textPrimary,
                  fontSize: 30,
                  fontWeight:
                      FontWeight.w900,
                ),
              ),
              Text(
                _t(
                  'Total reviews',
                  'إجمالي التقييمات',
                ),
                style: TextStyle(
                  color: context
                      .palette.textSecondary,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(
          height: 12,
        ),

        Row(
          children: [
            Expanded(
              child: _summaryCard(
                context,
                title: _t(
                  'Shop',
                  'المحل',
                ),
                icon:
                    Icons.storefront_rounded,
                average: _readDouble(
                  shop,
                  ['averageRating'],
                ),
                count: _readInt(
                  shop,
                  ['reviewCount'],
                ),
              ),
            ),

            const SizedBox(
              width: 12,
            ),

            Expanded(
              child: _summaryCard(
                context,
                title: _t(
                  'Products',
                  'المنتجات',
                ),
                icon:
                    Icons.inventory_2_outlined,
                average: _readDouble(
                  products,
                  ['averageRating'],
                ),
                count: _readInt(
                  products,
                  ['reviewCount'],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _summaryCard(
    BuildContext context, {
    required String title,
    required IconData icon,
    required double average,
    required int count,
  }) {
    final palette =
        context.palette;

    return Container(
      padding:
          const EdgeInsets.all(16),
      decoration:
          AppSurface.card(
        context,
        radius: 18,
      ),
      child: Column(
        children: [
          Icon(
            icon,
            color:
                palette.primary,
          ),
          const SizedBox(
            height: 8,
          ),
          Text(
            title,
            style: TextStyle(
              color:
                  palette.textPrimary,
              fontWeight:
                  FontWeight.w800,
            ),
          ),
          const SizedBox(
            height: 6,
          ),
          Text(
            '${average.toStringAsFixed(1)} ★',
            style: const TextStyle(
              color: Colors.amber,
              fontSize: 20,
              fontWeight:
                  FontWeight.w900,
            ),
          ),
          Text(
            _t(
              '$count reviews',
              '$count تقييم',
            ),
            style: TextStyle(
              color:
                  palette.textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _typeFilters(
    BuildContext context,
  ) {
    final filters = [
      'all',
      'shop',
      'product',
    ];

    return SingleChildScrollView(
      scrollDirection:
          Axis.horizontal,
      child: Row(
        children: filters.map(
          (filter) {
            return Padding(
              padding:
                  const EdgeInsets.only(
                right: 8,
              ),
              child: FilterChip(
                selected:
                    _type == filter,
                onSelected: (_) {
                  _changeType(filter);
                },
                label: Text(
                  filter == 'all'
                      ? _t(
                          'All',
                          'الكل',
                        )
                      : filter == 'shop'
                          ? _t(
                              'Shop',
                              'المحل',
                            )
                          : _t(
                              'Products',
                              'المنتجات',
                            ),
                ),
              ),
            );
          },
        ).toList(),
      ),
    );
  }

  Widget _ratingFilters(
    BuildContext context,
  ) {
    final ratings = <int?>[
      null,
      5,
      4,
      3,
      2,
      1,
    ];

    return SingleChildScrollView(
      scrollDirection:
          Axis.horizontal,
      child: Row(
        children: ratings.map(
          (rating) {
            return Padding(
              padding:
                  const EdgeInsets.only(
                right: 8,
              ),
              child: ChoiceChip(
                selected:
                    _rating == rating,
                onSelected: (_) {
                  _changeRating(rating);
                },
                label: Text(
                  rating == null
                      ? _t(
                          'All ratings',
                          'كل النجوم',
                        )
                      : '$rating ★',
                ),
              ),
            );
          },
        ).toList(),
      ),
    );
  }

  Widget _reviewCard(
    BuildContext context,
    Map<String, dynamic> review,
  ) {
    final palette =
        context.palette;

    final reviewId = _readString(
      review,
      ['id'],
    );

    final type = _readString(
      review,
      ['_reviewType'],
    );

    final isProduct =
        type == 'product';

    final rating = _readInt(
      review,
      ['rating'],
    );

    final orderNumber =
        _readString(
      review,
      [
        'orderNumber',
        'order_number',
      ],
    );

    final customerName =
        _readString(
      review,
      [
        'customerName',
        'customer_name',
      ],
      fallback: _t(
        'Customer',
        'الزبون',
      ),
    );

    final comment = _readString(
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

    final productNameAr =
        _readString(
      review,
      [
        'productNameAr',
        'product_name_ar',
      ],
    );

    final productNameEn =
        _readString(
      review,
      [
        'productNameEn',
        'product_name_en',
      ],
      fallback: _t(
        'Product',
        'منتج',
      ),
    );

    final productName =
        _isArabic &&
                productNameAr.isNotEmpty
            ? productNameAr
            : productNameEn;

    final createdAt = _readString(
      review,
      [
        'createdAt',
        'created_at',
      ],
    );

    final isReplying =
        _replyingReviewId ==
        reviewId;

    return Container(
      padding:
          const EdgeInsets.all(16),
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
              Container(
                padding:
                    const EdgeInsets
                        .symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration:
                    BoxDecoration(
                  color: palette.primary
                      .withValues(
                    alpha: 0.12,
                  ),
                  borderRadius:
                      BorderRadius.circular(
                    999,
                  ),
                ),
                child: Text(
                  isProduct
                      ? _t(
                          'Product',
                          'منتج',
                        )
                      : _t(
                          'Shop',
                          'المحل',
                        ),
                  style: TextStyle(
                    color:
                        palette.primary,
                    fontSize: 11,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),
              ),

              const Spacer(),

              Text(
                _formatDate(createdAt),
                style: TextStyle(
                  color:
                      palette.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),

          if (isProduct) ...[
            const SizedBox(
              height: 10,
            ),
            Text(
              productName,
              style: TextStyle(
                color:
                    palette.textPrimary,
                fontSize: 17,
                fontWeight:
                    FontWeight.w800,
              ),
            ),
          ],

          const SizedBox(
            height: 10,
          ),

          Row(
            children: [
              Expanded(
                child: Text(
                  customerName,
                  style: TextStyle(
                    color:
                        palette.textSecondary,
                    fontWeight:
                        FontWeight.w700,
                  ),
                ),
              ),
              if (orderNumber.isNotEmpty)
                Text(
                  _t(
                    'Order #$orderNumber',
                    'الطلب #$orderNumber',
                  ),
                  style: TextStyle(
                    color:
                        palette.textMuted,
                    fontSize: 12,
                  ),
                ),
            ],
          ),

          const SizedBox(
            height: 8,
          ),

          _starsDisplay(rating),

          const SizedBox(
            height: 10,
          ),

          Text(
            comment.isEmpty
                ? _t(
                    'No written comment.',
                    'لا يوجد تعليق مكتوب.',
                  )
                : comment,
            style: TextStyle(
              color: comment.isEmpty
                  ? palette.textMuted
                  : palette.textPrimary,
              fontStyle: comment.isEmpty
                  ? FontStyle.italic
                  : null,
            ),
          ),

          if (vendorReply.isNotEmpty) ...[
            const SizedBox(
              height: 12,
            ),
            Container(
              width:
                  double.infinity,
              padding:
                  const EdgeInsets
                      .all(12),
              decoration:
                  BoxDecoration(
                color: palette.primary
                    .withValues(
                  alpha: 0.08,
                ),
                borderRadius:
                    BorderRadius.circular(
                  14,
                ),
              ),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    _t(
                      'Your reply',
                      'ردك',
                    ),
                    style: TextStyle(
                      color:
                          palette.primary,
                      fontWeight:
                          FontWeight.w800,
                    ),
                  ),
                  const SizedBox(
                    height: 5,
                  ),
                  Text(
                    vendorReply,
                    style: TextStyle(
                      color: palette
                          .textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(
            height: 12,
          ),

          OutlinedButton.icon(
            onPressed: isReplying
                ? null
                : () {
                    _replyToReview(
                      review,
                    );
                  },
            icon: isReplying
                ? const SizedBox(
                    width: 17,
                    height: 17,
                    child:
                        CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                : Icon(
                    vendorReply.isEmpty
                        ? Icons
                            .reply_rounded
                        : Icons
                            .edit_outlined,
                  ),
            label: Text(
              vendorReply.isEmpty
                  ? _t(
                      'Reply',
                      'رد',
                    )
                  : _t(
                      'Edit reply',
                      'تعديل الرد',
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _starsDisplay(
    int rating,
  ) {
    return Row(
      children: List.generate(
        5,
        (index) {
          return Icon(
            index < rating
                ? Icons.star_rounded
                : Icons
                    .star_border_rounded,
            color: Colors.amber,
            size: 22,
          );
        },
      ),
    );
  }

  Widget _errorCard(
    BuildContext context,
  ) {
    final palette =
        context.palette;

    return Container(
      padding:
          const EdgeInsets.all(26),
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
            size: 44,
          ),
          const SizedBox(
            height: 12,
          ),
          Text(
            _error!,
            textAlign:
                TextAlign.center,
            style: TextStyle(
              color:
                  palette.textSecondary,
            ),
          ),
          const SizedBox(
            height: 14,
          ),
          FilledButton(
            onPressed: _load,
            child: Text(
              _t(
                'Try again',
                'إعادة المحاولة',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyCard(
    BuildContext context,
  ) {
    final palette =
        context.palette;

    return Container(
      padding:
          const EdgeInsets.all(34),
      decoration:
          AppSurface.card(
        context,
        radius: 20,
      ),
      child: Column(
        children: [
          Icon(
            Icons.star_outline_rounded,
            color:
                palette.textMuted,
            size: 48,
          ),
          const SizedBox(
            height: 12,
          ),
          Text(
            _t(
              'No reviews found',
              'لا توجد تقييمات',
            ),
            style: TextStyle(
              color:
                  palette.textPrimary,
              fontSize: 18,
              fontWeight:
                  FontWeight.w800,
            ),
          ),
        ],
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

  static Map<String, dynamic> _readMap(
    dynamic value,
  ) {
    return value is Map
        ? Map<String, dynamic>.from(
            value,
          )
        : {};
  }

  static List<Map<String, dynamic>>
      _readMapList(
    dynamic value,
  ) {
    return value is List
        ? value
            .whereType<Map>()
            .map(
              (item) =>
                  Map<String, dynamic>.from(
                item,
              ),
            )
            .toList()
        : [];
  }

  static String _readString(
    Map<String, dynamic> data,
    List<String> keys, {
    String fallback = '',
  }) {
    for (final key in keys) {
      final value = data[key];

      if (value == null) {
        continue;
      }

      final result =
          value.toString().trim();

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
      final value = data[key];

      if (value is int) {
        return value;
      }

      if (value is num) {
        return value.toInt();
      }

      final parsed =
          int.tryParse(
        value?.toString() ?? '',
      );

      if (parsed != null) {
        return parsed;
      }
    }

    return fallback;
  }

  static double _readDouble(
    Map<String, dynamic> data,
    List<String> keys, {
    double fallback = 0,
  }) {
    for (final key in keys) {
      final value = data[key];

      if (value is num) {
        return value.toDouble();
      }

      final parsed =
          double.tryParse(
        value?.toString() ?? '',
      );

      if (parsed != null) {
        return parsed;
      }
    }

    return fallback;
  }

  String _formatDate(
    String raw,
  ) {
    final date =
        DateTime.tryParse(raw);

    if (date == null) {
      return '';
    }

    final local =
        date.toLocal();

    final day = local.day
        .toString()
        .padLeft(2, '0');

    final month = local.month
        .toString()
        .padLeft(2, '0');

    return '$day/$month/${local.year}';
  }
}