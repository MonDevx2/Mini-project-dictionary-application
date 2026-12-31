import 'dart:convert';
import 'dart:math';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'backup.dart';
import 'review.dart';

/// Accent colours offered in settings.
const accentColors = <Color>[
  Color(0xFF171A3D), // night sky, the app's own look
  Color(0xFF00897B), // teal
  Color(0xFFE53935), // red
  Color(0xFFFB8C00), // orange
  Color(0xFF8E24AA), // purple
  Color(0xFF43A047), // green
];

/// App-wide state: settings, saved words with their review schedule, history
/// and game progress, persisted with SharedPreferences.
class AppState extends ChangeNotifier {
  AppState._(this._prefs) {
    _load();
  }

  static Future<AppState> load() async =>
      AppState._(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  // Keys kept from v1 so existing users keep their lists.
  static const _kFavorites = 'favorite_list';
  static const _kHistory = 'history_list';
  static const _kLanguage = 'ui_language';
  static const _kTheme = 'theme_mode';
  static const _kAccent = 'accent_index';
  static const _kTextScale = 'text_scale';
  static const _kSpeechRate = 'speech_rate';
  static const _kKeepHistory = 'keep_history';
  static const _kQuizBest = 'quiz_best';
  static const _kXp = 'xp';
  static const _kStreak = 'streak';
  static const _kLastPlayed = 'last_played';
  static const _kBestPrefix = 'best_';
  static const _kCards = 'review_cards';
  static const _kLog = 'review_log';
  static const _kGameLevel = 'game_level';
  static const _kTodayDate = 'today_date';
  static const _kTodayWords = 'today_words';
  static const _kRemind = 'remind';
  static const _kRemindAt = 'remind_at';
  static const _kCheckUpdates = 'check_updates';
  static const _kSkippedVersion = 'skipped_version';
  static const _kWantsUpdate = 'wants_update';
  static const _kChoosingProfile = 'choosing_profile';

  /// Today's date; replaced in tests.
  static DateTime Function() clock = DateTime.now;

  /// Words to answer correctly each day, in any game or review.
  static const dailyGoal = 10;

  /// Words in one review.
  static const reviewSize = 10;

  /// How many of the latest reviews tell how well words are remembered.
  static const logSize = 400;

  /// Reminders are planned for this many days. Someone who does not open the
  /// app in all that time is left alone.
  static const reminderDays = 14;

  /// XP needed per level.
  static const xpPerLevel = 250;

  static const maxHistory = 200;

  // Ends of the sliders in settings.
  static const minTextScale = 0.85;
  static const maxTextScale = 1.4;
  static const minSpeechRate = 0.2;
  static const maxSpeechRate = 1.0;

  late List<String> _favorites; // oldest first
  late List<String> _history; // oldest first
  late String _languageCode;
  late ThemeMode _themeMode;
  late int _accentIndex;
  late double _textScale;
  late double _speechRate;
  late bool _keepHistory;
  late int _quizBest;
  late int _xp;
  late int _streak;
  late String? _lastPlayed;
  late Map<String, ReviewCard> _cards;
  late List<double> _log; // as Fsrs.pace takes it, oldest first
  double? _pace;
  late int _gameLevel;
  late String? _todayDate;
  late Set<String> _todayWords;
  late bool? _remind;
  late int _remindAt;
  late bool _checkUpdates;
  late String? _skippedVersion;

  /// Schedules of words that were just removed, so undo brings them back.
  final _removedCards = <String, ReviewCard>{};

  /// Reads everything back. Stored values may be damaged or come from another
  /// version, so each one that makes no sense falls back to its default.
  void _load() {
    _favorites = _words(_kFavorites);
    _history = _words(_kHistory);
    final device = PlatformDispatcher.instance.locale.languageCode;
    final language = _read<String>(_kLanguage);
    _languageCode = language == 'th' || language == 'en'
        ? language!
        : (device == 'th' ? 'th' : 'en');
    _themeMode = ThemeMode.values[
        (_read<int>(_kTheme) ?? 0).clamp(0, ThemeMode.values.length - 1)];
    _accentIndex =
        (_read<int>(_kAccent) ?? 0).clamp(0, accentColors.length - 1);
    _textScale = _within(_read<double>(_kTextScale), minTextScale, maxTextScale,
        orElse: 1);
    _speechRate = _within(
        _read<double>(_kSpeechRate), minSpeechRate, maxSpeechRate,
        orElse: 0.5);
    _keepHistory = _read<bool>(_kKeepHistory) ?? true;
    _quizBest = max(0, _read<int>(_kQuizBest) ?? 0);
    _xp = max(0, _read<int>(_kXp) ?? 0);
    _streak = max(0, _read<int>(_kStreak) ?? 0);
    _lastPlayed = _date(_kLastPlayed);
    _gameLevel = (_read<int>(_kGameLevel) ?? 1).clamp(1, 3);
    _todayDate = _date(_kTodayDate);
    _todayWords = _words(_kTodayWords).toSet();
    _remind = _read<bool>(_kRemind);
    _remindAt = (_read<int>(_kRemindAt) ?? 19 * 60).clamp(0, 24 * 60 - 1);
    _checkUpdates = _read<bool>(_kCheckUpdates) ?? true;
    _skippedVersion = _read<String>(_kSkippedVersion);
    _removedCards.clear();
    _loadCards();
  }

  /// The value under [key], or null if there is none of this type.
  T? _read<T>(String key) {
    final v = _prefs.get(key);
    return v is T ? v : null;
  }

  /// A stored list of words, each of them once.
  List<String> _words(String key) {
    final v = _prefs.get(key);
    return v is! List
        ? []
        : {
            for (final w in v)
              if (w is String && w.trim().isNotEmpty) w
          }.toList();
  }

  String? _date(String key) {
    final v = _read<String>(key);
    return v == null || DateTime.tryParse(v) == null ? null : v;
  }

  static double _within(double? v, double low, double high,
          {required double orElse}) =>
      v == null || !v.isFinite ? orElse : v.clamp(low, high);

  void _loadCards() {
    _cards = {};
    try {
      final raw = jsonDecode(_read<String>(_kCards) ?? '{}');
      if (raw is Map<String, dynamic>) {
        for (final e in raw.entries) {
          final card = ReviewCard.fromJson(e.value);
          if (card != null) _cards[e.key] = card.inReach(today);
        }
      }
    } on FormatException {
      // Unreadable data: the words themselves are kept and start over below.
    }
    _cards.removeWhere((w, _) => !_favorites.contains(w));
    // Words saved before reviews existed: spread them out, ten a day.
    final missing =
        favorites.where((w) => !_cards.containsKey(w)).toList(growable: false);
    for (final (i, w) in missing.indexed) {
      _cards[w] = ReviewCard.kept(today, wait: i ~/ 10);
    }
    if (missing.isNotEmpty) _saveCards();
    try {
      _setLog(Backup.readLog(jsonDecode(_read<String>(_kLog) ?? '[]')));
    } on FormatException {
      _setLog(const []);
    }
  }

  // ---------- settings ----------
  String get languageCode => _languageCode;
  ThemeMode get themeMode => _themeMode;
  int get accentIndex => _accentIndex;
  Color get accent => accentColors[_accentIndex];
  double get textScale => _textScale;
  double get speechRate => _speechRate;
  bool get keepHistory => _keepHistory;

  set languageCode(String v) {
    _languageCode = v;
    _prefs.setString(_kLanguage, v);
    notifyListeners();
  }

  set themeMode(ThemeMode v) {
    _themeMode = v;
    _prefs.setInt(_kTheme, v.index);
    notifyListeners();
  }

  set accentIndex(int v) {
    _accentIndex = v;
    _prefs.setInt(_kAccent, v);
    notifyListeners();
  }

  set textScale(double v) {
    _textScale = v;
    _prefs.setDouble(_kTextScale, v);
    notifyListeners();
  }

  set speechRate(double v) {
    _speechRate = v;
    _prefs.setDouble(_kSpeechRate, v);
    notifyListeners();
  }

  set keepHistory(bool v) {
    _keepHistory = v;
    _prefs.setBool(_kKeepHistory, v);
    notifyListeners();
  }

  /// True while a profile picture is being chosen, also after Android closed
  /// the app meanwhile.
  bool get choosingProfile => _read<bool>(_kChoosingProfile) ?? false;
  set choosingProfile(bool v) => v
      ? _prefs.setBool(_kChoosingProfile, v)
      : _prefs.remove(_kChoosingProfile);

  // ---------- new versions of the app ----------
  /// Whether to look for a new version when the app opens.
  bool get checkUpdates => _checkUpdates;

  /// The version the user does not want to hear about on the first page.
  String? get skippedVersion => _skippedVersion;

  /// Whether the user went to the settings to let the app install an update.
  /// Android closes the app there, so this has to be stored first.
  bool get wantsUpdate => _read<bool>(_kWantsUpdate) ?? false;
  Future<void> keepWantsUpdate(bool v) =>
      v ? _prefs.setBool(_kWantsUpdate, true) : _prefs.remove(_kWantsUpdate);

  set checkUpdates(bool v) {
    _checkUpdates = v;
    _prefs.setBool(_kCheckUpdates, v);
    notifyListeners();
  }

  set skippedVersion(String? v) {
    _skippedVersion = v;
    v == null
        ? _prefs.remove(_kSkippedVersion)
        : _prefs.setString(_kSkippedVersion, v);
    notifyListeners();
  }

  // ---------- reminders ----------
  bool get remind => _remind ?? false;

  /// Whether the user has turned reminders on or off themselves.
  bool get remindChosen => _remind != null;

  /// Time of the daily reminder, in minutes after midnight.
  int get remindAt => _remindAt;

  set remind(bool v) {
    _remind = v;
    _prefs.setBool(_kRemind, v);
    notifyListeners();
  }

  set remindAt(int v) {
    _remindAt = v;
    _prefs.setInt(_kRemindAt, v);
    notifyListeners();
  }

  /// When to remind the user, and of how many words, if none is reviewed until
  /// then. Days on which nothing is due are left out.
  List<({DateTime at, int words})> get reminders {
    if (!remind) return const [];
    final now = clock();
    return [
      for (var i = 0; i < reminderDays; i++)
        if (DateTime(now.year, now.month, now.day + i, 0, _remindAt)
            case final at when at.isAfter(now))
          if (_cards.values.where((c) => c.isDue(today + i)).length
              case final words when words > 0)
            (at: at, words: words)
    ];
  }

  // ---------- games & progress ----------
  int get xp => _xp;
  int get level => _xp ~/ xpPerLevel + 1;
  double get levelProgress => (_xp % xpPerLevel) / xpPerLevel;

  /// Days in a row with at least one game or review; 0 if the streak is broken.
  int get streak {
    final gap = _daysSincePlayed;
    return gap != null && gap <= 1 ? _streak : 0;
  }

  /// Counted in calendar days, so that a day of 23 hours, when the clocks
  /// change, does not break a streak.
  int? get _daysSincePlayed => _lastPlayed == null
      ? null
      : today - dayNumber(DateTime.parse(_lastPlayed!));

  int bestScore(String game) {
    final v = _read<int>('$_kBestPrefix$game') ?? 0;
    return game == 'quiz' && _quizBest > v ? _quizBest : v;
  }

  /// Records a finished game: adds XP, updates the daily streak and the best
  /// score. Returns true if [score] is a new best.
  bool finishGame(String game, int score, {int xpEarned = 0}) {
    _xp += xpEarned;
    _prefs.setInt(_kXp, _xp);

    final key = _dateKey;
    if (_lastPlayed != key) {
      _streak = _daysSincePlayed == 1 ? _streak + 1 : 1;
      _lastPlayed = key;
      _prefs.setInt(_kStreak, _streak);
      _prefs.setString(_kLastPlayed, key);
    }

    final isBest = score > bestScore(game);
    if (isBest) _prefs.setInt('$_kBestPrefix$game', score);
    notifyListeners();
    return isBest;
  }

  static DateTime _today() {
    final n = clock();
    return DateTime(n.year, n.month, n.day);
  }

  /// Which words the games ask about: 1 basic, 2 general, 3 advanced.
  int get gameLevel => _gameLevel;

  set gameLevel(int v) {
    _gameLevel = v.clamp(1, 3);
    _prefs.setInt(_kGameLevel, _gameLevel);
    notifyListeners();
  }

  // ---------- reviews ----------
  int get today => dayNumber(clock());

  ReviewCard? cardOf(String word) => _cards[word];

  Memory memoryOf(String word) =>
      _cards[word]?.memory(today, pace: pace) ?? Memory.learning;

  /// How long this user remembers words compared with the average, learned
  /// from their reviews.
  double get pace => _pace ??= Fsrs.pace(_log);

  /// How many of the latest reviews there are, and in how many of them the
  /// word was remembered.
  ({int reviews, int remembered}) get recall =>
      (reviews: _log.length, remembered: _log.where((e) => e > 0).length);

  /// Words that keep being forgotten, the worst first.
  List<String> get hardWords {
    final hard = favorites.where((w) => (_cards[w]?.lapses ?? 0) > 1).toList();
    return hard
      ..sort((a, b) => _cards[b]!.lapses != _cards[a]!.lapses
          ? _cards[b]!.lapses - _cards[a]!.lapses
          : _cards[b]!.difficulty.compareTo(_cards[a]!.difficulty));
  }

  /// How many words come up for review on each of the next [days] days; those
  /// that are due count for today.
  List<int> dueByDay(int days) {
    final out = List.filled(days, 0);
    for (final c in _cards.values) {
      final day = max(0, c.due - today);
      if (day < days) out[day]++;
    }
    return out;
  }

  /// Days until [word] is reviewed again if the answer now is [r].
  int daysAfter(String word, Recall r) {
    final next = _cards[word]?.rate(r, today, pace: pace);
    return next == null ? 1 : next.due - today;
  }

  /// How likely [word] is remembered now; null before its first review.
  double? chanceOf(String word) {
    final card = _cards[word];
    return card == null || card.reviews == 0
        ? null
        : card.chance(today, pace: pace);
  }

  /// Days until [word] is reviewed again; 0 when it is due.
  int daysUntilReview(String word) {
    final d = (_cards[word]?.due ?? today) - today;
    return d < 0 ? 0 : d;
  }

  /// Saved words to review now, the longest overdue first.
  List<String> get dueWords {
    final due = favorites.where((w) => _cards[w]?.isDue(today) ?? false);
    return due.toList()..sort((a, b) => _cards[a]!.due - _cards[b]!.due);
  }

  /// Distinct words answered correctly today.
  int get todayCount => _todayDate == _dateKey ? _todayWords.length : 0;

  String get _dateKey => _today().toIso8601String().substring(0, 10);

  /// Records the answer to a review of a saved word.
  void rateReview(String word, Recall recall) {
    final card = _cards[word];
    if (card == null) return;
    _cards[word] = card.rate(recall, today, pace: pace);
    if (recall != Recall.forgot) _countToday(word);
    // The same word twice a day says nothing about how long it lasts.
    final waited = card.waited(today);
    if (waited > 0) {
      _setLog([..._log, recall == Recall.forgot ? -waited : waited]);
      _saveLog();
    }
    _saveCards();
    notifyListeners();
  }

  void _setLog(List<double> log) {
    _log = log.length > logSize ? log.sublist(log.length - logSize) : log;
    _pace = null;
  }

  void _saveLog() => _prefs.setString(_kLog, jsonEncode(_rounded(_log)));

  static List<double> _rounded(List<double> log) =>
      [for (final e in log) double.parse(e.toStringAsFixed(3))];

  /// A correct answer in a game. It counts towards today's goal, and as a
  /// review if the word is saved and due. Picking an answer from a list is
  /// weaker proof than producing the word, which [produced] stands for.
  void practised(String word, {bool produced = false}) {
    _countToday(word);
    final card = _cards[word];
    if (card != null && card.isDue(today)) {
      _cards[word] = card.rate(
          produced ? Recall.remembered : Recall.recognised, today,
          pace: pace);
      _saveCards();
    }
    notifyListeners();
  }

  /// A word that was read out well. It was on screen, so this says nothing
  /// about how well it is remembered.
  void spoken(String word) {
    _countToday(word);
    notifyListeners();
  }

  /// A word missed in a game is kept if it was not already, and comes back
  /// tomorrow.
  void missed(String word) {
    final card = _cards[word];
    if (card == null) {
      _favorites.add(word);
      _cards[word] = ReviewCard.kept(today, missed: true);
    } else if (card.due != today + 1) {
      _cards[word] = card.rate(Recall.forgot, today, pace: pace);
    }
    _saveFavorites();
  }

  void _countToday(String word) {
    if (_todayDate != _dateKey) {
      _todayDate = _dateKey;
      _todayWords = {};
      _prefs.setString(_kTodayDate, _dateKey);
    }
    if (_todayWords.add(word)) {
      _prefs.setStringList(_kTodayWords, _todayWords.toList());
    }
  }

  void _saveCards() => _prefs.setString(_kCards, jsonEncode(_cards));

  // ---------- favorites ----------
  /// Newest first.
  List<String> get favorites => _favorites.reversed.toList(growable: false);
  int get favoriteCount => _favorites.length;
  bool isFavorite(String word) => _favorites.contains(word);

  /// Returns the new favourite state.
  bool toggleFavorite(String word) {
    final added = !_favorites.remove(word);
    if (added) {
      _favorites.add(word);
      _cards[word] = _removedCards.remove(word) ?? ReviewCard.kept(today);
    } else {
      _forgetCard(word);
    }
    _saveFavorites();
    return added;
  }

  void removeFavorite(String word) {
    if (!_favorites.remove(word)) return;
    _forgetCard(word);
    _saveFavorites();
  }

  void _forgetCard(String word) {
    final card = _cards.remove(word);
    if (card != null) _removedCards[word] = card;
  }

  /// Puts [word] back at its position in the newest-first list.
  void restoreFavorite(String word, int newestFirstIndex) {
    if (_favorites.contains(word)) return;
    final i =
        (_favorites.length - newestFirstIndex).clamp(0, _favorites.length);
    _favorites.insert(i, word);
    _cards[word] = _removedCards.remove(word) ?? ReviewCard.kept(today);
    _saveFavorites();
  }

  void clearFavorites() {
    _favorites.clear();
    _cards.clear();
    _saveFavorites();
  }

  void _saveFavorites() {
    _prefs.setStringList(_kFavorites, _favorites);
    _saveCards();
    notifyListeners();
  }

  // ---------- history ----------
  List<String> get history => _history.reversed.toList(growable: false);
  int get historyCount => _history.length;

  void addHistory(String word) {
    if (!_keepHistory) return;
    _history.remove(word);
    _history.add(word);
    if (_history.length > maxHistory) {
      _history.removeRange(0, _history.length - maxHistory);
    }
    _saveHistory();
  }

  void removeHistory(String word) {
    if (_history.remove(word)) _saveHistory();
  }

  void restoreHistory(String word, int newestFirstIndex) {
    if (_history.contains(word)) return;
    final i = (_history.length - newestFirstIndex).clamp(0, _history.length);
    _history.insert(i, word);
    _saveHistory();
  }

  void clearHistory() {
    _history.clear();
    _saveHistory();
  }

  void _saveHistory() {
    _prefs.setStringList(_kHistory, _history);
    notifyListeners();
  }

  // ---------- backup ----------
  Backup backup() => Backup(
        words: {
          for (final w in _favorites)
            if (_cards[w] case final card?) w: card
        },
        log: _rounded(_log),
        xp: _xp,
        streak: _savedStreak,
        best: {
          for (final g in {
            'quiz',
            for (final k in _prefs.getKeys())
              if (k.startsWith(_kBestPrefix)) k.substring(_kBestPrefix.length)
          })
            if (bestScore(g) > 0) g: bestScore(g)
        },
      );

  Streak? get _savedStreak => _lastPlayed == null
      ? null
      : (last: dayNumber(DateTime.parse(_lastPlayed!)), days: _streak);

  /// Adds what [backup] holds to what is here; nothing is taken away, and
  /// doing it twice changes nothing more. Returns how many words are new.
  int restore(Backup backup) {
    final mine = _favorites.toSet();
    final added = backup.words.keys.where((w) => !mine.contains(w)).toList();
    _favorites.insertAll(0, added); // as the oldest
    for (final MapEntry(key: word, value: card) in backup.words.entries) {
      final own = _cards[word];
      if (own == null || card.reviews > own.reviews) {
        _cards[word] = card.inReach(today);
      }
    }
    if (backup.log.length > _log.length) {
      _setLog(backup.log);
      _saveLog();
    }
    _xp = max(_xp, backup.xp);
    _prefs.setInt(_kXp, _xp);
    for (final MapEntry(key: game, value: score) in backup.best.entries) {
      if (score > bestScore(game)) _prefs.setInt('$_kBestPrefix$game', score);
    }
    if (backup.streak case final streak? when streak.last <= today) {
      final joined = _join(streak, _savedStreak);
      _streak = joined.days;
      _lastPlayed = DateTime.utc(1970, 1, 1 + joined.last)
          .toIso8601String()
          .substring(0, 10);
      _prefs.setInt(_kStreak, _streak);
      _prefs.setString(_kLastPlayed, _lastPlayed!);
    }
    _saveFavorites();
    return added.length;
  }

  /// One streak if no day is missing between the two, otherwise the later one.
  static Streak _join(Streak a, Streak? b) {
    if (b == null) return a;
    final (early, late) = a.last <= b.last ? (a, b) : (b, a);
    final gap = late.last - early.last;
    return (
      last: late.last,
      days: gap <= late.days ? max(late.days, early.days + gap) : late.days,
    );
  }

  Future<void> resetAll() async {
    await _prefs.clear();
    _load();
    notifyListeners();
  }
}

/// Hands [state] to the widgets below it and builds them again when it
/// changes.
///
/// Most changes come from an answer in a game, which covers the rest of the
/// app. A scope that is out of sight, behind another page or in another tab,
/// waits until it is seen again: building all of that for each answer takes
/// longer than a picture of the game is on the screen.
class AppScope extends StatefulWidget {
  const AppScope({super.key, required this.state, required this.child});
  final AppState state;
  final Widget child;

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_StateNow>()!.state;

  /// Access without registering a rebuild dependency (for callbacks).
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_StateNow>()!.state;

  @override
  State<AppScope> createState() => _AppScopeState();
}

class _AppScopeState extends State<AppScope> {
  int _shown = 0; // counts the changes that were passed on
  bool _changed = false;
  bool _seen = true;

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onChange);
  }

  @override
  void didUpdateWidget(AppScope old) {
    super.didUpdateWidget(old);
    if (old.state == widget.state) return;
    old.state.removeListener(_onChange);
    widget.state.addListener(_onChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _seen = TickerMode.valuesOf(context).enabled;
    if (_seen && _changed) _pass();
  }

  @override
  void dispose() {
    widget.state.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() => _seen ? setState(_pass) : _changed = true;

  void _pass() {
    _changed = false;
    _shown++;
  }

  @override
  Widget build(BuildContext context) =>
      _StateNow(widget.state, _shown, child: widget.child);
}

class _StateNow extends InheritedWidget {
  const _StateNow(this.state, this.change, {required super.child});
  final AppState state;
  final int change;

  @override
  bool updateShouldNotify(_StateNow old) =>
      old.state != state || old.change != change;
}
