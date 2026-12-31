import 'dart:math';

import '../core/app_state.dart';
import '../data/dictionary_db.dart';
import '../data/models.dart';
import '../data/word_lists.dart';

/// Supplies the words a game asks about: the player's own words, those due
/// for review first, mixed with words of the chosen level.
class WordPool {
  WordPool._(this._levelWords, this._mine, this._sameLevel);

  /// Words must be [minLen] to [maxLen] letters long and their meaning at most
  /// [maxMeaning] characters. With [onlyMine] the level words only fill up a
  /// short list of saved words.
  static Future<WordPool> load(
    AppState app, {
    int minLen = 3,
    int maxLen = 9,
    int maxMeaning = 18,
    bool onlyMine = false,
  }) async {
    final lists = await WordLists.load();
    final letters = RegExp('^[a-zA-Z]{$minLen,$maxLen}\$');
    bool fits(GameWord w) =>
        letters.hasMatch(w.word) && w.meaning.length <= maxMeaning;

    final due = app.dueWords.where(letters.hasMatch).take(20).toList();
    final others = app.favorites
        .where((w) => letters.hasMatch(w) && !due.contains(w))
        .toList()
      ..shuffle();
    final mine = <GameWord>[];
    for (final h in await DictionaryDb.instance
        .pairsFor([...due, ...others.take(20)], maxMeaning: maxMeaning)) {
      mine.add(lists[h.word] ?? GameWord(h.word, 0, '', h.preview));
    }
    final level = lists.ofLevel(app.gameLevel).where(fits).toList();
    return WordPool._([...level]..shuffle(), mine, level)..onlyMine = onlyMine;
  }

  bool onlyMine = false;
  final List<GameWord> _levelWords;
  final List<GameWord> _mine;
  final List<GameWord> _sameLevel;
  final _again = <(int, GameWord)>[];
  final _asked = <String>{};
  int _count = 0;

  GameWord next() {
    _count++;
    if (_again.isNotEmpty && _again.first.$1 <= _count) {
      return _again.removeAt(0).$2;
    }
    // Two of the player's own words for every new one.
    if (_mine.isNotEmpty && (onlyMine || _count % 3 != 0)) {
      final w = _mine.removeAt(0);
      _asked.add(w.word);
      return w;
    }
    while (_levelWords.isNotEmpty) {
      final w = _levelWords.removeLast();
      if (_asked.add(w.word)) return w;
    }
    // Every word of this level was asked: start over.
    _asked.clear();
    _levelWords.addAll([..._sameLevel]..shuffle());
    return _levelWords.removeLast();
  }

  /// Asks [word] again after a few others.
  void askAgain(GameWord word) => _again.add((_count + 4, word));

  /// [n] words whose meanings are wrong answers for [target], of the same
  /// kind where possible so that they do not give the answer away.
  Future<List<GameWord>> wrongAnswers(GameWord target, int n) async {
    final related = await DictionaryDb.instance.relatedTo(target.word);
    final out = <GameWord>[];
    bool clashes(GameWord w) =>
        w.word == target.word ||
        related.contains(w.word) ||
        related.any((r) => isThaiText(r) && _overlap(r, w.meaning)) ||
        _overlap(w.meaning, target.meaning) ||
        out.any((o) => _overlap(o.meaning, w.meaning));

    void take(Iterable<GameWord> from) {
      for (final w in from) {
        if (out.length == n) return;
        if (!clashes(w)) out.add(w);
      }
    }

    final others = [..._sameLevel]..shuffle(Random());
    take(others.where((w) => w.pos == target.pos));
    take(others);
    return out;
  }

  static bool _overlap(String a, String b) => a.contains(b) || b.contains(a);
}
