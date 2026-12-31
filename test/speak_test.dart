import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/core/hearing.dart';
import 'package:mini_project/core/pronunciation.dart';
import 'package:mini_project/core/strings.dart';
import 'package:mini_project/games/game_over_sheet.dart';
import 'package:mini_project/games/speak_game.dart';
import 'package:speech_to_text_platform_interface/speech_to_text_platform_interface.dart';

import 'support.dart';

/// Speech recognition that hears what a test says.
class _Ears extends SpeechToTextPlatform {
  bool allowed = true;
  bool broken = false;
  int listening = 0;
  int cancelled = 0;
  SpeechListenOptions? options;

  @override
  Future<bool> initialize(
          {debugLogging = false, List<SpeechConfigOption>? options}) async =>
      allowed;

  @override
  Future<bool> listen(
      {String? localeId,
      partialResults = true,
      onDevice = false,
      int listenMode = 0,
      sampleRate = 0,
      SpeechListenOptions? options}) async {
    if (broken) throw Exception('broken');
    listening++;
    this.options = options;
    onStatus?.call('listening');
    return true;
  }

  @override
  Future<void> cancel() async => cancelled++;

  @override
  Future<void> stop() async {}

  void hear(List<String> words, {bool done = true}) =>
      onTextRecognition!(jsonEncode({
        'alternates': [
          for (final w in words) {'recognizedWords': w, 'confidence': 0.9}
        ],
        'resultType': done ? 2 : 0,
      }));

  void fail(String error) =>
      onError!(jsonEncode({'errorMsg': error, 'permanent': true}));
}

void main() {
  final ears = _Ears();
  setUpAll(() async {
    SpeechToTextPlatform.instance = ears;
    await openDictionary();
    await loadFonts();
  });

  group('the judge', () {
    test('gives full marks to the word and to words that sound the same', () {
      for (final (word, heard) in [
        ('borrow', 'borrow'),
        ('borrow', 'Borrow'),
        ('right', 'write'),
        ('sea', 'see'),
        ('two', '2'),
        ('eight', 'Eight'),
        ('market', 'the market'),
        ('phone', 'fone'),
      ]) {
        final v = judge(word, [heard]);
        expect(v.score, 1, reason: '$word / $heard');
        expect(v.slip, isNull);
      }
    });

    test('marks down what sounds different, more the further it is', () {
      double score(String word, String heard) => judge(word, [heard]).score;
      expect(score('right', 'light'), inInclusiveRange(0.6, 0.85));
      expect(score('market', 'mark it'), greaterThan(0.85));
      expect(score('borrow', 'banana'), lessThan(0.5));
      expect(score('happy', 'elephant'), lessThan(0.35));
      expect(
          score('travel', 'trouble'), lessThan(score('travel', 'traveller')));
      expect(judge('happy', const []).score, 0);
      expect(judge('happy', ['12345 ไทย']).score, 0);
    });

    test('takes the best of what may have been said', () {
      final v = judge('ship', ['chip', 'ship']);
      expect(v.score, closeTo(0.95, 0.001));
      expect(v.heard, 'ship');
      expect(judge('ship', ['a', 'b', 'c', 'd', 'e', 'f', 'ship']).score, 0.8);
      expect(judge('thin', ['it is tin']).heard, 'tin');
    });

    test('knows the usual slips', () {
      for (final (word, heard, slip) in [
        ('right', 'light', Slip.r),
        ('light', 'right', Slip.l),
        ('very', 'wary', Slip.v),
        ('think', 'sink', Slip.th),
        ('three', 'tree', Slip.th),
        ('ship', 'chip', Slip.sh),
        ('chair', 'share', Slip.ch),
        ('belt', 'bell', Slip.ending),
        ('happy', 'hippie', null),
      ]) {
        expect(judge(word, [heard]).slip, slip, reason: '$word / $heard');
      }
      for (final code in ['th', 'en']) {
        final s = S.inLanguage(code);
        expect(Slip.values.map(s.tip).toSet(), hasLength(Slip.values.length));
      }
    });

    test('takes any text', () {
      for (final word in ['', 'x', 'e', 'zzz', 'aeiou', "o'clock", 'queue']) {
        for (final heard in ['', ' ', '7', '99 bottles', 'e', '😀', 'a b c']) {
          expect(judge(word, [heard]).score, inInclusiveRange(0, 1));
        }
      }
    });
  });

  // Speech recognition starts only once, so the first of these fails.
  group('hearing', () {
    test('needs the microphone', () async {
      ears.allowed = false;
      expect((await Hearing.instance.listen()).$2, Deaf.off);
      ears.allowed = true;
    });

    test('answers with what was said', () async {
      final answer = Hearing.instance.listen();
      await pumpEventQueue();
      expect(ears.options!.localeId, 'en_US');
      ears.onSoundLevel!(-2);
      ears.onSoundLevel!(8);
      expect(Hearing.instance.level.value, 1);
      ears.hear(['happen'], done: false);
      ears.hear(['happy', 'happen', ' ']);
      final (heard, deaf) = await answer;
      expect(heard, ['happy', 'happen']);
      expect(deaf, isNull);
      expect(Hearing.instance.level.value, 0);
    });

    test('says why it heard nothing', () async {
      for (final (error, why) in [
        ('error_no_match', Deaf.quiet),
        ('error_speech_timeout', Deaf.quiet),
        ('error_network', Deaf.network),
        ('error_language_unavailable', Deaf.network),
        ('error_permission', Deaf.off),
      ]) {
        final answer = Hearing.instance.listen();
        await pumpEventQueue();
        ears.fail(error);
        expect((await answer).$2, why, reason: error);
      }
      final quiet = Hearing.instance.listen();
      await pumpEventQueue();
      ears.onStatus!('doneNoResult');
      expect((await quiet).$2, Deaf.quiet);
      ears.broken = true;
      expect((await Hearing.instance.listen()).$2, Deaf.off);
      ears.broken = false;
    });

    test('gives up on a word when asked for another', () async {
      final first = Hearing.instance.listen();
      await pumpEventQueue();
      final before = ears.cancelled;
      final second = Hearing.instance.listen();
      expect((await first).$2, Deaf.quiet);
      expect(ears.cancelled, before + 1);
      await pumpEventQueue();
      ears.hear(['quiet']);
      expect((await second).$1, ['quiet']);
      Hearing.instance.stop();
    });
  });

  group('the game', () {
    Future<AppState> play(WidgetTester tester) async {
      final app = await stateWith(saved: ['borrow']);
      await tester.pumpWidget(appWith(app, const SpeakGame()));
      await settle(tester);
      return app;
    }

    Future<void> leave(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 15));
    }

    Future<void> say(WidgetTester tester, List<String> words) async {
      await tester.tap(find.byIcon(Icons.mic_rounded));
      await settle(tester, 3);
      expect(find.text('กำลังฟังอยู่ พูดได้เลย'), findsOneWidget);
      ears.hear(words);
      await settle(tester, 5);
    }

    testWidgets('scores a word, and lets it be said again', (tester) async {
      phoneSize(tester);
      final app = await play(tester);
      expect(find.text('borrow'), findsOneWidget);
      await say(tester, ['bowl']);
      expect(
          find.textContaining('ลองอีกที').evaluate().length +
              find.textContaining('อีกนิดเดียว').evaluate().length,
          1);
      expect(find.text('ได้ยินเป็น "bowl"'), findsOneWidget);
      expect(app.todayCount, 0);

      await tester.tap(find.text('พูดอีกครั้ง'));
      await settle(tester, 3);
      ears.hear(['borrow']);
      await settle(tester, 5);
      expect(find.text('ชัด 100%'), findsOneWidget);
      expect(find.text('พูดอีกครั้ง'), findsNothing);
      expect(app.todayCount, 1);
      expect(app.dueWords, ['borrow'], reason: 'reading is not remembering');

      await tester.tap(find.text('คำต่อไป'));
      await settle(tester, 4);
      expect(find.text('borrow'), findsNothing);
      for (var i = 0; i < 7; i++) {
        await tester.tap(find.text('ข้ามคำนี้'));
        await settle(tester, 4);
      }
      await settle(tester, 20);
      expect(find.byType(GameOverCard), findsOneWidget);
      expect(find.text('พูดชัด 1 จาก 8 คำ'), findsOneWidget);
      expect(app.bestScore(SpeakGame.id), 13);
      expect(app.favoriteCount, 1);
      await leave(tester);
    });

    testWidgets('tells what to do when nothing was heard', (tester) async {
      phoneSize(tester);
      await play(tester);
      for (final (error, text) in [
        ('error_no_match', 'ไม่ได้ยินเสียงเลย'),
        ('error_network', 'ต้องต่อเน็ต'),
        ('error_permission', 'ใช้ไมค์ไม่ได้'),
      ]) {
        await tester.tap(find.byIcon(Icons.mic_rounded));
        await settle(tester, 3);
        ears.fail(error);
        await settle(tester, 3);
        expect(find.textContaining(text), findsOneWidget);
      }
      // The button stops it too.
      await tester.tap(find.byIcon(Icons.mic_rounded));
      await settle(tester, 3);
      await tester.tap(find.byIcon(Icons.stop_rounded));
      await settle(tester, 3);
      expect(find.byIcon(Icons.mic_rounded), findsOneWidget);
      await tester.tap(find.byIcon(Icons.mic_rounded));
      await settle(tester, 3);
      final before = ears.cancelled;
      await leave(tester);
      expect(ears.cancelled, before + 1, reason: 'not after the page closed');
    });

    testWidgets('fits a small phone with large text', (tester) async {
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await play(tester);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byIcon(Icons.mic_rounded));
      await tester.pump();
      await say(tester, ['follow']);
      expect(tester.takeException(), isNull);
      expect(find.text('พูดอีกครั้ง'), findsOneWidget);
      await leave(tester);
    });
  });
}
