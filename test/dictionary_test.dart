import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/data/dictionary_db.dart';
import 'package:mini_project/data/models.dart';
import 'package:mini_project/data/spelling.dart';
import 'package:mini_project/data/word_lists.dart';
import 'package:mini_project/games/star_round.dart';
import 'package:mini_project/games/word_pool.dart';

import 'support.dart';

void main() {
  late WordLists lists;
  setUpAll(() async {
    await openDictionary();
    lists = await WordLists.load();
  });

  group('spelling', () {
    test('counts edits, with swapped neighbours as one', () {
      expect(editDistance('recieve', 'receive'), 1);
      expect(editDistance('wich', 'which'), 1);
      expect(editDistance('same', 'same'), 0);
      expect(editDistance('cat', 'elephant'), 3, reason: 'over the limit');
    });

    test('finds base words', () {
      List<String> of(String w) => [for (final b in baseForms(w)) b.word];
      expect(of('studies'), contains('study'));
      expect(of('running'), contains('run'));
      expect(of('making'), contains('make'));
      expect(of('happiest'), contains('happy'));
      expect(of('glass'), isEmpty);
      expect(of('เรียน'), isEmpty);
    });
  });

  group('search', () {
    Future<(String?, Correction)> top(String q) async {
      final r = await DictionaryDb.instance.search(q);
      return (r.hits.firstOrNull?.word, r.correction);
    }

    test('corrects typing mistakes in both languages', () async {
      expect(await top('recieve'), ('receive', Correction.spelling));
      expect(await top('becuase'), ('because', Correction.spelling));
      expect(await top('happyness'), ('happiness', Correction.spelling));
      expect(await top('เงียบบ'), ('เงียบ', Correction.spelling));
    });

    test('goes from an inflected form to the base word', () async {
      expect(await top('studies'), ('study', Correction.inflection));
      expect(await top('boxes'), ('box', Correction.inflection));
      expect(await top('smartest'), ('smart', Correction.inflection));
    });

    test('leaves words alone while they are being typed', () async {
      expect(await top('sma'), ('small', Correction.none));
      expect(await top('thes'), ('these', Correction.none));
      expect(await top('smart'), ('smart', Correction.none));
      final hits = (await DictionaryDb.instance.search('beautifull')).hits;
      expect(hits.map((h) => h.word), contains('beautiful'));
    });

    test('finds nothing for nonsense or odd characters', () async {
      expect(await top('xqzvkj'), (null, Correction.none));
      expect(await top("%_'"), (null, Correction.none));
    });
  });

  group('word lists', () {
    test('every word and synonym opens in the dictionary', () async {
      final names = {
        for (final w in lists.words) w.word,
        for (final g in lists.groups) ...[g.word, ...g.same, ...g.opposite],
      };
      final hits = await DictionaryDb.instance.meaningsOf(names);
      expect(names.difference(hits.keys.toSet()), isEmpty);
      // meaningsOf trusts the lists for words that they hold.
      for (final w in [...lists.words]..shuffle(Random(1))) {
        if (w.word.hashCode % 40 != 0) continue;
        expect(await DictionaryDb.instance.lookup(w.word), isNotNull,
            reason: w.word);
      }
    });

    test('levels are filled and meanings are Thai', () {
      for (final level in [1, 2, 3]) {
        expect(lists.ofLevel(level).length, greaterThan(1000));
      }
      // The examples shown next to the level picker.
      expect(['happy', 'journey'].map((w) => lists[w]!.level), [1, 1]);
      expect(['borrow', 'generous'].map((w) => lists[w]!.level), [2, 2]);
      expect(['arduous', 'affluent'].map((w) => lists[w]!.level), [3, 3]);
      expect(lists['which'], isNull, reason: 'only used for ranking');
      expect(lists.rank('which'), lessThan(lists.rank('arduous')));
      for (final w in lists.words) {
        expect(isThaiText(w.meaning), isTrue, reason: w.word);
      }
      for (final g in lists.groups) {
        expect(g.same.length, inInclusiveRange(3, 5), reason: g.word);
        expect(g.same.toSet().intersection(g.opposite.toSet()), isEmpty);
      }
    });

    test('the word of the day stays the same all day', () {
      final a = lists.wordOfDay(DateTime(2026, 1, 5, 1));
      expect(lists.wordOfDay(DateTime(2026, 1, 5, 23)), a);
      expect(a.level, lessThan(3));
    });
  });

  group('games', () {
    test('ask due words first and mix in the chosen level', () async {
      final app = await stateWith(
          saved: ['borrow', 'smart', 'ประหยัด'], more: {'game_level': 3});
      final pool = await WordPool.load(app);
      final asked = [for (var i = 0; i < 12; i++) pool.next()];
      expect(asked.take(2).map((w) => w.word), {'borrow', 'smart'});
      expect(asked.skip(2).map((w) => w.level), everyElement(3));
      expect(asked.map((w) => w.word).toSet(), hasLength(12));
      pool.askAgain(asked.last);
      expect([for (var i = 0; i < 5; i++) pool.next()], contains(asked.last));
    });

    test('never offer a second right answer', () async {
      final pool = await WordPool.load(await stateWith());
      for (var i = 0; i < 60; i++) {
        final w = pool.next();
        final wrong = await pool.wrongAnswers(w, 3);
        final entry = (await DictionaryDb.instance.lookup(w.word))!;
        final right = entry.senses.map((s) => s.translation).toSet();
        expect(wrong, hasLength(3));
        expect({for (final x in wrong) x.meaning}, hasLength(3));
        expect(right.intersection({for (final x in wrong) x.meaning}), isEmpty,
            reason: w.word);
      }
    });

    test('constellations hold three synonyms and nothing ambiguous', () async {
      for (var level = 1; level <= 3; level++) {
        final app = await stateWith(more: {'game_level': level});
        for (var i = 0; i < 6; i++) {
          final groups = await StarRound.load(app, 5, random: Random(i));
          expect(groups, hasLength(5));
          for (final g in groups) {
            expect(g.stars, hasLength(6));
            expect({for (final s in g.stars) s.word}, hasLength(6));
            expect(g.left, 3);
            final related = await DictionaryDb.instance.relatedTo(g.hub.word);
            for (final s in g.stars) {
              if (s.kind == StarKind.same) continue;
              expect(g.hub.same, isNot(contains(s.word)));
              if (s.kind == StarKind.unrelated) {
                expect(related, isNot(contains(s.word)), reason: g.hub.word);
              }
            }
          }
        }
      }
    });

    test('a constellation can start from a chosen word', () async {
      final AppState app = await stateWith();
      final groups = await StarRound.load(app, 5, first: 'smart');
      expect(groups.first.hub.word, 'smart');
    });
  });
}
