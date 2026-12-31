import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:typed_data';

import 'review.dart';

/// Days in a row with a game or review: [days] of them, the last on the
/// [dayNumber] [last].
typedef Streak = ({int last, int days});

/// The kept words with their reviews, and what the games brought, as a text
/// that can be sent anywhere and pasted back into the app.
class Backup {
  const Backup(
      {required this.words,
      this.log = const [],
      this.xp = 0,
      this.streak,
      this.best = const {}});

  /// Oldest first.
  final Map<String, ReviewCard> words;

  /// The latest reviews, as [Fsrs.pace] takes them.
  final List<double> log;
  final int xp;
  final Streak? streak;

  /// Best score by game.
  final Map<String, int> best;

  // The number is that of the format. 1 came before 3.3; it had no log.
  static const _start = 'DICT2:', _starts = 'DICT[12]:';
  static const _maxText = 1000000;
  static const _maxBytes = 4000000;
  static const _maxWord = 100;
  static const _maxNumber = 1000000000;

  /// Ends in a colon, which shows whether all of it was copied.
  String encode() {
    final json = jsonEncode({
      'words': [
        for (final e in words.entries) [e.key, ...e.value.toJson()]
      ],
      'log': log,
      'xp': xp,
      if (streak case (:final last, :final days)) 'streak': [last, days],
      'best': best,
    });
    return '$_start${base64.encode(gzip.encode(utf8.encode(json)))}:';
  }

  /// Finds a backup in [text], which may hold other text around it and line
  /// breaks inside it. Null if there is none or it is damaged.
  static Backup? decode(String text) {
    if (text.length > _maxText) return null;
    final code = RegExp('$_starts([A-Za-z0-9+/=\\s]+):').firstMatch(text)?[1];
    if (code == null) return null;
    final Object? json;
    try {
      json = jsonDecode(utf8
          .decode(_unpack(base64.decode(code.replaceAll(RegExp(r'\s'), '')))));
    } on FormatException {
      return null;
    }
    if (json is! Map || json['words'] is! List) return null;
    final streak = json['streak'];
    final best = json['best'];
    return Backup(
      words: {
        for (final w in json['words'] as List)
          if (w case [final String word, ...final card]
              when word.trim().isNotEmpty && word.length <= _maxWord)
            if (ReviewCard.fromJson(card) case final c?) word: c
      },
      log: readLog(json['log']),
      xp: _number(json['xp']) ?? 0,
      streak: streak is List && streak.length == 2
          ? switch ((_number(streak[0]), _number(streak[1]))) {
              (final last?, final days?) => (last: last, days: days),
              _ => null,
            }
          : null,
      best: {
        if (best is Map)
          for (final e in best.entries)
            if (_number(e.value) case final score?)
              if (RegExp(r'^[a-z]{1,20}$').hasMatch('${e.key}'))
                '${e.key}': score
      },
    );
  }

  /// The entries of a stored log that make sense.
  static List<double> readLog(Object? json) => [
        if (json is List)
          for (final e in json)
            if (e is num && e != 0 && e.abs() < 100000) e.toDouble()
      ];

  static int? _number(Object? v) =>
      v is int && v >= 0 && v <= _maxNumber ? v : null;

  /// Stops at [_maxBytes]: a short text can unpack to more than fits in memory.
  static Uint8List _unpack(List<int> packed) {
    final out = _Limited(_maxBytes);
    gzip.decoder.startChunkedConversion(out)
      ..add(packed)
      ..close();
    return out.bytes.takeBytes();
  }
}

class _Limited implements Sink<List<int>> {
  _Limited(this.limit);
  final int limit;
  final bytes = BytesBuilder();

  @override
  void add(List<int> data) {
    if (bytes.length + data.length > limit) {
      throw const FormatException('Too much data');
    }
    bytes.add(data);
  }

  @override
  void close() {}
}
