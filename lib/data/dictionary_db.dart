import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// Access to the bundled LEXiTRON English–Thai dictionary.
class DictionaryDb {
  DictionaryDb._();
  static final DictionaryDb instance = DictionaryDb._();

  /// Bump when the bundled database asset changes, so the copy is refreshed.
  static const _dbVersion = 2;
  static const _fileName = 'lexitron_v$_dbVersion.sqlite';

  Database? _db;
  Future<Database>? _opening;

  Future<Database> get _database => _db != null
      ? Future.value(_db)
      : (_opening ??= _open().then((db) => _db = db));

  Future<Database> _open() async {
    final dir = await getDatabasesPath();
    final path = p.join(dir, _fileName);
    if (!await databaseExists(path)) {
      await Directory(dir).create(recursive: true);
      // Remove copies left behind by older versions of the app.
      for (final old in ['lexitron.sqlite', 'lexitron_v1.sqlite']) {
        final f = File(p.join(dir, old));
        if (await f.exists()) await f.delete();
      }
      final data = await rootBundle.load('assets/db/lexitron.sqlite');
      await File(path).writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
    }
    final db = await openDatabase(path);
    // Indexes make prefix search and exact lookups fast.
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_eng_search ON eng2th(esearch COLLATE NOCASE)');
    await db
        .execute('CREATE INDEX IF NOT EXISTS idx_th_search ON th2eng(tsearch)');
    return db;
  }

  /// Ensures the database is copied and opened.
  Future<void> warmUp() => _database;

  /// Suggestions whose headword starts with [query]; exact match first.
  Future<List<WordHit>> search(String query, {int limit = 30}) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final db = await _database;
    final like = '${_escapeLike(q)}%';
    if (isThaiText(q)) {
      final rows = await db.rawQuery(
        "SELECT tsearch AS w, group_concat(eentry, ', ') AS t FROM th2eng "
        "WHERE tsearch LIKE ? ESCAPE '\\' GROUP BY tsearch "
        'ORDER BY (tsearch = ?) DESC, length(tsearch), tsearch LIMIT ?',
        [like, q, limit],
      );
      return rows.map((r) => _hit(r, false)).toList();
    }
    final rows = await db.rawQuery(
      "SELECT esearch AS w, group_concat(tentry, ', ') AS t FROM eng2th "
      "WHERE esearch LIKE ? ESCAPE '\\' COLLATE NOCASE GROUP BY esearch "
      'ORDER BY (lower(esearch) = lower(?)) DESC, length(esearch), esearch LIMIT ?',
      [like, q, limit],
    );
    return rows.map((r) => _hit(r, true)).toList();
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

  /// A random headword. When [seed] is given the result is deterministic
  /// (used for "word of the day").
  Future<WordEntry?> randomEntry({int? seed, bool english = true}) async {
    final db = await _database;
    final table = english ? 'eng2th' : 'th2eng';
    final col = english ? 'esearch' : 'tsearch';
    final maxId = Sqflite.firstIntValue(
            await db.rawQuery('SELECT max(id) FROM $table')) ??
        1;
    final rnd = seed == null ? Random() : Random(seed);
    for (var attempt = 0; attempt < 10; attempt++) {
      final id = rnd.nextInt(maxId) + 1;
      final rows = await db.rawQuery(
        'SELECT $col AS w FROM $table WHERE id >= ? '
        "AND $col NOT LIKE '% %' AND length($col) > 2 ORDER BY id LIMIT 1",
        [id],
      );
      if (rows.isEmpty) continue;
      final entry = await lookup(rows.first['w'] as String);
      if (entry != null && entry.senses.isNotEmpty) return entry;
    }
    return null;
  }

  /// Random English headwords with their first Thai translation, used as
  /// quiz distractors.
  Future<List<WordHit>> randomHits(int count) async {
    final db = await _database;
    final rows = await db.rawQuery(
      'SELECT esearch AS w, tentry AS t FROM eng2th '
      'WHERE id IN (SELECT abs(random()) % (SELECT max(id) FROM eng2th) + 1 '
      'FROM eng2th LIMIT ?) AND tentry IS NOT NULL',
      [count * 3],
    );
    final seen = <String>{};
    final out = <WordHit>[];
    for (final r in rows) {
      final w = r['w'] as String;
      if (seen.add(w)) out.add(WordHit(w, r['t'] as String, true));
      if (out.length == count) break;
    }
    return out;
  }

  /// English words with a short Thai meaning, suitable for games.
  /// Only lower-case a–z words between [minLen] and [maxLen] letters.
  Future<List<WordHit>> gamePairs(int count,
      {int minLen = 3, int maxLen = 7, int maxMeaning = 18}) async {
    final db = await _database;
    final rows = await db.rawQuery(
      'SELECT esearch AS w, tentry AS t FROM eng2th '
      'WHERE length(esearch) BETWEEN ? AND ? '
      "AND esearch NOT GLOB '*[^a-z]*' "
      'AND tentry IS NOT NULL AND length(tentry) BETWEEN 2 AND ? '
      "AND tentry NOT LIKE '%(%' AND tentry NOT LIKE '%ของ %' "
      "AND ecat IN ('N','ADJ','VT','VI','ADV','V') "
      'ORDER BY random() LIMIT ?',
      [minLen, maxLen, maxMeaning, count * 2],
    );
    final words = <String>{};
    final meanings = <String>{};
    final out = <WordHit>[];
    for (final r in rows) {
      final w = r['w'] as String;
      final t = (r['t'] as String).trim();
      if (words.add(w) && meanings.add(t)) out.add(WordHit(w, t, true));
      if (out.length == count) break;
    }
    return out;
  }

  /// A short Thai meaning for each English word in [words] that is in the
  /// dictionary (used to mix saved words into games).
  Future<List<WordHit>> pairsFor(Iterable<String> words,
      {int maxMeaning = 22}) async {
    final db = await _database;
    final out = <WordHit>[];
    for (final w in words) {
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

  static String _escapeLike(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');
}
