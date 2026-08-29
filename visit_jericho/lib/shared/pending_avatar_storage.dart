import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'picked_image.dart';

const _pendingAvatarKey = 'pending_profile_avatar_v1';

class PendingAvatarStorage {
  static Future<void> save(PickedImage image) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pendingAvatarKey, jsonEncode(image.toJson()));
  }

  static Future<PickedImage?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_pendingAvatarKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is Map<String, dynamic>) {
        return PickedImage.fromJson(map);
      }
      if (map is Map) {
        return PickedImage.fromJson(Map<String, dynamic>.from(map));
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pendingAvatarKey);
  }
}
