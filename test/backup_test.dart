import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/core/backup.dart';
import 'package:mini_project/core/review.dart';
import 'package:mini_project/data/models.dart';
import 'package:mini_project/screens/settings_page.dart';

import 'support.dart';

/// [json] packed the way a backup is.
String pack(String json) =>
    'DICT1:${base64.encode(gzip.encode(utf8.encode(json)))}:';

ReviewCard card({required int due, int reviews = 0}) => ReviewCard(
    due: due,
    last: due - 10,
    stability: 3.5,
    difficulty: 5,
    reviews: reviews,
    lapses: 1);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  tearDown(() => AppState.clock = DateTime.now);

  group('the text', () {
    final backup = Backup(
      words: {
        'borrow': card(due: 20800, reviews: 7),
        'ประหยัด': card(due: 20801),
      },
      log: const [1.5, -0.25],
      xp: 1250,
      streak: (last: 20799, days: 12),
      best: const {'rain': 340, 'quiz': 9},
    );

    void expectSame(Backup? b) {
      expect(b!.words.keys, ['borrow', 'ประหยัด']);
      expect(b.words['borrow']!.toJson(), [20800, 20790, 3.5, 5, 7, 1]);
      expect(b.words['ประหยัด']!.toJson(), [20801, 20791, 3.5, 5, 0, 1]);
      expect(b.log, [1.5, -0.25]);
      expect(b.xp, 1250);
      expect(b.streak, (last: 20799, days: 12));
      expect(b.best, {'rain': 340, 'quiz': 9});
    }

    test('gives back what went in', () {
      expectSame(Backup.decode(backup.encode()));
      final empty = Backup.decode(const Backup(words: {}).encode())!;
      expect(empty.words, isEmpty);
      expect(empty.streak, isNull);
    });

    test('of a version before 3.3 is still read', () {
      final old = Backup.decode(pack('{"words":[["borrow",3,20800,7]],"xp":5,'
          '"streak":[20799,2],"best":{"rain":7}}'))!;
      final card = old.words['borrow']!;
      expect((card.due, card.stability, card.reviews), (20800, 8, 7));
      expect((old.xp, old.best['rain'], old.log.length), (5, 7, 0));
    });

    test('is found among other text and across lines', () {
      final code = backup.encode();
      final lines = [
        for (var i = 0; i < code.length; i += 20)
          code.substring(i, min(i + 20, code.length))
      ];
      expectSame(Backup.decode('คำของฉัน 2 คำ: ลองดู\n\n$code\nส่งจากมือถือ'));
      expectSame(Backup.decode(lines.join('\r\n ')));
    });

    test('is refused when part of it is missing or changed', () {
      final code = backup.encode();
      for (var i = 0; i < code.length; i++) {
        expect(Backup.decode(code.substring(0, i)), isNull, reason: 'cut $i');
        expect(Backup.decode(code.substring(i + 1)), isNull, reason: 'from $i');
      }
      // One wrong letter, except in the header, which holds no data.
      for (var i = 6 + 16; i < code.length - 3; i++) {
        final wrong = code.replaceRange(i, i + 1, code[i] == 'A' ? 'B' : 'A');
        expect(Backup.decode(wrong), isNull, reason: 'letter $i');
      }
    });

    test('stays short', () {
      final random = Random(3);
      final many = Backup(words: {
        for (var i = 0; i < 1000; i++)
          String.fromCharCodes(
                  [for (var k = 0; k < 8; k++) 97 + random.nextInt(26)]):
              card(due: 20800 + i % 90, reviews: i % 12)
      });
      expect(many.encode().length, lessThan(20000));
      expect(Backup.decode(many.encode())!.words.length, 1000);
    });

    test('that was not made by the app does no harm', () {
      for (final text in [
        '',
        'DICT1::',
        'DICT1:====:',
        'DICT1:AAAA:',
        'DICT1:${base64.encode(utf8.encode('{"words":[]}'))}:',
        pack(''),
        pack('null'),
        pack('[]'),
        pack('{"words":{}}'),
        pack('{"words":'),
        'DICT1:${'A' * 2000000}:',
        // 200 MB of spaces in 200 KB.
        'DICT1:${base64.encode(gzip.encode(List.filled(200000000 ~/ 10, 32)))}:',
      ]) {
        expect(Backup.decode(text), isNull,
            reason: text.substring(0, min(60, text.length)));
      }

      final odd = Backup.decode(pack(jsonEncode({
        'words': [
          ['good', 1, 20800, 2],
          ['', 1, 1, 1],
          ['x' * 101, 1, 1, 1],
          ['short', 1],
          ['text', '1', '2', '3'],
          [1, 2, 3, 4],
          'word',
          null,
        ],
        'xp': -5,
        'streak': [1, 'many'],
        'best': {'rain': 10, 'xp': '9', '../x': 9, 'quiz': 1e30, 'LONG': 1},
      })))!;
      expect(odd.words.keys, ['good']);
      expect(odd.xp, 0);
      expect(odd.streak, isNull);
      expect(odd.best, {'rain': 10});
    });

    test('random letters never fail', () {
      final random = Random(4);
      const letters = 'ABCxyz019+/= \n:';
      for (var i = 0; i < 2000; i++) {
        Backup.decode('DICT1:${[
          for (var k = random.nextInt(60); k > 0; k--)
            letters[random.nextInt(letters.length)]
        ].join()}:');
      }
    });
  });

  group('restoring', () {
    test('after installing again brings everything back', () async {
      AppState.clock = () => DateTime(2026, 12, 31, 9);
      final old = await stateWith(saved: ['borrow', 'happy', 'ประหยัด']);
      old
        ..rateReview('borrow', Recall.remembered)
        ..rateReview('happy', Recall.unsure)
        ..finishGame('rain', 120, xpEarned: 300)
        ..finishGame('quiz', 8);
      final text = old.backup().encode();

      final fresh = await stateWith();
      expect(fresh.restore(Backup.decode(text)!), 3);
      for (final app in [fresh, await AppState.load()]) {
        expect(app.favorites, old.favorites);
        for (final w in old.favorites) {
          expect(app.cardOf(w)!.toJson(), old.cardOf(w)!.toJson());
        }
        expect(app.recall, (reviews: 2, remembered: 2));
        expect(app.pace, old.pace);
        expect(app.xp, 300);
        expect(app.streak, 1);
        expect(app.bestScore('rain'), 120);
        expect(app.bestScore('quiz'), 8);
        expect(app.dueWords, ['ประหยัด']);
      }
    });

    test('takes nothing away and works twice', () async {
      final today = dayNumber(DateTime.now());
      final app = await stateWith(saved: [
        'mine',
        'both'
      ], more: {
        'review_cards': '{"mine":[2,$today,3],"both":[5,${today + 30},9]}',
        'review_log': '[1,1]',
        'xp': 500,
        'best_rain': 200,
      });
      final backup = Backup(
        words: {
          'older': card(due: today - 40, reviews: 1),
          'both': card(due: today, reviews: 2),
        },
        log: const [-1],
        xp: 100,
        best: const {'rain': 50, 'spell': 70},
      );
      var told = 0;
      app.addListener(() => told++);
      expect(app.restore(backup), 1);
      expect(told, greaterThan(0));
      expect(app.restore(backup), 0);
      expect(app.favorites, ['both', 'mine', 'older']);
      expect(app.cardOf('both')!.reviews, 9, reason: 'reviewed more often');
      expect(app.dueWords, ['older', 'mine']);
      expect(app.recall, (reviews: 2, remembered: 2));
      expect(app.xp, 500);
      expect(app.bestScore('rain'), 200);
      expect(app.bestScore('spell'), 70);
    });

    test('takes the review of the word that was reviewed more', () async {
      final app = await stateWith(saved: ['a']);
      app.restore(
          Backup(words: {'a': card(due: app.today + 100000, reviews: 4)}));
      expect(app.cardOf('a')!.reviews, 4);
      expect(app.daysUntilReview('a'), ReviewCard.maxWait,
          reason: 'no wait is longer');
    });

    test('joins the streaks', () async {
      AppState.clock = () => DateTime(2026, 12, 31, 9);
      final today = dayNumber(AppState.clock());
      for (final (mine, theirs, joined) in <(Streak?, Streak?, int)>[
        (null, null, 0),
        (null, (last: today, days: 5), 5),
        (null, (last: today - 1, days: 5), 5),
        (null, (last: today - 2, days: 5), 0),
        ((last: today, days: 2), null, 2),
        // Played on after installing again.
        ((last: today, days: 1), (last: today - 1, days: 5), 6),
        ((last: today, days: 2), (last: today - 2, days: 5), 7),
        ((last: today, days: 2), (last: today - 3, days: 5), 2),
        ((last: today, days: 3), (last: today - 1, days: 2), 3),
        ((last: today, days: 3), (last: today, days: 8), 8),
        // From another phone that played later.
        ((last: today - 1, days: 3), (last: today, days: 1), 4),
        // A date that is still to come.
        ((last: today, days: 2), (last: today + 9, days: 99), 2),
      ]) {
        final app = await stateWith(more: {
          if (mine != null) ...{
            'streak': mine.days,
            'last_played': DateTime.utc(1970, 1, 1 + mine.last)
                .toIso8601String()
                .substring(0, 10),
          }
        });
        app.restore(Backup(words: const {}, streak: theirs));
        expect(app.streak, joined, reason: '$mine and $theirs');
        expect((await AppState.load()).streak, joined);
      }
    });
  });

  group('in settings', () {
    Future<AppState> open(WidgetTester tester,
        {List<String> saved = const [], String language = 'th'}) async {
      phoneSize(tester);
      final app = await stateWith(saved: saved, more: {
        'ui_language': language,
        'text_scale': 1.0,
      });
      await tester.pumpWidget(appWith(app, const SettingsPage()));
      await settle(tester, 3);
      await tester.scrollUntilVisible(
          find.text(language == 'th' ? 'กู้คืนคำ' : 'Restore words'), 300,
          scrollable: find.byType(Scrollable).first);
      await settle(tester, 2);
      return app;
    }

    void clipboard(WidgetTester tester, String? text) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async => call.method == 'Clipboard.getData' && text != null
              ? {'text': text}
              : null);
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
    }

    testWidgets('words are sent out and come back', (tester) async {
      final shared = <MethodCall>[];
      const share = MethodChannel('dev.fluttercommunity.plus/share');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(share,
          (call) async {
        shared.add(call);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(share, null));

      await open(tester);
      await tester.tap(find.text('สำรองคำของฉัน'));
      await settle(tester, 4);
      expect(find.text('ยังไม่มีคำให้สำรอง'), findsOneWidget);
      expect(shared, isEmpty);

      await open(tester, saved: ['borrow', 'happy']);
      await tester.tap(find.text('สำรองคำของฉัน'));
      await settle(tester, 4);
      final text = shared.single.arguments['text'] as String;
      expect(text, startsWith('คำของฉันในแอป Dictionary 2 คำ'));

      final app = await open(tester, saved: ['happy']);
      clipboard(tester, text);
      await tester.tap(find.text('กู้คืนคำ'));
      await settle(tester, 4);
      await tester.tap(find.text('วางและกู้คืน'));
      await settle(tester, 4);
      expect(app.favorites, ['happy', 'borrow']);
      expect(find.text('กู้คืนแล้ว เพิ่ม 1 คำ'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('a wrong text is explained and can be tried again',
        (tester) async {
      final app = await open(tester, saved: ['happy']);
      await tester.tap(find.text('กู้คืนคำ'));
      await settle(tester, 4);
      for (final text in [null, 'สวัสดี', 'DICT1:AAAA']) {
        clipboard(tester, text);
        await tester.tap(find.text('วางและกู้คืน'));
        await settle(tester, 2);
        expect(find.text('ไม่เจอข้อความที่สำรองไว้ หรืออาจคัดลอกมาไม่ครบ'),
            findsOneWidget);
      }
      await tester.tap(find.text('ยกเลิก'));
      await settle(tester, 4);
      expect(find.text('วางและกู้คืน'), findsNothing);
      expect(app.favorites, ['happy']);
    });

    for (final language in ['th', 'en']) {
      testWidgets('it fits a small phone with large text ($language)',
          (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.4;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await open(tester, language: language);
        tester.view.physicalSize = const Size(640, 1136);
        await settle(tester, 2);
        final restore =
            find.text(language == 'th' ? 'กู้คืนคำ' : 'Restore words');
        await tester.ensureVisible(restore);
        await tester.pump();
        await tester.tap(restore);
        await settle(tester, 4);
        clipboard(tester, null);
        await tester.tap(find.byType(FilledButton));
        await settle(tester, 4);
        for (final t in tester.widgetList<Text>(find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(Text)))) {
          expect(isThaiText(t.data!), language == 'th', reason: t.data);
        }
      });
    }
  });
}
