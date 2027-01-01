import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/data/spelling.dart';
import 'package:mini_project/data/word_lists.dart';
import 'package:mini_project/games/game_sky.dart';
import 'package:mini_project/main.dart';
import 'package:mini_project/screens/my_words_page.dart';
import 'package:mini_project/widgets/night.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support.dart';

/// What keeps the app quick, so that a later change does not undo it unseen.
void main() {
  setUpAll(openDictionary);

  group('the bundled dictionary', () {
    late Database db;
    setUpAll(() async => db = await databaseFactory.openDatabase(
        File('assets/db/lexitron.sqlite').absolute.path,
        options: OpenDatabaseOptions(readOnly: true)));
    tearDownAll(() => db.close());

    Future<String> plan(String sql) async => [
          for (final r in await db.rawQuery('EXPLAIN QUERY PLAN $sql'))
            r['detail']
        ].join('\n');

    for (final (name, sql) in [
      (
        'a word being typed',
        "SELECT DISTINCT esearch FROM eng2th WHERE esearch >= 'c' "
            "COLLATE NOCASE AND esearch < 'd' COLLATE NOCASE"
      ),
      (
        'a Thai word being typed',
        "SELECT DISTINCT tsearch FROM th2eng "
            "WHERE tsearch >= 'ก' AND tsearch < 'ข'"
      ),
    ]) {
      test('finds $name in the index alone', () async {
        expect(await plan(sql), contains('COVERING INDEX idx_'));
      });
    }

    for (final (name, sql) in [
      (
        'exact words',
        "SELECT esearch FROM eng2th WHERE esearch COLLATE NOCASE IN ('a', 'b') "
            "AND esearch IN ('a', 'b') GROUP BY esearch"
      ),
      ('one word', "SELECT * FROM th2eng WHERE tsearch = 'บ้าน' ORDER BY id"),
    ]) {
      test('finds $name without reading every row', () async {
        expect(await plan(sql), allOf(contains('SEARCH'), contains('idx_')));
      });
    }

    test('lists the words that a misspelled one may be', () async {
      for (final (english, table, col) in [
        (1, 'eng2th', 'esearch'),
        (0, 'th2eng', 'tsearch'),
      ]) {
        final listed = [
          for (final r in await db
              .query('spelling', where: 'english = ?', whereArgs: [english]))
            ...(r['words'] as String).split('\n')
        ];
        final words = {
          for (final r in await db.rawQuery('SELECT DISTINCT $col AS w '
              "FROM $table WHERE $col IS NOT NULL AND $col NOT LIKE '% %'"))
            if ((r['w'] as String).runes.length case >= 2 && <= 24) r['w']
        };
        expect(listed.length, words.length);
        expect(words.difference(listed.toSet()), isEmpty);
      }
    });
  });

  group('spelling', () {
    test('finds the same words as comparing with each of them', () {
      final rnd = Random(3);
      String word(int from, int size) => String.fromCharCodes([
            for (var n = 0; n < 2 + rnd.nextInt(7); n++)
              from + rnd.nextInt(size),
          ]);
      for (final (from, size) in [(0x61, 6), (0x0E01, 70)]) {
        final words = {for (var i = 0; i < 4000; i++) word(from, size)};
        final index = SpellingIndex(words.join('\n'));
        for (var i = 0; i < 60; i++) {
          final q = word(from, size);
          final allowed = q.length <= 4 ? 1 : 2;
          expect(
              index.closest(q, rank: (_) => 0, limit: 9999).toSet(),
              q.length < 3
                  ? isEmpty
                  : {
                      for (final w in words)
                        if (editDistance(q, w, limit: allowed) <= allowed) w
                    });
        }
      }
    });

    test('gives a word back as it is written', () {
      final index = SpellingIndex('polish\nPolish\nFrench');
      expect(index.closest('polsh', rank: (_) => 0), ['Polish', 'polish']);
      expect(index.closest('frenhc', rank: (_) => 0), ['French']);
      expect(SpellingIndex('').closest('word', rank: (_) => 0), isEmpty);
    });
  });

  group('the night sky', () {
    testWidgets('moves about 30 times a second, all of it together',
        (tester) async {
      final pictures = <double>{};
      var painted = 0;
      Widget loop(int seconds) => Loop(
            period: Duration(seconds: seconds),
            builder: (context, clock) => ListenableBuilder(
                listenable: clock,
                builder: (context, _) {
                  painted++;
                  if (seconds == 10) pictures.add(clock.value);
                  return const SizedBox();
                }),
          );
      await tester.pumpWidget(
          MaterialApp(home: Column(children: [loop(10), loop(20), loop(30)])));
      pictures.clear();
      painted = 0;
      var frames = 0;
      for (var i = 0; i < 125; i++) {
        await tester.pump(const Duration(milliseconds: 8));
        frames++;
      }
      expect(frames, 125);
      expect(pictures.length, inInclusiveRange(25, 40));
      expect(painted, pictures.length * 3);
      expect(pictures.last - pictures.first, closeTo(0.1, 0.01),
          reason: 'one second of ten');
    });

    testWidgets('rests when it is out of sight or should not move',
        (tester) async {
      late Animation<double> clock;
      Widget sky({bool seen = true, bool still = false}) => MaterialApp(
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: still),
                child: TickerMode(
                  enabled: seen,
                  child: Loop(
                      period: const Duration(seconds: 10),
                      builder: (context, c) {
                        clock = c;
                        return const SizedBox();
                      }),
                ),
              ),
            ),
          );
      Future<bool> moves() async {
        final before = clock.value;
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
        return clock.value != before;
      }

      await tester.pumpWidget(sky());
      expect(await moves(), isTrue);
      await tester.pumpWidget(sky(seen: false));
      expect(await moves(), isFalse);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pumpWidget(sky());
      expect(await moves(), isTrue);
      await tester.pumpWidget(sky(still: true));
      expect(await moves(), isFalse);
    });
  });

  testWidgets('an answer does not work out the colours again', (tester) async {
    phoneSize(tester);
    final state = await stateWith(saved: ['happy']);
    await tester.pumpWidget(DictionaryApp(state: state));
    await settle(tester);
    MaterialApp app() => tester.widget(find.byType(MaterialApp));
    final before = app();
    state.practised('happy');
    await settle(tester, 2);
    expect(app(), same(before));

    state.accentIndex = 1;
    await settle(tester, 2);
    expect(app(), isNot(same(before)));
    expect(app().theme!.colorScheme.primary, isNot(before.theme!.primaryColor));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('what is out of sight waits for a change until it is seen',
      (tester) async {
    phoneSize(tester);
    final state = await stateWith(saved: ['happy']);
    await tester.pumpWidget(DictionaryApp(state: state));
    await settle(tester);

    /// How many parts of the app the change builds again.
    Future<int> built(void Function() change) async {
      var n = 0;
      debugOnRebuildDirtyWidget = (e, builtOnce) => n++;
      change();
      await tester.pump();
      debugOnRebuildDirtyWidget = null;
      return n;
    }

    Future<void> open(IconData tab) async {
      await tester.tap(find.byIcon(tab).last);
      await settle(tester);
    }

    // Once every tab was opened, a change still builds only one of them.
    final atFirst = await built(() => state.practised('happy'));
    for (final tab in [
      Icons.auto_awesome_rounded,
      Icons.sports_esports_rounded,
      Icons.person_rounded,
      Icons.search_rounded,
    ]) {
      await open(tab);
    }
    expect(
        await built(() => state.practised('happy')), lessThan(atFirst * 1.2));

    // Nothing at all behind a game.
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const Text('game')));
    await settle(tester);
    expect(await built(() => state.toggleFavorite('small')), lessThan(5));

    // And then it is there.
    navigator.pop();
    await settle(tester);
    await open(Icons.auto_awesome_rounded);
    expect(find.text('small'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('words that share a meaning are joined, however many are saved',
      (tester) async {
    phoneSize(tester);
    final lists = (await tester.runAsync(WordLists.load))!;
    final group = lists.groups.firstWhere((g) =>
        g.same.length > 1 && g.same.take(2).every((w) => lists[w] != null));
    final others = [
      for (final w in lists.words.take(900))
        if (lists.groupOf(w.word) == null) w.word
    ];
    final state = await stateWith(
        saved: [...others, group.same[1], group.word, group.same.first]);
    await tester.pumpWidget(
        appWith(state, MyWordsPage(onFindWord: () {}, onOpenGames: () {})));
    await settle(tester);
    final first = tester.widget<StarMap>(find.byType(StarMap).first);
    expect([for (final s in first.stars) s.word],
        containsAll([group.word, ...group.same.take(2)]));
  });
}
