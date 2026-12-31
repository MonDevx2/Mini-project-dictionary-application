import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/core/review.dart';
import 'package:mini_project/core/strings.dart';
import 'package:mini_project/screens/memory_page.dart';

import 'support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  var now = DateTime(2026, 3, 1, 21);
  setUp(() {
    now = DateTime(2026, 3, 1, 21);
    AppState.clock = () => now;
  });
  tearDown(() => AppState.clock = DateTime.now);
  void daysPass(int n) => now = now.add(Duration(days: n));

  group('Fsrs', () {
    // py-fsrs 6.3.5, test_basic: the same answers give the same waits.
    test('waits as long as the reference implementation', () {
      var s = 2.3065;
      var d = Fsrs.nextDifficulty(2.11810, Recall.remembered);
      final waits = <int>[];
      void answer(int waited, Recall r) {
        s = Fsrs.nextStability(s, d, Fsrs.chance(waited / s), r);
        d = Fsrs.nextDifficulty(d, r);
        waits.add(s.round());
      }

      for (var wait = 2; waits.length < 4; wait = waits.last) {
        answer(wait, Recall.remembered);
      }
      expect(waits, [11, 46, 163, 498]);
    });

    test('nine in ten are remembered after one stability', () {
      expect(Fsrs.chance(0), 1);
      expect(Fsrs.chance(1), closeTo(0.9, 1e-9));
      expect(Fsrs.chance(5), lessThan(0.8));
    });

    test('the pace follows how much is remembered', () {
      List<double> log(int n, int forgotten) => [
            for (var i = 0; i < n; i++) i % 100 < forgotten ? -1.0 : 1.0,
          ];
      expect(Fsrs.pace(const []), 1);
      expect(Fsrs.pace(log(400, 10)), closeTo(1, 0.05));
      expect(Fsrs.pace(log(400, 25)), lessThan(0.6));
      expect(Fsrs.pace(log(400, 3)), greaterThan(1.7));
      // A single bad day hardly counts.
      expect(Fsrs.pace(log(3, 3)), inInclusiveRange(0.7, 1));
      expect(Fsrs.pace(log(400, 100)), closeTo(1 / 3, 0.01));
    });
  });

  group('ReviewCard', () {
    test('waits longer each time the word is remembered', () {
      var card = ReviewCard.kept(0);
      final waits = <int>[];
      for (var i = 0; i < 6; i++) {
        final day = card.due;
        card = card.rate(Recall.remembered, day);
        waits.add(card.due - day);
      }
      expect(waits, [5, 17, 50, 133, 321, 365]);
      expect((card.reviews, card.lapses), (6, 0));
    });

    test('a hard word waits less than an easy one', () {
      int wait(List<Recall> answers) {
        var card = ReviewCard.kept(0);
        for (final r in answers) {
          card = card.rate(r, card.due);
        }
        return card.due - card.last;
      }

      const ok = Recall.remembered, no = Recall.forgot;
      final easy = wait([ok, ok, ok]);
      final unsure = wait([ok, ok, Recall.unsure]);
      final picked = wait([ok, ok, Recall.recognised]);
      final hard = wait([ok, no, ok, no, ok, ok]);
      expect(unsure, allOf(greaterThan(17), lessThan(easy)));
      expect(picked, unsure);
      expect(hard, lessThan(easy ~/ 3));
      expect(wait([ok, ok, ok, no]), 1);
      expect(wait([no, ok]), lessThan(wait([ok])));
    });

    test('a word that is remembered late has proved more', () {
      final card = ReviewCard.kept(0);
      final late = card.rate(Recall.remembered, 10);
      expect(late.stability,
          greaterThan(card.rate(Recall.remembered, 1).stability));
      expect(card.rate(Recall.remembered, 0).stability, card.stability);
    });

    test('the pace stretches the waits, not what is known of the word', () {
      final card = ReviewCard.kept(0);
      final slow = card.rate(Recall.remembered, 1, pace: 0.5);
      final fast = card.rate(Recall.remembered, 1, pace: 2);
      expect(slow.due, lessThan(fast.due));
      expect(card.chance(3, pace: 0.5), lessThan(card.chance(3, pace: 2)));
    });

    test('is fading once due, strong once it lasts a week', () {
      final card = ReviewCard.kept(0).rate(Recall.remembered, 1);
      expect(card.memory(card.due), Memory.fading);
      expect(card.memory(2), Memory.learning);
      expect(card.memory(2, pace: 2), Memory.strong);
      final next = card.rate(Recall.remembered, card.due);
      expect(next.memory(card.due + 1), Memory.strong);
    });

    test('reads what it wrote, and the steps of older versions', () {
      final card = ReviewCard.kept(100)
          .rate(Recall.remembered, 101)
          .rate(Recall.forgot, 106);
      expect(ReviewCard.fromJson(card.toJson())!.toJson(), card.toJson());
      final old = ReviewCard.fromJson([4, 120, 5])!;
      expect(
          (old.due, old.last, old.stability, old.reviews), (120, 104, 16, 5));
      expect(ReviewCard.fromJson([0, 120, 0])!.toJson(),
          ReviewCard.kept(119).toJson());
      expect(ReviewCard.fromJson([0, 120, 3])!.stability, lessThan(1));
      expect(ReviewCard.fromJson([99, 500, 1])!.stability, 180);
    });

    test('ignores stored data that it did not write', () {
      for (final bad in [
        null,
        'x',
        [1, 2],
        [1, 'a', 3],
        [1, 2, 'a', 4, 5, 6],
        [1, 2, 3, 4, 5, 6, 7],
      ]) {
        expect(ReviewCard.fromJson(bad), isNull);
      }
      final odd = ReviewCard.fromJson([9999999, -4, -1, 99, -2, -3])!;
      expect((odd.stability, odd.difficulty), (0.01, 10));
      expect((odd.reviews, odd.lapses), (0, 0));
      final near = odd.inReach(100);
      expect((near.due, near.last), (100 + ReviewCard.maxWait, 0));
    });

    test('day numbers follow the calendar date', () {
      final late = dayNumber(DateTime(2026, 3, 1, 23, 59));
      expect(dayNumber(DateTime(2026, 3, 1)), late);
      expect(dayNumber(DateTime(2026, 3, 2)), late + 1);
    });
  });

  group('AppState', () {
    test('a word saved today is due tomorrow and is removed with its card',
        () async {
      final app = await stateWith();
      app.toggleFavorite('borrow');
      expect(app.dueWords, isEmpty);
      expect(app.daysUntilReview('borrow'), 1);
      daysPass(1);
      expect(app.dueWords, ['borrow']);
      app.toggleFavorite('borrow');
      expect(app.dueWords, isEmpty);
      expect(app.cardOf('borrow'), isNull);
    });

    test('undoing a removal brings the schedule back', () async {
      final app = await stateWith();
      app.toggleFavorite('borrow');
      daysPass(1);
      app.rateReview('borrow', Recall.remembered);
      app.removeFavorite('borrow');
      app.restoreFavorite('borrow', 0);
      expect(app.daysUntilReview('borrow'), 5);
    });

    test('words saved in older versions are spread over the coming days',
        () async {
      final app = await stateWith(saved: [for (var i = 0; i < 25; i++) 'w$i']);
      expect(app.dueWords, hasLength(10));
      daysPass(1);
      expect(app.dueWords, hasLength(20));
      daysPass(1);
      expect(app.dueWords, hasLength(25));
    });

    test('schedules survive a restart, broken data does not break it',
        () async {
      final app = await stateWith(saved: [
        'borrow'
      ], more: {
        'review_cards': '{"borrow":[3,99999,4],"gone":[1,1,1]}',
      });
      expect(app.cardOf('borrow')!.reviews, 4);
      expect(app.cardOf('gone'), isNull);
      final broken =
          await stateWith(saved: ['borrow'], more: {'review_cards': '{oops'});
      expect(broken.dueWords, ['borrow']);
    });

    test('a missed word is kept, or starts over if it was kept already',
        () async {
      final app = await stateWith(saved: [
        'smart'
      ], more: {
        'review_cards': '{"smart":[4,${dayNumber(now) + 9},5]}',
      });
      app
        ..missed('borrow')
        ..missed('smart')
        ..missed('smart');
      expect(app.favorites, containsAll(['borrow', 'smart']));
      expect(app.daysUntilReview('borrow'), 1);
      expect(app.daysUntilReview('smart'), 1);
      expect(app.cardOf('smart')!.reviews, 6, reason: 'counted once a day');
    });

    test('a right answer in a game only moves words that are due', () async {
      final d = dayNumber(now);
      final app = await stateWith(saved: [
        'picked',
        'typed',
        'early'
      ], more: {
        'review_cards': '{"picked":[2,$d,2],"typed":[2,$d,2],'
            '"early":[2,${d + 3},2]}',
      });
      app
        ..practised('picked')
        ..practised('typed', produced: true)
        ..practised('early', produced: true);
      expect(app.daysUntilReview('picked'), 10);
      expect(app.daysUntilReview('typed'), 14);
      expect(app.daysUntilReview('early'), 3);
    });

    test('learns from reviews how fast this user forgets', () async {
      final app = await stateWith(saved: [for (var i = 0; i < 60; i++) 'w$i']);
      expect((app.pace, app.recall.reviews), (1, 0));
      expect(app.chanceOf('w1'), isNull);
      daysPass(7);
      for (var i = 0; i < 60; i++) {
        app.rateReview('w$i', i.isEven ? Recall.forgot : Recall.remembered);
        app.rateReview('w$i', Recall.remembered); // again the same day
      }
      expect(app.recall, (reviews: 60, remembered: 30));
      expect(app.pace, lessThan(0.7));
      expect(app.chanceOf('w1'), 1);
      expect(app.daysAfter('w1', Recall.forgot), 1);
      expect(app.daysAfter('gone', Recall.remembered), 1);
      final again = await AppState.load();
      expect(again.pace, app.pace);
      daysPass(3);
      expect(again.chanceOf('w1'), lessThan(1));
    });

    test('keeps the latest reviews only', () async {
      final app = await stateWith(saved: [
        'borrow'
      ], more: {
        'review_log': '[${List.filled(AppState.logSize + 5, -1).join(',')}]',
      });
      expect(app.recall, (reviews: AppState.logSize, remembered: 0));
      daysPass(1);
      app.rateReview('borrow', Recall.remembered);
      expect(app.recall, (reviews: AppState.logSize, remembered: 1));
      final broken =
          await stateWith(saved: ['borrow'], more: {'review_log': '[1,'});
      expect(broken.recall.reviews, 0);
    });

    test('knows what comes up and which words are hard', () async {
      final d = dayNumber(now);
      final app = await stateWith(saved: [
        'a',
        'b',
        'c',
        'd'
      ], more: {
        'review_cards': '{"a":[${d - 3},${d - 9},5,5,4,2],'
            '"b":[${d + 1},$d,1,9,9,2],"c":[${d + 1},$d,1,9,9,4],'
            '"d":[${d + 30},$d,30,2,3,1]}',
      });
      expect(app.dueByDay(3), [1, 2, 0]);
      expect(app.hardWords, ['c', 'b', 'a']);
    });

    test("today's goal counts each word once and restarts at midnight",
        () async {
      final app = await stateWith();
      app
        ..practised('a')
        ..practised('a')
        ..practised('b');
      expect(app.todayCount, 2);
      daysPass(1);
      expect(app.todayCount, 0);
      app.practised('a');
      expect(app.todayCount, 1);
    });
  });

  group('the memory page', () {
    setUpAll(() async {
      await openDictionary();
      await loadFonts();
    });

    testWidgets('waits for the first review', (tester) async {
      phoneSize(tester);
      final app = await stateWith(saved: ['borrow']);
      await tester.pumpWidget(appWith(app, const MemoryPage()));
      await settle(tester, 3);
      expect(find.text('ยังไม่มีผลทบทวน'), findsOneWidget);
      expect(find.text('คำที่ลืมบ่อย'), findsNothing);
    });

    testWidgets('shows what the reviews say, on small phones too',
        (tester) async {
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final d = dayNumber(now);
      final app = await stateWith(saved: [
        'happy',
        'borrow'
      ], more: {
        'review_cards': '{"borrow":[${d + 1},${d - 1},2,8,9,3],'
            '"happy":[$d,${d - 9},9,3,4,0]}',
        'review_log': '[1,1,1,-1]',
      });
      await tester.pumpWidget(appWith(app, const MemoryPage()));
      await settle(tester, 3);
      expect(find.text('75%'), findsOneWidget);
      expect(find.textContaining('ถี่ขึ้น'), findsOneWidget);
      expect(find.text('จ.'), findsOneWidget);
      await tester.dragUntilVisible(find.text('borrow'),
          find.byType(Scrollable).first, const Offset(0, -100));
      expect(find.text('ลืม 3 ครั้ง'), findsOneWidget);
      expect(find.text('happy'), findsNothing);
      await tester.ensureVisible(find.text('borrow'));
      await tester.pump();
      await tester.tap(find.text('borrow'));
      await settle(tester);
      expect(find.textContaining('น่าจะจำได้'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
    });

    test('says what the pace means', () {
      for (final code in ['th', 'en']) {
        final s = S.inLanguage(code);
        expect(s.paceNote(1.42), contains('1.4'));
        expect(s.paceNote(0.5), contains('2.0'));
        expect(s.paceNote(1), isNot(contains('1.0')));
        expect(s.weekday(8), s.weekday(1));
      }
    });
  });
}
