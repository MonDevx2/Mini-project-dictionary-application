import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/data/word_lists.dart';
import 'package:mini_project/games/constellation_game.dart';
import 'package:mini_project/games/game_ui.dart';
import 'package:mini_project/games/listen_game.dart';
import 'package:mini_project/games/spell_game.dart';
import 'package:mini_project/games/word_pool.dart';
import 'package:mini_project/games/word_rain_game.dart';
import 'package:mini_project/screens/quiz_page.dart';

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

  testWidgets('spell: letters go back, a wrong word clears', (tester) async {
    final app = await play(tester, const SpellGame());
    await settle(tester, 30);
    int placed() => _tray(tester).fold(6, (n, _) => n - 1);
    await tester.tap(find.text('สลับ'));
    await settle(tester, 2);
    expect(_tray(tester), hasLength(6));

    await tester.tap(_tray(tester).first);
    await settle(tester, 4);
    expect(placed(), 1);
    // The placed letter is the topmost one with that text.
    await tester.tapAt(_slot(tester, 0));
    await settle(tester, 8);
    expect(placed(), 0);

    // "w" comes last in borrow, so starting with it is wrong.
    await tester.tap(
        _tray(tester).firstWhere((f) => (tester.widget<Text>(f)).data == 'W'));
    await settle(tester, 4);
    while (_tray(tester).isNotEmpty) {
      await tester.tap(_tray(tester).first);
      await settle(tester, 3);
    }
    await settle(tester);
    expect(_tray(tester), hasLength(6), reason: 'start again');
    expect(app.todayCount, 0);

    // A hint replaces a wrong letter.
    await tester.tap(
        _tray(tester).firstWhere((f) => (tester.widget<Text>(f)).data == 'W'));
    await settle(tester, 4);
    await tester.tap(find.text('ใบ้'));
    await settle(tester, 4);
    expect(
        _tray(tester).map((f) => tester.widget<Text>(f).data), contains('W'));
    expect(_tray(tester).map((f) => tester.widget<Text>(f).data),
        isNot(contains('B')));
    await leave(tester);
  });

  testWidgets('spell: when the time is up the word is kept, then play again',
      (tester) async {
    final app = await play(tester, const SpellGame(), saved: []);
    await settle(tester, 30);
    await fall(tester, 62);
    await settle(tester);
    expect(find.text('หมดเวลา!'), findsOneWidget);
    expect(find.text('สะกดถูก 0 คำ'), findsOneWidget);
    expect(app.favoriteCount, 1);
    expect(app.streak, 1);
    await tester.tap(find.text('เล่นอีกครั้ง'));
    await settle(tester);
    await fall(tester, 5);
    expect(find.text('หมดเวลา!'), findsNothing);
    expect(find.text('60'), findsNothing, reason: 'the clock runs');
    await leave(tester);
  });

  testWidgets('rain: five in a row reach level 2', (tester) async {
    final app = await play(tester, const WordRainGame());
    await fall(tester, 4);
    for (var i = 1; i <= 5; i++) {
      for (var k = 0; k < 60 && app.todayCount < i; k++) {
        final asked = lists.words
            .where((w) => find.text(w.word).evaluate().isNotEmpty)
            .firstOrNull;
        final star = find.text(asked?.meaning ?? '').hitTestable();
        if (star.evaluate().isNotEmpty) await tester.tap(star.first);
        await settle(tester, 1);
      }
      expect(app.todayCount, i);
      if (i > 1) expect(find.text('x$i'), findsOneWidget);
      if (i == 5) expect(find.text('เลเวล 2!'), findsOneWidget);
      await settle(tester, 6);
    }
    expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(3));
    await fall(tester, 2);
    expect(find.text('เลเวล 2!'), findsNothing);
    await leave(tester);
  });

  testWidgets('rain: nothing falls while it is paused', (tester) async {
    final app = await play(tester, const WordRainGame());
    await fall(tester, 5);
    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pump();
    expect(find.text('หยุดชั่วคราว'), findsOneWidget);
    final star = find.text(lists['borrow']!.meaning);
    final before = tester.getCenter(star);
    await fall(tester, 20);
    expect(tester.getCenter(star), before);
    expect(app.favorites, ['borrow']);
    await tester.tap(find.text('เล่นต่อ'));
    await fall(tester, 1);
    expect(tester.getCenter(star).dy, greaterThan(before.dy));
    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pump();
    await tester.tap(find.text('ออก'));
    await leave(tester);
  });

  testWidgets('a pool that ran out of words starts over', (tester) async {
    final app = await stateWith(saved: ['borrow']);
    final pool = await tester
        .runAsync(() => WordPool.load(app, maxLen: 6, maxMeaning: 12));
    final asked = [for (var i = 0; i < 3000; i++) pool!.next().word];
    expect(asked.first, 'borrow');
    expect(asked.toSet().length, lessThan(asked.length));
    expect(asked.every((w) => w.length <= 6), isTrue);
  });

  testWidgets('quiz: new words, and a wrong answer shows the right one',
      (tester) async {
    final app = await play(tester, const QuizPage(), saved: ['smart']);
    expect(find.textContaining('อย่างน้อย 4 คำ'), findsOneWidget);
    await tester.tap(find.text('คละกับคำใหม่'));
    await settle(tester);
    for (var i = 1; i <= 10; i++) {
      final asked = lists.words
          .firstWhere((w) => find.text(w.word).evaluate().isNotEmpty);
      final wrong = lists.words.firstWhere((w) =>
          w.meaning != asked.meaning &&
          find.text(w.meaning).evaluate().isNotEmpty);
      await tester.tap(find.text(wrong.meaning));
      await settle(tester, 2);
      expect(find.text('ยังไม่ถูก'), findsOneWidget);
      expect(find.text(asked.meaning), findsOneWidget);
      expect(app.isFavorite(asked.word), isTrue);
      await tester.tap(find.byType(FilledButton));
      await settle(tester, 4);
    }
    expect(find.text('0/10'), findsOneWidget);
    expect(app.todayCount, 0);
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

/// The letters still in the tray of the spelling game. Used ones stay there
/// but shrink to nothing.
List<Finder> _tray(WidgetTester tester) {
  final tray = find.descendant(
      of: find.byType(Wrap).last,
      matching: find.byWidgetPredicate(
          (w) => w is Text && RegExp(r'^[A-Z]$').hasMatch(w.data ?? '')));
  return [
    for (var i = 0; i < tray.evaluate().length; i++)
      if (tester.getRect(tray.at(i)).width > 1) tray.at(i)
  ];
}

/// Centre of the slot for letter [i].
Offset _slot(WidgetTester tester, int i) => tester.getCenter(find
    .descendant(
        of: find.byType(Wrap).first, matching: find.byType(GestureDetector))
    .at(i));

/// Lets a running game go on for [seconds].
Future<void> fall(WidgetTester tester, int seconds) async {
  for (var i = 0; i < seconds * 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
