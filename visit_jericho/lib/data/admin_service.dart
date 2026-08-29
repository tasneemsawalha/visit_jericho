import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../shared/picked_image.dart';

class AdminService {
  final Dio _dio;
  final String baseUrl = dotenv.env['API_BASE_URL'] ?? 'http://localhost:3000';

  AdminService() : _dio = Dio() {
    _dio.options.baseUrl = baseUrl;
  }

  Options _auth(String token) => Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      );

  Future<Response> listDestinations(String token) =>
      _dio.get('/admin/destinations', options: _auth(token));

  Future<Response> createDestination(String token, Map<String, dynamic> data) =>
      _dio.post('/admin/destinations', options: _auth(token), data: data);

  Future<Response> updateDestination(String token, String slug, Map<String, dynamic> data) =>
      _dio.patch('/admin/destinations/$slug', options: _auth(token), data: data);

  Future<Response> getOverview(String token, {required String destinationSlug}) =>
      _dio.get('/admin/overview', options: _auth(token), queryParameters: {'destination_slug': destinationSlug});

  Future<Response> listLandmarks(String token, {String? search, required String destinationSlug}) => _dio.get(
        '/admin/landmarks',
        options: _auth(token),
        queryParameters: {
          'destination_slug': destinationSlug,
          if (search != null && search.isNotEmpty) 'search': search,
        },
      );

  Future<Response> getLandmark(String token, String slug) =>
      _dio.get('/admin/landmarks/$slug', options: _auth(token));

  Future<Response> createLandmark(String token, Map<String, dynamic> data) =>
      _dio.post('/admin/landmarks', options: _auth(token), data: data);

  Future<Response> updateLandmark(String token, String slug, Map<String, dynamic> data) =>
      _dio.patch('/admin/landmarks/$slug', options: _auth(token), data: data);

  Future<Response> deleteLandmark(String token, String slug) =>
      _dio.delete('/admin/landmarks/$slug', options: _auth(token));

  Future<Response> listRoutes(String token, {required String destinationSlug}) =>
      _dio.get('/admin/routes', options: _auth(token), queryParameters: {'destination_slug': destinationSlug});

  Future<Response> getRoute(String token, String id) =>
      _dio.get('/admin/routes/$id', options: _auth(token));

  Future<Response> createRoute(String token, Map<String, dynamic> data) =>
      _dio.post('/admin/routes', options: _auth(token), data: data);

  Future<Response> updateRoute(String token, String id, Map<String, dynamic> data) =>
      _dio.patch('/admin/routes/$id', options: _auth(token), data: data);

  Future<Response> deleteRoute(String token, String id) =>
      _dio.delete('/admin/routes/$id', options: _auth(token));

  Future<Response> setRouteLandmarks(
    String token,
    String routeId,
    List<Map<String, dynamic>> landmarks,
  ) =>
      _dio.put(
        '/admin/routes/$routeId/landmarks',
        options: _auth(token),
        data: {'landmarks': landmarks},
      );

  Future<Response> listActivities(String token, {required String destinationSlug}) =>
      _dio.get('/admin/activities', options: _auth(token), queryParameters: {'destination_slug': destinationSlug});

  Future<Response> getActivity(String token, String slug) =>
      _dio.get('/admin/activities/$slug', options: _auth(token));

  Future<Response> createActivity(String token, Map<String, dynamic> data) =>
      _dio.post('/admin/activities', options: _auth(token), data: data);

  Future<Response> updateActivity(String token, String slug, Map<String, dynamic> data) =>
      _dio.patch('/admin/activities/$slug', options: _auth(token), data: data);

  Future<Response> deleteActivity(String token, String slug) =>
      _dio.delete('/admin/activities/$slug', options: _auth(token));

  Future<Response> listServices(String token, {required String destinationSlug}) =>
      _dio.get('/admin/essential-services', options: _auth(token), queryParameters: {'destination_slug': destinationSlug});

  Future<Response> getService(String token, String slug) =>
      _dio.get('/admin/essential-services/$slug', options: _auth(token));

  Future<Response> createService(String token, Map<String, dynamic> data) =>
      _dio.post('/admin/essential-services', options: _auth(token), data: data);

  Future<Response> updateService(String token, String slug, Map<String, dynamic> data) =>
      _dio.patch('/admin/essential-services/$slug', options: _auth(token), data: data);

  Future<Response> deleteService(String token, String slug) =>
      _dio.delete('/admin/essential-services/$slug', options: _auth(token));

  Future<Response> listUsers(
    String token, {
    required String destinationSlug,
  }) =>
      _dio.get(
        '/admin/users',
        options: _auth(token),
        queryParameters: {'destination_slug': destinationSlug},
      );
Future<Response> getUserDetails(
  String token,
  String id,
) =>
    _dio.get(
      '/admin/users/$id/details',
      options: _auth(token),
    );

    Future<Response> banUser(
  String token,
  String id,
  String duration,
) =>
    _dio.patch(
      '/admin/users/$id/ban',
      options: _auth(token),
      data: {
        'duration': duration,
      },
    );

Future<Response> unbanUser(
  String token,
  String id,
) =>
    _dio.patch(
      '/admin/users/$id/unban',
      options: _auth(token),
    );
  Future<Response> updateUser(String token, String id, Map<String, dynamic> data) =>
      _dio.patch('/admin/users/$id', options: _auth(token), data: data);

  Future<Response> listReviews(
    String token, {
    required String destinationSlug,
  }) =>
      _dio.get(
        '/admin/reviews',
        options: _auth(token),
        queryParameters: {'destination_slug': destinationSlug},
      );

  Future<Response> deleteReview(String token, String id) =>
      _dio.delete('/admin/reviews/$id', options: _auth(token));

  Future<Response> lookupLandmarks(String token, {required String destinationSlug}) =>
      _dio.get('/admin/lookup/landmarks', options: _auth(token), queryParameters: {'destination_slug': destinationSlug});

  Future<Response> getAnalytics(String token, {required String destinationSlug}) =>
      _dio.get('/admin/analytics', options: _auth(token), queryParameters: {'destination_slug': destinationSlug});

  Future<Response> uploadLandmarkImage(String token, PickedImage image) async {
    final formData = FormData.fromMap({
      'image': MultipartFile.fromBytes(
        image.bytes,
        filename: image.name,
      ),
    });
    return _dio.post(
      '/admin/upload/landmark-image',
      options: _auth(token),
      data: formData,
    );
  }

  Future<Response> uploadLandmarkImages(
      String token, List<PickedImage> images) async {
    final formData = FormData();
    for (final image in images) {
      formData.files.add(
        MapEntry(
          'images',
          MultipartFile.fromBytes(
            image.bytes,
            filename: image.name,
          ),
        ),
      );
    }
    return _dio.post(
      '/admin/upload/landmark-images',
      options: _auth(token),
      data: formData,
    );
  }

  Future<Response> listVendorShops(String token, {String? status, required String destinationSlug}) => _dio.get(
        '/admin/vendor-shops',
        options: _auth(token),
        queryParameters: {
          'destination_slug': destinationSlug,
          if (status != null && status.isNotEmpty) 'status': status,
        },
      );

  Future<Response> getVendorShop(String token, String id) =>
      _dio.get('/admin/vendor-shops/$id', options: _auth(token));



Future<Response> getVendorVerification(
  String token,
  String shopId,
) =>
    _dio.get(
      '/admin/vendor-verifications/$shopId',
      options: _auth(token),
    );

Future<Response> reviewVendorVerification(
  String token,
  String shopId, {
  required String status,
  String? notes,
}) =>
    _dio.patch(
      '/admin/vendor-verifications/$shopId/review',
      options: _auth(token),
      data: {
        'status': status,
        if (
          notes != null &&
          notes.trim().isNotEmpty
        )
          'notes': notes.trim(),
      },
    );

  Future<Response> approveVendorShop(String token, String id) => _dio.patch(
        '/admin/vendor-shops/$id/approve',
        options: _auth(token),
      );

  Future<Response> rejectVendorShop(String token, String id, String reason) =>
      _dio.patch(
        '/admin/vendor-shops/$id/reject',
        options: _auth(token),
        data: {'reason': reason},
      );

  Future<Response> suspendVendorShop(String token, String id,
          {bool suspended = true}) =>
      _dio.patch(
        '/admin/vendor-shops/$id/suspend',
        options: _auth(token),
        data: {'suspended': suspended},
      );

  Future<Response> deleteVendorShop(String token, String id) =>
      _dio.delete('/admin/vendor-shops/$id', options: _auth(token));

  Future<Response> deleteVendorProduct(String token, String id) =>
      _dio.delete('/admin/vendor-products/$id', options: _auth(token));

  Future<Response> listQuizzes(String token, {required String destinationSlug}) =>
      _dio.get('/admin/quizzes', options: _auth(token), queryParameters: {'destination_slug': destinationSlug});

  Future<Response> getQuizForLandmark(String token, String slug) =>
      _dio.get('/admin/quizzes/landmark/$slug', options: _auth(token));

  Future<Response> upsertQuizForLandmark(
          String token, String slug, Map<String, dynamic> data) =>
      _dio.put('/admin/quizzes/landmark/$slug',
          options: _auth(token), data: data);


  Future<Response> generateQuizWithAi(
    String token,
    String landmarkSlug, {
    int questionCount = 5,
  }) =>
      _dio.post(
        '/admin/quizzes/landmark/$landmarkSlug/generate-ai',
        options: _auth(token),
        data: {
          'questionCount': questionCount,
        },
      );

  Future<Response> createQuizQuestion(
          String token, String quizId, Map<String, dynamic> data) =>
      _dio.post('/admin/quizzes/$quizId/questions',
          options: _auth(token), data: data);

  Future<Response> updateQuizQuestion(
          String token, String id, Map<String, dynamic> data) =>
      _dio.patch('/admin/quiz-questions/$id', options: _auth(token), data: data);

  Future<Response> deleteQuizQuestion(String token, String id) =>
      _dio.delete('/admin/quiz-questions/$id', options: _auth(token));
      // ===================== Guides =====================

Future<Response> listGuides(
  String token, {
  String? status,
  required String destinationSlug,
}) =>
    _dio.get(
      '/admin/guides',
      options: _auth(token),
      queryParameters: {
        'destination_slug': destinationSlug,
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );

Future<Response> getGuide(
  String token,
  String id,
) =>
    _dio.get(
      '/admin/guides/$id',
      options: _auth(token),
    );

Future<Response> getGuidePlans(
  String token,
  String id,
) =>
    _dio.get(
      '/admin/guides/$id/plans',
      options: _auth(token),
    );

Future<Response> approveGuide(
  String token,
  String id,
) =>
    _dio.patch(
      '/admin/guides/$id/approve',
      options: _auth(token),
    );

Future<Response> rejectGuide(
  String token,
  String id,
  String reason,
) =>
    _dio.patch(
      '/admin/guides/$id/reject',
      options: _auth(token),
      data: {
        'reason': reason,
      },
    );
}

