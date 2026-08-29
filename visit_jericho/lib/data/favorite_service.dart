import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class FavoriteService {
  final Dio _dio;

  final String baseUrl =
      dotenv.env['API_BASE_URL'] ?? 'http://localhost:3000';

  FavoriteService() : _dio = Dio() {
    _dio.options.baseUrl = baseUrl;
  }

  Options _auth(String token) => Options(
        validateStatus: (_) => true,
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

  /// يجلب IDs جميع المنتجات المفضلة للمستخدم الحالي.
  Future<Response> getFavoriteProducts(
    String token,
  ) =>
      _dio.get(
        '/favorites/products',
        options: _auth(token),
      );

  /// يفحص هل منتج معين موجود في المفضلة.
  Future<Response> checkFavoriteProduct(
    String token,
    String productId,
  ) =>
      _dio.get(
        '/favorites/products/$productId',
        options: _auth(token),
      );

  /// يضيف منتجًا إلى المفضلة.
  Future<Response> addFavoriteProduct(
    String token,
    String productId,
  ) =>
      _dio.post(
        '/favorites/products/$productId',
        options: _auth(token),
      );

  /// يحذف منتجًا من المفضلة.
  Future<Response> removeFavoriteProduct(
    String token,
    String productId,
  ) =>
      _dio.delete(
        '/favorites/products/$productId',
        options: _auth(token),
      );




Future<Response> getFavoriteLandmarks(
  String token,
) {
  return _dio.get(
    '/favorites/landmarks',
    options: _auth(token),
  );
}

Future<Response> checkFavoriteLandmark(
  String token,
  String landmarkId,
) {
  return _dio.get(
    '/favorites/landmarks/$landmarkId',
    options: _auth(token),
  );
}

Future<Response> addFavoriteLandmark(
  String token,
  String landmarkId,
) {
  return _dio.post(
    '/favorites/landmarks/$landmarkId',
    options: _auth(token),
  );
}

Future<Response> removeFavoriteLandmark(
  String token,
  String landmarkId,
) {
  return _dio.delete(
    '/favorites/landmarks/$landmarkId',
    options: _auth(token),
  );
}

}