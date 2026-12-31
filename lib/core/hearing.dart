import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Why nothing was understood: it was too [quiet], the phone has no [network]
/// and no English of its own, or the microphone or the phone's speech
/// recognition is [off].
enum Deaf { quiet, network, off }

/// The phone's speech recognition, for one word at a time.
class Hearing {
  Hearing._();
  static final Hearing instance = Hearing._();

  static const _longest = Duration(seconds: 8);

  final _speech = SpeechToText();

  /// How loud it is while listening, from 0 to 1.
  final ValueNotifier<double> level = ValueNotifier(0);
  double _low = 0, _high = 0;

  Completer<(List<String>, Deaf?)>? _answer;
  List<String> _soFar = const [];
  Timer? _limit;

  /// Listens until a word was said. Answers with what it may have been, the
  /// likeliest first, or with the reason why there is nothing.
  Future<(List<String>, Deaf?)> listen() async {
    stop();
    final answer = _answer = Completer();
    _soFar = const [];
    _low = double.infinity;
    _high = double.negativeInfinity;
    try {
      final ready = await _speech.initialize(
          onError: _onError,
          onStatus: _onStatus,
          // Would ask for one more permission.
          options: [SpeechToText.androidNoBluetooth]);
      if (!ready) {
        _finish(const [], Deaf.off);
      } else if (!answer.isCompleted) {
        // A phone that never answers must not keep the game waiting.
        _limit = Timer(_longest + const Duration(seconds: 4), _done);
        await _speech.listen(
          onResult: (r) {
            if (_answer != answer) return; // of a word given up on
            _soFar = [
              for (final a in r.alternates)
                if (a.recognizedWords.trim().isNotEmpty) a.recognizedWords
            ];
            if (r.finalResult) _done();
          },
          onSoundLevelChange: _onLevel,
          listenOptions: SpeechListenOptions(
              localeId: 'en_US',
              cancelOnError: true,
              listenFor: _longest,
              pauseFor: const Duration(seconds: 3)),
        );
      }
    } catch (e) {
      debugPrint('Hearing error: $e');
      _finish(const [], Deaf.off);
    }
    return answer.future;
  }

  /// Gives up on what is being said now.
  void stop() {
    if (_answer == null) return;
    _finish(const [], Deaf.quiet);
    _speech.cancel().ignore();
  }

  void _onStatus(String status) {
    if (status == SpeechToText.doneStatus) _done();
  }

  void _onError(SpeechRecognitionError e) => _finish(
      const [],
      switch (e.errorMsg) {
        'error_network' ||
        'error_network_timeout' ||
        'error_server' ||
        'error_server_disconnected' ||
        'error_language_not_supported' ||
        'error_language_unavailable' =>
          Deaf.network,
        'error_permission' || 'error_speech_recognizer_disabled' => Deaf.off,
        _ => Deaf.quiet,
      });

  /// Phones measure loudness on scales of their own, so it is compared with
  /// the quietest and the loudest moment so far.
  void _onLevel(double loudness) {
    _low = min(_low, loudness);
    _high = max(_high, loudness);
    level.value = ((loudness - _low) / max(_high - _low, 6)).clamp(0, 1);
  }

  void _done() => _finish(_soFar, _soFar.isEmpty ? Deaf.quiet : null);

  void _finish(List<String> heard, Deaf? deaf) {
    _limit?.cancel();
    final answer = _answer;
    _answer = null;
    level.value = 0;
    if (answer != null && !answer.isCompleted) answer.complete((heard, deaf));
  }
}
