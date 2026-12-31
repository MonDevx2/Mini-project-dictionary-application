import 'dart:math';

import '../core/app_state.dart';
import '../data/dictionary_db.dart';
import '../data/word_lists.dart';

enum StarKind { same, opposite, unrelated }

/// One of the words around the hub.
class RoundStar {
  RoundStar(this.word, this.kind, this.meaning);
  final String word;
  final StarKind kind;

  /// Null for the few synonyms that are not in the word lists.
  final String? meaning;
  bool tapped = false;
}

/// One group in the constellation game: a hub word, the words close to it,
/// and others that are not.
class StarRound {
  StarRound(this.hub, this.stars);
  final StarGroup hub;
  final List<RoundStar> stars;

  static const _stars = 6;
  static const _same = 3;
  static const _opposites = 2;

  /// [related] holds every word the dictionary links to the hub, so that an
  /// unrelated star is really unrelated.
  factory StarRound.of(
      StarGroup hub, WordLists lists, Set<String> related, Random rnd) {
    final same = hub.same.take(_same).toList();
    final opposite = ([...hub.opposite]..shuffle(rnd)).take(_opposites);
    final near = {hub.word, ...hub.same, ...hub.opposite, ...related};
    final pos = lists[hub.word]?.pos;
    bool unrelated(StarGroup g) {
      final words = {g.word, ...g.same, ...g.opposite};
      return words.intersection(near).isEmpty &&
          !related.contains(g.meaning) &&
          g.meaning != hub.meaning;
    }

    // Words about as common and of the same kind do not stand out.
    final pool = lists.groups.where((g) => g.level == hub.level).toList()
      ..shuffle(rnd);
    final others = [
      ...pool.where((g) => lists[g.word]?.pos == pos),
      ...pool.where((g) => lists[g.word]?.pos != pos),
    ].where(unrelated).take(_stars - same.length - opposite.length);

    RoundStar star(String w, StarKind kind) =>
        RoundStar(w, kind, lists[w]?.meaning);
    return StarRound(
        hub,
        [
          for (final w in same) star(w, StarKind.same),
          for (final w in opposite) star(w, StarKind.opposite),
          for (final g in others)
            RoundStar(g.word, StarKind.unrelated, g.meaning),
        ]..shuffle(rnd));
  }

  int get left =>
      stars.where((s) => s.kind == StarKind.same && !s.tapped).length;
  List<String> get same => [
        for (final s in stars)
          if (s.kind == StarKind.same) s.word
      ];

  /// The groups of one game: [first] if given, then saved words that are due,
  /// other saved words, and words of the chosen level.
  static Future<List<StarRound>> load(AppState app, int count,
      {String? first, Random? random}) async {
    final rnd = random ?? Random();
    final lists = await WordLists.load();
    final due = app.dueWords;
    final saved = app.favorites.where((w) => !due.contains(w)).toList()
      ..shuffle(rnd);
    final level = lists.groups.where((g) => g.level == app.gameLevel).toList()
      ..shuffle(rnd);

    final mine = [
      for (final w in [...due, ...saved]) lists.groupOf(w)
    ].nonNulls.take(count - count ~/ 3);
    final hubs = <StarGroup>[];
    void add(Iterable<StarGroup> groups) {
      for (final g in groups) {
        if (hubs.length == count) return;
        // No word appears as hub or synonym in two groups of a game.
        final words = {g.word, ...g.same.take(_same)};
        if (hubs.any((h) =>
            words.intersection({h.word, ...h.same.take(_same)}).isNotEmpty)) {
          continue;
        }
        hubs.add(g);
      }
    }

    add([if (first != null) lists.groupOf(first)].nonNulls);
    add(mine);
    add(level);
    return [
      for (final h in hubs)
        StarRound.of(
            h, lists, await DictionaryDb.instance.relatedTo(h.word), rnd)
    ];
  }
}
