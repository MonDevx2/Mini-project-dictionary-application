import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';
import 'spelling.dart';
import 'word_lists.dart';

/// Access to the bundled LEXiTRON English–Thai dictionary.
class DictionaryDb {
  DictionaryDb._();
  static final DictionaryDb instance = DictionaryDb._();

  /// Bump when the bundled database asset changes, so the copy is refreshed.
  static const _dbVersion = 3;
  static const _fileName = 'lexitron_v$_dbVersion.sqlite';

  /// Longer than any headword. SQLite refuses very long search patterns.
  static const maxQuery = 100;

  Database? _db;
  Future<Database>? _opening;

  Future<Database> get _database => _db != null
      ? Future.value(_db)
      : (_opening ??= _open().then((db) => _db = db, onError: (Object e) {
          _opening = null; // the next search tries again
          throw e;
        }));

  Future<Database> _open() async {
    final dir = await getDatabasesPath();
    final path = p.join(dir, _fileName);
    if (await databaseExists(path)) {
      try {
        return await _openCopy(path);
      } on DatabaseException {
        // Damaged, for example when the app was killed while it was copying.
        await deleteDatabase(path);
      }
    }
    await Directory(dir).create(recursive: true);
    // Remove copies left behind by older versions of the app.
    for (final old in ['', '_v1', '_v2']) {
      final f = File(p.join(dir, 'lexitron$old.sqlite'));
      if (await f.exists()) await f.delete();
    }
    final data = await rootBundle.load('assets/db/lexitron.sqlite');
    // Takes its real name only once it is complete.
    final part = File('$path.part');
    await part.writeAsBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      flush: true,
    );
    await part.rename(path);
    return _openCopy(path);
  }

  Future<Database> _openCopy(String path) async {
    final db = await openDatabase(path);
    try {
      // Fails when the copy is not whole.
      await db.rawQuery('SELECT (SELECT min(id) FROM eng2th), '
          '(SELECT min(id) FROM th2eng)');
      return db;
    } on DatabaseException {
      await db.close();
      rethrow;
    }
  }

  /// Ensures the database is copied and opened.
  Future<void> warmUp() => _database;

  /// Closes the database; the next search opens it again.
  @visibleForTesting
  Future<void> close() async {
    await _db?.close();
    _db = _opening = null;
  }

  /// Looks [query] up as it is being typed: words that start with it, the
  /// word it is a form of (studies → study), or, when there is nothing else,
  /// words spelled almost like it.
  Future<SearchResult> search(String query) async {
    final q = query.trim();
    if (q.length > maxQuery) return const SearchResult([]);
    final hits = await _startingWith(q);
    if (hits.isNotEmpty && hits.first.word.toLowerCase() == q.toLowerCase()) {
      return SearchResult(hits);
    }
    final lists = await WordLists.load();
    for (final base in baseForms(q)) {
      // With other suggestions on screen, only trust a base word that takes
      // this ending: "thes" is someone typing "these", not a form of "the".
      final fits = base.pos.contains(lists[base.word]?.pos);
      if (hits.isNotEmpty && !fits) continue;
      final found = await _hitsFor([base.word], english: true);
      if (found.isEmpty) continue;
      return SearchResult(
          [...found, ...hits.where((h) => h.word != found.first.word)],
          Correction.inflection);
    }
    final english = !isThaiText(q);
    // With only a few suggestions, add what a slip of the finger may have
    // missed: "beautifull" starts "beautifully" but is closer to "beautiful".
    if (hits.length >= 5) return SearchResult(hits);
    final close =
        (await _headwords(english)).closest(q, rank: lists.rank, limit: 6);
    if (hits.isNotEmpty) {
      final shown = {for (final h in hits) h.word};
      final more = close.where((w) => editDistance(q, w, limit: 1) == 1);
      return SearchResult([
        ...hits,
        ...await _hitsFor(more.where((w) => !shown.contains(w)).toList(),
            english: english),
      ]);
    }
    return SearchResult(await _hitsFor(close, english: english),
        close.isEmpty ? Correction.none : Correction.spelling);
  }

  final _headwordCache = <bool, SpellingIndex>{};

  /// Every single-word headword, read once and kept for spelling checks.
  Future<SpellingIndex> _headwords(bool english) async {
    final cached = _headwordCache[english];
    if (cached != null) return cached;
    final db = await _database;
    final (table, col) =
        english ? ('eng2th', 'esearch') : ('th2eng', 'tsearch');
    // In a few long rows: handing over one row for each of the 36,000 words
    // would hold up the screen.
    final rows = await db.rawQuery('SELECT group_concat(w, char(10)) AS part '
        'FROM (SELECT $col AS w, min(id) AS id FROM $table '
        "WHERE length($col) BETWEEN 2 AND 24 AND $col NOT LIKE '% %' "
        'GROUP BY $col) GROUP BY id / 8192');
    return _headwordCache[english] =
        SpellingIndex([for (final r in rows) r['part'] as String].join('\n'));
  }

  /// Rows for exactly these [words], in the same order.
  Future<List<WordHit>> _hitsFor(List<String> words,
      {required bool english}) async {
    if (words.isEmpty) return const [];
    final db = await _database;
    final (table, col, to) = english
        ? ('eng2th', 'esearch', 'tentry')
        : ('th2eng', 'tsearch', 'eentry');
    final marks = List.filled(words.length, '?').join(', ');
    // The index for English ignores case, so it only helps a search that does.
    final any = english ? '$col COLLATE NOCASE IN ($marks) AND ' : '';
    final rows = await db.rawQuery(
      "SELECT $col AS w, group_concat($to, ', ') AS t FROM $table "
      'WHERE $any$col IN ($marks) GROUP BY $col',
      [if (english) ...words, ...words],
    );
    final byWord = {for (final r in rows) r['w']: _hit(r, english)};
    return [
      for (final w in words)
        if (byWord[w] case final hit?) hit,
    ];
  }

  /// The entry for each of these English [words], or for the word it is a form
  /// of. Words that are not in the dictionary are left out.
  Future<Map<String, WordHit>> headwordsOf(Iterable<String> words) async {
    final lists = await WordLists.load();
    final tries = {
      for (final w in words.toSet())
        if (w.length > 1 && w.length <= maxQuery)
          w: [w, for (final b in baseForms(w)) b.word]
    };
    final db = await _database;
    final all = {for (final t in tries.values) ...t}.toList();
    final found = <String, WordHit>{};
    for (var i = 0; i < all.length; i += 400) {
      final part = all.sublist(i, min(i + 400, all.length));
      for (final r in await db.rawQuery(
        "SELECT esearch AS w, group_concat(tentry, ', ') AS t FROM eng2th "
        'WHERE esearch COLLATE NOCASE IN '
        "(${List.filled(part.length, '?').join(', ')}) GROUP BY esearch",
        part,
      )) {
        final hit = _hit(r, true);
        final known = lists[hit.word];
        found.putIfAbsent(hit.word.toLowerCase(),
            () => known == null ? hit : WordHit(hit.word, known.meaning, true));
      }
    }
    return {
      for (final MapEntry(key: w, value: forms) in tries.entries)
        if (forms.map((f) => found[f.toLowerCase()]).nonNulls.firstOrNull
            case final hit?)
          w: hit
    };
  }

  /// A short meaning for each word, for lists of saved words.
  Future<Map<String, String>> meaningsOf(Iterable<String> words) async {
    final lists = await WordLists.load();
    final out = <String, String>{};
    final rest = <bool, List<String>>{true: [], false: []};
    for (final w in words) {
      final known = lists[w];
      known != null ? out[w] = known.meaning : rest[!isThaiText(w)]!.add(w);
    }
    for (final e in rest.entries) {
      // SQLite takes a limited number of values in one statement.
      for (var i = 0; i < e.value.length; i += 400) {
        final part = e.value.skip(i).take(400).toList();
        for (final h in await _hitsFor(part, english: e.key)) {
          out[h.word] = h.preview.split(', ').first;
        }
      }
    }
    return out;
  }

  /// Suggestions whose headword starts with [q]; exact match first.
  Future<List<WordHit>> _startingWith(String q, {int limit = 30}) async {
    if (q.isEmpty) return const [];
    final db = await _database;
    // A range and not LIKE, which would read the whole table.
    final end = '$q\u{10FFFF}';
    if (isThaiText(q)) {
      final rows = await db.rawQuery(
        "SELECT tsearch AS w, group_concat(eentry, ', ') AS t FROM th2eng "
        'WHERE tsearch >= ? AND tsearch < ? GROUP BY tsearch '
        'ORDER BY (tsearch = ?) DESC, length(tsearch), tsearch LIMIT ?',
        [q, end, q, limit],
      );
      return rows.map((r) => _hit(r, false)).toList();
    }
    final rows = await db.rawQuery(
      "SELECT esearch AS w, group_concat(tentry, ', ') AS t FROM eng2th "
      'WHERE esearch >= ? COLLATE NOCASE AND esearch < ? COLLATE NOCASE '
      'GROUP BY esearch '
      'ORDER BY (lower(esearch) = lower(?)) DESC, length(esearch), esearch LIMIT ?',
      [q, end, q, 300],
    );
    // Common words first: "sma" suggests small and smart before smack.
    final lists = await WordLists.load();
    final hits = rows.map((r) => _hit(r, true)).toList();
    final order = {for (final (i, h) in hits.indexed) h: i};
    int rank(WordHit h) =>
        h.word.toLowerCase() == q.toLowerCase() ? -1 : lists.rank(h.word);
    hits.sort((a, b) {
      final d = rank(a) - rank(b);
      return d != 0 ? d : order[a]! - order[b]!;
    });
    return hits.take(limit).toList();
  }

  WordHit _hit(Map<String, Object?> r, bool english) {
    final preview = (r['t'] as String? ?? '')
        .split(', ')
        .where((s) => s.trim().isNotEmpty)
        .toSet()
        .take(3)
        .join(', ');
    return WordHit(r['w'] as String, preview, english);
  }

  /// All senses for [word], or null if it is not in the dictionary.
  Future<WordEntry?> lookup(String word) async {
    final w = word.trim();
    if (w.isEmpty) return null;
    final db = await _database;
    if (isThaiText(w)) {
      final rows = await db.query('th2eng',
          where: 'tsearch = ?', whereArgs: [w], orderBy: 'id');
      if (rows.isEmpty) return null;
      return WordEntry(
        word: rows.first['tsearch'] as String,
        isEnglish: false,
        senses: rows.map(_thSense).toList(),
      );
    }
    final rows = await db.query('eng2th',
        where: 'esearch = ? COLLATE NOCASE', whereArgs: [w], orderBy: 'id');
    if (rows.isEmpty) return null;
    return WordEntry(
      word: rows.first['esearch'] as String,
      isEnglish: true,
      senses: rows.map(_enSense).toList(),
    );
  }

  /// A short Thai meaning for each English word in [words] that is in the
  /// dictionary (used to mix saved words into games).
  Future<List<WordHit>> pairsFor(Iterable<String> words,
      {int maxMeaning = 22}) async {
    final db = await _database;
    final lists = await WordLists.load();
    final out = <WordHit>[];
    for (final w in words) {
      final known = lists[w];
      if (known != null) {
        if (known.meaning.length <= maxMeaning) {
          out.add(WordHit(w, known.meaning, true));
        }
        continue;
      }
      final rows = await db.rawQuery(
        'SELECT esearch AS w, tentry AS t FROM eng2th '
        'WHERE esearch = ? COLLATE NOCASE AND tentry IS NOT NULL '
        'ORDER BY length(tentry) LIMIT 1',
        [w],
      );
      if (rows.isEmpty) continue;
      final t = (rows.first['t'] as String).trim();
      if (t.length <= maxMeaning) {
        out.add(WordHit(rows.first['w'] as String, t, true));
      }
    }
    return out;
  }

  /// Everything [word] can mean and every word listed as its synonym or
  /// antonym. Games use it so that no "wrong" answer is in fact right.
  Future<Set<String>> relatedTo(String word) async {
    final entry = await lookup(word);
    return {
      for (final s in entry?.senses ?? const <Sense>[]) ...[
        s.translation,
        ...s.relatedTranslations,
        ...s.synonyms.map((w) => w.toLowerCase()),
        ...s.antonyms.map((w) => w.toLowerCase()),
      ],
    };
  }

  static Sense _enSense(Map<String, Object?> r) => Sense(
        translation: _clean(r['tentry']) ?? '',
        partOfSpeech: _pos(r['ecat']),
        relatedTranslations: _split(r['ethai'], ','),
        synonyms: _split(r['esyn'], ';'),
        antonyms: _split(r['eant'], ';'),
      );

  static Sense _thSense(Map<String, Object?> r) => Sense(
        translation: _clean(r['eentry']) ?? '',
        partOfSpeech: _pos(r['tcat']),
        synonyms: _split(r['tsyn'], ','),
        relatedTranslations: _split(r['tenglish'], ';'),
        antonyms: _split(r['tant'], ','),
        example: _clean(r['tsample']),
        definition: _clean(r['tdef']),
        classifier: _clean(r['tnum']),
      );

  static String? _clean(Object? v) {
    final s = (v as String?)?.trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  static String? _pos(Object? v) {
    final s = _clean(v)?.replaceAll(RegExp(r'[^A-Za-z, ]'), '').trim();
    if (s == null || s.isEmpty || s.length > 12) return null;
    return s.toUpperCase();
  }

  static List<String> _split(Object? v, String sep) {
    final s = _clean(v);
    if (s == null) return const [];
    return s
        .split(sep)
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
  }
}
