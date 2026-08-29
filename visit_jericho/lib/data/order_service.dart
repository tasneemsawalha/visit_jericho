import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class OrderService {
  final Dio _dio;

  final String baseUrl =
      dotenv.env['API_BASE_URL'] ?? 'http://localhost:3000';

  OrderService() : _dio = Dio() {
    _dio.options.baseUrl = baseUrl;
  }

  Options _auth(String token) {
    return Options(
      validateStatus: (_) => true,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );
  }

  // =====================================================
  // Customer orders
  // =====================================================

  /// إنشاء طلب جديد.
  Future<Response> createOrder(
    String token, {
    required String shopId,
    required List<Map<String, dynamic>> items,
    required String fulfillmentType,
    required String paymentMethod,
    required String customerName,
    required String customerPhone,
    String? deliveryAddress,
    String? customerNotes,
  }) {
    return _dio.post(
      '/orders',
      options: _auth(token),
      data: {
        'shopId': shopId,
        'items': items,
        'fulfillmentType': fulfillmentType,
        'paymentMethod': paymentMethod,
        'customerName': customerName,
        'customerPhone': customerPhone,
        if (deliveryAddress != null &&
            deliveryAddress.trim().isNotEmpty)
          'deliveryAddress': deliveryAddress.trim(),
        if (customerNotes != null &&
            customerNotes.trim().isNotEmpty)
          'customerNotes': customerNotes.trim(),
      },
    );
  }


  /// إنشاء طلب جديد وبدء الدفع الإلكتروني عبر PayTabs.
Future<Response> createPayTabsPayment(
  String token, {
  required String shopId,
  required List<Map<String, dynamic>> items,
  required String fulfillmentType,
  required String customerName,
  required String customerPhone,
  String? deliveryAddress,
  String? customerNotes,
}) {
  return _dio.post(
    '/payments/paytabs/create',
    options: _auth(token),
    data: {
      'shopId': shopId,
      'items': items,
      'fulfillmentType': fulfillmentType,
      'paymentMethod': 'online',
      'customerName': customerName,
      'customerPhone': customerPhone,
      if (deliveryAddress != null &&
          deliveryAddress.trim().isNotEmpty)
        'deliveryAddress':
            deliveryAddress.trim(),
      if (customerNotes != null &&
          customerNotes.trim().isNotEmpty)
        'customerNotes':
            customerNotes.trim(),
    },
  );
}

/// فحص حالة عملية الدفع الإلكتروني.
Future<Response> getPayTabsPaymentStatus(
  String token,
  String orderId,
) {
  return _dio.get(
    '/payments/paytabs/orders/$orderId/status',
    options: _auth(token),
  );
}

  /// عرض جميع طلبات المستخدم الحالي.
  Future<Response> listMyOrders(
    String token,
  ) {
    return _dio.get(
      '/orders/my',
      options: _auth(token),
    );
  }

  /// عرض تفاصيل طلب واحد للمستخدم الحالي.
  Future<Response> getMyOrder(
    String token,
    String orderId,
  ) {
    return _dio.get(
      '/orders/$orderId',
      options: _auth(token),
    );
  }

  /// إلغاء طلب بشرط أن يكون ما زال pending.
  Future<Response> cancelMyOrder(
    String token,
    String orderId, {
    String? reason,
  }) {
    return _dio.patch(
      '/orders/$orderId/cancel',
      options: _auth(token),
      data: {
        if (reason != null && reason.trim().isNotEmpty)
          'reason': reason.trim(),
      },
    );
  }
  // =====================================================
  // Customer order reviews
  // =====================================================

  /// جلب تقييمات طلب مكتمل والتقييمات السابقة إن وجدت.
  Future<Response> getCustomerOrderReviews(
    String token,
    String orderId,
  ) {
    return _dio.get(
      '/reviews/orders/$orderId',
      options: _auth(token),
    );
  }

  /// إنشاء أو تعديل تقييم المحل والمنتجات.
  /// إنشاء أو تعديل تقييمات المنتجات فقط.
Future<Response> saveCustomerProductReviews(
  String token,
  String orderId, {
  required List<Map<String, dynamic>> productReviews,
}) {
  return _dio.put(
    '/reviews/orders/$orderId',
    options: _auth(token),
    data: {
      'products': productReviews,
    },
  );
}

/// حذف تقييم منتج واحد من طلب المستخدم.
Future<Response> deleteCustomerProductReview(
  String token,
  String orderId,
  String orderItemId,
) {
  return _dio.delete(
    '/reviews/orders/$orderId/products/$orderItemId',
    options: _auth(token),
  );
}

/// جلب متوسط وجميع تقييمات منتج محدد.
///
/// هذا المسار عام ولا يحتاج تسجيل دخول.
Future<Response> getPublicProductReviews(
  String productId, {
  int limit = 50,
}) {
  return _dio.get(
    '/reviews/products/$productId/reviews',
    queryParameters: {
      'limit': limit,
    },
    options: Options(
      validateStatus: (_) => true,
    ),
  );
}

/// جلب متوسط وعدد تقييمات المحل.
/// هذا المسار عام ولا يحتاج تسجيل دخول.
Future<Response> getPublicShopReviewSummary(
  String shopId,
) {
  return _dio.get(
    '/reviews/shops/$shopId/summary',
  );
}


/// جلب جميع تقييمات المحل للعامة.
///
/// تشمل تقييمات جميع المستخدمين:
/// visitor / family / student
Future<Response> getPublicShopReviews(
  String shopId, {
  int limit = 100,
}) {
  return _dio.get(
    '/reviews/shops/$shopId/reviews',
    queryParameters: {
      'limit': limit,
    },
  );
}

/// جلب تقييم المستخدم الحالي للمحل،
/// ومعرفة هل يحق له التقييم.
Future<Response> getCustomerShopReview(
  String token,
  String shopId,
) {
  return _dio.get(
    '/reviews/shops/$shopId/me',
    options: _auth(token),
  );
}

/// إنشاء أو تعديل تقييم المستخدم للمحل.
Future<Response> saveCustomerShopReview(
  String token,
  String shopId, {
  required int rating,
  String? comment,
}) {
  final normalizedComment =
      comment?.trim();

  return _dio.put(
    '/reviews/shops/$shopId/me',
    options: _auth(token),
    data: {
      'rating': rating,
      'comment':
          normalizedComment == null ||
                  normalizedComment.isEmpty
              ? null
              : normalizedComment,
    },
  );
}

/// حذف تقييم المستخدم الحالي للمحل.
Future<Response> deleteCustomerShopReview(
  String token,
  String shopId,
) {
  return _dio.delete(
    '/reviews/shops/$shopId/me',
    options: _auth(token),
  );
}

  // =====================================================
  // Vendor orders
  // =====================================================

  /// عرض طلبات متجر الفندور.
  ///
  /// يمكن تمرير status مثل:
  /// pending, accepted, preparing, ready, completed
  Future<Response> listVendorOrders(
    String token, {
    String? status,
  }) {
    return _dio.get(
      '/vendor/orders',
      options: _auth(token),
      queryParameters:
          status != null && status.trim().isNotEmpty
              ? {
                  'status': status.trim(),
                }
              : null,
    );
  }

  /// جلب عدد الطلبات المفتوحة للفندور.
  Future<Response> getVendorOpenOrderCount(
    String token,
  ) {
    return _dio.get(
      '/vendor/orders/open-count',
      options: _auth(token),
    );
  }

  /// عرض تفاصيل طلب واحد تابع لمتجر الفندور.
  Future<Response> getVendorOrder(
    String token,
    String orderId,
  ) {
    return _dio.get(
      '/vendor/orders/$orderId',
      options: _auth(token),
    );
  }


  /// تأكيد أن الفندور استلم المبلغ النقدي.
///
/// تعمل مع:
/// cash_on_pickup
/// cash_on_delivery
Future<Response> confirmVendorCashReceived(
  String token,
  String orderId,
) {
  return _dio.patch(
    '/vendor/orders/$orderId/confirm-cash',
    options: _auth(token),
  );
}



/// تأكيد أن الفندور أعاد المبلغ النقدي للزبون.
///
/// هذه العملية تعمل فقط مع طلب نقدي
/// تم تأكيد دفعه سابقًا.
Future<Response> confirmVendorCashRefunded(
  String token,
  String orderId,
) {
  return _dio.patch(
    '/vendor/orders/$orderId/confirm-cash-refund',
    options: _auth(token),
  );
}
  /// تغيير حالة الطلب من طرف الفندور.
  Future<Response> updateVendorOrderStatus(
    String token,
    String orderId, {
    required String status,
    String? reason,
  }) {
    return _dio.patch(
      '/vendor/orders/$orderId/status',
      options: _auth(token),
      data: {
        'status': status,
        if (reason != null && reason.trim().isNotEmpty)
          'reason': reason.trim(),
      },
    );
  }
}