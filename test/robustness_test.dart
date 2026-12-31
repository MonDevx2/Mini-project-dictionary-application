import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/core/review.dart';
import 'package:mini_project/data/dictionary_db.dart';
import 'package:mini_project/data/spelling.dart';
import 'package:mini_project/main.dart';
import 'package:mini_project/screens/home_shell.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support.dart';

/// Hostile and damaged input: nothing here may crash the app, change the
/// dictionary or show more than what was asked for.
void main() {
  setUpAll(() async {
    await openDictionary();
    await loadFonts();
  });
  final db = DictionaryDb.instance;
  tearDown(() => AppState.clock = DateTime.now);

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  group('search', () {
    test('treats SQL as plain text', () async {
      for (final q in [
        "' OR 1=1 --",
        "' OR '1'='1",
        "x'; DROP TABLE eng2th; --",
        "' UNION SELECT name, sql FROM sqlite_master --",
        '" OR ""="',
        ') OR (1=1',
        "กิน' OR 1=1 --",
      ]) {
        expect((await db.search(q)).hits, isEmpty, reason: q);
        expect(await db.lookup(q), isNull, reason: q);
        expect(await db.pairsFor([q]), isEmpty, reason: q);
        expect(await db.meaningsOf([q]), isEmpty, reason: q);
      }
      expect((await db.lookup('happy'))?.word, 'happy');
    });

    test('wildcards do not match everything', () async {
      for (final q in [
        '%',
        '_',
        '%%%%',
        '____',
        r'\',
        r'\%',
        'a%z',
        'h_ppy%'
      ]) {
        final words = (await db.search(q)).hits.map((h) => h.word);
        expect(words.where((w) => !w.contains(q)).where((w) => w.length > 8),
            isEmpty,
            reason: q);
      }
    });

    test('text of any length is answered', () async {
      for (final n in [DictionaryDb.maxQuery, 101, 10000, 60000, 1000000]) {
        for (final c in ['a', 'ก', '%', '😀']) {
          expect((await db.search(c * n)).hits, isEmpty, reason: '$n × $c');
          expect(await db.lookup(c * n), isNull, reason: '$n × $c');
        }
      }
    });

    test('random input never fails', () async {
      final random = Random(1);
      const odd = "'\"%_\\;-()[]{}<>&|\$*?/ \t\n\u0000\u200B\u202E\uD800\uFFFD"
          'aeiouthsงกนเ็์ำ😀é';
      for (var i = 0; i < 300; i++) {
        final q = String.fromCharCodes([
          for (var k = random.nextInt(14); k >= 0; k--)
            random.nextInt(4) == 0
                ? random.nextInt(0xFFFF)
                : odd.codeUnitAt(random.nextInt(odd.length)),
        ]);
        await db.search(q);
        await db.lookup(q);
        baseForms(q);
      }
      expect((await db.search('happy')).hits.first.word, 'happy');
    });

    test('many words at once', () async {
      final many = [for (var i = 0; i < 3000; i++) 'zz$i', 'happy'];
      expect((await db.meaningsOf(many)).keys, ['happy']);
    });

    testWidgets('a pasted page does not leave the spinner running',
        (tester) async {
      phoneSize(tester);
      await tester.pumpWidget(DictionaryApp(state: await stateWith()));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'happy ' * 20000);
      await settle(tester);
      expect(
          tester
              .widget<TextField>(find.byType(TextField))
              .controller!
              .text
              .length,
          DictionaryDb.maxQuery);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('ไม่พบคำที่ค้นหา'), findsOneWidget);
      await leave(tester);
    });
  });

  group('the copied dictionary', () {
    late File file;
    setUp(() async => file = File(p.join(
        await databaseFactory.getDatabasesPath(), 'lexitron_v2.sqlite')));

    for (final (name, damage) in <(String, void Function(File))>[
      (
        'cut short',
        (f) {
          final whole = f.readAsBytesSync();
          f.writeAsBytesSync(whole.sublist(0, whole.length ~/ 3));
        }
      ),
      ('empty', (f) => f.writeAsBytesSync([])),
      ('not a database', (f) => f.writeAsStringSync('hello ' * 5000)),
      ('missing', (f) => f.deleteSync()),
    ]) {
      test('is made again when it is $name', () async {
        await db.close();
        // Without the indexes, as an interrupted copy would be.
        if (name == 'cut short') {
          file.writeAsBytesSync(
              File('assets/db/lexitron.sqlite').readAsBytesSync());
        }
        damage(file);
        expect((await db.lookup('happy'))?.word, 'happy');
        expect((await db.search('ประหยัด')).hits, isNotEmpty);
        expect(File('${file.path}.part').existsSync(), isFalse);
      });
    }

    test('is tried again after a failure', () async {
      await db.close();
      final dir = await databaseFactory.getDatabasesPath();
      final blocked = File(p.join(dir, 'blocked'))..writeAsStringSync('');
      // A folder cannot be made inside a file.
      await databaseFactory.setDatabasesPath(p.join(blocked.path, 'db'));
      await expectLater(db.lookup('happy'), throwsA(anything));
      await databaseFactory.setDatabasesPath(dir);
      expect((await db.lookup('happy'))?.word, 'happy');
    });

    test('of an older version is removed', () async {
      await db.close();
      final old = File(p.join(file.parent.path, 'lexitron_v1.sqlite'))
        ..writeAsStringSync('old');
      file.deleteSync();
      await db.warmUp();
      expect(old.existsSync(), isFalse);
    });
  });

  group('damaged settings', () {
    for (final (name, stored) in <(String, Map<String, Object>)>[
      ('dates', {'last_played': 'soon', 'streak': 3, 'today_date': '--'}),
      (
        'sizes that are not numbers',
        {'text_scale': double.nan, 'speech_rate': double.infinity}
      ),
      ('sizes too small', {'text_scale': 0.0, 'speech_rate': -5.0}),
      ('sizes too large', {'text_scale': 1e9, 'speech_rate': 1e9}),
      (
        'negative numbers',
        {'xp': -9999, 'streak': -1, 'quiz_best': -1, 'theme_mode': -1}
      ),
      (
        'numbers out of range',
        {'theme_mode': 99, 'accent_index': 99, 'game_level': 99}
      ),
      (
        'text for everything',
        {
          for (final k in [
            'favorite_list',
            'history_list',
            'theme_mode',
            'accent_index',
            'text_scale',
            'speech_rate',
            'keep_history',
            'quiz_best',
            'xp',
            'streak',
            'game_level',
            'today_words',
            'best_rain',
          ])
            k: 'x'
        }
      ),
      (
        'numbers for text',
        {'ui_language': 1, 'last_played': 1, 'review_cards': 1, 'today_date': 1}
      ),
      ('an unknown language', {'ui_language': '<script>'}),
      ('no language', {'ui_language': ''}),
      (
        'odd words',
        {
          'favorite_list': ['', ' ', 'a' * 5000, "'; --", '\u0000', 'a', 'a'],
          'history_list': ['', 'happy', 'happy'],
        }
      ),
      (
        'review dates out of range',
        {
          'favorite_list': ['borrow', 'happy'],
          'review_cards': '{"borrow":[1,9223372036854775807,1],'
              '"happy":[-5,-9223372036854775808,-1]}',
        }
      ),
      (
        'broken reviews',
        {
          'favorite_list': ['borrow'],
          'review_cards': '{"borrow":[1,'
        }
      ),
    ]) {
      testWidgets('$name do not stop the app', (tester) async {
        phoneSize(tester);
        SharedPreferences.setMockInitialValues(stored);
        final app = await AppState.load();
        expect(app.textScale, inInclusiveRange(0.85, 1.4));
        expect(app.speechRate, inInclusiveRange(0.2, 1.0));
        expect(app.xp, 0);
        expect(app.streak, 0);
        expect(app.bestScore('rain'), 0);
        expect(['th', 'en'], contains(app.languageCode));
        expect(app.favorites.toSet().length, app.favoriteCount);
        for (final w in app.favorites) {
          expect(
              app.daysUntilReview(w), inInclusiveRange(0, ReviewCard.maxWait));
        }
        await tester.pumpWidget(DictionaryApp(state: app));
        await settle(tester);
        for (final icon in [
          Icons.auto_awesome_rounded,
          Icons.sports_esports_rounded,
          Icons.person_rounded,
        ]) {
          await tester.tap(find.byIcon(icon).first);
          await settle(tester, 6);
          expect(tester.takeException(), isNull, reason: '$icon');
        }
        // It still works and saves.
        app.finishGame('rain', 10, xpEarned: 5);
        app.missed('quiet');
        final again = await AppState.load();
        expect(again.xp, 5);
        expect(again.streak, 1);
        expect(again.favorites, contains('quiet'));
        await leave(tester);
      });
    }

    test('random reviews are read or replaced', () async {
      final random = Random(2);
      Object? any(int depth) => switch (random.nextInt(depth > 2 ? 5 : 7)) {
            0 => null,
            1 => random.nextInt(1 << 32) - (1 << 31),
            2 => random.nextDouble() * 1e18,
            3 => '"\\u0000x"',
            4 => random.nextBool(),
            5 => [for (var i = random.nextInt(5); i > 0; i--) any(depth + 1)],
            _ => '{"borrow":${any(depth + 1)}}',
          };
      for (var i = 0; i < 500; i++) {
        final app = await stateWith(
            saved: ['borrow'], more: {'review_cards': '{"borrow":${any(0)}}'});
        expect(app.favorites, ['borrow']);
        expect(app.daysUntilReview('borrow'),
            inInclusiveRange(0, ReviewCard.maxWait));
        app.rateReview('borrow', Recall.remembered);
      }
    });
  });

  test('a streak lasts through the days the clocks change', () async {
    // Both changes in Europe and America; days of 23 and 25 hours.
    for (final first in [
      DateTime(2026, 3, 6),
      DateTime(2026, 3, 27),
      DateTime(2026, 10, 23),
      DateTime(2026, 10, 30),
    ]) {
      final app = await stateWith();
      for (var i = 0; i < 6; i++) {
        AppState.clock =
            () => DateTime(first.year, first.month, first.day + i, 9);
        app.finishGame('rain', 1);
        expect(app.streak, i + 1, reason: '${AppState.clock()}');
      }
      AppState.clock =
          () => DateTime(first.year, first.month, first.day + 7, 9);
      expect(app.streak, 0, reason: 'a day was left out');
      app.finishGame('rain', 1);
      expect(app.streak, 1);
    }
  });

  testWidgets('another app cannot open a page that is not there',
      (tester) async {
    phoneSize(tester);
    for (final route in ['/evil/../x?y=1', '//', 'javascript:alert(1)']) {
      tester.platformDispatcher.defaultRouteNameTestValue = route;
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      await tester.pumpWidget(DictionaryApp(state: await stateWith()));
      await settle(tester);
      tester.takeException(); // "Could not navigate", in debug mode only
      expect(find.byType(HomeShell), findsOneWidget, reason: route);
      await leave(tester);
    }
  });
}
