import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/data/word_lists.dart';
import 'package:mini_project/games/constellation_game.dart';
import 'package:mini_project/games/listen_game.dart';
import 'package:mini_project/games/spell_game.dart';
import 'package:mini_project/games/word_rain_game.dart';
import 'package:mini_project/screens/quiz_page.dart';
import 'package:mini_project/widgets/night.dart';

import 'support.dart';

void main() {
  late WordLists lists;
  setUpAll(() async {
    await openDictionary();
    await loadFonts();
    lists = await WordLists.load();
  });

  /// Opens [game] with "borrow" due, so that it is the first word asked.
  Future<AppState> play(WidgetTester tester, Widget game,
      {List<String> saved = const ['borrow']}) async {
    phoneSize(tester);
    final app = await stateWith(saved: saved);
    await tester.pumpWidget(appWith(app, game));
    await settle(tester);
    return app;
  }

  /// Takes the game off the screen and lets its timers run out.
  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  testWidgets('constellation: joining all groups wins', (tester) async {
    final app =
        await play(tester, const ConstellationGame(word: 'smart'), saved: []);
    for (var round = 1; round <= 5; round++) {
      expect(find.text('กลุ่มที่ $round/5'), findsOneWidget);
      const prompt = 'แตะคำที่ความหมายใกล้กับ ';
      final asked = tester.widget<Text>(find.textContaining(prompt));
      final hub = lists
          .groupOf(asked.textSpan!.toPlainText().substring(prompt.length))!;
      for (final w in hub.same.take(3)) {
        await tester.tap(find.text(w));
        await settle(tester, 4);
      }
      await tester.tap(
          find.widgetWithText(FilledButton, round < 5 ? 'กลุ่มต่อไป' : 'ดูผล'));
      await settle(tester, 6);
    }
    expect(find.text('ไม่พลาดเลยสักคำ'), findsOneWidget);
    expect(app.bestScore(ConstellationGame.id), 200);
    expect(app.todayCount, greaterThanOrEqualTo(15));
    expect(app.favorites, isEmpty);
    await leave(tester);
  });

  testWidgets('constellation: a wrong star costs a life and is kept',
      (tester) async {
    final app =
        await play(tester, const ConstellationGame(word: 'smart'), saved: []);
    final wrong = lists
        .groupOf('smart')!
        .opposite
        .firstWhere((w) => find.text(w).evaluate().isNotEmpty);
    await tester.tap(find.text(wrong));
    await settle(tester, 4);
    expect(find.textContaining('ตรงข้ามกับ smart'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(2));
    expect(app.favorites, [lists[wrong] == null ? 'smart' : wrong]);
    await tester.tap(find.text('เล่นต่อ'));
    await settle(tester, 4);
    expect(find.byType(TeachCard), findsNothing);
    await leave(tester);
  });

  testWidgets('rain: a mistake stops the rain and shows the answer',
      (tester) async {
    final app = await play(tester, const WordRainGame());
    // Countdown, then let every star appear.
    await fall(tester, 6);
    final wrong = lists.words.firstWhere((w) =>
        w.word != 'borrow' && find.text(w.meaning).evaluate().isNotEmpty);
    await tester.tap(find.text(wrong.meaning));
    await settle(tester, 8);
    expect(
        find.text('borrow แปลว่า ${lists['borrow']!.meaning}'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(2));
    expect(app.daysUntilReview('borrow'), 1);
    // Nothing moves while the answer is on screen.
    final star = find.text(lists['borrow']!.meaning);
    final before = tester.getCenter(star);
    await fall(tester, 3);
    expect(tester.getCenter(star), before);
    await tester.tap(find.text('เล่นต่อ'));
    await settle(tester, 6);
    expect(find.byType(TeachCard), findsNothing);
    expect(find.text('borrow'), findsNothing);
    await leave(tester);
  });

  testWidgets('rain: a right answer scores and three misses end the game',
      (tester) async {
    final app = await play(tester, const WordRainGame());
    await fall(tester, 6);
    await tester.tap(find.text(lists['borrow']!.meaning));
    await settle(tester, 6);
    expect(app.todayCount, 1);
    expect(app.daysUntilReview('borrow'), 2);
    for (var i = 0; i < 3; i++) {
      await fall(tester, 12);
      expect(find.text('ตกถึงพื้นก่อน ไม่เป็นไร'), findsOneWidget);
      await tester.tap(find.text(i < 2 ? 'เล่นต่อ' : 'ดูผล'));
      await settle(tester, 6);
    }
    expect(find.text('จบเกม'), findsOneWidget);
    expect(find.text('เก็บไว้ทบทวนพรุ่งนี้'), findsOneWidget);
    expect(app.bestScore(WordRainGame.id), greaterThan(0));
    expect(app.favoriteCount, 4);
    await leave(tester);
  });

  testWidgets('listen: right and wrong answers', (tester) async {
    final app = await play(tester, const ListenGame());
    await tester.enterText(find.byType(TextField), 'Borrow');
    await tester.pump();
    await tester.tap(find.text('ตรวจ'));
    await settle(tester);
    expect(app.daysUntilReview('borrow'), 4, reason: 'typed from memory');
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    await tester.tap(find.text('ตรวจ'));
    await settle(tester, 4);
    expect(find.text('คุณพิมพ์ zzz'), findsOneWidget);
    expect(app.favoriteCount, 2);
    for (var i = 0; i < 8; i++) {
      await tester.tap(find.text('คำต่อไป'));
      await settle(tester, 3);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump();
      await tester.tap(find.text('ตรวจ'));
      await settle(tester, 3);
    }
    await tester.tap(find.text('ดูผล'));
    await settle(tester, 4);
    expect(find.text('คุณตอบถูก 1 จาก 10 ข้อ'), findsOneWidget);
    expect(app.bestScore(ListenGame.id), 10);
    await leave(tester);
  });

  testWidgets('spell: placing the letters in order solves the word',
      (tester) async {
    final app = await play(tester, const SpellGame());
    await settle(tester, 30);
    expect(find.text(lists['borrow']!.meaning), findsOneWidget);
    for (final l in 'BORROW'.split('')) {
      // A used letter stays in the tray but shrinks to nothing.
      final letters = find.text(l);
      final tray = [
        for (var i = 0; i < letters.evaluate().length; i++)
          if (tester.getSize(letters.at(i)).width > 0) letters.at(i)
      ].where((f) => tester.getRect(f).width > 1).last;
      await tester.tap(tray);
      await settle(tester, 4);
    }
    expect(app.todayCount, 1);
    expect(app.daysUntilReview('borrow'), 4);
    await settle(tester, 8);
    await tester.tap(find.text('ข้าม'));
    await settle(tester, 2);
    expect(app.favoriteCount, 2, reason: 'a skipped word is kept');
    await leave(tester);
  });

  testWidgets('spell: a hint makes it weaker proof', (tester) async {
    final app = await play(tester, const SpellGame());
    await settle(tester, 30);
    for (var i = 0; i < 6; i++) {
      await tester.tap(find.text('ใบ้'));
      await settle(tester, 1);
    }
    expect(app.daysUntilReview('borrow'), 2);
    await leave(tester);
  });

  testWidgets('quiz: ten questions from my words', (tester) async {
    final saved = ['borrow', 'smart', 'quiet', 'journey', 'happy'];
    final app = await play(tester, const QuizPage(), saved: saved);
    await tester.tap(find.text('เฉพาะคำของฉัน'));
    await settle(tester);
    for (var i = 1; i <= 10; i++) {
      expect(find.text('ข้อ $i จาก 10'), findsOneWidget);
      final asked = lists.words
          .firstWhere((w) => find.text(w.word).evaluate().isNotEmpty);
      if (i <= 5) expect(saved, contains(asked.word));
      await tester.tap(find.text(asked.meaning));
      await settle(tester, 2);
      expect(find.text('ถูกต้อง!'), findsOneWidget);
      await tester.tap(find.byType(FilledButton));
      await settle(tester, 4);
    }
    expect(find.text('10/10'), findsOneWidget);
    expect(app.bestScore(QuizPage.id), 10);
    expect(app.todayCount, 10);
    await leave(tester);
  });
}

/// Lets a running game go on for [seconds].
Future<void> fall(WidgetTester tester, int seconds) async {
  for (var i = 0; i < seconds * 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
