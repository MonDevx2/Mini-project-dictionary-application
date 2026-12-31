import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/core/review.dart';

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

  group('ReviewCard', () {
    test('waits longer each time the word is remembered', () {
      var card = const ReviewCard(due: 0);
      final waits = <int>[];
      for (var i = 0; i < 8; i++) {
        waits.add(card.daysAfter(Recall.remembered));
        card = card.rate(Recall.remembered, card.due);
      }
      expect(waits, [4, 8, 16, 35, 90, 180, 180, 180]);
      expect(card.reviews, 8);
    });

    test('unsure repeats the wait and forgotten starts over', () {
      const card = ReviewCard(step: 4, due: 100);
      expect(card.daysAfter(Recall.unsure), 16);
      expect(card.rate(Recall.unsure, 100).step, 4);
      final again = card.rate(Recall.forgot, 100);
      expect((again.step, again.due), (0, 101));
    });

    test('is fading once due, strong from step 3', () {
      expect(const ReviewCard(step: 5, due: 10).memory(10), Memory.fading);
      expect(const ReviewCard(step: 3, due: 11).memory(10), Memory.strong);
      expect(const ReviewCard(step: 2, due: 11).memory(10), Memory.learning);
    });

    test('ignores stored data that it did not write', () {
      expect(ReviewCard.fromJson([99, 5, 1])!.step, 7);
      for (final bad in [
        null,
        'x',
        [1, 2],
        [1, 'a', 3]
      ]) {
        expect(ReviewCard.fromJson(bad), isNull);
      }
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
      expect(app.daysUntilReview('borrow'), 4);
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
      expect(app.daysUntilReview('picked'), 4);
      expect(app.daysUntilReview('typed'), 8);
      expect(app.daysUntilReview('early'), 3);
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
}
