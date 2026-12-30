import 'dart:math';

import '../data/dictionary_db.dart';
import '../data/models.dart';

/// Supplies English→Thai pairs for games, mixing in the player's saved
/// English words first, and keeps a stock of meanings for wrong answers.
class WordPool {
  WordPool({this.minLen = 3, this.maxLen = 7, this.maxMeaning = 18});
  final int minLen;
  final int maxLen;
  final int maxMeaning;

  final _rnd = Random();
  final _queue = <WordHit>[];
  final _meanings = <String>[];
  final _used = <String>{};

  Future<void> load(List<String> saved) async {
    final mine = saved
        .where((w) =>
            !isThaiText(w) &&
            w.length >= minLen &&
            w.length <= maxLen &&
            RegExp(r'^[a-zA-Z]+$').hasMatch(w))
        .toList()
      ..shuffle(_rnd);
    final pairs = await DictionaryDb.instance
        .pairsFor(mine.take(15), maxMeaning: maxMeaning + 4);
    _queue.addAll(pairs);
    await _refill();
  }

  Future<void> _refill() async {
    final more = await DictionaryDb.instance
        .gamePairs(40, minLen: minLen, maxLen: maxLen, maxMeaning: maxMeaning);
    for (final h in more) {
      _meanings.add(h.preview);
      if (!_used.contains(h.word)) _queue.add(h);
    }
  }

  /// Next word to ask about. Interleaves saved and random words.
  Future<WordHit> next() async {
    if (_queue.length < 5) await _refill();
    final h = _queue.removeAt(0);
    _used.add(h.word);
    return h;
  }

  /// [n] distinct wrong meanings, none equal to [correct].
  List<String> distractors(String correct, int n) {
    final pool = _meanings.where((m) => m != correct).toSet().toList()
      ..shuffle(_rnd);
    return pool.take(n).toList();
  }
}
