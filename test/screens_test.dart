import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/review.dart';
import 'package:mini_project/games/constellation_game.dart';
import 'package:mini_project/games/listen_game.dart';
import 'package:mini_project/games/spell_game.dart';
import 'package:mini_project/games/word_rain_game.dart';
import 'package:mini_project/screens/history_page.dart';
import 'package:mini_project/screens/home_shell.dart';
import 'package:mini_project/screens/quiz_page.dart';
import 'package:mini_project/screens/review_page.dart';
import 'package:mini_project/screens/word_detail_page.dart';

import 'support.dart';

const _saved = ['clever', 'swift', 'smart', 'quick', 'borrow', 'ประหยัด'];

void main() {
  setUpAll(() async {
    await openDictionary();
    await loadFonts();
  });

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  testWidgets('search, open a word and keep it', (tester) async {
    phoneSize(tester);
    final app = await stateWith();
    await tester.pumpWidget(appWith(app, const HomeShell()));
    await settle(tester);
    expect(find.text('ยังไม่มีคำที่เก็บไว้'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'recieve');
    await settle(tester);
    expect(
        find.text('ไม่มีคำว่า recieve หมายถึงคำนี้หรือเปล่า'), findsOneWidget);
    await tester.tap(find.text('receive'));
    await settle(tester);
    expect(find.text('ยังไม่ได้เก็บคำนี้'), findsOneWidget);
    await tester.tap(find.text('เก็บคำนี้'));
    await settle(tester, 4);
    expect(app.favorites, ['receive']);
    expect(find.text('ทบทวนครั้งต่อไปพรุ่งนี้'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('review all due words, forgotten ones come up again',
      (tester) async {
    phoneSize(tester);
    final app = await stateWith(saved: _saved);
    await tester.pumpWidget(appWith(app, const HomeShell()));
    await settle(tester);
    expect(find.text('ได้เวลาทบทวน 6 คำ'), findsOneWidget);
    await tester.tap(find.text('เริ่มทบทวน'));
    await settle(tester);

    const answers = ['ลืม', 'ไม่แน่ใจ', 'จำได้', 'จำได้', 'จำได้', 'จำได้'];
    for (final (i, a) in answers.indexed) {
      expect(find.text('${i + 1}/6'), findsOneWidget);
      await tester.tap(find.text('เฉลย'));
      await settle(tester, 3);
      await tester.tap(find.text(a));
      await settle(tester, 3);
    }
    expect(find.text('ลองอีกที'), findsOneWidget);
    await tester.tap(find.text('เฉลย'));
    await settle(tester, 3);
    await tester.tap(find.text('คำต่อไป'));
    await settle(tester, 3);

    expect(find.text('เก่งมาก จำได้ 4 คำ'), findsOneWidget);
    expect(app.dueWords, isEmpty);
    expect(app.todayCount, 5);
    expect(app.streak, 1);
    expect(app.favorites.map(app.daysUntilReview).toList()..sort(),
        [1, 3, 4, 4, 4, 4]);
    await tester.tap(find.text('ไปเล่นเกมต่อ'));
    await settle(tester);
    expect(find.text('เป้าหมายวันนี้ ตอบถูก 10 คำ'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('my words: sky, filter, list, remove and undo', (tester) async {
    phoneSize(tester);
    final today = dayNumber(DateTime.now());
    final app = await stateWith(saved: _saved, more: {
      'review_cards': '{"smart":[4,${today + 9},5],"quick":[1,${today + 1},1]}',
    });
    await tester.pumpWidget(appWith(app, const HomeShell()));
    await settle(tester);
    await tester.tap(find.text('คำของฉัน'));
    await settle(tester);
    await tester.tap(find.text('smart'));
    await settle(tester, 3);
    expect(find.text('ทบทวนครั้งต่อไปในอีก 9 วัน'), findsOneWidget);

    await tester.tap(find.text('จำแม่น'));
    await settle(tester, 3);
    expect(find.text('swift'), findsNothing);
    await tester.tap(find.text('จำแม่น'));
    await tester.tap(find.text('รายการ'));
    await settle(tester);
    expect(find.text('ฉลาด'), findsOneWidget);
    final before = app.favorites;
    await tester.drag(find.text('smart'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(app.favorites, isNot(contains('smart')));
    await tester.tap(find.text('เลิกทำ'));
    await settle(tester, 4);
    expect(app.favorites, before);
    expect(app.daysUntilReview('smart'), 9);
    await leave(tester);
  });

  testWidgets('the games tab stands still when asked for less motion',
      (tester) async {
    phoneSize(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester
        .pumpWidget(appWith(await stateWith(saved: _saved), const HomeShell()));
    await settle(tester);
    await tester.tap(find.byIcon(Icons.sports_esports_rounded));
    // Never settles while anything moves.
    await tester.pumpAndSettle();
    expect(find.text('ฝนคำศัพท์'), findsOneWidget);
    await leave(tester);
  });

  // Overflowing text throws in tests, so opening each screen is the check.
  for (final language in ['th', 'en']) {
    testWidgets('all screens fit a small phone with large text ($language)',
        (tester) async {
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = await stateWith(saved: _saved, more: {
        'ui_language': language,
        'history_list': ['responsibility', 'borrow'],
        'streak': 12,
        'last_played': DateTime.now().toIso8601String().substring(0, 10),
      });
      await tester.pumpWidget(appWith(app, const HomeShell()));
      await settle(tester);
      for (final icon in [
        Icons.auto_awesome_rounded,
        Icons.sports_esports_rounded,
        Icons.person_rounded,
      ]) {
        await tester.tap(find.byIcon(icon));
        await settle(tester, 6);
        expect(tester.takeException(), isNull, reason: '$icon');
      }
      for (final page in const [
        WordDetailPage(word: 'smart'),
        WordDetailPage(word: 'ประหยัด'),
        ReviewPage(),
        HistoryPage(),
        QuizPage(),
        ConstellationGame(word: 'smart'),
        ListenGame(),
        SpellGame(),
        WordRainGame(),
      ]) {
        await tester.pumpWidget(appWith(app, page));
        await settle(tester, 8);
        expect(tester.takeException(), isNull, reason: '$page');
      }
      await leave(tester);
    });
  }
}
