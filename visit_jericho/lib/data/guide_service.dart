import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class GuideService {
  final Dio _dio;
  final String baseUrl =
      dotenv.env['API_BASE_URL'] ?? 'http://localhost:3000';

  GuideService() : _dio = Dio() {
    _dio.options.baseUrl = baseUrl;
  }

  Options _auth(String token) => Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      );

  Future<Response> getGuideProfile(String token) =>
      _dio.get('/guide/profile', options: _auth(token));

  Future<Response> getBookableGuides(String token) =>
      _dio.get('/guide/guides', options: _auth(token));

  Future<Response> getGuidePublicAvailability(
    String token,
    String guideId, {
    String? date,
  }) =>
      _dio.get(
        '/guide/guides/$guideId/availability',
        queryParameters: {if (date != null) 'date': date},
        options: _auth(token),
      );
      

  Future<Response> getAvailability(String token) =>
      _dio.get('/guide/availability', options: _auth(token));

  Future<Response> addAvailability(
    String token, {
    required String availableDate,
    required String startTime,
    required String endTime,
  }) =>
      _dio.post(
        '/guide/availability',
        options: _auth(token),
        data: {
          'available_date': availableDate,
          'start_time': startTime,
          'end_time': endTime,
        },
      );

  Future<Response> deleteAvailability(
    String token,
    String availabilityId,
  ) =>
      _dio.delete(
        '/guide/availability/$availabilityId',
        options: _auth(token),
      );

  Future<Response> getAssignedBookings(String token) =>
      _dio.get('/guide/assigned-bookings', options: _auth(token));

  Future<Response> startBooking(
    String token,
    String bookingId,
  ) =>
      _dio.patch(
        '/guide/assigned-bookings/$bookingId/start',
        options: _auth(token),
      );

  Future<Response> completeBooking(
    String token,
    String bookingId,
  ) =>
      _dio.patch(
        '/guide/assigned-bookings/$bookingId/complete',
        options: _auth(token),
      );


  Future<Response> shareLiveLocation(
    String token, {
    required String bookingId,
    required double latitude,
    required double longitude,
    double? accuracyMeters,
  }) =>
      _dio.post(
        '/guide/live-location',
        options: _auth(token),
        data: {
          'booking_id': bookingId,
          'latitude': latitude,
          'longitude': longitude,
          if (accuracyMeters != null) 'accuracy_meters': accuracyMeters,
        },
      );

  Future<Response> getVisitorLiveLocation(
    String token,
    String bookingId,
  ) =>
      _dio.get(
        '/guide/live-location/$bookingId',
        options: _auth(token),
      );

  Future<Response> stopSharingLiveLocation(
    String token,
    String bookingId,
  ) =>
      _dio.delete(
        '/guide/live-location/$bookingId',
        options: _auth(token),
      );


  Future<Response> confirmBookingPayment(
    String token,
    String bookingId,
  ) =>
      _dio.post(
        '/guide/assigned-bookings/$bookingId/confirm-payment',
        options: _auth(token),
      );

  @Deprecated('Payment is confirmed by the guide.')
  Future<Response> markGuideBookingPaid(String token, String bookingId) =>
      Future.value(Response(
        requestOptions: RequestOptions(path: '/guide/bookings/$bookingId'),
        statusCode: 400,
        data: {'error': 'Payment must be confirmed by the guide.'},
      ));

  @Deprecated('Bookings are removed automatically.')
  Future<Response> finishGuideBooking(String token, String bookingId) =>
      Future.value(Response(
        requestOptions: RequestOptions(path: '/guide/bookings/$bookingId'),
        statusCode: 400,
        data: {'error': 'The booking is removed automatically.'},
      ));

  Future<Response> rateGuideBooking(
    String token,
    String bookingId, {
    required int rating,
  }) =>
      _dio.post(
        '/guide/bookings/$bookingId/rate',
        options: _auth(token),
        data: {'rating': rating},
      );

  Future<Response> getMyGuideBookings(String token) =>
      _dio.get('/guide/my-bookings', options: _auth(token));

  Future<Response> createGuideBooking(
    String token, {
    required String guideId,
    required String language,
    required String bookingDate,
    required String startTime,
    required String endTime,
    required String meetingPoint,
    String? notes,
  }) {
    return _dio.post(
      '/guide/bookings',
      options: _auth(token),
      data: {
        'guide_id': guideId,
        'language': language,
        'booking_date': bookingDate,
        'start_time': startTime,
        'end_time': endTime,
        'meeting_point': meetingPoint,
        'notes': notes,
      },
    );
  }


  Future<Response> getPublicGroupTours(String token, String guideId) =>
      _dio.get('/guide/guides/$guideId/group-tours', options: _auth(token));

  // Compatibility alias used by visitor booking screens.
  Future<Response> getGuideGroupToursForVisitor(
    String token,
    String guideId,
  ) =>
      getPublicGroupTours(token, guideId);

  Future<Response> joinGroupTour(String token, String groupTourId) =>
      _dio.post('/guide/group-tours/$groupTourId/join', options: _auth(token));

  Future<Response> getMyGroupTours(String token) =>
      _dio.get('/guide/my-group-tours', options: _auth(token));

  Future<Response> getGuideGroupTours(String token) =>
      _dio.get('/guide/group-tours/mine', options: _auth(token));

  Future<Response> createGroupTour(
    String token, {
    required String title,
    String? description,
    required List<String> plan,
    required String tourDate,
    required String startTime,
    required String endTime,
    required String meetingPoint,
    required String language,
    required double pricePerPerson,
    required int maxParticipants,
  }) =>
      _dio.post(
        '/guide/group-tours',
        options: _auth(token),
        data: {
          'title': title,
          'description': description,
          'plan': plan,
          'tour_date': tourDate,
          'start_time': startTime,
          'end_time': endTime,
          'meeting_point': meetingPoint,
          'language': language,
          'price_per_person': pricePerPerson,
          'max_participants': maxParticipants,
        },
      );

  Future<Response> updateGroupTourStatus(
    String token,
    String groupTourId,
    String status,
  ) =>
      _dio.patch(
        '/guide/group-tours/$groupTourId/status',
        options: _auth(token),
        data: {'status': status},
      );


  Future<Response> shareVisitorGroupTourLiveLocation(
    String token, {
    required String groupTourId,
    required double latitude,
    required double longitude,
    double? accuracyMeters,
  }) {
    return _dio.post(
      '/guide/group-tours/$groupTourId/live-location',
      options: _auth(token),
      data: {
        'latitude': latitude,
        'longitude': longitude,
        if (accuracyMeters != null) 'accuracy_meters': accuracyMeters,
      },
    );
  }

  // Compatibility alias for screens that still use the older method name.
  Future<Response> shareGroupTourLiveLocation(
    String token, {
    required String groupTourId,
    required double latitude,
    required double longitude,
    double? accuracyMeters,
  }) {
    return shareVisitorGroupTourLiveLocation(
      token,
      groupTourId: groupTourId,
      latitude: latitude,
      longitude: longitude,
      accuracyMeters: accuracyMeters,
    );
  }

  Future<Response> stopGroupTourLiveLocation(
    String token,
    String groupTourId,
  ) =>
      _dio.delete(
        '/guide/group-tours/$groupTourId/live-location',
        options: _auth(token),
      );

  Future<Response> getGroupMemberLiveLocation(
    String token,
    String groupTourId,
    String memberId,
  ) =>
      _dio.get(
        '/guide/group-tours/$groupTourId/members/$memberId/live-location',
        options: _auth(token),
      );

  Future<Response> rateCompletedGroupTour(
    String token,
    String groupTourId,
    String memberId, {
    required int rating,
  }) =>
      _dio.post(
        '/guide/group-tours/$groupTourId/members/$memberId/rate',
        options: _auth(token),
        data: {'rating': rating},
      );

  Future<Response> confirmGroupMemberPayment(
    String token,
    String groupTourId,
    String memberId,
  ) =>
      _dio.post(
        '/guide/group-tours/$groupTourId/members/$memberId/confirm-payment',
        options: _auth(token),
      );


  // Visitor <-> guide private messaging (separate from the AI chat).
  Future<Response> startGuideConversation(
    String token, {
    required String guideId,
  }) =>
      _dio.post(
        '/guide-chat/conversations',
        options: _auth(token),
        data: {'guide_id': guideId},
      );

  Future<Response> getGuideChatConversations(String token) =>
      _dio.get('/guide-chat/conversations', options: _auth(token));

  Future<Response> getGuideChatMessages(
    String token,
    String conversationId,
  ) =>
      _dio.get(
        '/guide-chat/conversations/$conversationId/messages',
        options: _auth(token),
      );

  Future<Response> sendGuideChatMessage(
    String token,
    String conversationId,
    String message,
  ) =>
      _dio.post(
        '/guide-chat/conversations/$conversationId/messages',
        options: _auth(token),
        data: {'message': message},
      );

  Future<Response> markGuideConversationRead(
    String token,
    String conversationId,
  ) =>
      _dio.post(
        '/guide-chat/conversations/$conversationId/read',
        options: _auth(token),
      );

}

