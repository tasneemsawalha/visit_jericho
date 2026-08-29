import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../shared/picked_image.dart';

class VendorService {
  final Dio _dio;
  final String baseUrl = dotenv.env['API_BASE_URL'] ?? 'http://localhost:3000';

  VendorService() : _dio = Dio() {
    _dio.options.baseUrl = baseUrl;
  }

  Options _auth(String token) => Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      );

  Future<Response> getMyShop(String token) =>
      _dio.get('/vendor/shop', options: _auth(token));



      /// جلب ملخص أموال الفندور.
Future<Response> getFinanceSummary(
  String token,
) {
  return _dio.get(
    '/vendor/finance/summary',
    options: _auth(token),
  );
}

  Future<Response> updateMyShop(String token, Map<String, dynamic> data) =>
      _dio.put('/vendor/shop', options: _auth(token), data: data);

  Future<Response> listMyProducts(String token) =>
      _dio.get('/vendor/products', options: _auth(token));

  Future<Response> createProduct(String token, Map<String, dynamic> data) =>
      _dio.post('/vendor/products', options: _auth(token), data: data);

  Future<Response> updateProduct(
          String token, String id, Map<String, dynamic> data) =>
      _dio.put('/vendor/products/$id', options: _auth(token), data: data);

  Future<Response> deleteProduct(String token, String id) =>
      _dio.delete('/vendor/products/$id', options: _auth(token));

  Future<Response> uploadImage(String token, PickedImage image) async {
    final formData = FormData.fromMap({
      'image': MultipartFile.fromBytes(
        image.bytes,
        filename: image.name,
      ),
    });
    return _dio.post(
      '/vendor/upload-image',
      options: _auth(token),
      data: formData,
    );
  }

  Future<Response> listPublicShops({String? city}) => _dio.get(
        '/auth/vendor-shops',
        options: Options(validateStatus: (_) => true),
        queryParameters: {if (city != null && city.trim().isNotEmpty) 'city': city.trim()},
      );

  Future<Response> getPublicShop(String shopId) => _dio.get(
        '/auth/vendor-shops/$shopId',
        options: Options(validateStatus: (_) => true),
      );
}
