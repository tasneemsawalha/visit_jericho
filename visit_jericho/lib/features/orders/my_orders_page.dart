import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../reviews/customer_order_review_page.dart';
import '../../core/app_palette.dart';
import '../../data/order_service.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/navigation_helpers.dart';
import '../auth/auth_locale.dart';

class MyOrdersPage extends ConsumerStatefulWidget {
  const MyOrdersPage({super.key});

  @override
  ConsumerState<MyOrdersPage> createState() =>
      _MyOrdersPageState();
}

class _MyOrdersPageState
    extends ConsumerState<MyOrdersPage> {
  final _orderService = OrderService();

  List<Map<String, dynamic>> _orders = [];

  bool _loading = true;
  String? _error;
  String _filter = 'all';

  String? _openingOrderId;
  String? _cancellingOrderId;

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
    _loadOrders();
  }

  Future<String?> _token() async {
    final prefs =
        await SharedPreferences.getInstance();

    return prefs.getString(
      'access_token',
    );
  }

  Future<void> _loadOrders() async {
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
          await _orderService.listMyOrders(
        token,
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
                'Could not load your orders.',
                'تعذر تحميل طلباتك.',
              );
        });

        return;
      }

      final data =
          Map<String, dynamic>.from(
        response.data as Map,
      );

      final rawOrders =
          data['orders'];

      final orders = rawOrders is List
          ? rawOrders
              .whereType<Map>()
              .map(
                (item) =>
                    Map<String, dynamic>.from(
                  item,
                ),
              )
              .toList()
          : <Map<String, dynamic>>[];

      setState(() {
        _orders = orders;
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
      get _visibleOrders {
    if (_filter == 'all') {
      return _orders;
    }

    return _orders.where(
      (order) {
        final status = _readString(
          order,
          ['status'],
        );

        if (_filter == 'active') {
          return status == 'pending' ||
              status == 'accepted' ||
              status == 'preparing' ||
              status == 'ready' ||
              status ==
                  'out_for_delivery';
        }

        if (_filter == 'completed') {
          return status == 'completed';
        }

        if (_filter == 'cancelled') {
          return status == 'cancelled' ||
              status == 'canceled' ||
              status == 'rejected';
        }

        return true;
      },
    ).toList();
  }

  Future<void> _openOrder(
    Map<String, dynamic> order,
  ) async {
    final orderId = _readString(
      order,
      ['id', 'orderId', 'order_id'],
    );

    if (orderId.isEmpty) {
      return;
    }

    final token = await _token();

    if (token == null ||
        token.isEmpty) {
      return;
    }

    setState(() {
      _openingOrderId = orderId;
    });

    try {
      final response =
          await _orderService.getMyOrder(
        token,
        orderId,
      );

      if (!mounted) return;

      setState(() {
        _openingOrderId = null;
      });

      if (response.statusCode != 200 ||
          response.data is! Map) {
        _showMessage(
          _t(
            'Could not load order details.',
            'تعذر تحميل تفاصيل الطلب.',
          ),
          error: true,
        );
        return;
      }

      final data =
          Map<String, dynamic>.from(
        response.data as Map,
      );

      final rawOrder =
          data['order'];

      if (rawOrder is Map) {
        await _showDetailsSheet(
          Map<String, dynamic>.from(
            rawOrder,
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _openingOrderId = null;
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

  Future<void> _cancelOrder(
    Map<String, dynamic> order,
  ) async {
    final orderId = _readString(
      order,
      ['id', 'orderId', 'order_id'],
    );

    if (orderId.isEmpty) {
      return;
    }

    final reasonController =
        TextEditingController();

    final confirmed =
        await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(
            Icons.cancel_outlined,
            color: Colors.red,
          ),
          title: Text(
            _t(
              'Cancel order?',
              'إلغاء الطلب؟',
            ),
          ),
          content: TextField(
            controller:
                reasonController,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: _t(
                'Reason (optional)',
                'سبب الإلغاء (اختياري)',
              ),
              hintText: _t(
                'Tell the shop why you are cancelling.',
                'اكتب سبب إلغاء الطلب.',
              ),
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
                  'Back',
                  'رجوع',
                ),
              ),
            ),
            FilledButton(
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
              child: Text(
                _t(
                  'Cancel order',
                  'إلغاء الطلب',
                ),
              ),
            ),
          ],
        );
      },
    );

    final reason =
        reasonController.text.trim();

    reasonController.dispose();

    if (confirmed != true) {
      return;
    }

    final token = await _token();

    if (token == null ||
        token.isEmpty) {
      return;
    }

    setState(() {
      _cancellingOrderId =
          orderId;
    });

    try {
      final response =
          await _orderService.cancelMyOrder(
        token,
        orderId,
        reason:
            reason.isEmpty
                ? null
                : reason,
      );

      if (!mounted) return;

      setState(() {
        _cancellingOrderId =
            null;
      });

      if (response.statusCode == 200) {
        _showMessage(
          _t(
            'Order cancelled successfully.',
            'تم إلغاء الطلب بنجاح.',
          ),
        );

        await _loadOrders();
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
              'The order could not be cancelled.',
              'تعذر إلغاء الطلب.',
            ),
        error: true,
      );
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _cancellingOrderId =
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

    Future<void> _openReviewPage(
    Map<String, dynamic> order,
  ) async {
    final orderId = _readString(
      order,
      [
        'id',
        'orderId',
        'order_id',
      ],
    );

    final orderNumber = _readString(
      order,
      [
        'orderNumber',
        'order_number',
      ],
      fallback: orderId,
    );

    if (orderId.isEmpty) {
      return;
    }

    final changed =
        await Navigator.of(context)
            .push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            CustomerOrderReviewPage(
          orderId: orderId,
          orderNumber: orderNumber,
        ),
      ),
    );

    if (
      changed == true &&
      mounted
    ) {
      await _loadOrders();
    }
  }

  Future<void> _showDetailsSheet(
    Map<String, dynamic> order,
  ) {
    final items = _readMapList(
      order,
      [
        'items',
        'orderItems',
        'order_items',
      ],
    );

    final orderNumber =
        _readString(
      order,
      [
        'orderNumber',
        'order_number',
      ],
      fallback: _readString(
        order,
        ['id'],
      ),
    );

    final status = _readString(
      order,
      ['status'],
      fallback: 'pending',
    );
final refundStatus = _readString(
  order,
  [
    'refundStatus',
    'refund_status',
  ],
  fallback: 'none',
).toLowerCase();

final displayStatus =
    refundStatus == 'refunded'
        ? 'refunded'
        : status;
    final shopNameEn =
        _readString(
      order,
      [
        'shopNameEn',
        'shop_name_en',
      ],
    );

    final shopNameAr =
        _readString(
      order,
      [
        'shopNameAr',
        'shop_name_ar',
      ],
    );

    final shopName =
        _isArabic &&
                shopNameAr.isNotEmpty
            ? shopNameAr
            : shopNameEn;

    final fulfillment =
        _readString(
      order,
      [
        'fulfillmentType',
        'fulfillment_type',
      ],
    );

    final payment = _readString(
      order,
      [
        'paymentMethod',
        'payment_method',
      ],
    );

    final address = _readString(
      order,
      [
        'deliveryAddress',
        'delivery_address',
      ],
    );

    final notes = _readString(
      order,
      [
        'customerNotes',
        'customer_notes',
      ],
    );
final rejectionReason =
    _readString(
  order,
  [
    'rejectionReason',
    'rejection_reason',
  ],
);
    final cancellationReason =
        _readString(
      order,
      [
        'cancellationReason',
        'cancellation_reason',
      ],
    );

    final subtotal = _readDouble(
      order,
      ['subtotal'],
    );

    final deliveryFee = _readDouble(
      order,
      [
        'deliveryFee',
        'delivery_fee',
      ],
    );

    final total = _readDouble(
      order,
      ['total'],
    );

    final currency = _readString(
      order,
      ['currency'],
      fallback: 'ILS',
    );

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor:
          Colors.transparent,
      builder: (sheetContext) {
        final palette =
            sheetContext.palette;

        return FractionallySizedBox(
          heightFactor: 0.90,
          child: Container(
            decoration: BoxDecoration(
              color:
                  palette.background,
              borderRadius:
                  const BorderRadius
                      .vertical(
                top:
                    Radius.circular(26),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  Container(
                    width: 48,
                    height: 5,
                    margin:
                        const EdgeInsets
                            .only(
                      top: 10,
                      bottom: 8,
                    ),
                    decoration:
                        BoxDecoration(
                      color:
                          palette.border,
                      borderRadius:
                          BorderRadius
                              .circular(
                        999,
                      ),
                    ),
                  ),

                  Padding(
                    padding:
                        const EdgeInsets
                            .fromLTRB(
                      20,
                      6,
                      10,
                      10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _t(
                              'Order #$orderNumber',
                              'الطلب #$orderNumber',
                            ),
                            style:
                                TextStyle(
                              color: palette
                                  .textPrimary,
                              fontSize: 21,
                              fontWeight:
                                  FontWeight
                                      .w800,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            Navigator.of(
                              sheetContext,
                            ).pop();
                          },
                          icon:
                              const Icon(
                            Icons
                                .close_rounded,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: ListView(
                      padding:
                          const EdgeInsets
                              .fromLTRB(
                        20,
                        4,
                        20,
                        24,
                      ),
                      children: [
                        Row(
                          children: [
                            _statusChip(
                              sheetContext,
                              displayStatus,
                            ),
                            const Spacer(),
                            if (shopName
                                .isNotEmpty)
                              Text(
                                shopName,
                                style:
                                    TextStyle(
                                  color: palette
                                      .textSecondary,
                                  fontWeight:
                                      FontWeight
                                          .w700,
                                ),
                              ),
                          ],
                        ),

                        const SizedBox(
                          height: 16,
                        ),

                        _detailsCard(
                          sheetContext,
                          title: _t(
                            'Order information',
                            'معلومات الطلب',
                          ),
                          icon:
                              Icons.receipt_long_outlined,
                          children: [
                           _detailRow(
  sheetContext,
  _t(
    'Status',
    'الحالة',
  ),
  _statusLabel(
    displayStatus,
  ),
),
                            _detailRow(
                              sheetContext,
                              _t(
                                'Receiving',
                                'الاستلام',
                              ),
                              _fulfillmentLabel(
                                fulfillment,
                              ),
                            ),
                            _detailRow(
                              sheetContext,
                              _t(
                                'Payment',
                                'الدفع',
                              ),
                              _paymentLabel(
                                payment,
                              ),
                            ),
                            if (address
                                .isNotEmpty)
                              _detailRow(
                                sheetContext,
                                _t(
                                  'Address',
                                  'العنوان',
                                ),
                                address,
                              ),
                            if (notes
                                .isNotEmpty)
                              _detailRow(
                                sheetContext,
                                _t(
                                  'Notes',
                                  'الملاحظات',
                                ),
                                notes,
                              ),
                            if (rejectionReason
    .isNotEmpty)
  _detailRow(
    sheetContext,
    _t(
      'Rejection reason',
      'سبب الرفض',
    ),
    rejectionReason,
  ),

if (cancellationReason
    .isNotEmpty)
  _detailRow(
    sheetContext,
    _t(
      'Cancellation reason',
      'سبب الإلغاء',
    ),
    cancellationReason,
  ),
                          ],
                        ),

                        const SizedBox(
                          height: 14,
                        ),

                        _detailsCard(
                          sheetContext,
                          title: _t(
                            'Products',
                            'المنتجات',
                          ),
                          icon:
                              Icons.inventory_2_outlined,
                          children: items.isEmpty
                              ? [
                                  Text(
                                    _t(
                                      'Product details are unavailable.',
                                      'تفاصيل المنتجات غير متوفرة.',
                                    ),
                                  ),
                                ]
                              : items.map(
                                  (item) {
                                    final nameAr =
                                        _readString(
                                      item,
                                      [
                                        'productNameAr',
                                        'product_name_ar',
                                        'nameAr',
                                        'name_ar',
                                      ],
                                    );

                                    final nameEn =
                                        _readString(
                                      item,
                                      [
                                        'productNameEn',
                                        'product_name_en',
                                        'nameEn',
                                        'name_en',
                                      ],
                                      fallback:
                                          _t(
                                        'Product',
                                        'منتج',
                                      ),
                                    );

                                    final name =
                                        _isArabic &&
                                                nameAr
                                                    .isNotEmpty
                                            ? nameAr
                                            : nameEn;

                                    final quantity =
                                        _readInt(
                                      item,
                                      ['quantity'],
                                    );

                                    final lineTotal =
                                        _readDouble(
                                      item,
                                      [
                                        'lineTotal',
                                        'line_total',
                                      ],
                                    );

                                    return Padding(
                                      padding:
                                          const EdgeInsets
                                              .only(
                                        bottom:
                                            10,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child:
                                                Text(
                                              '$name × $quantity',
                                            ),
                                          ),
                                          Text(
                                            '${_formatPrice(lineTotal)} $currency',
                                            style:
                                                TextStyle(
                                              color: palette
                                                  .textPrimary,
                                              fontWeight:
                                                  FontWeight
                                                      .w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ).toList(),
                        ),

                        const SizedBox(
                          height: 14,
                        ),

                        _detailsCard(
                          sheetContext,
                          title: _t(
                            'Payment summary',
                            'ملخص السعر',
                          ),
                          icon:
                              Icons.payments_outlined,
                          children: [
                            _detailRow(
                              sheetContext,
                              _t(
                                'Subtotal',
                                'المجموع الفرعي',
                              ),
                              '${_formatPrice(subtotal)} $currency',
                            ),
                            _detailRow(
                              sheetContext,
                              _t(
                                'Delivery fee',
                                'رسوم التوصيل',
                              ),
                              deliveryFee == 0
                                  ? _t(
                                      'Free',
                                      'مجاني',
                                    )
                                  : '${_formatPrice(deliveryFee)} $currency',
                            ),
                            const Divider(),
                            _detailRow(
                              sheetContext,
                              _t(
                                'Total',
                                'المجموع النهائي',
                              ),
                              '${_formatPrice(total)} $currency',
                              bold: true,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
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

    final orders =
        _visibleOrders;

    return AppScaffold(
      appBar: AppBar(
        backgroundColor:
            palette.background,
        foregroundColor:
            palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor:
            Colors.transparent,
        leading: IconButton(
          onPressed: () {
            safeBack(
              context,
              fallbackRoute:
                  '/home?tab=4',
            );
          },
          icon: const Icon(
            Icons.arrow_back_rounded,
          ),
        ),
        title: Text(
          _t(
            'My Orders',
            'طلباتي',
          ),
        ),
        actions: [
          IconButton(
            onPressed:
                _loading
                    ? null
                    : _loadOrders,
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
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh:
              _loadOrders,
          child: ListView(
            padding:
                const EdgeInsets.fromLTRB(
              18,
              10,
              18,
              28,
            ),
            children: [
              _filters(context),

              const SizedBox(
                height: 16,
              ),

              if (_loading)
                const Padding(
                  padding:
                      EdgeInsets.all(
                    50,
                  ),
                  child: Center(
                    child:
                        CircularProgressIndicator(),
                  ),
                )
              else if (_error != null)
                _errorCard(context)
              else if (orders.isEmpty)
                _emptyCard(context)
              else
                ...orders.map(
                  (order) => Padding(
                    padding:
                        const EdgeInsets
                            .only(
                      bottom: 12,
                    ),
                    child: _orderCard(
                      context,
                      order,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filters(
    BuildContext context,
  ) {
    final filters = [
      'all',
      'active',
      'completed',
      'cancelled',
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
                    _filter == filter,
                onSelected: (_) {
                  setState(() {
                    _filter = filter;
                  });
                },
                label: Text(
                  filter == 'all'
                      ? _t(
                          'All',
                          'الكل',
                        )
                      : filter == 'active'
                          ? _t(
                              'Active',
                              'قيد التنفيذ',
                            )
                          : filter ==
                                  'completed'
                              ? _t(
                                  'Completed',
                                  'مكتملة',
                                )
                              : _t(
                                  'Cancelled',
                                  'ملغية',
                                ),
                ),
              ),
            );
          },
        ).toList(),
      ),
    );
  }

  Widget _orderCard(
    BuildContext context,
    Map<String, dynamic> order,
  ) {
    final palette =
        context.palette;

    final orderId = _readString(
      order,
      ['id', 'orderId', 'order_id'],
    );

    final orderNumber =
        _readString(
      order,
      [
        'orderNumber',
        'order_number',
      ],
      fallback: orderId,
    );

    final status = _readString(
      order,
      ['status'],
      fallback: 'pending',
    );
final refundStatus = _readString(
  order,
  [
    'refundStatus',
    'refund_status',
  ],
  fallback: 'none',
).toLowerCase();

final displayStatus =
    refundStatus == 'refunded'
        ? 'refunded'
        : status;
    final shopNameAr =
        _readString(
      order,
      [
        'shopNameAr',
        'shop_name_ar',
      ],
    );

    final shopNameEn =
        _readString(
      order,
      [
        'shopNameEn',
        'shop_name_en',
      ],
      fallback: _t(
        'Local shop',
        'محل محلي',
      ),
    );

    final shopName =
        _isArabic &&
                shopNameAr.isNotEmpty
            ? shopNameAr
            : shopNameEn;

    final fulfillment =
        _readString(
      order,
      [
        'fulfillmentType',
        'fulfillment_type',
      ],
    );

    final total = _readDouble(
      order,
      ['total'],
    );

    final currency = _readString(
      order,
      ['currency'],
      fallback: 'ILS',
    );

    final createdAt = _readString(
      order,
      [
        'createdAt',
        'created_at',
      ],
    );


    final rejectionReason =
    _readString(
  order,
  [
    'rejectionReason',
    'rejection_reason',
  ],
);

    final isOpening =
        _openingOrderId == orderId;

    final isCancelling =
        _cancellingOrderId == orderId;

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
              Expanded(
                child: Text(
                  _t(
                    'Order #$orderNumber',
                    'الطلب #$orderNumber',
                  ),
                  style: TextStyle(
                    color:
                        palette.textPrimary,
                    fontSize: 17,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),
              ),
              _statusChip(
                context,
                displayStatus,
              ),
            ],
          ),

          const SizedBox(
            height: 12,
          ),

          Text(
            shopName,
            style: TextStyle(
              color:
                  palette.textPrimary,
              fontWeight:
                  FontWeight.w700,
            ),
          ),

          const SizedBox(
            height: 8,
          ),

          Row(
            children: [
              Icon(
                fulfillment ==
                        'delivery'
                    ? Icons
                        .delivery_dining_rounded
                    : Icons
                        .storefront_rounded,
                size: 19,
                color:
                    palette.primary,
              ),
              const SizedBox(
                width: 7,
              ),
              Text(
                _fulfillmentLabel(
                  fulfillment,
                ),
                style: TextStyle(
                  color:
                      palette.textSecondary,
                ),
              ),
              const Spacer(),
              Text(
                '${_formatPrice(total)} $currency',
                style: TextStyle(
                  color:
                      palette.primary,
                  fontSize: 17,
                  fontWeight:
                      FontWeight.w900,
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 10,
          ),

          if (displayStatus != 'refunded' &&
    status != 'rejected' &&
    status != 'cancelled' &&
    status != 'canceled')
            ClipRRect(
              borderRadius:
                  BorderRadius.circular(
                999,
              ),
              child:
                  LinearProgressIndicator(
                value:
                    _statusProgress(
                  status,
                ),
                minHeight: 7,
              ),
            ),

          const SizedBox(
            height: 8,
          ),

          Text(
            _formatDate(createdAt),
            style: TextStyle(
              color:
                  palette.textMuted,
              fontSize: 11,
            ),
          ),
if (
  status == 'rejected' &&
  rejectionReason.isNotEmpty
) ...[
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
        BoxDecoration(
      color:
          Colors.red.withValues(
        alpha: 0.08,
      ),
      borderRadius:
          BorderRadius.circular(
        14,
      ),
      border: Border.all(
        color:
            Colors.red.withValues(
          alpha: 0.25,
        ),
      ),
    ),
    child: Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.info_outline_rounded,
          color: Colors.red,
          size: 20,
        ),
        const SizedBox(
          width: 8,
        ),
        Expanded(
          child: Text(
            _t(
              'Rejection reason: $rejectionReason',
              'سبب الرفض: $rejectionReason',
            ),
            style: TextStyle(
              color:
                  palette.textPrimary,
              fontWeight:
                  FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  ),
],
          const SizedBox(
            height: 14,
          ),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed:
                    isOpening
                        ? null
                        : () {
                            _openOrder(
                              order,
                            );
                          },
                icon: isOpening
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child:
                            CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(
                        Icons
                            .visibility_outlined,
                      ),
                label: Text(
                  _t(
                    'Details',
                    'التفاصيل',
                  ),
                ),
              ),
              if (
  status == 'completed' &&
  displayStatus != 'refunded'
)
  OutlinedButton.icon(
                  onPressed: () {
                    _openReviewPage(
                      order,
                    );
                  },
                  icon: const Icon(
                    Icons.star_outline_rounded,
                  ),
                  label: Text(
                    _t(
                     'Rate products',
'تقييم المنتجات',
                    ),
                  ),
                ),
              if (status == 'pending')
                OutlinedButton.icon(
                  onPressed:
                      isCancelling
                          ? null
                          : () {
                              _cancelOrder(
                                order,
                              );
                            },
                  icon: isCancelling
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child:
                              CircularProgressIndicator(
                            strokeWidth:
                                2,
                          ),
                        )
                      : const Icon(
                          Icons
                              .cancel_outlined,
                        ),
                  label: Text(
                    _t(
                      'Cancel order',
                      'إلغاء الطلب',
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusChip(
    BuildContext context,
    String status,
  ) {
    final color =
        _statusColor(status);

    return Container(
      padding:
          const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(
          alpha: 0.12,
        ),
        borderRadius:
            BorderRadius.circular(
          999,
        ),
      ),
      child: Text(
        _statusLabel(status),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight:
              FontWeight.w800,
        ),
      ),
    );
  }

  Widget _detailsCard(
    BuildContext context, {
    required String title,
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
        radius: 18,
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
                width: 8,
              ),
              Text(
                title,
                style: TextStyle(
                  color:
                      palette.textPrimary,
                  fontSize: 16,
                  fontWeight:
                      FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(
            height: 13,
          ),
          ...children,
        ],
      ),
    );
  }

  Widget _detailRow(
    BuildContext context,
    String label,
    String value, {
    bool bold = false,
  }) {
    final palette =
        context.palette;

    return Padding(
      padding:
          const EdgeInsets.only(
        bottom: 9,
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: TextStyle(
                color:
                    palette.textMuted,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color:
                    palette.textPrimary,
                fontWeight:
                    bold
                        ? FontWeight.w900
                        : FontWeight.w600,
              ),
            ),
          ),
        ],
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
          const EdgeInsets.all(
        28,
      ),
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
            onPressed:
                _loadOrders,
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
          const EdgeInsets.all(
        36,
      ),
      decoration:
          AppSurface.card(
        context,
        radius: 20,
      ),
      child: Column(
        children: [
          Icon(
            Icons.receipt_long_outlined,
            color:
                palette.textMuted,
            size: 50,
          ),
          const SizedBox(
            height: 12,
          ),
          Text(
            _t(
              'No orders found',
              'لا توجد طلبات',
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

  double _statusProgress(
    String status,
  ) {
    switch (status) {
      case 'pending':
        return 0.15;
      case 'accepted':
        return 0.35;
      case 'preparing':
        return 0.55;
      case 'ready':
        return 0.75;
      case 'out_for_delivery':
        return 0.90;
      case 'completed':
        return 1;
      default:
        return 0;
    }
  }

  String _statusLabel(
    String status,
  ) {
    switch (status) {
      case 'pending':
        return _t(
          'Pending',
          'بانتظار المراجعة',
        );
      case 'accepted':
        return _t(
          'Accepted',
          'تم القبول',
        );
      case 'preparing':
        return _t(
          'Preparing',
          'قيد التجهيز',
        );
      case 'ready':
        return _t(
          'Ready',
          'جاهز',
        );
      case 'out_for_delivery':
        return _t(
          'Out for delivery',
          'خرج للتوصيل',
        );
      case 'completed':
        return _t(
          'Completed',
          'مكتمل',
        );

        case 'refunded':
  return _t(
    'Refunded',
    'تم استرجاع المبلغ',
  );
      case 'rejected':
        return _t(
          'Rejected',
          'مرفوض',
        );
      case 'cancelled':
      case 'canceled':
        return _t(
          'Cancelled',
          'ملغي',
        );
      default:
        return status;
    }
  }

  Color _statusColor(
    String status,
  ) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'accepted':
        return Colors.blue;
      case 'preparing':
        return Colors.deepPurple;
      case 'ready':
        return Colors.teal;
      case 'out_for_delivery':
        return Colors.indigo;
      case 'completed':
        return Colors.green;

        case 'refunded':
  return Colors.orange;
      case 'rejected':
      case 'cancelled':
      case 'canceled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _fulfillmentLabel(
    String value,
  ) {
    if (value == 'delivery') {
      return _t(
        'Delivery',
        'توصيل',
      );
    }

    return _t(
      'Pickup from shop',
      'استلام من المحل',
    );
  }

  String _paymentLabel(
    String value,
  ) {
    switch (value) {
      case 'cash_on_delivery':
        return _t(
          'Cash on delivery',
          'نقدًا عند التوصيل',
        );
      case 'cash_on_pickup':
        return _t(
          'Cash on pickup',
          'نقدًا عند الاستلام',
        );
      default:
        return value;
    }
  }

  String _formatPrice(
    double value,
  ) {
    if (value ==
        value.roundToDouble()) {
      return value
          .toInt()
          .toString();
    }

    return value
        .toStringAsFixed(2);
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

    final hour = local.hour
        .toString()
        .padLeft(2, '0');

    final minute = local.minute
        .toString()
        .padLeft(2, '0');

    return '$day/$month/${local.year} '
        '$hour:$minute';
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

  static List<Map<String, dynamic>>
      _readMapList(
    Map<String, dynamic> data,
    List<String> keys,
  ) {
    for (final key in keys) {
      final value = data[key];

      if (value is List) {
        return value
            .whereType<Map>()
            .map(
              (item) =>
                  Map<String, dynamic>.from(
                item,
              ),
            )
            .toList();
      }
    }

    return [];
  }
}