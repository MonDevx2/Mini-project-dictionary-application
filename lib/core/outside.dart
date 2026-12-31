import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Why the app was opened from outside: to look [text] up, or, without one,
/// to review. With [leave], the person came from another app and goes back
/// there afterwards.
typedef Visit = ({String text, bool leave});

/// Text sent from other apps and taps on the word widget. Only Android has
/// these.
class Outside {
  Outside._();
  static final Outside instance = Outside._();

  static const _channel = MethodChannel('dictionary/outside');

  /// More than this is cut off. It is also the most that Android reads out.
  static const maxText = 4000;

  static bool get isHere =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Calls [arrived] when someone comes in while the app is running.
  void listen(VoidCallback? arrived) =>
      _channel.setMethodCallHandler(arrived == null
          ? null
          : (_) async {
              arrived();
            });

  /// Whoever came in last, once.
  Future<Visit?> take() async {
    if (!isHere) return null;
    try {
      final visit = await _channel.invokeMapMethod<String, Object?>('take');
      if (visit == null) return null;
      return (
        text: (visit['text'] as String? ?? '').trim(),
        leave: visit['leave'] == true,
      );
    } catch (e) {
      debugPrint('Outside error: $e');
      return null;
    }
  }

  /// Goes back to the app that was open before this one.
  Future<void> leave() async {
    try {
      await _channel.invokeMethod<void>('leave');
    } catch (e) {
      debugPrint('Outside error: $e');
    }
  }
}
