import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/core/review.dart';

import 'support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => AppState.clock = DateTime.now);

  test('settings start with sensible values', () async {
    final app = await stateWith();
    expect(app.themeMode, ThemeMode.system);
    expect(app.accent, accentColors.first);
    expect(app.textScale, 1);
    expect(app.speechRate, 0.5);
    expect(app.keepHistory, isTrue);
    expect(app.gameLevel, 1);
    expect(app.levelProgress, 0);
  });

  test('settings are announced and survive a restart', () async {
    final app = await stateWith();
    var told = 0;
    app.addListener(() => told++);
    app
      ..languageCode = 'en'
      ..themeMode = ThemeMode.dark
      ..accentIndex = 3
      ..textScale = 1.2
      ..speechRate = 0.8
      ..keepHistory = false
      ..gameLevel = 2;
    expect(told, 7);

    final again = await AppState.load();
    expect(again.languageCode, 'en');
    expect(again.themeMode, ThemeMode.dark);
    expect(again.accent, accentColors[3]);
    expect(again.textScale, 1.2);
    expect(again.speechRate, 0.8);
    expect(again.keepHistory, isFalse);
    expect(again.gameLevel, 2);
  });

  test('the game level stays between 1 and 3', () async {
    final app = await stateWith();
    expect((app..gameLevel = 9).gameLevel, 3);
    expect((app..gameLevel = 0).gameLevel, 1);
  });

  group('history', () {
    test('is newest first, with each word once', () async {
      final app = await stateWith();
      for (final w in ['a', 'b', 'a', 'c']) {
        app.addHistory(w);
      }
      expect(app.history, ['c', 'a', 'b']);
      expect((await AppState.load()).history, ['c', 'a', 'b']);
    });

    test('forgets the oldest words when it is full', () async {
      final app = await stateWith();
      for (var i = 0; i < AppState.maxHistory + 5; i++) {
        app.addHistory('w$i');
      }
      expect(app.historyCount, AppState.maxHistory);
      expect(app.history.last, 'w5');
    });

    test('is not kept when switched off', () async {
      final app = await stateWith(more: {'keep_history': false});
      app.addHistory('a');
      expect(app.history, isEmpty);
    });

    test('a removed word goes back where it was', () async {
      final app = await stateWith(more: {
        'history_list': ['a', 'b', 'c']
      });
      app.removeHistory('b');
      app.removeHistory('b');
      expect(app.history, ['c', 'a']);
      app.restoreHistory('b', 1);
      app.restoreHistory('b', 0);
      expect(app.history, ['c', 'b', 'a']);
      app.clearHistory();
      expect((await AppState.load()).history, isEmpty);
    });
  });

  group('saved words', () {
    test('are kept once and go back where they were', () async {
      final app = await stateWith(saved: ['a', 'b', 'c']);
      app.restoreFavorite('b', 0);
      app.removeFavorite('nothing');
      expect(app.favorites, ['c', 'b', 'a']);
      app.removeFavorite('b');
      app.restoreFavorite('b', 99);
      expect(app.favorites, ['c', 'a', 'b']);
      expect(app.toggleFavorite('a'), isFalse);
      expect(app.isFavorite('a'), isFalse);
    });

    test('clearing them clears their reviews', () async {
      final app = await stateWith(saved: ['a', 'b']);
      app.clearFavorites();
      expect(app.favoriteCount, 0);
      expect(app.cardOf('a'), isNull);
      expect(app.memoryOf('a'), Memory.learning);
      expect((await AppState.load()).dueWords, isEmpty);
    });

    test('a word that was not saved cannot be reviewed', () async {
      final app = await stateWith();
      app.rateReview('a', Recall.remembered);
      expect(app.cardOf('a'), isNull);
      expect(app.todayCount, 0);
    });
  });

  test('a day without playing ends the streak', () async {
    final app = await stateWith();
    AppState.clock = () => DateTime(2026, 12, 30, 23, 59);
    app.finishGame('rain', 1);
    AppState.clock = () => DateTime(2026, 12, 31, 0, 1);
    expect(app.streak, 1, reason: 'today can still continue it');
    app.finishGame('rain', 1);
    AppState.clock = () => DateTime(2027, 1, 1, 12);
    app.finishGame('rain', 1);
    expect(app.streak, 3);
    AppState.clock = () => DateTime(2027, 1, 3);
    expect(app.streak, 0);
  });

  test('the best quiz of older versions still counts', () async {
    final app = await stateWith(more: {'quiz_best': 8});
    expect(app.bestScore('quiz'), 8);
    expect(app.finishGame('quiz', 7), isFalse);
    expect(app.finishGame('quiz', 9), isTrue);
    expect(app.bestScore('quiz'), 9);
    expect(app.bestScore('rain'), 0);
  });

  test('a reset leaves nothing behind', () async {
    final app = await stateWith(saved: [
      'a'
    ], more: {
      'history_list': ['b'],
      'theme_mode': 2,
      'text_scale': 1.4,
      'game_level': 3,
    });
    app
      ..finishGame('rain', 50, xpEarned: 100)
      ..practised('a');
    await app.resetAll();
    for (final state in [app, await AppState.load()]) {
      expect(state.favorites, isEmpty);
      expect(state.history, isEmpty);
      expect(state.themeMode, ThemeMode.system);
      expect(state.textScale, 1);
      expect(state.gameLevel, 1);
      expect(state.xp, 0);
      expect(state.streak, 0);
      expect(state.todayCount, 0);
      expect(state.bestScore('rain'), 0);
    }
  });
}
