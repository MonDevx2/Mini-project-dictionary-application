import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/strings.dart';
import 'package:mini_project/core/tts.dart';
import 'package:mini_project/data/models.dart';
import 'package:mini_project/widgets/common.dart';

import 'support.dart';

const _voice = MethodChannel('flutter_tts');

void main() {
  /// Answers for the phone's voice; every call to it ends up in the result.
  List<MethodCall> voice(WidgetTester tester,
      {Object? Function(MethodCall)? answer}) {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_voice,
        (call) async {
      calls.add(call);
      return answer == null ? 1 : answer(call);
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(_voice, null));
    return calls;
  }

  /// A message from the phone's voice to the app.
  Future<void> fromVoice(WidgetTester tester, String method) =>
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          _voice.name,
          _voice.codec.encodeMethodCall(
              MethodCall(method, method.endsWith('Error') ? 'broken' : null)),
          (_) {});

  void leaveAndReturn(WidgetTester tester) => const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ].forEach(tester.binding.handleAppLifecycleStateChanged);

  Object? said(List<MethodCall> calls, String method) =>
      calls.lastWhere((c) => c.method == method).arguments;

  group('speech', () {
    testWidgets('picks the language and the speed', (tester) async {
      final calls = voice(tester);
      await Tts.instance.speak('happy', rate: 0.7);
      expect(said(calls, 'setLanguage'), 'en-US');
      expect(said(calls, 'setSpeechRate'), 0.7);
      expect(said(calls, 'speak'), 'happy');
      expect(Tts.instance.speaking.value, 'happy');

      calls.clear();
      await Tts.instance.speak('สุข');
      expect(calls.first.method, 'stop', reason: 'the first word is cut off');
      expect(said(calls, 'setLanguage'), 'th-TH');
      await fromVoice(tester, 'speak.onComplete');
      expect(Tts.instance.speaking.value, isNull);

      calls.clear();
      await Tts.instance.speak('  ');
      expect(calls, isEmpty);
    });

    testWidgets('sets the language once, and again after the app was away',
        (tester) async {
      final calls = voice(tester);
      int times() => calls.where((c) => c.method == 'setLanguage').length;
      await Tts.instance.speak('สุข');
      calls.clear();
      await Tts.instance.prepare();
      expect(times(), 1);
      await Tts.instance.speak('happy');
      await Tts.instance.speak('sad');
      expect(times(), 1);

      leaveAndReturn(tester);
      await Tts.instance.speak('glad');
      expect(times(), 2);
      await Tts.instance.stop();
    });

    testWidgets('a voice that never answers does not hold a game up',
        (tester) async {
      voice(tester, answer: (_) => Completer<void>().future);
      Tts.instance.speaking.value = null;
      var ready = false;
      leaveAndReturn(tester);
      Tts.instance.prepare().then((_) => ready = true);
      await tester.pump(const Duration(milliseconds: 1100));
      expect(ready, isTrue);
    });

    testWidgets('is over when it is cancelled, breaks or stops',
        (tester) async {
      voice(tester);
      for (final end in ['speak.onCancel', 'speak.onError']) {
        await Tts.instance.speak('happy');
        await fromVoice(tester, 'speak.onStart');
        expect(Tts.instance.speaking.value, 'happy');
        await fromVoice(tester, end);
        expect(Tts.instance.speaking.value, isNull, reason: end);
      }
      await Tts.instance.speak('happy');
      await Tts.instance.stop();
      expect(Tts.instance.speaking.value, isNull);
    });

    testWidgets('a phone without a voice does not break the app',
        (tester) async {
      voice(tester, answer: (_) => throw PlatformException(code: 'none'));
      await Tts.instance.speak('happy');
      expect(Tts.instance.speaking.value, isNull);
      await Tts.instance.stop();
      expect(await Tts.instance.speaksEnglish(), isFalse);
    });

    testWidgets('asks the phone for an English voice', (tester) async {
      voice(tester, answer: (_) => true);
      expect(await Tts.instance.speaksEnglish(), isTrue);
    });

    testWidgets('the button turns into stop while it speaks', (tester) async {
      final calls = voice(tester);
      final app = await stateWith(more: {'speech_rate': 0.9});
      for (final filled in [false, true]) {
        await tester.pumpWidget(appWith(
            app,
            Scaffold(
                body: SpeakButton('happy', tooltip: 'ฟัง', filled: filled))));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.volume_up_rounded));
        await tester.pump();
        expect(said(calls, 'setSpeechRate'), 0.9);
        await tester.tap(find.byIcon(Icons.stop_rounded));
        await tester.pump();
        expect(calls.last.method, 'stop');
        expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);
      }
    });
  });

  testWidgets('deleting everything needs a yes', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(appWith(await stateWith(), Builder(builder: (c) {
      context = c;
      return const Scaffold();
    })));
    for (final (button, answer) in [('ยกเลิก', false), ('ลบ', true)]) {
      final asked = confirmDelete(context, 'ลบเลยไหม');
      await tester.pumpAndSettle();
      expect(find.text('ลบเลยไหม'), findsOneWidget);
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(await asked, answer);
    }
    final asked = confirmDelete(context, 'ลบเลยไหม');
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(await asked, isFalse, reason: 'closing it is not a yes');
  });

  testWidgets('an empty list says why', (tester) async {
    for (final hint in [null, 'ลองใหม่']) {
      await tester.pumpWidget(appWith(
          await stateWith(),
          Scaffold(
              body: EmptyState(
                  icon: Icons.history, title: 'ว่าง', subtitle: hint))));
      await tester.pumpAndSettle();
      expect(find.text('ว่าง'), findsOneWidget);
      expect(
          find.text('ลองใหม่'), hint == null ? findsNothing : findsOneWidget);
    }
  });

  testWidgets('a message replaces the one before it', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
        appWith(await stateWith(), Scaffold(body: Builder(builder: (c) {
      context = c;
      return const SizedBox();
    }))));
    showToast(context, 'หนึ่ง');
    await tester.pump();
    showToast(context, 'สอง', actionLabel: 'เลิกทำ');
    await tester.pumpAndSettle();
    expect(find.text('หนึ่ง'), findsNothing);
    expect(find.text('สอง'), findsOneWidget);
    await tester.tap(find.text('เลิกทำ'));
    await tester.pumpAndSettle();
    expect(find.text('สอง'), findsNothing);
  });

  test('parts of speech have a name in both languages', () {
    expect(posLabel('N', true), 'คำนาม');
    expect(posLabel('N', false), 'noun');
    expect(posLabel('XYZ', true), 'XYZ');
  });

  group('texts', () {
    Future<S> strings(WidgetTester tester, String language) async {
      late S s;
      await tester.pumpWidget(
          appWith(await stateWith(more: {'ui_language': language}),
              Builder(builder: (context) {
        s = S.of(context);
        return const SizedBox();
      })));
      return s;
    }

    testWidgets('count correctly in English', (tester) async {
      final s = await strings(tester, 'en');
      for (final (one, many) in [
        (s.wordsFading(1), s.wordsFading(2)),
        (s.reviewDone(1), s.reviewDone(2)),
        (s.reviewMore(1), s.reviewMore(2)),
        (s.timesReviewed(1), s.timesReviewed(2)),
        (s.itemCount(1), s.itemCount(2)),
        (s.wordsSolved(1), s.wordsSolved(2)),
        (s.reviewTime(1), s.reviewTime(20)),
      ]) {
        expect(one, isNot(matches(r'\b(words|items|times|minutes)\b')));
        expect(many, matches(r'\b(words|items|times|minutes)\b'));
      }
      expect(s.streakDays(1), '1-day streak');
      expect([
        for (final d in [-1, 0, 1, 5]) s.dueShort(d)
      ], [
        'Today',
        'Today',
        'Tomorrow',
        'In 5 days'
      ]);
      expect(s.nextReview(1), 'Next review tomorrow');
      expect(s.reviewDone(0), 'Try again tomorrow');
      expect(s.timesReviewed(0), 'Kept for review');
      expect([
        for (final l in [1, 2, 3]) s.levelName(l)
      ], [
        'Basic',
        'General',
        'Advanced'
      ]);
      expect(s.goalProgress(3, 10), contains('3'));
      expect(s.goalProgress(10, 10), startsWith('Done'));
    });

    testWidgets('are in the chosen language and keep their values',
        (tester) async {
      for (final thai in [true, false]) {
        final s = await strings(tester, thai ? 'th' : 'en');
        expect(s.th, thai);
        for (final (text, values) in <(String, List<String>)>[
          (s.appName, []),
          (s.noResultsHint('q1'), ['q1']),
          (s.didYouMean('q1'), ['q1']),
          (s.formOf('q1', 'q2'), ['q1', 'q2']),
          (s.wordsFading(7), ['7']),
          (s.reviewTime(10), ['2']),
          (s.nextReview(7), ['7']),
          (s.reviewDone(7), ['7']),
          (s.reviewMore(7), ['7']),
          (s.timesReviewed(7), ['7']),
          (s.starsOf('q1'), ['q1']),
          (s.addedToSaved('q1'), ['q1']),
          (s.removedFromSaved('q1'), ['q1']),
          (s.deleted('q1'), ['q1']),
          (s.itemCount(7), ['7']),
          (s.quizProgress(7, 10), ['7', '10']),
          (s.quizScore(7, 10), ['7', '10']),
          (s.goalTitle(10), ['10']),
          (s.levelHint(1), ['happy']),
          (s.levelHint(2), ['borrow']),
          (s.levelHint(3), ['arduous']),
          (s.starRound(2, 5), ['2/5']),
          (s.starFind(3), ['3']),
          (s.starRight('q1'), ['q1']),
          (s.starRightHint('q1', 'q2', 2), ['q1', 'q2', '2']),
          (s.starOpposite('q1', 'q2'), ['q1', 'q2']),
          (s.starUnrelated('q1', 'q2'), ['q1', 'q2']),
          (s.starComplete('q1'), ['q1']),
          (s.starCompleteHint('q1', 'q2'), ['q1', 'q2']),
          (s.means('q1', 'q2'), ['q1', 'q2']),
          (s.isThe('q1', 'q2'), ['q1', 'q2']),
          (s.youTyped('q1'), ['q1']),
          (s.levelLabel(7), ['7']),
          (s.levelUp(7), ['7']),
          (s.xpToNext(7), ['7']),
          (s.streakDays(7), ['7']),
          (s.bestLabel(7), ['7']),
        ]) {
          for (final v in values) {
            expect(text, contains(v));
          }
          expect(isThaiText(text), thai, reason: text);
        }
        expect(s.xpEarned(7), '+7 XP');
      }
    });
  });
}
