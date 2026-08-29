import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class StudentLearningService {
  final Dio _dio;
  final String baseUrl = dotenv.env['API_BASE_URL'] ?? 'http://localhost:3000';

  StudentLearningService() : _dio = Dio() {
    _dio.options.baseUrl = baseUrl;
  }

  Options _auth(String token) => Options(
        validateStatus: (_) => true,
        headers: {'Authorization': 'Bearer $token'},
      );

  Future<Response> getLandmarkQuiz(String token, String slug) =>
      _dio.get('/student/quiz/landmark/$slug', options: _auth(token));

  Future<Response> submitAnswer(
    String token, {
    required String questionId,
    required String selectedOption,
  }) =>
      _dio.post(
        '/student/quiz/attempt',
        options: _auth(token),
        data: {
          'questionId': questionId,
          'selectedOption': selectedOption,
        },
      );

  Future<Response> getStats(String token) =>
      _dio.get('/student/learning/stats', options: _auth(token));

  Future<Response> getLeaderboard(String token, {int limit = 20}) => _dio.get(
        '/student/learning/leaderboard',
        options: _auth(token),
        queryParameters: {'limit': limit},
      );
}
