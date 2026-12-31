import 'dart:math';

/// Edits (insert, delete, replace, or swap two neighbours) that turn [a] into
/// [b], or [limit] + 1 as soon as it is clear that it takes more than [limit].
int editDistance(String a, String b, {int limit = 2}) {
  if ((a.length - b.length).abs() > limit) return limit + 1;
  var before = <int>[];
  var prev = List.generate(b.length + 1, (j) => j);
  for (var i = 1; i <= a.length; i++) {
    final row = List.filled(b.length + 1, i);
    var best = i;
    for (var j = 1; j <= b.length; j++) {
      final same = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1);
      var v = min(min(prev[j], row[j - 1]) + 1, prev[j - 1] + (same ? 0 : 1));
      if (i > 1 &&
          j > 1 &&
          a.codeUnitAt(i - 1) == b.codeUnitAt(j - 2) &&
          a.codeUnitAt(i - 2) == b.codeUnitAt(j - 1)) {
        v = min(v, before[j - 2] + 1);
      }
      row[j] = v;
      best = min(best, v);
    }
    if (best > limit) return limit + 1;
    before = prev;
    prev = row;
  }
  return min(prev[b.length], limit + 1);
}

/// Words that are ready to be compared with what someone typed.
///
/// Counting the edits to tens of thousands of words takes long enough to be
/// felt while typing. Most of them have three or more letters that the typed
/// word lacks, or the other way round, which one look at two numbers tells.
class SpellingIndex {
  /// [words] has one word on each line. It stays one text: cutting it up into
  /// words takes longer than the search does.
  SpellingIndex(this._words) : _lower = _words.toLowerCase() {
    assert(_lower.length == _words.length);
    var bits = 0;
    for (var i = 0; i < _lower.length; i++) {
      final c = _lower.codeUnitAt(i);
      if (c != 0x0A) {
        bits |= _bit(c);
        continue;
      }
      _letters.add(bits);
      _ends.add(i);
      bits = 0;
    }
    _letters.add(bits);
    _ends.add(_lower.length);
  }

  final String _words;
  final String _lower;
  final _ends = <int>[];

  /// The letters in each word, one bit each. Some letters share a bit, which
  /// only means that a word may be looked at closely for nothing.
  final _letters = <int>[];

  static int _bit(int codeUnit) => 1 << (codeUnit & 31);

  /// Words spelled almost like [query], the most likely first: fewest edits,
  /// then the same first letter, then the lowest [rank].
  List<String> closest(String query,
      {required int Function(String) rank, int limit = 6}) {
    final q = query.toLowerCase();
    if (q.length < 3) return const [];
    final allowed = q.length <= 4 ? 1 : 2;
    final letters = q.codeUnits.fold(0, (bits, c) => bits | _bit(c));
    // One edit adds at most one new letter and takes at most one away.
    bool tooMany(int bits) {
      for (var n = 0; n < allowed; n++) {
        bits &= bits - 1;
      }
      return bits != 0;
    }

    final found = <(int, int, int, String)>[];
    var next = 0;
    for (var i = 0; i < _ends.length; i++) {
      final start = next;
      final end = _ends[i];
      next = end + 1;
      if ((end - start - q.length).abs() > allowed ||
          tooMany(letters & ~_letters[i]) ||
          tooMany(_letters[i] & ~letters)) {
        continue;
      }
      final lower = _lower.substring(start, end);
      final d = editDistance(q, lower, limit: allowed);
      if (d > allowed) continue;
      final word = _words.substring(start, end);
      found.add((d, lower[0] == q[0] ? 0 : 1, rank(word), word));
    }
    found.sort((a, b) {
      if (a.$1 != b.$1) return a.$1 - b.$1;
      if (a.$2 != b.$2) return a.$2 - b.$2;
      if (a.$3 != b.$3) return a.$3 - b.$3;
      return a.$4.compareTo(b.$4);
    });
    return [for (final f in found.take(limit)) f.$4];
  }
}

/// An English word [form] may be built from, with the parts of speech that
/// take that ending: studies → study (noun or verb).
class BaseForm {
  const BaseForm(this.word, this.pos);
  final String word;
  final Set<String> pos;
}

/// Base words [form] could be an inflection of. Only spelling rules, so check
/// each one against the dictionary.
List<BaseForm> baseForms(String form) {
  final w = form.toLowerCase();
  if (!RegExp(r'^[a-z]{4,}$').hasMatch(w)) return const [];
  const nounVerb = {'N', 'V', 'VT', 'VI'};
  const verb = {'V', 'VT', 'VI'};
  const adjective = {'ADJ', 'ADV'};
  final out = <BaseForm>[];
  void add(String word, Set<String> pos) {
    if (word.length >= 3 && !out.any((b) => b.word == word)) {
      out.add(BaseForm(word, pos));
    }
  }

  String cut(int n) => w.substring(0, w.length - n);
  void stem(String s, Set<String> pos) {
    add(s, pos);
    add('${s}e', pos);
    // running → run
    if (s.length > 3 && s[s.length - 1] == s[s.length - 2]) {
      add(s.substring(0, s.length - 1), pos);
    }
  }

  if (w.endsWith('ies')) add('${cut(3)}y', nounVerb);
  if (w.endsWith('es')) add(cut(2), nounVerb);
  if (w.endsWith('s') && !w.endsWith('ss')) add(cut(1), nounVerb);
  if (w.endsWith('ied')) add('${cut(3)}y', verb);
  if (w.endsWith('ed')) stem(cut(2), verb);
  if (w.endsWith('ing')) stem(cut(3), verb);
  if (w.endsWith('ier')) add('${cut(3)}y', adjective);
  if (w.endsWith('iest')) add('${cut(4)}y', adjective);
  if (w.endsWith('er')) stem(cut(2), adjective);
  if (w.endsWith('est')) stem(cut(3), adjective);
  return out;
}
