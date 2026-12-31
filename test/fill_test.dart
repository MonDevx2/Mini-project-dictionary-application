import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/data/sentences.dart';
import 'package:mini_project/data/word_lists.dart';
import 'package:mini_project/games/fill_game.dart';
import 'package:mini_project/games/game_over_sheet.dart';
import 'package:mini_project/games/game_ui.dart';

import 'support.dart';

void main() {
  setUpAll(openDictionary);

  group('sentences to ask about', () {
    List<String> fit(String word, List<String> all) => [
          for (final x
              in gapsFor(word, [for (final x in all) Sentence.parse(x)]))
            x.text
        ];

    test('have the word once, just as it is in the dictionary', () {
      expect(
          fit('borrow', [
            'May I *borrow* your lawn mower?',
            '*Borrow* some of my books.',
            'He *borrowed* a lot of money.',
            'To *borrow* and to borrow again.',
            'He borrows what he can *borrow*.',
          ]),
          ['May I borrow your lawn mower?', 'Borrow some of my books.']);
      expect(fit('sue', ['Mary plays best, with John and *Sue* following.']),
          isEmpty,
          reason: 'someone called Sue');
    });

    test('tell something and fit on a phone', () {
      expect(
          fit('happy', [
            'a *happy* smile',
            'spent many *happy* days on the beach',
            '${'a very long sentence ' * 5}*happy*',
          ]),
          ['spent many happy days on the beach']);
    });

    test('are there for many words of each level', () async {
      final lists = await WordLists.load();
      final sentences = await Sentences.load();
      for (final level in [1, 2, 3]) {
        final words = lists.ofLevel(level);
        final able = words
            .where((w) => gapsFor(w.word, sentences.of(w.word)).isNotEmpty);
        expect(able.length / words.length, greaterThan(0.3), reason: '$level');
      }
    });
  });

  group('the game', () {
    Future<AppState> open(WidgetTester tester,
        {List<String> saved = const []}) async {
      phoneSize(tester);
      final app = await stateWith(saved: saved);
      await tester.pumpWidget(appWith(app, const FillGame()));
      await settle(tester, 30);
      return app;
    }

    Future<void> leave(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }

    List<String> options(WidgetTester tester) => [
          for (final o
              in tester.widgetList<OptionTile>(find.byType(OptionTile)))
            o.label
        ];

    /// The sentence on screen, with the gap as one odd character.
    String sentence(WidgetTester tester) => tester
        .widgetList<RichText>(find.byType(RichText))
        .map((t) => t.text.toPlainText())
        .firstWhere((t) => t.contains('\uFFFC'));

    /// The option that makes the sentence one of its own examples.
    Future<int> answer(WidgetTester tester) async {
      final [before, after] = sentence(tester).split('\uFFFC');
      final sentences = (await tester.runAsync(() => Sentences.load()))!;
      final all = options(tester);
      return all.indexWhere((w) =>
          sentences.of(w).any((x) => x.before == before && x.after == after));
    }

    Future<void> pick(WidgetTester tester, int i) async {
      await tester.tap(find.byType(OptionTile).at(i));
      await settle(tester);
    }

    testWidgets('gives 10 points for an answer without help', (tester) async {
      final app = await open(tester);
      expect(options(tester).toSet(), hasLength(4));
      await pick(tester, await answer(tester));
      expect(find.text('ถูกต้อง +10'), findsOneWidget);
      expect(find.byType(OptionTile), findsNothing);
      expect(app.todayCount, 1);
      expect(app.favoriteCount, 0);
      await leave(tester);
    });

    testWidgets('gives 5 with a hint, and shows it after a mistake',
        (tester) async {
      final app = await open(tester);
      await tester.tap(find.text('ขอคำใบ้ (จะได้แค่ 5 คะแนน)'));
      await settle(tester);
      expect(find.textContaining('คำที่หายไปแปลว่า'), findsOneWidget);
      await pick(tester, await answer(tester));
      expect(find.text('ถูกต้อง +5'), findsOneWidget);
      await tester.tap(find.text('ประโยคต่อไป'));
      await settle(tester);

      final right = await answer(tester);
      final wrong = right == 0 ? 1 : 0;
      await pick(tester, wrong);
      expect(find.textContaining('ยังไม่ใช่ ลองอีกครั้ง'), findsOneWidget);
      await pick(tester, wrong); // the same one again changes nothing
      expect(find.byType(OptionTile), findsNWidgets(4));
      await pick(tester, right);
      expect(find.text('ถูกต้อง +5'), findsOneWidget);
      expect(app.favoriteCount, 0, reason: 'nothing was missed');
      await leave(tester);
    });

    testWidgets('keeps a word that was missed twice', (tester) async {
      final app = await open(tester);
      final right = await answer(tester);
      final word = options(tester)[right];
      final [a, b, ...] = [0, 1, 2, 3].where((i) => i != right).toList();
      await pick(tester, a);
      await pick(tester, b);
      expect(find.text('คำตอบคือ $word'), findsOneWidget);
      expect(app.favorites, [word]);
      await leave(tester);
    });

    testWidgets('asks about saved words, and counts to 100', (tester) async {
      final app = await open(tester, saved: ['borrow']);
      var asked = '';
      for (var i = 0; i < 10; i++) {
        final right = await answer(tester);
        asked += ' ${options(tester)[right]}';
        await pick(tester, right);
        await tester.tap(find.text(i < 9 ? 'ประโยคต่อไป' : 'ดูผล'));
        await settle(tester);
      }
      expect(asked, contains('borrow'));
      expect(find.byType(GameOverCard), findsOneWidget);
      expect(app.bestScore(FillGame.id), 100);
      expect(app.xp, 50);
      await settle(tester, 20);
      await tester.tap(find.text('เล่นอีกครั้ง'));
      await settle(tester, 30);
      expect(find.byType(GameOverCard), findsNothing);
      expect(find.byType(OptionTile), findsNWidgets(4));
      await leave(tester);
    });

    testWidgets('fits a small phone with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 2;
      for (final size in const [Size(640, 1136), Size(1136, 640)]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(appWith(await stateWith(), const FillGame()));
        await settle(tester, 30);
        final right = await answer(tester);
        for (final i in [0, 1, 2, 3].where((i) => i != right).take(2)) {
          await tester.ensureVisible(find.byType(OptionTile).at(i));
          await settle(tester, 4);
          await pick(tester, i);
        }
        expect(find.textContaining('คำตอบคือ'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await leave(tester);
      }
    });
  });
}
