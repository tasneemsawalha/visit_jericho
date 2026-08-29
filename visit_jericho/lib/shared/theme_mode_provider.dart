import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemeMode { light, dark }

const _prefKey = 'app_theme_mode_v1';

final themeModeProvider =
    StateNotifierProvider<ThemeModeController, AppThemeMode>((ref) {
  return ThemeModeController();
});

class ThemeModeController extends StateNotifier<AppThemeMode> {
  ThemeModeController() : super(AppThemeMode.light) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefKey);
    if (raw == 'dark') state = AppThemeMode.dark;
  }

  Future<void> setMode(AppThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefKey,
      mode == AppThemeMode.dark ? 'dark' : 'light',
    );
  }

  Future<void> toggle() async {
    await setMode(state == AppThemeMode.dark ? AppThemeMode.light : AppThemeMode.dark);
  }
}
