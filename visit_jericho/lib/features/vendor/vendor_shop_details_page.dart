import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_palette.dart';
import '../../data/order_service.dart';
import '../../data/vendor_service.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/vendor_constants.dart';
import '../auth/auth_locale.dart';

class VendorShopDetailsPage extends ConsumerStatefulWidget {
  final String shopId;

  const VendorShopDetailsPage({
    super.key,
    required this.shopId,
  });

  @override
  ConsumerState<VendorShopDetailsPage> createState() =>
      _VendorShopDetailsPageState();
}

class _VendorShopDetailsPageState
    extends ConsumerState<VendorShopDetailsPage> {
  final _vendor = VendorService();
  final _orderService = OrderService();

 Map<String, dynamic>? _shop;
List<Map<String, dynamic>> _products = [];

List<Map<String, dynamic>> _publicShopReviews = [];

  Map<String, dynamic> _shopReviewSummary = {};
  Map<String, dynamic>? _myShopReview;

  bool _loading = true;
  bool _signedIn = false;
  bool _canReviewShop = false;
bool _deletingShopReview = false;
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

    try {
      final shopResponse =
          await _vendor.getPublicShop(
        widget.shopId,
      );

      if (!mounted) return;

      if (shopResponse.statusCode != 200 ||
          shopResponse.data is! Map) {
        setState(() {
          _error = _t(
            'Shop not found',
            'المحل غير موجود',
          );

          _loading = false;
        });

        return;
      }

      final shopData =
          Map<String, dynamic>.from(
        shopResponse.data as Map,
      );

      final shop =
          shopData['shop'] is Map
              ? Map<String, dynamic>.from(
                  shopData['shop'] as Map,
                )
              : null;

      final products =
          (shopData['products'] as List? ??
                  const [])
              .whereType<Map>()
              .map(
                (product) =>
                    Map<String, dynamic>.from(
                  product,
                ),
              )
              .toList();

     Map<String, dynamic> summary = {};
Map<String, dynamic>? myReview;

List<Map<String, dynamic>> publicReviews = [];

      bool signedIn = false;
      bool canReview = false;

      /*
       * تحميل متوسط وعدد تقييمات المحل.
       * هذا المسار عام ولا يحتاج تسجيل دخول.
       */
      try {
        final summaryResponse =
            await _orderService
                .getPublicShopReviewSummary(
          widget.shopId,
        );

        if (summaryResponse.statusCode == 200 &&
            summaryResponse.data is Map) {
          final responseData =
              Map<String, dynamic>.from(
            summaryResponse.data as Map,
          );

          if (responseData['summary'] is Map) {
            summary =
                Map<String, dynamic>.from(
              responseData['summary']
                  as Map,
            );
          }
        }
      } catch (_) {
        /*
         * لا نمنع عرض المحل إذا فشل
         * تحميل ملخص التقييمات.
         */
      }
      /*
       * تحميل تقييمات جميع المستخدمين:
       * visitor / family / student
       */
      try {
        final reviewsResponse =
            await _orderService
                .getPublicShopReviews(
          widget.shopId,
          limit: 100,
        );

        if (reviewsResponse.statusCode == 200 &&
            reviewsResponse.data is Map) {
          final reviewsData =
              Map<String, dynamic>.from(
            reviewsResponse.data as Map,
          );

          final rawReviews =
              reviewsData['reviews'];

          if (rawReviews is List) {
            publicReviews = rawReviews
                .whereType<Map>()
                .map(
                  (review) =>
                      Map<String, dynamic>.from(
                    review,
                  ),
                )
                .toList();
          }
        }
      } catch (_) {
        /*
         * لا نمنع عرض المحل إذا فشل
         * تحميل قائمة التقييمات.
         */
      }
      /*
       * تحميل تقييم المستخدم الحالي
       * ومعرفة هل يحق له التقييم.
       */
      try {
        final token =
            await _token();

        if (token != null &&
            token.isNotEmpty) {
          signedIn = true;

          final reviewResponse =
              await _orderService
                  .getCustomerShopReview(
            token,
            widget.shopId,
          );

          if (reviewResponse.statusCode == 200 &&
              reviewResponse.data is Map) {
            final reviewData =
                Map<String, dynamic>.from(
              reviewResponse.data as Map,
            );

            canReview =
                reviewData['canReview'] ==
                    true;

            if (reviewData['review'] is Map) {
              myReview =
                  Map<String, dynamic>.from(
                reviewData['review']
                    as Map,
              );
            }

            if (reviewData['summary'] is Map) {
              summary =
                  Map<String, dynamic>.from(
                reviewData['summary']
                    as Map,
              );
            }
          }
        }
      } catch (_) {
        /*
         * لا نمنع عرض المحل إذا لم يكن
         * المستخدم مسجلًا أو انتهت الجلسة.
         */
      }

      if (!mounted) return;

      setState(() {
        _shop = shop;
        _products = products;
_publicShopReviews =
    publicReviews;
        _shopReviewSummary =
            summary;

        _myShopReview =
            myReview;

        _signedIn =
            signedIn;

        _canReviewShop =
            canReview;

        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = _t(
          'Could not load the shop.',
          'تعذر تحميل المحل.',
        );

        _loading = false;
      });
    }
  }


  Future<void> _deleteShopReview() async {
  final currentReview =
      _myShopReview;

  if (currentReview == null) {
    return;
  }

  final confirmed =
      await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(
          _t(
            'Delete review?',
            'حذف التقييم؟',
          ),
        ),
        content: Text(
          _t(
            'Your shop rating and comment will be permanently deleted.',
            'سيتم حذف تقييمك وتعليقك على المحل نهائيًا.',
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
            style:
                FilledButton.styleFrom(
              backgroundColor:
                  Colors.red,
              foregroundColor:
                  Colors.white,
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

  if (confirmed != true) {
    return;
  }

  final token =
      await _token();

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

  final reviewId =
      _readString(
    currentReview,
    ['id'],
  );

  setState(() {
    _deletingShopReview = true;
  });

  try {
    final response =
        await _orderService
            .deleteCustomerShopReview(
      token,
      widget.shopId,
    );

    if (!mounted) return;

    if (response.statusCode == 200 &&
        response.data is Map) {
      final data =
          Map<String, dynamic>.from(
        response.data as Map,
      );

      setState(() {
        _myShopReview = null;
        _deletingShopReview = false;

        if (data['summary'] is Map) {
          _shopReviewSummary =
              Map<String, dynamic>.from(
            data['summary'] as Map,
          );
        }

        _publicShopReviews.removeWhere(
          (review) =>
              _readString(
                review,
                ['id'],
              ) ==
              reviewId,
        );
      });

      _showMessage(
        _t(
          'Your review was deleted successfully.',
          'تم حذف تقييمك بنجاح.',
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
      _deletingShopReview = false;
    });

    _showMessage(
      message ??
          _t(
            'Could not delete the review.',
            'تعذر حذف التقييم.',
          ),
      error: true,
    );
  } catch (_) {
    if (!mounted) return;

    setState(() {
      _deletingShopReview = false;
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

  Future<void> _openShopReviewDialog() async {
    if (!_canReviewShop) {
      _showMessage(
        _t(
         'Please sign in to rate this shop.',
'يرجى تسجيل الدخول لتقييم هذا المحل.',
        ),
        error: true,
      );

      return;
    }

    int selectedRating =
        _myShopReview == null
            ? 0
            : _readInt(
                _myShopReview!,
                ['rating'],
              );

    final commentController =
        TextEditingController(
      text: _myShopReview == null
          ? ''
          : _readString(
              _myShopReview!,
              ['comment'],
            ),
    );

    final previousVendorReply =
        _myShopReview == null
            ? ''
            : _readString(
                _myShopReview!,
                [
                  'vendorReply',
                  'vendor_reply',
                ],
              );

    try {
      final saved =
          await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          bool saving = false;

          return StatefulBuilder(
            builder: (
              context,
              setDialogState,
            ) {
              final palette =
                  context.palette;

              return AlertDialog(
                title: Text(
                  _myShopReview == null
                      ? _t(
                          'Rate this shop',
                          'تقييم المحل',
                        )
                      : _t(
                          'Edit shop review',
                          'تعديل تقييم المحل',
                        ),
                ),
                content: SizedBox(
                  width: 430,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize:
                          MainAxisSize.min,
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t(
                            'How was your experience with this shop?',
                            'كيف كانت تجربتك مع هذا المحل؟',
                          ),
                          style: TextStyle(
                            color:
                                palette.textSecondary,
                            fontWeight:
                                FontWeight.w600,
                          ),
                        ),

                        const SizedBox(
                          height: 12,
                        ),

                        _editableStars(
                          rating:
                              selectedRating,
                          onChanged:
                              saving
                                  ? null
                                  : (value) {
                                      setDialogState(
                                        () {
                                          selectedRating =
                                              value;
                                        },
                                      );
                                    },
                        ),

                        const SizedBox(
                          height: 14,
                        ),

                        TextField(
                          controller:
                              commentController,
                          enabled:
                              !saving,
                          maxLines:
                              4,
                          maxLength:
                              2000,
                          decoration:
                              InputDecoration(
                            labelText: _t(
                              'Comment (optional)',
                              'التعليق (اختياري)',
                            ),
                            hintText: _t(
                              'Write your experience with the shop.',
                              'اكتب تجربتك مع المحل.',
                            ),
                            border:
                                const OutlineInputBorder(),
                          ),
                        ),

                        if (previousVendorReply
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
                                AppSurface
                                    .accentCard(
                              context,
                              palette.primary,
                              radius: 14,
                            ),
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment
                                      .start,
                              children: [
                                Text(
                                  _t(
                                    'Shop reply',
                                    'رد المحل',
                                  ),
                                  style:
                                      TextStyle(
                                    color: palette
                                        .textPrimary,
                                    fontWeight:
                                        FontWeight
                                            .w800,
                                  ),
                                ),
                                const SizedBox(
                                  height: 5,
                                ),
                                Text(
                                  previousVendorReply,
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
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed:
                        saving
                            ? null
                            : () {
                                Navigator.of(
                                  dialogContext,
                                ).pop(
                                  false,
                                );
                              },
                    child: Text(
                      _t(
                        'Cancel',
                        'إلغاء',
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed:
                        saving
                            ? null
                            : () async {
                                if (selectedRating <
                                        1 ||
                                    selectedRating >
                                        5) {
                                  _showMessage(
                                    _t(
                                      'Please select a rating from 1 to 5.',
                                      'يرجى اختيار تقييم من 1 إلى 5.',
                                    ),
                                    error:
                                        true,
                                  );

                                  return;
                                }

                                final token =
                                    await _token();

                                if (token ==
                                        null ||
                                    token
                                        .isEmpty) {
                                  _showMessage(
                                    _t(
                                      'Please sign in again.',
                                      'يرجى تسجيل الدخول مرة أخرى.',
                                    ),
                                    error:
                                        true,
                                  );

                                  return;
                                }

                                setDialogState(
                                  () {
                                    saving =
                                        true;
                                  },
                                );

                                try {
                                  final response =
                                      await _orderService
                                          .saveCustomerShopReview(
                                    token,
                                    widget
                                        .shopId,
                                    rating:
                                        selectedRating,
                                    comment:
                                        commentController
                                            .text,
                                  );

                                  if (!mounted) {
                                    return;
                                  }

                                  if (response
                                              .statusCode ==
                                          200 &&
                                      response.data
                                          is Map) {
                                    final data =
                                        Map<String,
                                                dynamic>.from(
                                      response.data
                                          as Map,
                                    );

                                    setState(
                                      () {
                                        _canReviewShop =
                                            data['canReview'] ==
                                                true;

                                        if (data['review']
                                            is Map) {
                                          _myShopReview =
                                              Map<String,
                                                      dynamic>.from(
                                            data['review']
                                                as Map,
                                          );
                                        }

                                        if (data['summary']
                                            is Map) {
                                          _shopReviewSummary =
                                              Map<String,
                                                      dynamic>.from(
                                            data['summary']
                                                as Map,
                                          );
                                        }
                                      },
                                    );

                                    if (dialogContext
                                        .mounted) {
                                      Navigator.of(
                                        dialogContext,
                                      ).pop(
                                        true,
                                      );
                                    }

                                    return;
                                  }

                                  final message =
                                      response.data
                                              is Map
                                          ? (response.data
                                                      as Map)[
                                                  'error']
                                              ?.toString()
                                          : null;

                                  setDialogState(
                                    () {
                                      saving =
                                          false;
                                    },
                                  );

                                  _showMessage(
                                    message ??
                                        _t(
                                          'Could not save the shop review.',
                                          'تعذر حفظ تقييم المحل.',
                                        ),
                                    error:
                                        true,
                                  );
                                } catch (_) {
                                  setDialogState(
                                    () {
                                      saving =
                                          false;
                                    },
                                  );

                                  _showMessage(
                                    _t(
                                      'A network error occurred.',
                                      'حدث خطأ في الاتصال.',
                                    ),
                                    error:
                                        true,
                                  );
                                }
                              },
                    icon:
                        saving
                            ? const SizedBox(
                                width:
                                    18,
                                height:
                                    18,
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
                      _myShopReview ==
                              null
                          ? _t(
                              'Submit review',
                              'إرسال التقييم',
                            )
                          : _t(
                              'Save changes',
                              'حفظ التعديلات',
                            ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      );

      if (saved == true) {
        _showMessage(
          _myShopReview == null
              ? _t(
                  'Shop review submitted successfully.',
                  'تم إرسال تقييم المحل بنجاح.',
                )
              : _t(
                  'Shop review saved successfully.',
                  'تم حفظ تقييم المحل بنجاح.',
                ),
        );
      }
    } finally {
      commentController.dispose();
    }
  }

  void _openProductDetails(
    Map<String, dynamic> product,
  ) {
    final shop =
        _shop;

    if (shop == null) {
      return;
    }

    context.push(
      '/vendor-product',
      extra: {
        'product':
            Map<String, dynamic>.from(
          product,
        ),
        'shop':
            Map<String, dynamic>.from(
          shop,
        ),
      },
    );
  }

  Future<void> _openPhone(
    String phone,
  ) async {
    final cleanedPhone =
        phone.replaceAll(
      RegExp(r'[^\d+]'),
      '',
    );

    if (cleanedPhone.isEmpty) {
      _showMessage(
        _t(
          'Invalid phone number',
          'رقم الهاتف غير صالح',
        ),
        error: true,
      );

      return;
    }

    final uri =
        Uri(
      scheme: 'tel',
      path: cleanedPhone,
    );

    try {
      final opened =
          await launchUrl(
        uri,
        mode:
            LaunchMode.externalApplication,
      );

      if (!opened) {
        _showMessage(
          _t(
            'Could not open the phone app',
            'تعذر فتح تطبيق الاتصال',
          ),
          error: true,
        );
      }
    } catch (_) {
      _showMessage(
        _t(
          'Could not open the phone app',
          'تعذر فتح تطبيق الاتصال',
        ),
        error: true,
      );
    }
  }

  Future<void> _openWebsite(
    String website,
  ) async {
    var normalizedWebsite =
        website.trim();

    if (normalizedWebsite.isEmpty) {
      _showMessage(
        _t(
          'Invalid website address',
          'رابط الموقع الإلكتروني غير صالح',
        ),
        error: true,
      );

      return;
    }

    if (!normalizedWebsite
            .startsWith('http://') &&
        !normalizedWebsite
            .startsWith('https://')) {
      normalizedWebsite =
          'https://$normalizedWebsite';
    }

    final uri =
        Uri.tryParse(
      normalizedWebsite,
    );

    if (uri == null ||
        !uri.hasScheme ||
        uri.host.isEmpty) {
      _showMessage(
        _t(
          'Invalid website address',
          'رابط الموقع الإلكتروني غير صالح',
        ),
        error: true,
      );

      return;
    }

    try {
      final opened =
          await launchUrl(
        uri,
        mode:
            LaunchMode.externalApplication,
      );

      if (!opened) {
        _showMessage(
          _t(
            'Could not open the website',
            'تعذر فتح الموقع الإلكتروني',
          ),
          error: true,
        );
      }
    } catch (_) {
      _showMessage(
        _t(
          'Could not open the website',
          'تعذر فتح الموقع الإلكتروني',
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

    const accent =
        Color(0xFF0D9488);

    final name =
        _isArabic &&
                (_shop?['nameAr'] ?? '')
                    .toString()
                    .isNotEmpty
            ? _shop!['nameAr']
                .toString()
            : (_shop?['nameEn'] ?? '')
                .toString();

    final description =
        _isArabic &&
                (_shop?['descriptionAr'] ??
                        '')
                    .toString()
                    .isNotEmpty
            ? _shop!['descriptionAr']
                .toString()
            : (_shop?['descriptionEn'] ??
                    '')
                .toString();

    final openingHours =
        (_shop?['openingHours'] ?? '')
            .toString();

    final phone =
        (_shop?['phone'] ?? '')
            .toString();

    final websiteUrl =
        (_shop?['websiteUrl'] ?? '')
            .toString();

    return Scaffold(
      backgroundColor:
          palette.background,
      appBar: AppBar(
        title: Text(
          _t(
            'Local shop',
            'محل محلي',
          ),
        ),
        backgroundColor:
            palette.background,
        foregroundColor:
            palette.textPrimary,
        elevation:
            0,
      ),
      body:
          _loading
              ? const Center(
                  child:
                      CircularProgressIndicator(),
                )
              : _error != null
                  ? Center(
                      child:
                          Text(
                        _error!,
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh:
                          _load,
                      child: ListView(
                        padding:
                            const EdgeInsets
                                .fromLTRB(
                          20,
                          8,
                          20,
                          24,
                        ),
                        children: [
                          if ((_shop?[
                                          'coverImageUrl'] ??
                                      '')
                                  .toString()
                                  .isNotEmpty)
                            ClipRRect(
                              borderRadius:
                                  BorderRadius
                                      .circular(
                                20,
                              ),
                              child:
                                  CachedNetworkImage(
                                imageUrl:
                                    _shop![
                                            'coverImageUrl']
                                        .toString(),
                                height:
                                    180,
                                width:
                                    double.infinity,
                                fit:
                                    BoxFit.cover,
                              ),
                            ),

                          const SizedBox(
                            height: 16,
                          ),

                          Text(
                            name,
                            style:
                                TextStyle(
                              color: palette
                                  .textPrimary,
                              fontSize:
                                  24,
                              fontWeight:
                                  FontWeight
                                      .w800,
                            ),
                          ),

                          const SizedBox(
                            height: 6,
                          ),

                          Row(
                            children: [
                              Container(
                                padding:
                                    const EdgeInsets
                                        .all(
                                  6,
                                ),
                                decoration:
                                    BoxDecoration(
                                  color:
                                      vendorShopTypeColor(
                                    (_shop?[
                                                'shopType'] ??
                                            'other')
                                        .toString(),
                                  ),
                                  borderRadius:
                                      BorderRadius
                                          .circular(
                                    8,
                                  ),
                                ),
                                child:
                                    Icon(
                                  vendorShopTypeIcon(
                                    (_shop?[
                                                'shopType'] ??
                                            'other')
                                        .toString(),
                                  ),
                                  color:
                                      Colors.white,
                                  size:
                                      18,
                                ),
                              ),
                              const SizedBox(
                                width: 8,
                              ),
                              Text(
                                vendorShopTypeLabel(
                                  (_shop?[
                                              'shopType'] ??
                                          'other')
                                      .toString(),
                                  _isArabic,
                                ),
                                style:
                                    TextStyle(
                                  color: palette
                                      .textSecondary,
                                ),
                              ),
                            ],
                          ),

                          if (description
                              .isNotEmpty) ...[
                            const SizedBox(
                              height: 12,
                            ),
                            Text(
                              description,
                              style:
                                  TextStyle(
                                color: palette
                                    .textSecondary,
                                height:
                                    1.45,
                              ),
                            ),
                          ],

                          if (openingHours
                              .isNotEmpty) ...[
                            const SizedBox(
                              height: 12,
                            ),
                            Row(
                              crossAxisAlignment:
                                  CrossAxisAlignment
                                      .start,
                              children: [
                                Icon(
                                  Icons
                                      .schedule_rounded,
                                  size:
                                      18,
                                  color: palette
                                      .textMuted,
                                ),
                                const SizedBox(
                                  width: 8,
                                ),
                                Expanded(
                                  child:
                                      Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment
                                            .start,
                                    children: [
                                      Text(
                                        _t(
                                          'Opening hours',
                                          'ساعات العمل',
                                        ),
                                        style:
                                            TextStyle(
                                          color: palette
                                              .textPrimary,
                                          fontSize:
                                              12,
                                          fontWeight:
                                              FontWeight
                                                  .w700,
                                        ),
                                      ),
                                      const SizedBox(
                                        height:
                                            2,
                                      ),
                                      Text(
                                        openingHours,
                                        style:
                                            TextStyle(
                                          color: palette
                                              .textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],

                          if (phone
                              .isNotEmpty) ...[
                            const SizedBox(
                              height: 12,
                            ),
                            Row(
                              crossAxisAlignment:
                                  CrossAxisAlignment
                                      .start,
                              children: [
                                Icon(
                                  Icons
                                      .phone_rounded,
                                  size:
                                      18,
                                  color: palette
                                      .textMuted,
                                ),
                                const SizedBox(
                                  width: 8,
                                ),
                                Expanded(
                                  child:
                                      Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment
                                            .start,
                                    children: [
                                      Text(
                                        _t(
                                          'Phone (optional)',
                                          'الهاتف (اختياري)',
                                        ),
                                        style:
                                            TextStyle(
                                          color: palette
                                              .textPrimary,
                                          fontSize:
                                              12,
                                          fontWeight:
                                              FontWeight
                                                  .w700,
                                        ),
                                      ),
                                      const SizedBox(
                                        height:
                                            2,
                                      ),
                                      InkWell(
                                        onTap:
                                            () {
                                          _openPhone(
                                            phone,
                                          );
                                        },
                                        borderRadius:
                                            BorderRadius
                                                .circular(
                                          6,
                                        ),
                                        child:
                                            Padding(
                                          padding:
                                              const EdgeInsets
                                                  .symmetric(
                                            vertical:
                                                4,
                                          ),
                                          child:
                                              Text(
                                            phone,
                                            style:
                                                const TextStyle(
                                              color:
                                                  accent,
                                              fontWeight:
                                                  FontWeight.w600,
                                              decoration:
                                                  TextDecoration.underline,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],

                          if (websiteUrl
                              .isNotEmpty) ...[
                            const SizedBox(
                              height: 12,
                            ),
                            Row(
                              crossAxisAlignment:
                                  CrossAxisAlignment
                                      .start,
                              children: [
                                Icon(
                                  Icons
                                      .language_rounded,
                                  size:
                                      18,
                                  color: palette
                                      .textMuted,
                                ),
                                const SizedBox(
                                  width: 8,
                                ),
                                Expanded(
                                  child:
                                      Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment
                                            .start,
                                    children: [
                                      Text(
                                        _t(
                                          'Website (optional)',
                                          'الموقع الإلكتروني (اختياري)',
                                        ),
                                        style:
                                            TextStyle(
                                          color: palette
                                              .textPrimary,
                                          fontSize:
                                              12,
                                          fontWeight:
                                              FontWeight
                                                  .w700,
                                        ),
                                      ),
                                      const SizedBox(
                                        height:
                                            2,
                                      ),
                                      InkWell(
                                        onTap:
                                            () {
                                          _openWebsite(
                                            websiteUrl,
                                          );
                                        },
                                        borderRadius:
                                            BorderRadius
                                                .circular(
                                          6,
                                        ),
                                        child:
                                            Padding(
                                          padding:
                                              const EdgeInsets
                                                  .symmetric(
                                            vertical:
                                                4,
                                          ),
                                          child:
                                              Text(
                                            websiteUrl,
                                            style:
                                                const TextStyle(
                                              color:
                                                  accent,
                                              fontWeight:
                                                  FontWeight.w600,
                                              decoration:
                                                  TextDecoration.underline,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],

                          

                          Text(
                            _t(
                              'Products & prices',
                              'المنتجات والأسعار',
                            ),
                            style:
                                TextStyle(
                              color: palette
                                  .textPrimary,
                              fontSize:
                                  18,
                              fontWeight:
                                  FontWeight
                                      .w800,
                            ),
                          ),

                          const SizedBox(
                            height: 4,
                          ),

                          Text(
                            _t(
                              'Browse the products available from this shop.',
                              'تصفح المنتجات المتوفرة من هذا المحل.',
                            ),
                            style:
                                TextStyle(
                              color: palette
                                  .textMuted,
                              fontSize:
                                  12,
                            ),
                          ),

                          const SizedBox(
                            height: 12,
                          ),

                          if (_products
                              .isEmpty)
                            Padding(
                              padding:
                                  const EdgeInsets
                                      .symmetric(
                                vertical:
                                    24,
                              ),
                              child:
                                  Text(
                                _t(
                                  'No products listed yet.',
                                  'لا توجد منتجات بعد.',
                                ),
                                style:
                                    TextStyle(
                                  color: palette
                                      .textMuted,
                                ),
                              ),
                            )
                          else
                            ..._products.map(
                              (
                                product,
                              ) {
                                final title =
                                    _isArabic &&
                                            (product['nameAr'] ??
                                                    '')
                                                .toString()
                                                .isNotEmpty
                                        ? product['nameAr']
                                            .toString()
                                        : (product['nameEn'] ??
                                                '')
                                            .toString();

                                final productDescription =
                                    _isArabic &&
                                            (product['descriptionAr'] ??
                                                    '')
                                                .toString()
                                                .isNotEmpty
                                        ? product['descriptionAr']
                                            .toString()
                                        : (product['descriptionEn'] ??
                                                '')
                                            .toString();

                                return InkWell(
                                  onTap:
                                      () {
                                    _openProductDetails(
                                      product,
                                    );
                                  },
                                  borderRadius:
                                      BorderRadius
                                          .circular(
                                    16,
                                  ),
                                  child:
                                      Container(
                                    margin:
                                        const EdgeInsets
                                            .only(
                                      bottom:
                                          10,
                                    ),
                                    padding:
                                        const EdgeInsets
                                            .all(
                                      14,
                                    ),
                                    decoration:
                                        AppSurface
                                            .card(
                                      context,
                                      radius:
                                          16,
                                    ),
                                    child:
                                        Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment
                                              .start,
                                      children: [
                                        if ((product['imageUrl'] ??
                                                    '')
                                                .toString()
                                                .isNotEmpty)
                                          ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(
                                              10,
                                            ),
                                            child:
                                                CachedNetworkImage(
                                              imageUrl:
                                                  product['imageUrl']
                                                      .toString(),
                                              width:
                                                  56,
                                              height:
                                                  56,
                                              fit:
                                                  BoxFit.cover,
                                            ),
                                          )
                                        else
                                          Container(
                                            width:
                                                56,
                                            height:
                                                56,
                                            decoration:
                                                BoxDecoration(
                                              color:
                                                  palette.surfaceMuted,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                10,
                                              ),
                                            ),
                                            child:
                                                Icon(
                                              Icons
                                                  .inventory_2_outlined,
                                              color:
                                                  palette.textMuted,
                                            ),
                                          ),

                                        const SizedBox(
                                          width:
                                              12,
                                        ),

                                        Expanded(
                                          child:
                                              Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                title,
                                                style:
                                                    TextStyle(
                                                  color:
                                                      palette.textPrimary,
                                                  fontWeight:
                                                      FontWeight.w700,
                                                ),
                                              ),
                                              if (productDescription
                                                  .isNotEmpty)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    top:
                                                        4,
                                                  ),
                                                  child:
                                                      Text(
                                                    productDescription,
                                                    style:
                                                        TextStyle(
                                                      color:
                                                          palette.textMuted,
                                                      fontSize:
                                                          12,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),

                                        const SizedBox(
                                          width:
                                              8,
                                        ),

                                        Row(
                                          mainAxisSize:
                                              MainAxisSize
                                                  .min,
                                          children: [
                                            Text(
                                              '${product['price']} '
                                              '${product['currency'] ?? 'ILS'}',
                                              style:
                                                  const TextStyle(
                                                color:
                                                    accent,
                                                fontWeight:
                                                    FontWeight.w800,
                                                fontSize:
                                                    16,
                                              ),
                                            ),
                                            const SizedBox(
                                              width:
                                                  6,
                                            ),
                                            Icon(
                                              _isArabic
                                                  ? Icons.chevron_left_rounded
                                                  : Icons.chevron_right_rounded,
                                              color:
                                                  palette.textMuted,
                                              size:
                                                  22,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),

                            const SizedBox(
  height: 22,
),

_shopReviewsCard(
  context,
),
                        ],
                      ),
                    ),
    );
  }

  Widget _shopReviewsCard(
  BuildContext context,
) {
  final palette =
      context.palette;

  final reviewCount =
      _readInt(
    _shopReviewSummary,
    ['reviewCount'],
  );

  final averageRating =
      _readDouble(
    _shopReviewSummary,
    ['averageRating'],
  );

  final hasMyReview =
      _myShopReview != null;

  final myReviewId =
      hasMyReview
          ? _readString(
              _myShopReview!,
              ['id'],
            )
          : '';

  final myRating =
      hasMyReview
          ? _readInt(
              _myShopReview!,
              ['rating'],
            )
          : 0;

  final myComment =
      hasMyReview
          ? _readString(
              _myShopReview!,
              ['comment'],
            )
          : '';

  final vendorReply =
      hasMyReview
          ? _readString(
              _myShopReview!,
              [
                'vendorReply',
                'vendor_reply',
              ],
            )
          : '';

  /*
   * تقييم المستخدم الحالي يظهر في
   * قسم Your review، لذلك نحذفه من
   * قائمة باقي المستخدمين حتى لا يتكرر.
   */
  final otherReviews =
      _publicShopReviews.where(
    (review) {
      final reviewId =
          _readString(
        review,
        ['id'],
      );

      if (myReviewId.isEmpty) {
        return true;
      }

      return reviewId != myReviewId;
    },
  ).toList();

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
              Icons.storefront_rounded,
              color: palette.primary,
            ),
            const SizedBox(
              width: 9,
            ),
            Expanded(
              child: Text(
                _t(
                  'Shop rating',
                  'تقييم المحل',
                ),
                style: TextStyle(
                  color:
                      palette.textPrimary,
                  fontSize: 18,
                  fontWeight:
                      FontWeight.w800,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(
          height: 12,
        ),

        Wrap(
          crossAxisAlignment:
              WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 6,
          children: [
            _readOnlyStars(
              averageRating,
            ),
            Text(
              reviewCount == 0
                  ? _t(
                      'No ratings yet',
                      'لا توجد تقييمات بعد',
                    )
                  : '${averageRating.toStringAsFixed(1)} '
                      '($reviewCount ${_t('reviews', 'تقييم')})',
              style: TextStyle(
                color:
                    palette.textSecondary,
                fontWeight:
                    FontWeight.w700,
              ),
            ),
          ],
        ),

        if (hasMyReview) ...[
          const Divider(
            height: 28,
          ),

          Text(
            _t(
              'Your review',
              'تقييمك',
            ),
            style: TextStyle(
              color:
                  palette.textPrimary,
              fontWeight:
                  FontWeight.w800,
            ),
          ),

          const SizedBox(
            height: 7,
          ),

          _readOnlyStars(
            myRating.toDouble(),
          ),

          if (myComment.isNotEmpty) ...[
            const SizedBox(
              height: 8,
            ),
            Text(
              myComment,
              style: TextStyle(
                color:
                    palette.textSecondary,
              ),
            ),
          ],

          if (vendorReply.isNotEmpty) ...[
            const SizedBox(
              height: 12,
            ),

            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.all(
                12,
              ),
              decoration:
                  AppSurface.accentCard(
                context,
                palette.primary,
                radius: 14,
              ),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    _t(
                      'Shop reply',
                      'رد المحل',
                    ),
                    style: TextStyle(
                      color: palette
                          .textPrimary,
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
                          .textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],

        const SizedBox(
          height: 14,
        ),

        if (_canReviewShop)
  Column(
    children: [
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed:
              _deletingShopReview
                  ? null
                  : _openShopReviewDialog,
          icon: Icon(
            hasMyReview
                ? Icons.edit_rounded
                : Icons.star_rounded,
          ),
          label: Text(
            hasMyReview
                ? _t(
                    'Edit my review',
                    'تعديل تقييمي',
                  )
                : _t(
                    'Rate this shop',
                    'تقييم المحل',
                  ),
          ),
        ),
      ),

      if (hasMyReview) ...[
        const SizedBox(
          height: 8,
        ),

        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            style:
                OutlinedButton.styleFrom(
              foregroundColor:
                  Colors.red,
              side: const BorderSide(
                color: Colors.red,
              ),
            ),
            onPressed:
                _deletingShopReview
                    ? null
                    : _deleteShopReview,
            icon: _deletingShopReview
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
              _deletingShopReview
                  ? _t(
                      'Deleting...',
                      'جارٍ الحذف...',
                    )
                  : _t(
                      'Delete my review',
                      'حذف تقييمي',
                    ),
            ),
          ),
        ),
      ],
    ],
  )
        else
          Container(
            width: double.infinity,
            padding:
                const EdgeInsets.all(
              12,
            ),
            decoration:
                AppSurface.accentCard(
              context,
              palette.primary,
              radius: 14,
            ),
            child: Text(
             _signedIn
    ? _t(
        'Could not load your review access. Pull down to refresh.',
        'تعذر تحميل إمكانية التقييم. اسحب للأسفل للتحديث.',
      )
    : _t(
        'Sign in to rate this shop.',
        'سجّل الدخول لتقييم هذا المحل.',
      ),
              style: TextStyle(
                color:
                    palette.textSecondary,
                fontSize: 13,
              ),
            ),
          ),

        if (otherReviews.isNotEmpty) ...[
          const Divider(
            height: 32,
          ),

          Text(
            hasMyReview
                ? _t(
                    'Other customer reviews',
                    'تقييمات المستخدمين الآخرين',
                  )
                : _t(
                    'Customer reviews',
                    'تقييمات المستخدمين',
                  ),
            style: TextStyle(
              color:
                  palette.textPrimary,
              fontSize: 17,
              fontWeight:
                  FontWeight.w800,
            ),
          ),

          const SizedBox(
            height: 12,
          ),

          ...otherReviews.map(
            (review) =>
                _publicShopReviewCard(
              context,
              review,
            ),
          ),
        ],
      ],
    ),
  );
}


Widget _publicShopReviewCard(
  BuildContext context,
  Map<String, dynamic> review,
) {
  final palette =
      context.palette;

  final customerName =
      _readString(
    review,
    ['customerName'],
    fallback: _t(
      'Visitor',
      'زائر',
    ),
  );

  final customerRole =
      _readString(
    review,
    ['customerRole'],
    fallback: 'visitor',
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

  return Container(
    width: double.infinity,
    margin:
        const EdgeInsets.only(
      bottom: 12,
    ),
    padding:
        const EdgeInsets.all(
      14,
    ),
    decoration:
        AppSurface.accentCard(
      context,
      palette.primary,
      radius: 16,
    ),
    child: Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor:
                  palette.primary,
              child: const Icon(
                Icons.person_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),

            const SizedBox(
              width: 10,
            ),

            Expanded(
              child: Text(
                customerName,
                style: TextStyle(
                  color:
                      palette.textPrimary,
                  fontWeight:
                      FontWeight.w800,
                ),
              ),
            ),

            Container(
              padding:
                  const EdgeInsets.symmetric(
                horizontal: 9,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color:
                    palette.surfaceMuted,
                borderRadius:
                    BorderRadius.circular(
                  20,
                ),
              ),
              child: Text(
                _customerRoleLabel(
                  customerRole,
                ),
                style: TextStyle(
                  color:
                      palette.textSecondary,
                  fontSize: 11,
                  fontWeight:
                      FontWeight.w700,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(
          height: 10,
        ),

        _readOnlyStars(
          rating.toDouble(),
        ),

        if (comment.isNotEmpty) ...[
          const SizedBox(
            height: 8,
          ),

          Text(
            comment,
            style: TextStyle(
              color:
                  palette.textSecondary,
              height: 1.4,
            ),
          ),
        ],

        if (vendorReply.isNotEmpty) ...[
          const SizedBox(
            height: 12,
          ),

          Container(
            width: double.infinity,
            padding:
                const EdgeInsets.all(
              10,
            ),
            decoration: BoxDecoration(
              color:
                  palette.surfaceMuted,
              borderRadius:
                  BorderRadius.circular(
                12,
              ),
            ),
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  _t(
                    'Shop reply',
                    'رد المحل',
                  ),
                  style: TextStyle(
                    color:
                        palette.textPrimary,
                    fontSize: 12,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),

                const SizedBox(
                  height: 4,
                ),

                Text(
                  vendorReply,
                  style: TextStyle(
                    color:
                        palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

String _customerRoleLabel(
  String role,
) {
  switch (role.toLowerCase()) {
    case 'student':
      return _t(
        'Student',
        'طالب',
      );

    case 'family':
      return _t(
        'Family',
        'عائلة',
      );

    case 'visitor':
      return _t(
        'Visitor',
        'زائر',
      );

    default:
      return role.isEmpty
          ? _t(
              'Visitor',
              'زائر',
            )
          : role;
  }
}

  Widget _editableStars({
    required int rating,
    required ValueChanged<int>?
        onChanged,
  }) {
    return Wrap(
      spacing:
          2,
      children:
          List.generate(
        5,
        (
          index,
        ) {
          final value =
              index + 1;

          return IconButton(
            tooltip:
                '$value',
            padding:
                EdgeInsets.zero,
            constraints:
                const BoxConstraints(
              minWidth:
                  42,
              minHeight:
                  42,
            ),
            onPressed:
                onChanged == null
                    ? null
                    : () {
                        onChanged(
                          value,
                        );
                      },
            icon:
                Icon(
              value <= rating
                  ? Icons
                      .star_rounded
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

  Widget _readOnlyStars(
    double rating,
  ) {
    return Row(
      mainAxisSize:
          MainAxisSize.min,
      children:
          List.generate(
        5,
        (
          index,
        ) {
          final starValue =
              index + 1;

          IconData icon;

          if (rating >=
              starValue) {
            icon =
                Icons.star_rounded;
          } else if (rating >=
              starValue - 0.5) {
            icon =
                Icons.star_half_rounded;
          } else {
            icon =
                Icons.star_border_rounded;
          }

          return Icon(
            icon,
            color:
                Colors.amber,
            size:
                22,
          );
        },
      ),
    );
  }

  void _showMessage(
    String message, {
    bool error = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content:
              Text(
            message,
          ),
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

  static double _readDouble(
    Map<String, dynamic> data,
    List<String> keys, {
    double fallback = 0,
  }) {
    for (final key in keys) {
      final value =
          data[key];

      if (value is num) {
        return value.toDouble();
      }

      final parsed =
          double.tryParse(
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