import 'package:flutter_tts/flutter_tts.dart';

class VoiceNavigationService {
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  bool _arabic = false;

  Future<void> initialize({required bool arabic}) async {
    if (_initialized && _arabic == arabic) return;

    _arabic = arabic;
    await _tts.setLanguage(arabic ? 'ar-SA' : 'en-US');
    await _tts.setSpeechRate(0.45);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
    await _tts.awaitSpeakCompletion(true);
    _initialized = true;
  }

  Future<void> speak(
    String text, {
    required bool arabic,
  }) async {
    final value = text.trim();
    if (value.isEmpty) return;

    await initialize(arabic: arabic);
    await _tts.stop();
    await _tts.speak(value);
  }

  Future<void> stop() async {
    await _tts.stop();
  }
}
