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

/// Words in [words] spelled almost like [query], the most likely first:
/// fewest edits, then the same first letter, then the lowest [rank].
List<String> closestWords(String query, Iterable<String> words,
    {required int Function(String) rank, int limit = 6}) {
  final q = query.toLowerCase();
  if (q.length < 3) return const [];
  final allowed = q.length <= 4 ? 1 : 2;
  final found = <(int, int, int, String)>[];
  for (final w in words) {
    final lower = w.toLowerCase();
    final d = editDistance(q, lower, limit: allowed);
    if (d > allowed) continue;
    found.add((d, lower[0] == q[0] ? 0 : 1, rank(w), w));
  }
  found.sort((a, b) {
    if (a.$1 != b.$1) return a.$1 - b.$1;
    if (a.$2 != b.$2) return a.$2 - b.$2;
    if (a.$3 != b.$3) return a.$3 - b.$3;
    return a.$4.compareTo(b.$4);
  });
  return [for (final f in found.take(limit)) f.$4];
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
