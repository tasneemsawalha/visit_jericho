import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/app_palette.dart';
import '../../data/order_service.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/app_top_controls.dart';
import '../auth/auth_locale.dart';
import 'vendor_page_header.dart';
class VendorOrdersPage extends ConsumerStatefulWidget {
  const VendorOrdersPage({
    super.key,
  });

  @override
  ConsumerState<VendorOrdersPage> createState() =>
      _VendorOrdersPageState();
}

class _VendorOrdersPageState
    extends ConsumerState<VendorOrdersPage> {
  final _orderService = OrderService();

  List<Map<String, dynamic>> _orders = [];

  bool _loading = true;
  String? _error;

  String _filter = 'all';
  String? _updatingOrderId;
  String? _openingOrderId;

  int _openCount = 0;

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
          'Authentication token is missing.',
          'بيانات تسجيل الدخول غير موجودة.',
        );
      });

      return;
    }

    try {
      final ordersResponse =
          await _orderService.listVendorOrders(
        token,
        status:
            _filter == 'all'
                ? null
                : _filter,
      );

      final countResponse =
          await _orderService
              .getVendorOpenOrderCount(
        token,
      );

      if (!mounted) return;

      if (ordersResponse.statusCode != 200 ||
          ordersResponse.data is! Map) {
        final message =
            ordersResponse.data is Map
                ? (ordersResponse.data
                            as Map)['error']
                        ?.toString()
                : null;

        setState(() {
          _loading = false;
          _error = message ??
              _t(
                'Could not load orders.',
                'تعذر تحميل الطلبات.',
              );
        });

        return;
      }

      final responseData =
          Map<String, dynamic>.from(
        ordersResponse.data as Map,
      );

      final rawOrders =
          responseData['orders'];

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

      var openCount = 0;

      if (countResponse.statusCode == 200 &&
          countResponse.data is Map) {
        openCount = _readInt(
          Map<String, dynamic>.from(
            countResponse.data as Map,
          ),
          ['count'],
        );
      }

      setState(() {
        _orders = orders;
        _openCount = openCount;
        _loading = false;
      });
    } catch (error) {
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

  Future<void> _changeFilter(
    String value,
  ) async {
    if (_filter == value) {
      return;
    }

    setState(() {
      _filter = value;
    });

    await _load();
  }

  Future<void> _updateStatus(
    Map<String, dynamic> order,
    String status, {
    String? reason,
  }) async {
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
      _updatingOrderId = orderId;
    });

    try {
      final response =
          await _orderService
              .updateVendorOrderStatus(
        token,
        orderId,
        status: status,
        reason: reason,
      );

      if (!mounted) return;

      setState(() {
        _updatingOrderId = null;
      });

      if (response.statusCode == 200) {
        _showMessage(
          _t(
            'Order status updated.',
            'تم تحديث حالة الطلب.',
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
              'Could not update the order.',
              'تعذر تحديث الطلب.',
            ),
        error: true,
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _updatingOrderId = null;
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

  Future<void> _confirmCashReceived(
  Map<String, dynamic> order, {
  BuildContext? sheetContext,
}) async {
  final orderId = _readString(
    order,
    [
      'id',
      'orderId',
      'order_id',
    ],
  );

  if (orderId.isEmpty) {
    return;
  }

  final confirmed =
      await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        icon: const Icon(
          Icons.payments_rounded,
          color: Colors.green,
        ),
        title: Text(
          _t(
            'Confirm cash received?',
            'تأكيد استلام المبلغ؟',
          ),
        ),
        content: Text(
          _t(
            'Confirm only after you have actually received the cash from the customer.',
            'أكد فقط بعد استلام المبلغ النقدي فعليًا من الزبون.',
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
            onPressed: () {
              Navigator.of(
                dialogContext,
              ).pop(true);
            },
            icon: const Icon(
              Icons.check_rounded,
            ),
            label: Text(
              _t(
                'Confirm received',
                'تأكيد الاستلام',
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

  final token = await _token();

  if (
    token == null ||
    token.isEmpty
  ) {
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
    _updatingOrderId = orderId;
  });

  try {
    final response =
        await _orderService
            .confirmVendorCashReceived(
      token,
      orderId,
    );

    if (!mounted) return;

    setState(() {
      _updatingOrderId = null;
    });

    if (response.statusCode == 200) {
      if (
        sheetContext != null &&
        sheetContext.mounted
      ) {
        Navigator.of(
          sheetContext,
        ).pop();
      }

      _showMessage(
        _t(
          'Cash payment confirmed successfully.',
          'تم تأكيد استلام المبلغ النقدي.',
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
            'Could not confirm the cash payment.',
            'تعذر تأكيد استلام المبلغ.',
          ),
      error: true,
    );
  } catch (_) {
    if (!mounted) return;

    setState(() {
      _updatingOrderId = null;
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

Future<void> _confirmCashRefunded(
  Map<String, dynamic> order, {
  BuildContext? sheetContext,
}) async {
  final orderId = _readString(
    order,
    [
      'id',
      'orderId',
      'order_id',
    ],
  );

  if (orderId.isEmpty) {
    return;
  }

  final confirmed =
      await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        icon: const Icon(
          Icons.keyboard_return_rounded,
          color: Colors.orange,
        ),
        title: Text(
          _t(
            'Confirm cash refund?',
            'تأكيد إرجاع المبلغ؟',
          ),
        ),
        content: Text(
          _t(
            'Confirm only after you have actually returned the full cash amount to the customer. This amount will be deducted from your balance.',
            'أكد فقط بعد إعادة المبلغ النقدي كاملًا للزبون. سيتم خصم المبلغ من رصيدك.',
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
                  Colors.orange,
              foregroundColor:
                  Colors.white,
            ),
            onPressed: () {
              Navigator.of(
                dialogContext,
              ).pop(true);
            },
            icon: const Icon(
              Icons.keyboard_return_rounded,
            ),
            label: Text(
              _t(
                'Confirm refund',
                'تأكيد الاسترجاع',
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

  final token = await _token();

  if (
    token == null ||
    token.isEmpty
  ) {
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
    _updatingOrderId = orderId;
  });

  try {
    final response =
        await _orderService
            .confirmVendorCashRefunded(
      token,
      orderId,
    );

    if (!mounted) return;

    setState(() {
      _updatingOrderId = null;
    });

    if (response.statusCode == 200) {
      if (
        sheetContext != null &&
        sheetContext.mounted
      ) {
        Navigator.of(
          sheetContext,
        ).pop();
      }

      _showMessage(
        _t(
          'Cash refund confirmed successfully.',
          'تم تأكيد إعادة المبلغ النقدي.',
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
            'Could not confirm the cash refund.',
            'تعذر تأكيد إعادة المبلغ.',
          ),
      error: true,
    );
  } catch (_) {
    if (!mounted) return;

    setState(() {
      _updatingOrderId = null;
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

 Future<void> _rejectOrder(
  Map<String, dynamic> order,
) async {
  final controller =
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
            'Reject order?',
            'رفض الطلب؟',
          ),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: _t(
              'Rejection reason (required)',
              'سبب الرفض (مطلوب)',
            ),
            hintText: _t(
              'Example: Product unavailable',
              'مثال: المنتج غير متوفر',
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
                'Cancel',
                'إلغاء',
              ),
            ),
          ),

          ValueListenableBuilder<
              TextEditingValue>(
            valueListenable:
                controller,
            builder: (
              context,
              value,
              child,
            ) {
              final hasReason =
                  value.text
                      .trim()
                      .isNotEmpty;

              return FilledButton(
                style:
                    FilledButton.styleFrom(
                  backgroundColor:
                      Colors.red,
                  foregroundColor:
                      Colors.white,
                  disabledBackgroundColor:
                      Colors.red.withValues(
                    alpha: 0.35,
                  ),
                  disabledForegroundColor:
                      Colors.white70,
                ),
                onPressed: hasReason
                    ? () {
                        Navigator.of(
                          dialogContext,
                        ).pop(true);
                      }
                    : null,
                child: Text(
                  _t(
                    'Reject',
                    'رفض',
                  ),
                ),
              );
            },
          ),
        ],
      );
    },
  );

  final reason =
      controller.text.trim();

  controller.dispose();

  if (
    confirmed != true ||
    reason.isEmpty
  ) {
    return;
  }

  await _updateStatus(
    order,
    'rejected',
    reason: reason,
  );
}

  Future<void> _openOrderDetails(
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
          await _orderService
              .getVendorOrder(
        token,
        orderId,
      );

      if (!mounted) return;

      setState(() {
        _openingOrderId = null;
      });

      if (response.statusCode != 200 ||
          response.data is! Map) {
        final message =
            response.data is Map
                ? (response.data
                            as Map)['error']
                        ?.toString()
                : null;

        _showMessage(
          message ??
              _t(
                'Could not load order details.',
                'تعذر تحميل تفاصيل الطلب.',
              ),
          error: true,
        );

        return;
      }

      final responseData =
          Map<String, dynamic>.from(
        response.data as Map,
      );

      final rawOrder =
          responseData['order'];

      if (rawOrder is! Map) {
        return;
      }

      final fullOrder =
          Map<String, dynamic>.from(
        rawOrder,
      );

      await _showOrderDetailsSheet(
        fullOrder,
      );
    } catch (error) {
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

  Future<void> _showOrderDetailsSheet(
    Map<String, dynamic> order,
  ) {
    final items = _readMapList(
      order,
      ['items', 'orderItems', 'order_items'],
    );

    final status = _readString(
      order,
      ['status'],
      fallback: 'pending',
    );

    final orderNumber = _readString(
      order,
      [
        'orderNumber',
        'order_number',
        'number',
      ],
      fallback: _readString(
        order,
        ['id'],
      ),
    );

    final fulfillmentType =
        _readString(
      order,
      [
        'fulfillmentType',
        'fulfillment_type',
      ],
    );

   final paymentMethod = _readString(
  order,
  [
    'paymentMethod',
    'payment_method',
  ],
);

final paymentStatus = _readString(
  order,
  [
    'paymentStatus',
    'payment_status',
  ],
  fallback: 'pending',
).toLowerCase();

final refundStatus = _readString(
  order,
  [
    'refundStatus',
    'refund_status',
  ],
  fallback: 'none',
).toLowerCase();

final isCashPayment =
    paymentMethod ==
        'cash_on_pickup' ||
    paymentMethod ==
        'cash_on_delivery';

final canConfirmCash =
    isCashPayment &&
    paymentStatus != 'paid' &&
    refundStatus != 'refunded' &&
    (
      (
        paymentMethod ==
            'cash_on_pickup' &&
        (
          status == 'ready' ||
          status == 'completed'
        )
      ) ||
      (
        paymentMethod ==
            'cash_on_delivery' &&
        (
          status ==
              'out_for_delivery' ||
          status == 'completed'
        )
      )
    );


    final canConfirmCashRefund =
    isCashPayment &&
    paymentStatus == 'paid' &&
    status == 'completed' &&
    refundStatus != 'refunded' &&
    refundStatus != 'pending';

    final customerName = _readString(
      order,
      [
        'customerName',
        'customer_name',
      ],
      fallback: _t(
        'Customer',
        'الزبون',
      ),
    );

    final customerPhone = _readString(
      order,
      [
        'customerPhone',
        'customer_phone',
      ],
    );

    final deliveryAddress =
        _readString(
      order,
      [
        'deliveryAddress',
        'delivery_address',
      ],
    );


    final deliveryMapUrl =
    _extractMapUrl(
  deliveryAddress,
);

final deliveryAddressText =
    _addressWithoutUrl(
  deliveryAddress,
);

    final customerNotes = _readString(
      order,
      [
        'customerNotes',
        'customer_notes',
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

    final createdAt = _readString(
      order,
      [
        'createdAt',
        'created_at',
      ],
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
          heightFactor: 0.92,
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
                      8,
                      12,
                      12,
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
                        0,
                        20,
                        24,
                      ),
                      children: [
                        Row(
                          children: [
                            _statusChip(
                              sheetContext,
                              status,
                            ),
                            const Spacer(),
                            Text(
                              _formatDate(
                                createdAt,
                              ),
                              style:
                                  TextStyle(
                                color: palette
                                    .textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(
                          height: 14,
                        ),
                        _detailsCard(
                          sheetContext,
                          title: _t(
                            'Customer',
                            'الزبون',
                          ),
                          icon:
                              Icons.person_outline_rounded,
                          children: [
                            _detailRow(
                              sheetContext,
                              _t(
                                'Name',
                                'الاسم',
                              ),
                              customerName,
                            ),
                            if (customerPhone
                                .isNotEmpty)
                              _detailRow(
                                sheetContext,
                                _t(
                                  'Phone',
                                  'الهاتف',
                                ),
                                customerPhone,
                              ),
                            _detailRow(
                              sheetContext,
                              _t(
                                'Receiving',
                                'الاستلام',
                              ),
                              _fulfillmentLabel(
                                fulfillmentType,
                              ),
                            ),
                            _detailRow(
                              sheetContext,
                              _t(
                                'Payment',
                                'الدفع',
                              ),
                              _paymentLabel(
                                paymentMethod,
                              ),
                            ),
                            _detailRow(
  sheetContext,
  _t(
    'Payment status',
    'حالة الدفع',
  ),
  _paymentStatusLabel(
    paymentStatus,
    refundStatus,
  ),
),


                            if (deliveryAddress.isNotEmpty) ...[
  if (deliveryAddressText.isNotEmpty)
    _detailRow(
      sheetContext,
      _t(
        'Address',
        'العنوان',
      ),
      deliveryAddressText,
    ),

  if (deliveryMapUrl != null)
    Padding(
      padding: const EdgeInsets.only(
        top: 4,
        bottom: 8,
      ),
      child: Align(
        alignment:
            AlignmentDirectional.centerStart,
        child: OutlinedButton.icon(
          onPressed: () {
            _openLocation(
              deliveryMapUrl,
            );
          },
          icon: const Icon(
            Icons.map_outlined,
          ),
          label: Text(
            _t(
              'Open location',
              'فتح الموقع',
            ),
          ),
        ),
      ),
    ),
],
                            if (customerNotes
                                .isNotEmpty)
                              _detailRow(
                                sheetContext,
                                _t(
                                  'Notes',
                                  'الملاحظات',
                                ),
                                customerNotes,
                              ),
                            if (cancellationReason
                                .isNotEmpty)
                              _detailRow(
                                sheetContext,
                                _t(
                                  'Cancellation reason',
                                  'سبب الإلغاء أو الرفض',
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
                          children: [
                            if (items.isEmpty)
                              Text(
                                _t(
                                  'No product details available.',
                                  'تفاصيل المنتجات غير متوفرة.',
                                ),
                                style:
                                    TextStyle(
                                  color: palette
                                      .textMuted,
                                ),
                              )
                            else
                              ...items.map(
                                (item) {
                                  final name =
                                      _isArabic
                                              &&
                                              _readString(
                                                item,
                                                [
                                                  'productNameAr',
                                                  'product_name_ar',
                                                  'nameAr',
                                                  'name_ar',
                                                ],
                                              ).isNotEmpty
                                          ? _readString(
                                              item,
                                              [
                                                'productNameAr',
                                                'product_name_ar',
                                                'nameAr',
                                                'name_ar',
                                              ],
                                            )
                                          : _readString(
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
                                      bottom: 12,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child:
                                              Text(
                                            '$name × $quantity',
                                            style:
                                                TextStyle(
                                              color: palette
                                                  .textSecondary,
                                            ),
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
                              ),
                          ],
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
                              Icons.receipt_long_outlined,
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



                        if (
  paymentStatus == 'paid' &&
  refundStatus != 'refunded'
) ...[
  const SizedBox(height: 14),

  Container(
    width: double.infinity,
    padding:
        const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.green.withValues(
        alpha: 0.10,
      ),
      borderRadius:
          BorderRadius.circular(16),
      border: Border.all(
        color: Colors.green.withValues(
          alpha: 0.35,
        ),
      ),
    ),
    child: Row(
      children: [
        const Icon(
          Icons
              .check_circle_rounded,
          color: Colors.green,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            _t(
              'Payment received and added to your balance.',
              'تم استلام المبلغ وإضافته إلى رصيدك.',
            ),
          ),
        ),
      ],
    ),
  ),
],

if (
  refundStatus == 'refunded'
) ...[
  const SizedBox(height: 14),

  Container(
    width: double.infinity,
    padding:
        const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.orange.withValues(
        alpha: 0.10,
      ),
      borderRadius:
          BorderRadius.circular(16),
      border: Border.all(
        color: Colors.orange.withValues(
          alpha: 0.35,
        ),
      ),
    ),
    child: Row(
      children: [
        const Icon(
          Icons
              .keyboard_return_rounded,
          color: Colors.orange,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            _t(
              'This payment was refunded and deducted from your balance.',
              'تم استرجاع هذا المبلغ وخصمه من رصيدك.',
            ),
          ),
        ),
      ],
    ),
  ),
],

if (canConfirmCash) ...[
  const SizedBox(height: 14),

  SizedBox(
    width: double.infinity,
    child: FilledButton.icon(
      onPressed: () {
        _confirmCashReceived(
          order,
          sheetContext:
              sheetContext,
        );
      },
      icon: const Icon(
        Icons.payments_rounded,
      ),
      label: Text(
        _t(
          'Confirm cash received',
          'تأكيد استلام المبلغ',
        ),
      ),
    ),
  ),
],



if (canConfirmCashRefund) ...[
  const SizedBox(height: 10),

  SizedBox(
    width: double.infinity,
    child: OutlinedButton.icon(
      style:
          OutlinedButton.styleFrom(
        foregroundColor:
            Colors.orange,
        side: const BorderSide(
          color: Colors.orange,
        ),
      ),
      onPressed: () {
        _confirmCashRefunded(
          order,
          sheetContext:
              sheetContext,
        );
      },
      icon: const Icon(
        Icons.keyboard_return_rounded,
      ),
      label: Text(
        _t(
          'Confirm cash refund',
          'تأكيد إعادة المبلغ النقدي',
        ),
      ),
    ),
  ),
],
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
    'Orders',
    'الطلبات',
  ),
  isArabic: _isArabic,
),
            const SizedBox(height: 16),
            Container(
              padding:
                  const EdgeInsets.all(
                18,
              ),
              decoration:
                  AppSurface.accentCard(
                context,
                palette.primary,
                radius: 22,
              ),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    alignment:
                        Alignment.center,
                    decoration:
                        BoxDecoration(
                      color: palette.primary
                          .withValues(
                        alpha: 0.14,
                      ),
                      borderRadius:
                          BorderRadius
                              .circular(
                        16,
                      ),
                    ),
                    child: Icon(
                      Icons
                          .receipt_long_rounded,
                      color:
                          palette.primary,
                      size: 27,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment
                              .start,
                      children: [
                        Text(
                          '$_openCount',
                          style:
                              TextStyle(
                            color: palette
                                .textPrimary,
                            fontSize: 24,
                            fontWeight:
                                FontWeight
                                    .w900,
                          ),
                        ),
                        Text(
                          _t(
                            'Open orders require attention',
                            'طلبات مفتوحة تحتاج متابعة',
                          ),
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
              ),
            ),
            const SizedBox(height: 16),
            _filters(context),
            const SizedBox(height: 16),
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
            else if (_orders.isEmpty)
              _emptyCard(context)
            else
              ..._orders.map(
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
    );
  }

  Widget _filters(
    BuildContext context,
  ) {
    final filters = [
      'all',
      'pending',
      'accepted',
      'preparing',
      'ready',
      'out_for_delivery',
      'completed',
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
                  _changeFilter(filter);
                },
                label: Text(
                  filter == 'all'
                      ? _t(
                          'All',
                          'الكل',
                        )
                      : _statusLabel(
                          filter,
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

    final orderNumber = _readString(
      order,
      [
        'orderNumber',
        'order_number',
        'number',
      ],
      fallback: orderId,
    );

    final status = _readString(
      order,
      ['status'],
      fallback: 'pending',
    );

    final fulfillmentType =
        _readString(
      order,
      [
        'fulfillmentType',
        'fulfillment_type',
      ],
    );

    final paymentMethod = _readString(
  order,
  [
    'paymentMethod',
    'payment_method',
  ],
);

final paymentStatus = _readString(
  order,
  [
    'paymentStatus',
    'payment_status',
  ],
  fallback: 'pending',
).toLowerCase();

    final customerName = _readString(
      order,
      [
        'customerName',
        'customer_name',
      ],
      fallback: _t(
        'Customer',
        'الزبون',
      ),
    );

    final customerPhone = _readString(
      order,
      [
        'customerPhone',
        'customer_phone',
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

    final isUpdating =
        _updatingOrderId == orderId;

    final isOpening =
        _openingOrderId == orderId;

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
                status,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.person_outline_rounded,
                size: 19,
                color:
                    palette.textMuted,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  customerName,
                  style: TextStyle(
                    color:
                        palette.textSecondary,
                    fontWeight:
                        FontWeight.w600,
                  ),
                ),
              ),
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
          if (customerPhone.isNotEmpty) ...[
            const SizedBox(height: 7),
            Row(
              children: [
                Icon(
                  Icons.phone_outlined,
                  size: 18,
                  color:
                      palette.textMuted,
                ),
                const SizedBox(width: 7),
                Text(
                  customerPhone,
                  style: TextStyle(
                    color:
                        palette.textSecondary,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 7),
          Row(
            children: [
              Icon(
                fulfillmentType ==
                        'delivery'
                    ? Icons
                        .delivery_dining_rounded
                    : Icons
                        .storefront_rounded,
                size: 19,
                color:
                    palette.primary,
              ),
              const SizedBox(width: 7),
              Text(
                _fulfillmentLabel(
                  fulfillmentType,
                ),
                style: TextStyle(
                  color:
                      palette.textSecondary,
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
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed:
                    isOpening
                        ? null
                        : () {
                            _openOrderDetails(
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
              ..._statusActions(
  order,
  status,
  fulfillmentType,
  paymentMethod,
  paymentStatus,
  isUpdating,
),
            ],
          ),
        ],
      ),
    );
  }

 List<Widget> _statusActions(
  Map<String, dynamic> order,
  String status,
  String fulfillmentType,
  String paymentMethod,
  String paymentStatus,
  bool isUpdating,
) {
    if (isUpdating) {
      return [
        const Padding(
          padding:
              EdgeInsets.all(10),
          child: SizedBox(
            width: 20,
            height: 20,
            child:
                CircularProgressIndicator(
              strokeWidth: 2,
            ),
          ),
        ),
      ];
    }
    final isCashPayment =
    paymentMethod ==
        'cash_on_pickup' ||
    paymentMethod ==
        'cash_on_delivery';

final cashNotConfirmed =
    isCashPayment &&
    paymentStatus != 'paid';

    switch (status) {
      case 'pending':
        return [
          OutlinedButton.icon(
            onPressed: () {
              _rejectOrder(order);
            },
            icon: const Icon(
              Icons.close_rounded,
            ),
            label: Text(
              _t(
                'Reject',
                'رفض',
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: () {
              _updateStatus(
                order,
                'accepted',
              );
            },
            icon: const Icon(
              Icons.check_rounded,
            ),
            label: Text(
              _t(
                'Accept',
                'قبول',
              ),
            ),
          ),
        ];

      case 'accepted':
        return [
          FilledButton.icon(
            onPressed: () {
              _updateStatus(
                order,
                'preparing',
              );
            },
            icon: const Icon(
              Icons.kitchen_outlined,
            ),
            label: Text(
              _t(
                'Start preparing',
                'بدء التجهيز',
              ),
            ),
          ),
        ];

      case 'preparing':
        return [
          FilledButton.icon(
            onPressed: () {
              _updateStatus(
                order,
                'ready',
              );
            },
            icon: const Icon(
              Icons.inventory_rounded,
            ),
            label: Text(
              _t(
                'Mark ready',
                'جاهز',
              ),
            ),
          ),
        ];

      case 'ready':
        return [
          FilledButton.icon(
          onPressed:
    fulfillmentType != 'delivery' &&
            cashNotConfirmed
        ? null
        : () {
            _updateStatus(
              order,
              fulfillmentType ==
                      'delivery'
                  ? 'out_for_delivery'
                  : 'completed',
            );
          },
            icon: Icon(
              fulfillmentType ==
                      'delivery'
                  ? Icons
                      .delivery_dining_rounded
                  : Icons
                      .check_circle_outline_rounded,
            ),
          label: Text(
  fulfillmentType == 'delivery'
      ? _t(
          'Out for delivery',
          'خرج للتوصيل',
        )
      : cashNotConfirmed
          ? _t(
              'Confirm cash first',
              'أكد استلام الكاش أولًا',
            )
          : _t(
              'Complete',
              'مكتمل',
            ),
),
          ),
        ];

      case 'out_for_delivery':
        return [
          FilledButton.icon(
            onPressed:
    cashNotConfirmed
        ? null
        : () {
            _updateStatus(
              order,
              'completed',
            );
          },
            icon: const Icon(
              Icons
                  .check_circle_outline_rounded,
            ),
           label: Text(
  cashNotConfirmed
      ? _t(
          'Confirm cash first',
          'أكد استلام الكاش أولًا',
        )
      : _t(
          'Complete',
          'مكتمل',
        ),
),
          ),
        ];

      default:
        return [];
    }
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
          const EdgeInsets.all(16),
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
              const SizedBox(width: 8),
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
          const SizedBox(height: 13),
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
          const EdgeInsets.all(24),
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
            size: 42,
          ),
          const SizedBox(height: 10),
          Text(
            _error!,
            textAlign:
                TextAlign.center,
            style: TextStyle(
              color:
                  palette.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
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
            Icons.receipt_long_outlined,
            color:
                palette.textMuted,
            size: 48,
          ),
          const SizedBox(height: 12),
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
String? _extractMapUrl(String address) {
  final match = RegExp(
    r'https?://[^\s]+',
  ).firstMatch(address);

  return match?.group(0);
}

String _addressWithoutUrl(String address) {
  return address
      .replaceAll(
        RegExp(r'https?://[^\s]+'),
        '',
      )
      .trim();
}

Future<void> _openLocation(
  String url,
) async {
  final uri = Uri.tryParse(url);

  if (uri == null) {
    _showMessage(
      _t(
        'Invalid location link.',
        'رابط الموقع غير صالح.',
      ),
      error: true,
    );
    return;
  }

  try {
    final opened = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!opened && mounted) {
      _showMessage(
        _t(
          'Could not open the location.',
          'تعذر فتح الموقع.',
        ),
        error: true,
      );
    }
  } catch (_) {
    if (!mounted) return;

    _showMessage(
      _t(
        'Could not open the location.',
        'تعذر فتح الموقع.',
      ),
      error: true,
    );
  }
}
  void _showMessage(
    String message, {
    bool error = false,
  }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor:
              error
                  ? Colors.red
                  : null,
        ),
      );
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
          'مقبول',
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

    case 'online':
      return _t(
        'Online payment',
        'دفع إلكتروني',
      );

    default:
      return value;
  }
}

String _paymentStatusLabel(
  String paymentStatus,
  String refundStatus,
) {
  if (refundStatus == 'refunded') {
    return _t(
      'Refunded',
      'تم استرجاع المبلغ',
    );
  }

  if (refundStatus == 'pending') {
    return _t(
      'Refund pending',
      'استرجاع المبلغ قيد المعالجة',
    );
  }

  if (paymentStatus == 'paid') {
    return _t(
      'Paid',
      'تم الدفع',
    );
  }

  return _t(
    'Cash not received yet',
    'لم يتم استلام الكاش بعد',
  );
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

    final day =
        local.day
            .toString()
            .padLeft(2, '0');

    final month =
        local.month
            .toString()
            .padLeft(2, '0');

    final hour =
        local.hour
            .toString()
            .padLeft(2, '0');

    final minute =
        local.minute
            .toString()
            .padLeft(2, '0');

    return '$day/$month/${local.year} $hour:$minute';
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

      if (value == null) {
        continue;
      }

      if (value is int) {
        return value;
      }

      if (value is num) {
        return value.toInt();
      }

      final parsed =
          int.tryParse(
        value.toString(),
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

      if (value == null) {
        continue;
      }

      if (value is num) {
        return value.toDouble();
      }

      final parsed =
          double.tryParse(
        value.toString(),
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
      final value =
          data[key];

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