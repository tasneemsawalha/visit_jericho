import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class VendorReviewService {
  final Dio _dio;

  final String baseUrl =
      dotenv.env['API_BASE_URL'] ??
      'http://localhost:3000';

  VendorReviewService() : _dio = Dio() {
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

  /// متوسط وعدد تقييمات المحل والمنتجات.
  Future<Response> getReviewsSummary(
    String token,
  ) {
    return _dio.get(
      '/vendor/reviews/summary',
      options: _auth(token),
    );
  }

  /// عرض تقييمات الفندور.
  ///
  /// type:
  /// all, shop, product
  ///
  /// rating:
  /// من 1 إلى 5، أو null لعرض الكل.
  Future<Response> listReviews(
    String token, {
    String type = 'all',
    int? rating,
  }) {
    return _dio.get(
      '/vendor/reviews',
      options: _auth(token),
      queryParameters: {
        'type': type,
        if (rating != null)
          'rating': rating,
      },
    );
  }

  /// إضافة أو تعديل أو حذف رد الفندور
  /// على تقييم المحل.
  ///
  /// إرسال reply فارغ يحذف الرد.
  Future<Response> replyToShopReview(
    String token,
    String reviewId, {
    required String reply,
  }) {
    return _dio.patch(
      '/vendor/reviews/shop/$reviewId/reply',
      options: _auth(token),
      data: {
        'reply': reply.trim(),
      },
    );
  }

  /// إضافة أو تعديل أو حذف رد الفندور
  /// على تقييم منتج.
  Future<Response> replyToProductReview(
    String token,
    String reviewId, {
    required String reply,
  }) {
    return _dio.patch(
      '/vendor/reviews/product/$reviewId/reply',
      options: _auth(token),
      data: {
        'reply': reply.trim(),
      },
    );
  }
}