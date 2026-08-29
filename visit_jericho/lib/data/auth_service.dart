import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shared/picked_image.dart';

class AuthService {
  final Dio _dio;
  final String baseUrl = dotenv.env['API_BASE_URL'] ?? 'http://localhost:3000';

  AuthService() : _dio = Dio() {
    _dio.options.baseUrl = baseUrl;
  }
Future<Response> signup(
  String email,
  String password, {
  String? fullName,
  String? role,
  String? phone,
  String? country,
  String? city,
  String? destinationSlug,
  String? dateOfBirth,
  String? shopName,
  String? shopType,
  String? shopDescription,
  bool vendorCommissionAccepted = false,

  // Guide fields
  String? guideLanguages,
  int? guideExperienceYears,
  String? guideBio,
  PickedImage? guideCertificate,
}) async {

final selectedRole = (role ?? 'visitor').toLowerCase();

final fields = <String, dynamic>{
  'email': email,
  'password': password,
  'fullName': fullName,

  // يبقى Visitor حتى يوافق الأدمن
  'role': selectedRole == 'guide' ? 'visitor' : selectedRole,

  if (selectedRole == 'guide') 'requestedRole': 'guide',

  'phone': phone,
  'country': country,
  'city': city,
  if (destinationSlug != null && destinationSlug.isNotEmpty)
    'destinationSlug': destinationSlug,
  'dateOfBirth': dateOfBirth,

  if (shopName != null && shopName.isNotEmpty)
    'shopName': shopName,

  if (shopType != null && shopType.isNotEmpty)
    'shopType': shopType,

  if (shopDescription != null && shopDescription.isNotEmpty)
    'shopDescription': shopDescription,

    if (selectedRole == 'vendor')
  'vendorCommissionAccepted':
      vendorCommissionAccepted,

  if (guideLanguages != null && guideLanguages.isNotEmpty)
    'guideLanguages': guideLanguages,

  if (guideExperienceYears != null)
    'guideExperienceYears': guideExperienceYears,

  if (guideBio != null && guideBio.isNotEmpty)
    'guideBio': guideBio,

  if (selectedRole == 'guide')
    'applicationStatus': 'pending',
};

if (guideCertificate == null) {
  return _dio.post(
    '/auth/signup',
    options: Options(validateStatus: (_) => true),
    data: fields,
  );
}

final formData = FormData.fromMap({
  ...fields,
  'certificate': MultipartFile.fromBytes(
    guideCertificate.bytes,
    filename: guideCertificate.name,
  ),
});

return _dio.post(
  '/auth/signup',
  options: Options(validateStatus: (_) => true),
  data: formData,
);
}

  Future<Options> _optionalStoredAuthOptions() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    return Options(
      validateStatus: (_) => true,
      headers: token == null || token.isEmpty
          ? null
          : {'Authorization': 'Bearer $token'},
    );
  }

  Future<Response> signin(String email, String password) async {
    return _dio.post(
      '/auth/signin',
      options: Options(validateStatus: (_) => true),
      data: {'email': email, 'password': password},
    );
  }

  Future<Response> forgotPassword(String email) async {
    return _dio.post(
      '/auth/forgot-password',
      options: Options(validateStatus: (_) => true),
      data: {'email': email},
    );
  }

  Future<Response> getUser(String token) async {
    return _dio.get('/auth/user',
        options: Options(headers: {'Authorization': 'Bearer $token'}));
  }

  Future<Response> getProfile(String token) async {
    return _dio.get('/auth/profile',
        options: Options(headers: {'Authorization': 'Bearer $token'}));
  }

  Future<Response> updateProfile(
    String token, {
    String? fullName,
    String? phone,
    String? country,
    String? city,
    String? dateOfBirth,
  }) async {
    return _dio.patch(
      '/auth/profile',
      options: Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      ),
      data: {
        'fullName': fullName,
        'phone': phone,
        'country': country,
        'city': city,
        'dateOfBirth': dateOfBirth,
      },
    );
  }

  Future<Response> uploadAvatar(String token, PickedImage image) async {
    final formData = FormData.fromMap({
      'avatar': MultipartFile.fromBytes(
        image.bytes,
        filename: image.name,
      ),
    });
    return _dio.post(
      '/auth/profile/avatar',
      options: Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      ),
      data: formData,
    );
  }

  Future<Response> changePassword(String token, String password) async {
    return _dio.patch(
      '/auth/password',
      options: Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      ),
      data: {'password': password},
    );
  }

  Future<Response> getVisitPlan(
    String token, {
    String? city,
    String? country,
    String? duration,
    String? budget,
    String? tripType,
    String? pace,
    String? interests,
    String? routeId,
    String? seed,
    bool familyMode = false,
    int? familyAdults,
    int? familyChildren,
    int? youngestChildAge,
    bool familyHasStroller = false,
    String? familyWalkingTolerance,
    bool familyRestBreaks = false,
    String? familyKidsInterest,
  }) async {
    final query = <String, dynamic>{};
    if (city != null && city.isNotEmpty) query['city'] = city;
    if (country != null && country.isNotEmpty) query['country'] = country;
    if (duration != null && duration.isNotEmpty) query['duration'] = duration;
    if (budget != null && budget.isNotEmpty) query['budget'] = budget;
    if (tripType != null && tripType.isNotEmpty) query['tripType'] = tripType;
    if (pace != null && pace.isNotEmpty) query['pace'] = pace;
    if (interests != null && interests.isNotEmpty) {
      query['interests'] = interests;
    }
    if (routeId != null && routeId.isNotEmpty) query['routeId'] = routeId;
    if (seed != null && seed.isNotEmpty) query['seed'] = seed;

    if (familyMode) {
      query['familyMode'] = 'true';
      if (familyAdults != null) query['adults'] = familyAdults;
      if (familyChildren != null) query['children'] = familyChildren;
      if (youngestChildAge != null) {
        query['youngestAge'] = youngestChildAge;
      }
      query['stroller'] = familyHasStroller ? 'true' : 'false';
      if (familyWalkingTolerance != null &&
          familyWalkingTolerance.isNotEmpty) {
        query['walkingTolerance'] = familyWalkingTolerance;
      }
      query['restBreaks'] = familyRestBreaks ? 'true' : 'false';
      if (familyKidsInterest != null &&
          familyKidsInterest.isNotEmpty) {
        query['kidsInterest'] = familyKidsInterest;
      }
    }

    return _dio.get(
      '/auth/visit-plan',
      queryParameters: query.isEmpty ? null : query,
      options: Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
  }

  Future<Response> getVisitHubStats(String token) async {
    return _dio.get(
      '/auth/visit-hub-stats',
      options: Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
  }

  Future<Response> getLandmark(String slug) async {
    return _dio.get(
      '/auth/landmarks/$slug',
      options: await _optionalStoredAuthOptions(),
    );
  }

  Future<Response> searchLandmarks(String query) async {
    return _dio.get(
      '/auth/landmarks/search',
      options: await _optionalStoredAuthOptions(),
      queryParameters: {'q': query.trim()},
    );
  }

  Future<Response> getPlanPreferences(String token) async {
    return _dio.get(
      '/auth/plan-preferences',
      options: Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
  }

  Future<Response> getDestinations() async {
    return _dio.get(
      '/auth/destinations',
      options: Options(validateStatus: (_) => true),
    );
  }

  Future<Response> getInterests() async {
    return _dio.get(
      '/auth/interests',
      options: Options(validateStatus: (_) => true),
    );
  }

  Future<Response> getTripPlans(String token) async {
    return _dio.get(
      '/auth/trip-plans',
      options: Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
  }

  Future<Response> saveTripPlan(
    String token, {
    required String title,
    required List<String> landmarkSlugs,
    String? routeId,
    String? notes,
  }) async {
    return _dio.post(
      '/auth/trip-plans',
      options: Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      ),
      data: {
        'title': title,
        'landmarkSlugs': landmarkSlugs,
        if (routeId != null) 'routeId': routeId,
        if (notes != null) 'notes': notes,
      },
    );
  }

  Future<Response> deleteTripPlan(String token, String planId) async {
    return _dio.delete(
      '/auth/trip-plans/$planId',
      options: Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
  }

  Future<Response> getLandmarkReviews(String slug) async {
    return _dio.get(
      '/auth/landmarks/$slug/reviews',
      options: await _optionalStoredAuthOptions(),
    );
  }

  Future<Response> getWeather(String token) async {
    return _dio.get(
      '/weather/jericho',
      options: Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
  }

  Future<Response> submitLandmarkReview(
    String token,
    String slug, {
    required int rating,
    String? comment,
    List<PickedImage> photos = const [],
  }) async {
    final headers = Options(
      validateStatus: (_) => true,
      headers: {'Authorization': 'Bearer $token'},
    );

    if (photos.isEmpty) {
      return _dio.post(
        '/auth/landmarks/$slug/reviews',
        options: headers,
        data: {
          'rating': rating,
          if (comment != null && comment.isNotEmpty) 'comment': comment,
        },
      );
    }

    final formData = FormData.fromMap({
      'rating': rating,
      if (comment != null && comment.isNotEmpty) 'comment': comment,
    });

    for (final photo in photos.take(3)) {
      formData.files.add(
        MapEntry(
          'photos',
          MultipartFile.fromBytes(
            photo.bytes,
            filename: photo.name,
          ),
        ),
      );
    }

    return _dio.post(
      '/auth/landmarks/$slug/reviews',
      options: headers,
      data: formData,
    );
  }

  Future<Response> updatePlanPreferences(
    String token, {
    String? duration,
    String? budget,
    String? tripType,
    String? pace,
    List<String>? interests,
  }) async {
    return _dio.put(
      '/auth/plan-preferences',
      options: Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      ),
      data: {
        if (duration != null) 'duration': duration,
        if (budget != null) 'budget': budget,
        if (tripType != null) 'tripType': tripType,
        if (pace != null) 'pace': pace,
        if (interests != null) 'interests': interests,
      },
    );
  }

  Future<Response> getOrGenerateTimeTravelImage({
    required String token,
    required String landmarkSlug,
    required String landmarkName,
    required String periodLabel,
    required String historicalContext,
  }) async {
    return _dio.post(
      '/time-travel',
      options: Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      ),
      data: {
        'landmarkSlug': landmarkSlug,
        'landmarkName': landmarkName,
        'periodLabel': periodLabel,
        'historicalContext': historicalContext,
      },
    );
  }



Future<Response> registerNotificationDevice(
  String accessToken,
  String fcmToken,
) async {
  return _dio.post(
    '/notifications/register-device',
    options: Options(
      validateStatus: (_) => true,
      headers: {
        'Authorization': 'Bearer $accessToken',
      },
    ),
    data: {
      'token': fcmToken,
      'platform': 'android',
    },
  );
}

Future<Response> getNotificationPreferences(
  String accessToken,
) async {
  return _dio.get(
    '/notifications/preferences',
    options: Options(
      validateStatus: (_) => true,
      headers: {
        'Authorization': 'Bearer $accessToken',
      },
    ),
  );
}

Future<Response> updateNotificationPreferences(
  String accessToken, {
  bool? orderNotificationsEnabled,
  bool? tourNotificationsEnabled,
  bool? guideBookingNotificationsEnabled,
  bool? adminApplicationNotificationsEnabled,
  bool? vendorOrderNotificationsEnabled,
}) async {
  return _dio.patch(
    '/notifications/preferences',
    options: Options(
      validateStatus: (_) => true,
      headers: {
        'Authorization': 'Bearer $accessToken',
      },
    ),
    data: {
      if (orderNotificationsEnabled != null)
        'orderNotificationsEnabled':
            orderNotificationsEnabled,

      if (tourNotificationsEnabled != null)
        'tourNotificationsEnabled':
            tourNotificationsEnabled,

      if (guideBookingNotificationsEnabled != null)
        'guideBookingNotificationsEnabled':
            guideBookingNotificationsEnabled,

if (vendorOrderNotificationsEnabled != null)
  'vendorOrderNotificationsEnabled':
      vendorOrderNotificationsEnabled,


  if (adminApplicationNotificationsEnabled != null)
    'adminApplicationNotificationsEnabled':
        adminApplicationNotificationsEnabled,
    },
  );
}


}
