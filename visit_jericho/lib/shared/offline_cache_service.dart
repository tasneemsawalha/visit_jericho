import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class OfflineCacheService {
  static const _visitPlanKey = 'offline_visit_plan_v1';
  static const _savedPlansKey = 'offline_saved_plans_v1';
  static const _landmarksKey = 'offline_landmarks_v1';
  static const _weatherKey = 'offline_weather_v1';
  static const _cachedAtKey = 'offline_cached_at_v1';

  Future<void> cacheVisitPlan(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_visitPlanKey, jsonEncode(data));
    await _touch(prefs);
  }

  Future<Map<String, dynamic>?> getVisitPlan() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_visitPlanKey);
    if (raw == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  Future<void> cacheSavedPlans(List<Map<String, dynamic>> plans) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_savedPlansKey, jsonEncode(plans));
    await _touch(prefs);
  }

  Future<List<Map<String, dynamic>>> getSavedPlans() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_savedPlansKey);
    if (raw == null) return const [];
    try {
      return (jsonDecode(raw) as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> cacheLandmark(String slug, Map<String, dynamic> landmark) async {
    final prefs = await SharedPreferences.getInstance();
    final all = await getLandmarks();
    all[slug] = landmark;
    await prefs.setString(_landmarksKey, jsonEncode(all));
    await _touch(prefs);
  }

  Future<Map<String, dynamic>> getLandmarks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_landmarksKey);
    if (raw == null) return {};
    try {
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      return map.map((k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)));
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, dynamic>?> getLandmark(String slug) async {
    final all = await getLandmarks();
    final data = all[slug];
    if (data == null) return null;
    return Map<String, dynamic>.from(data);
  }

  Future<void> cacheWeather(Map<String, dynamic> weather) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_weatherKey, jsonEncode(weather));
    await _touch(prefs);
  }

  Future<Map<String, dynamic>?> getWeather() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_weatherKey);
    if (raw == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  Future<DateTime?> lastCachedAt() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cachedAtKey);
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }

  Future<void> _touch(SharedPreferences prefs) async {
    await prefs.setString(_cachedAtKey, DateTime.now().toIso8601String());
  }
}
