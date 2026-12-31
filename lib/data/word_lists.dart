import 'dart:isolate';
import 'dart:math';

import 'package:flutter/services.dart';

import 'models.dart';

/// A word picked for the games, with its most typical Thai meaning.
class GameWord {
  const GameWord(this.word, this.level, this.pos, this.meaning);
  final String word;
  final int level; // 1 basic, 2 general, 3 advanced
  final String pos;
  final String meaning;
}

/// One sense of [word] with words that mean the same and the opposite.
class StarGroup {
  const StarGroup(
      this.word, this.level, this.meaning, this.same, this.opposite);
  final String word;
  final int level;
  final String meaning;
  final List<String> same;
  final List<String> opposite;
}

/// The levelled word lists that `tool/build_word_levels.py` makes from
/// LEXiTRON and wordfreq. Rows are ordered from the most to the least used.
class WordLists {
  /// Rows of level 0 in [ranked] are common words that make poor questions,
  /// such as "which"; only their place in the order is used.
  WordLists(List<GameWord> ranked, this.groups)
      : words = [
          for (final w in ranked)
            if (w.level > 0) w
        ] {
    for (final (i, w) in ranked.indexed) {
      _rank[w.word] = i;
    }
    for (final w in words) {
      _byWord[w.word] = w;
    }
    for (final g in groups) {
      _groupOf[g.word] = g;
    }
  }

  factory WordLists.parse(String words, String groups) {
    List<List<String>> rows(String s) => [
          for (final l in s.split('\n'))
            if (l.isNotEmpty) l.split('\t')
        ];
    List<String> list(String s) => s.isEmpty ? const [] : s.split(';');
    return WordLists([
      for (final r in rows(words)) GameWord(r[0], int.parse(r[1]), r[2], r[3]),
    ], [
      for (final r in rows(groups))
        StarGroup(r[0], int.parse(r[1]), r[2], list(r[3]), list(r[4])),
    ]);
  }

  static Future<WordLists>? _loading;
  static Future<WordLists> load() => _loading ??= () async {
        final (words, groups) = await (
          rootBundle.loadString('assets/words/words.tsv'),
          rootBundle.loadString('assets/words/constellations.tsv'),
        ).wait;
        // Thousands of rows: the first screen would wait for them.
        return Isolate.run(() => WordLists.parse(words, groups));
      }();

  final List<GameWord> words;
  final List<StarGroup> groups;
  final _byWord = <String, GameWord>{};
  final _rank = <String, int>{};
  final _groupOf = <String, StarGroup>{};

  GameWord? operator [](String word) => _byWord[word.toLowerCase()];
  StarGroup? groupOf(String word) => _groupOf[word.toLowerCase()];

  /// Those of [hits] that are worth learning, each once: words of [level] and
  /// above, the least common first, then words so rare that they have none.
  /// Everyday words such as "which" and "doesn't" are left out.
  List<WordHit> worthKnowing(Iterable<WordHit> hits, {int level = 1}) {
    final out = [
      for (final h in {for (final h in hits) h.word.toLowerCase(): h}.values)
        if ((this[h.word]?.level ?? 0) >= level ||
            (h.word.length > 3 &&
                !h.word.contains("'") &&
                rank(h.word) == _rank.length))
          h
    ];
    int order(WordHit h) => this[h.word] == null ? -1 : rank(h.word);
    return out..sort((a, b) => order(b) - order(a));
  }

  /// Position by frequency; words outside the lists come last.
  int rank(String word) => _rank[word.toLowerCase()] ?? _rank.length;

  List<GameWord> ofLevel(int level) =>
      words.where((w) => w.level == level).toList();

  /// The same everyday word for everyone all day.
  GameWord wordOfDay(DateTime day) {
    final pool = words.where((w) => w.level <= 2).toList();
    final seed = day.year * 10000 + day.month * 100 + day.day;
    return pool[Random(seed).nextInt(pool.length)];
  }

  GameWord random() => words[Random().nextInt(words.length)];
}
