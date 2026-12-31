import 'dart:math';

/// What usually goes wrong when an English word is said by a Thai speaker:
/// [r], [l], [v], [th], [sh] and [ch] came out as another sound, or the
/// [ending] was left out.
enum Slip { r, l, v, th, sh, ch, ending }

/// How close a spoken word came: 1 is right. [heard] is what it sounded like.
typedef Verdict = ({double score, String heard, Slip? slip});

/// Compares [word] with what the phone thinks it heard, the likeliest first.
///
/// The phone only gives words, so a sound that is a little off shows in the
/// words it takes for likely. Words are compared by how they sound: "write"
/// for "right" is no mistake.
Verdict judge(String word, List<String> heard) {
  final wanted = sounds(word);
  Verdict best = (score: 0.0, heard: heard.firstOrNull ?? '', slip: null);
  for (final (i, text) in heard.indexed) {
    final parts = _spelledOut(text).split(RegExp(r'\s+'));
    // "mark it" may well be "market".
    for (final part in {...parts, parts.join()}) {
      final said = sounds(part);
      if (said.isEmpty) continue;
      final (lost, slip) = _compare(wanted, said);
      // Not the phone's first guess, so it was not quite clear.
      final clear = 1 - min<double>(i * 0.05, 0.2);
      final double score = lost == 0
          ? clear
          : min(0.9, 1 - lost / max(wanted.length, said.length)) * clear;
      if (score > best.score) {
        best = (
          score: score,
          heard: part.length == parts.join().length ? text : part,
          slip: slip
        );
      }
    }
  }
  return best;
}

const _numbers = [
  'zero', 'one', 'two', 'three', 'four', 'five', //
  'six', 'seven', 'eight', 'nine', 'ten',
];

String _spelledOut(String text) => text.toLowerCase().replaceAllMapped(
    RegExp(r'\d+'),
    (m) => switch (int.tryParse(m[0]!)) {
          final n? when n < _numbers.length => _numbers[n],
          _ => '',
        });

/// Roughly how [word] is said, one letter for each sound: T is th, S is sh,
/// C is ch and J is the g in "age". Good enough to compare two words.
String sounds(String word) {
  var w = word.toLowerCase().replaceAll(RegExp('[^a-z]'), '');
  for (final (spelling, sound) in _rules) {
    w = w.replaceAllMapped(spelling, (_) => sound);
  }
  return w.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
}

final _rules = [
  for (final (spelling, sound) in const [
    ('^(kn|gn|pn)', 'n'),
    ('^(wr|rh)', 'r'),
    ('^ps', 's'),
    ('^wh', 'w'),
    (r'mb$', 'm'),
    ('(?<=[aeiou])gh', ''),
    ('[ts]ion|cian', 'Sn'),
    ('[tc]i(?=[ao])', 'S'),
    ('sch', 'sk'),
    ('tch|ch', 'C'),
    ('sh', 'S'),
    ('ph', 'f'),
    ('th', 'T'),
    ('dge?(?=[eiy])|dge', 'J'),
    ('g(?=[eiy])', 'J'),
    ('ck', 'k'),
    ('qu', 'kw'),
    ('x', 'ks'),
    ('c(?=[eiy])', 's'),
    ('[cq]', 'k'),
    ('z', 's'),
    (r'(?<=[aeiouy].*[^aeiou])e$', ''), // silent, as in "write"
    ('ee|ea|ie|ei', 'i'),
    ('oo|ou|ew|ue|ui', 'u'),
    ('ai|ay|ey', 'e'),
    ('oa|ow|oe|au|aw', 'o'),
    ('(?<=.)y', 'i'),
  ])
    (RegExp(spelling), sound),
];

bool _vowel(String s) => 'aeiou'.contains(s);

/// Sounds that are easily taken for each other.
const _near = {
  'rl', 'vw', 'vf', 'vb', 'Tt', 'Td', 'Ts', 'Tf', 'SC', 'Ss', 'CJ', 'Ct', //
  'td', 'pb', 'kg', 'gJ', 'nm', 'ln', 'sJ',
};

double _swap(String a, String b) => a == b
    ? 0
    : _vowel(a) && _vowel(b)
        ? 0.4
        : _near.contains('$a$b') || _near.contains('$b$a')
            ? 0.6
            : 1;

double _drop(String a) => _vowel(a) ? 0.6 : 1;

/// How many sounds of [wanted] went wrong in [said], and the first mistake
/// that there is advice for.
(double, Slip?) _compare(String wanted, String said) {
  final n = wanted.length, m = said.length;
  // lost[i][j]: the least that goes wrong between the last n - i sounds of
  // [wanted] and the last m - j of [said].
  final lost = List.generate(n + 1, (_) => List.filled(m + 1, 0.0));
  for (var i = n; i >= 0; i--) {
    for (var j = m; j >= 0; j--) {
      if (i == n && j == m) continue;
      lost[i][j] = [
        if (i < n) _drop(wanted[i]) + lost[i + 1][j],
        if (j < m) _drop(said[j]) + lost[i][j + 1],
        if (i < n && j < m) _swap(wanted[i], said[j]) + lost[i + 1][j + 1],
      ].reduce(min);
    }
  }
  Slip? slip;
  var i = 0, j = 0;
  while (slip == null && i < n) {
    if (j < m && lost[i][j] == _swap(wanted[i], said[j]) + lost[i + 1][j + 1]) {
      slip = _slip(wanted[i], said[j]);
      i++;
      j++;
    } else if (lost[i][j] == _drop(wanted[i]) + lost[i + 1][j]) {
      if (i > 0 && !_vowel(wanted[i]) && j == m) slip = Slip.ending;
      i++;
    } else {
      j++;
    }
  }
  return (lost[0][0], slip);
}

Slip? _slip(String wanted, String said) => switch ('$wanted$said') {
      'rl' || 'rw' => Slip.r,
      'lr' || 'ln' => Slip.l,
      'vw' || 'vf' || 'vb' => Slip.v,
      'Tt' || 'Td' || 'Ts' || 'Tf' => Slip.th,
      'SC' || 'Ss' => Slip.sh,
      'CS' || 'Cs' || 'CJ' => Slip.ch,
      _ => null,
    };
