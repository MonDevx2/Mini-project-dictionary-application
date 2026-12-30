import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Accent colours offered in settings.
const accentColors = <Color>[
  Color(0xFF3D5AFE), // indigo
  Color(0xFF00897B), // teal
  Color(0xFFE53935), // red
  Color(0xFFFB8C00), // orange
  Color(0xFF8E24AA), // purple
  Color(0xFF43A047), // green
];

/// App-wide state: settings, saved words and history, persisted with
/// SharedPreferences.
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

  /// XP needed per level.
  static const xpPerLevel = 250;

  static const maxHistory = 200;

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

  void _load() {
    _favorites = _prefs.getStringList(_kFavorites) ?? [];
    _history = _prefs.getStringList(_kHistory) ?? [];
    final device = PlatformDispatcher.instance.locale.languageCode;
    _languageCode =
        _prefs.getString(_kLanguage) ?? (device == 'th' ? 'th' : 'en');
    _themeMode = ThemeMode.values[
        (_prefs.getInt(_kTheme) ?? 0).clamp(0, ThemeMode.values.length - 1)];
    _accentIndex =
        (_prefs.getInt(_kAccent) ?? 0).clamp(0, accentColors.length - 1);
    _textScale = _prefs.getDouble(_kTextScale) ?? 1.0;
    _speechRate = _prefs.getDouble(_kSpeechRate) ?? 0.5;
    _keepHistory = _prefs.getBool(_kKeepHistory) ?? true;
    _quizBest = _prefs.getInt(_kQuizBest) ?? 0;
    _xp = _prefs.getInt(_kXp) ?? 0;
    _streak = _prefs.getInt(_kStreak) ?? 0;
    _lastPlayed = _prefs.getString(_kLastPlayed);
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

  // ---------- games & progress ----------
  int get xp => _xp;
  int get level => _xp ~/ xpPerLevel + 1;
  double get levelProgress => (_xp % xpPerLevel) / xpPerLevel;

  /// Days in a row with at least one game; 0 if the streak is broken.
  int get streak {
    if (_lastPlayed == null) return 0;
    final last = DateTime.parse(_lastPlayed!);
    final gap = _today().difference(last).inDays;
    return gap <= 1 ? _streak : 0;
  }

  int bestScore(String game) {
    final v = _prefs.getInt('$_kBestPrefix$game') ?? 0;
    return game == 'quiz' && _quizBest > v ? _quizBest : v;
  }

  /// Records a finished game: adds XP, updates the daily streak and the best
  /// score. Returns true if [score] is a new best.
  bool finishGame(String game, int score, {int xpEarned = 0}) {
    _xp += xpEarned;
    _prefs.setInt(_kXp, _xp);

    final today = _today();
    final key = today.toIso8601String().substring(0, 10);
    if (_lastPlayed != key) {
      final last = _lastPlayed == null ? null : DateTime.parse(_lastPlayed!);
      _streak = (last != null && today.difference(last).inDays == 1)
          ? _streak + 1
          : 1;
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
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  // ---------- favorites ----------
  /// Newest first.
  List<String> get favorites => _favorites.reversed.toList(growable: false);
  int get favoriteCount => _favorites.length;
  bool isFavorite(String word) => _favorites.contains(word);

  /// Returns the new favourite state.
  bool toggleFavorite(String word) {
    final added = !_favorites.remove(word);
    if (added) _favorites.add(word);
    _saveFavorites();
    return added;
  }

  void removeFavorite(String word) {
    if (_favorites.remove(word)) _saveFavorites();
  }

  /// Puts [word] back at its position in the newest-first list.
  void restoreFavorite(String word, int newestFirstIndex) {
    if (_favorites.contains(word)) return;
    final i =
        (_favorites.length - newestFirstIndex).clamp(0, _favorites.length);
    _favorites.insert(i, word);
    _saveFavorites();
  }

  void clearFavorites() {
    _favorites.clear();
    _saveFavorites();
  }

  void _saveFavorites() {
    _prefs.setStringList(_kFavorites, _favorites);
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

  Future<void> resetAll() async {
    await _prefs.clear();
    _load();
    notifyListeners();
  }
}

/// Makes [AppState] available to the widget tree and rebuilds dependents
/// when it changes.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Access without registering a rebuild dependency (for callbacks).
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
