import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../data/word_lists.dart';
import 'app_state.dart';
import 'outside.dart';
import 'review.dart';
import 'strings.dart';

/// The word of the day on Android's home screen. The phone draws it while the
/// app is closed, so it is given what to show for the coming days each time
/// the app is left.
class WordWidget {
  WordWidget._();
  static final WordWidget instance = WordWidget._();

  static const _channel = MethodChannel('dictionary/widget');

  /// After this many days without the app, the words start over.
  static const days = 30;

  AppState? _app;
  AppLifecycleListener? _lifecycle;
  String? _language;

  Future<void> start(AppState app) async {
    _app?.removeListener(_onChanged);
    _lifecycle?.dispose();
    if (!Outside.isHere) return;
    _app = app..addListener(_onChanged);
    _lifecycle = AppLifecycleListener(onHide: update);
    _language = app.languageCode;
    await update();
  }

  void _onChanged() {
    if (_language == _app!.languageCode) return;
    _language = _app!.languageCode;
    update();
  }

  /// What the widget shows, for each day from today on.
  @visibleForTesting
  static Map<String, Object> content(AppState app, WordLists lists) {
    final s = S.inLanguage(app.languageCode);
    final now = AppState.clock();
    var due = 0;
    return {
      'title': s.wordOfDay,
      'from': dayNumber(now),
      'days': [
        for (final (i, more) in app.dueByDay(days).indexed)
          [
            ...() {
              final w =
                  lists.wordOfDay(DateTime(now.year, now.month, now.day + i));
              return [w.word, w.meaning];
            }(),
            // Words that nobody reviews stay due.
            (due += more) > 0 ? s.wordsWaiting(due) : '',
          ],
      ],
    };
  }

  Future<void> update() async {
    final app = _app;
    if (app == null) return;
    try {
      await _channel.invokeMethod<void>(
          'show', jsonEncode(content(app, await WordLists.load())));
    } catch (e) {
      debugPrint('Widget error: $e');
    }
  }

  /// Offers to put the widget on the home screen; false if this phone only
  /// lets people do that themselves.
  Future<bool> add() async {
    try {
      return await _channel.invokeMethod<bool>('add') ?? false;
    } catch (e) {
      debugPrint('Widget error: $e');
      return false;
    }
  }
}
