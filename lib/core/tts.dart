import 'package:flutter/widgets.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../data/models.dart';

/// Shared text-to-speech player. [speaking] holds the text currently spoken.
class Tts {
  Tts._() {
    _tts.setStartHandler(() {});
    _tts.setCompletionHandler(() => speaking.value = null);
    _tts.setCancelHandler(() => speaking.value = null);
    _tts.setErrorHandler((_) => speaking.value = null);
    // While the app is away, the phone may close its voice or get a new one.
    AppLifecycleListener(onHide: () => _language = null);
  }
  static final Tts instance = Tts._();

  final FlutterTts _tts = FlutterTts();
  final ValueNotifier<String?> speaking = ValueNotifier(null);

  /// The language the voice was last set to. Setting it takes the phone up to
  /// half a second in which nothing on the screen moves, so not for each word.
  String? _language;

  Future<void> _setLanguage(String language) async {
    if (_language == language) return;
    await _tts.setLanguage(language);
    _language = language;
  }

  /// Gets the English voice ready, for a game that says its words while things
  /// move. A phone whose voice does not answer does not hold the game up.
  Future<void> prepare() async {
    try {
      await _setLanguage('en-US').timeout(const Duration(seconds: 1));
    } catch (_) {} // speak says what is wrong
  }

  Future<void> speak(String text, {double rate = 0.5}) async {
    if (text.trim().isEmpty) return;
    try {
      if (speaking.value != null) await _tts.stop();
      speaking.value = text;
      await _setLanguage(isThaiText(text) ? 'th-TH' : 'en-US');
      await _tts.setSpeechRate(rate);
      await _tts.setPitch(1.0);
      await _tts.speak(text);
    } catch (e) {
      debugPrint('TTS error: $e');
      speaking.value = null;
    }
  }

  /// Whether the phone can speak English; false when it cannot tell.
  Future<bool> speaksEnglish() async {
    try {
      return await _tts.isLanguageAvailable('en-US') == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> stop() async {
    // Pages call this as they are taken away, when no button may rebuild yet.
    final text = speaking.value;
    await null;
    if (speaking.value == text) speaking.value = null;
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
