import 'package:flutter/services.dart';

/// An English sentence that shows how a word is used.
class Sentence {
  const Sentence(this.before, this.word, this.after);

  /// Reads "He *ran* home.", with the word between asterisks.
  factory Sentence.parse(String s) {
    final parts = s.split('*');
    return Sentence(parts[0], parts[1], parts[2]);
  }

  final String before;

  /// The word itself, in the form it has here: "ran" for run.
  final String word;
  final String after;

  String get text => '$before$word$after';
}

/// The example sentences that `tool/build_sentences.py` takes from WordNet.
class Sentences {
  Sentences.parse(this._rows);

  /// A line for each word, in the order of the words: the word and its
  /// sentences, between tabs. Kept as one text, because only a few of the
  /// 16,000 lines are ever needed.
  final String _rows;

  static Future<Sentences>? _loading;
  static Future<Sentences> load() => _loading ??=
      rootBundle.loadString('assets/words/sentences.tsv').then(Sentences.parse);

  /// Sentences with [word], the most typical first; none for many rare words.
  List<Sentence> of(String word) {
    final wanted = word.toLowerCase();
    var from = 0, to = _rows.length;
    while (from < to) {
      // The line in the middle of what is left.
      final mid = (from + to) ~/ 2;
      final start = mid == 0 ? 0 : _rows.lastIndexOf('\n', mid - 1) + 1;
      var end = _rows.indexOf('\n', mid);
      if (end < 0) end = _rows.length;
      final [found, ...sentences] = _rows.substring(start, end).split('\t');
      final order = found.compareTo(wanted);
      if (order == 0) return [for (final x in sentences) Sentence.parse(x)];
      order < 0 ? from = end + 1 : to = start;
    }
    return const [];
  }
}
