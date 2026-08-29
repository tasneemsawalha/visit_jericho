import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class SupportChatService {
  final Dio _dio;
  final String baseUrl =
      dotenv.env['API_BASE_URL'] ?? 'http://localhost:3000';

  SupportChatService() : _dio = Dio() {
    _dio.options.baseUrl = baseUrl;
  }

  Options _auth(String token) => Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      );

  Future<Response> startConversation(String token) =>
      _dio.post('/support-chat/conversation', options: _auth(token));

  Future<Response> listConversations(String token) =>
      _dio.get('/support-chat/conversations', options: _auth(token));

  Future<Response> getMessages(String token, String conversationId) => _dio.get(
        '/support-chat/conversations/$conversationId/messages',
        options: _auth(token),
      );

  Future<Response> sendMessage(
    String token,
    String conversationId,
    String message,
  ) =>
      _dio.post(
        '/support-chat/conversations/$conversationId/messages',
        options: _auth(token),
        data: {'message': message},
      );

  Future<Response> markRead(String token, String conversationId) => _dio.post(
        '/support-chat/conversations/$conversationId/read',
        options: _auth(token),
      );
}
