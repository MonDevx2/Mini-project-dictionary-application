// Throwaway: measures the app from the inside.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_state.dart';
import 'data/dictionary_db.dart';
import 'data/word_lists.dart';
import 'games/constellation_game.dart';
import 'games/fill_game.dart';
import 'games/games_hub_page.dart';
import 'games/listen_game.dart';
import 'games/speak_game.dart';
import 'games/spell_game.dart';
import 'games/word_rain_game.dart';
import 'main.dart' as app;
import 'screens/memory_page.dart';
import 'screens/quiz_page.dart';
import 'screens/settings_page.dart';
import 'screens/word_detail_page.dart';

void log(String s) => print('BENCH $s');
final frames = <FrameTiming>[];
double ms(num micros) => (micros / 100).round() / 10;

/// How long the UI thread was busy without a break, at most.
class Lag {
  int worst = 0;
  final _w = Stopwatch()..start();
  late final Timer _t;
  Lag() {
    _t = Timer.periodic(const Duration(milliseconds: 1), (_) {
      worst = max(worst, _w.elapsedMicroseconds);
      _w.reset();
    });
  }
  double stop() {
    worst = max(worst, _w.elapsedMicroseconds);
    _t.cancel();
    return ms(worst);
  }
}

String stats(List<FrameTiming> f, double seconds) {
  if (f.isEmpty) return 'frames 0';
  List<int> sorted(int Function(FrameTiming) of) => f.map(of).toList()..sort();
  final b = sorted((x) => x.buildDuration.inMicroseconds);
  final r = sorted((x) => x.rasterDuration.inMicroseconds);
  int sum(List<int> l) => l.fold(0, (a, b) => a + b);
  return 'frames ${f.length} fps ${(f.length / seconds).toStringAsFixed(0)} '
      'build avg ${ms(sum(b) / b.length)} p90 ${ms(b[b.length * 9 ~/ 10])} max ${ms(b.last)} | '
      'raster avg ${ms(sum(r) / r.length)} p90 ${ms(r[r.length * 9 ~/ 10])} max ${ms(r.last)} | '
      'busy ui ${(sum(b) / seconds / 10000).toStringAsFixed(1)}% raster ${(sum(r) / seconds / 10000).toStringAsFixed(1)}%';
}

Future<void> wait(int milliseconds) =>
    Future<void>.delayed(Duration(milliseconds: milliseconds));

Future<void> main() async {
  final all = Stopwatch()..start();
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getInt('bench') == null) return app.main();
  SchedulerBinding.instance.addTimingsCallback(frames.addAll);
  final tsv = await rootBundle.loadString('assets/words/words.tsv');
  final words = [
    for (final l in tsv.split('\n').skip(400).take(150)) l.split('\t').first
  ];
  final day = DateTime.now().difference(DateTime(1970)).inDays;
  await prefs.setStringList('favorite_list', words);
  await prefs.setString(
      'review_cards',
      jsonEncode({
        for (final (i, w) in words.indexed) w: [day - 1 + i % 9, day - 4, 3, 5, 2, 0]
      }));
  all.reset();
  var lag = Lag();
  unawaited(app.main());
  await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
  log('first frame after ${all.elapsedMilliseconds} ms');
  unawaited(WordLists.load()
      .then((_) => log('word lists after ${all.elapsedMilliseconds} ms')));
  await DictionaryDb.instance.warmUp();
  log('dictionary open after ${all.elapsedMilliseconds} ms');
  await wait(max(0, 6000 - all.elapsedMilliseconds));
  log('start: longest block ${lag.stop()} ms; ${stats(List.of(frames), 6)}');
  log('rss ${ProcessInfo.currentRss >> 20} MB');

  Future<void> look(String name, int seconds) async {
    await wait(1500); // the timings come in batches
    frames.clear();
    await wait(seconds * 1000 + 1000);
    log('$name: ${stats(List.of(frames), seconds + 1)}');
  }

  await look('idle home', 5);

  // ---------- searching ----------
  for (final round in ['cold', 'warm']) {
    for (final typed in ['beautifull', 'recieve', 'computer', 'สวยงาม', 'การเดินทาง']) {
      final each = <double>[];
      var worst = 0.0;
      for (var i = 1; i <= typed.length; i++) {
        final l = Lag();
        final w = Stopwatch()..start();
        final r = await DictionaryDb.instance.search(typed.substring(0, i));
        each.add(ms(w.elapsedMicroseconds));
        r.hits.length;
        worst = max(worst, l.stop());
        await wait(30);
      }
      log('search $round $typed: total ${each.fold(0.0, (a, b) => a + b).toStringAsFixed(0)} ms, '
          'slowest ${each.reduce(max)}, longest block $worst | $each');
    }
  }

  // ---------- pages ----------
  NavigatorState? nav;
  AppState? state;
  void find(Element e) {
    if (e is StatefulElement && e.state is NavigatorState) {
      nav ??= e.state as NavigatorState;
      state ??= AppScope.read(e);
    }
    if (nav == null) e.visitChildren(find);
  }

  WidgetsBinding.instance.rootElement!.visitChildren(find);
  for (final (name, page) in <(String, Widget)>[
    ('games', const Scaffold(body: GamesHubPage())),
    ('settings', const Scaffold(body: SettingsPage())),
    ('memory', const MemoryPage()),
    ('word', const WordDetailPage(word: 'make')),
    ('rain', const WordRainGame()),
    ('constellation', const ConstellationGame()),
    ('spell', const SpellGame()),
    ('listen', const ListenGame()),
    ('speak', const SpeakGame()),
    ('fill', const FillGame()),
    ('quiz', const QuizPage()),
  ]) {
    frames.clear();
    lag = Lag();
    final route = MaterialPageRoute<void>(builder: (_) => page);
    unawaited(nav!.push(route));
    await wait(2500);
    log('open $name: longest block ${lag.stop()} ms; ${stats(List.of(frames), 2.5)}');
    await look('in $name', 5);
    nav!.removeRoute(route);
    await wait(600);
  }

  // ---------- a change of the state ----------
  await wait(1500);
  frames.clear();
  for (var i = 0; i < 30; i++) {
    state!.checkUpdates = i.isOdd;
    await wait(60);
  }
  await wait(1500);
  log('state change: ${stats(List.of(frames), 3)}');
  final cover = MaterialPageRoute<void>(builder: (_) => const Scaffold());
  unawaited(nav!.push(cover));
  await wait(3000);
  frames.clear();
  for (var i = 0; i < 30; i++) {
    state!.checkUpdates = i.isOdd;
    WidgetsBinding.instance.scheduleFrame();
    await wait(60);
  }
  await wait(1500);
  log('state change behind a page: ${stats(List.of(frames), 3)}');
  log('rss ${ProcessInfo.currentRss >> 20} MB');
  log('DONE');
}
