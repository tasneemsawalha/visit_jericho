import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class ChatService {
  final Dio _dio;
  final String baseUrl = dotenv.env['API_BASE_URL'] ?? 'http://localhost:3000';

  ChatService() : _dio = Dio() {
    _dio.options.baseUrl = baseUrl;
  }

  Options _auth(String token) => Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      );

  Future<Response> getConfig() => _dio.get('/chat/config');

  Future<Response> getSuggestions(String token, {String? locale}) => _dio.get(
        '/chat/suggestions',
        options: _auth(token),
        queryParameters: locale != null ? {'locale': locale} : null,
      );

  Future<Response> listSessions(String token) =>
      _dio.get('/chat/sessions', options: _auth(token));

  Future<Response> getMessages(String token, String sessionId) => _dio.get(
        '/chat/sessions/$sessionId/messages',
        options: _auth(token),
      );

  Future<Response> deleteSession(String token, String sessionId) => _dio.delete(
        '/chat/sessions/$sessionId',
        options: _auth(token),
      );

  Future<Response> sendMessage(
    String token, {
    required String message,
    String? sessionId,
    String? locale,
  }) =>
      _dio.post(
        '/chat/message',
        options: _auth(token),
        data: {
          'message': message,
          if (sessionId != null) 'sessionId': sessionId,
          if (locale != null) 'locale': locale,
        },
      );

  Future<Response> planAssist(
    String token, {
    required String message,
    String? sessionId,
    String? locale,
  }) =>
      _dio.post(
        '/chat/plan-assist',
        options: _auth(token),
        data: {
          'message': message,
          if (sessionId != null) 'sessionId': sessionId,
          if (locale != null) 'locale': locale,
        },
      );
}
