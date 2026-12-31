import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/core/outside.dart';
import 'package:mini_project/core/review.dart';
import 'package:mini_project/core/word_widget.dart';
import 'package:mini_project/data/word_lists.dart';
import 'package:mini_project/screens/home_shell.dart';
import 'package:mini_project/screens/look_up_page.dart';
import 'package:mini_project/screens/review_page.dart';
import 'package:mini_project/screens/settings_page.dart';
import 'package:mini_project/screens/word_detail_page.dart';

import 'support.dart';

const _outside = MethodChannel('dictionary/outside');
const _widget = MethodChannel('dictionary/widget');

void main() {
  /// What Android answers and what it was asked.
  Map<String, Object?>? visit;
  Object? offered;
  final asked = <String>[];
  final shown = <Map<String, dynamic>>[];

  setUpAll(() async {
    await openDictionary();
    await loadFonts();
  });
  setUp(() {
    visit = null;
    offered = true;
    asked.clear();
    shown.clear();
    AppState.clock = () => DateTime(2027, 1, 30, 22);
    final phone =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    phone.setMockMethodCallHandler(_outside, (call) async {
      asked.add(call.method);
      if (call.method != 'take') return null;
      final last = visit;
      visit = null;
      return last;
    });
    phone.setMockMethodCallHandler(_widget, (call) async {
      asked.add(call.method);
      if (call.method == 'show') {
        shown.add(jsonDecode(call.arguments as String) as Map<String, dynamic>);
        return null;
      }
      return offered is Exception ? throw offered! : offered;
    });
  });
  tearDown(() => AppState.clock = DateTime.now);

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  /// Someone selects [text] in another app, which brings this one up.
  Future<void> send(WidgetTester tester, String text,
      {bool leave = true}) async {
    visit = {'text': text, 'leave': leave};
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        _outside.name,
        const StandardMethodCodec()
            .encodeMethodCall(const MethodCall('arrived')),
        (_) {});
    await settle(tester);
  }

  final android = TargetPlatformVariant.only(TargetPlatform.android);

  group('a text', () {
    Future<String?> wordFor(String text) async => switch (await pageFor(text)) {
          WordDetailPage(:final word) => word,
          _ => null,
        };

    test('of one word or phrase opens its own page', () async {
      expect(await wordFor('happy'), 'happy');
      expect(await wordFor(' “Hesitated,” '), 'hesitate');
      expect(await wordFor('GIVE\n up!'), 'give up');
      expect(await wordFor('teacher’s'), 'teacher');
      expect(await wordFor('ความสุข'), 'ความสุข');
      expect(await wordFor('happy https://example.com/happy'), 'happy');
    });

    test('of anything else is shown as it is', () async {
      for (final text in [
        'He was happy.',
        'zzqx',
        '😀',
        '',
        "'; DROP TABLE eng2th; --",
        'x' * 5000,
      ]) {
        final page = await pageFor(text);
        expect((page as LookUpPage).text, text);
      }
    });

    test('falls into words, in Thai as well', () {
      List<String> split(String text) =>
          [for (final w in wordsIn(text)) w.textInside(text)];
      expect(
          split('It’s well-known, 3 times!'), ['It’s', 'well-known', 'times']);
      expect(split('เรากิน rice ทุกวัน'), ['เรา', 'กิน', 'rice', 'ทุก', 'วัน']);
      expect(split('a café in Köln'), ['a', 'café', 'in', 'Köln']);
      expect(split('😀 123'), isEmpty);
    });
  });

  group('the page', () {
    /// Taps [word] in the text on screen.
    Future<void> tapWord(WidgetTester tester, String text, String word) async {
      final paragraph = tester.renderObject<RenderParagraph>(
          find.byWidgetPredicate(
              (w) => w is RichText && w.text.toPlainText() == text));
      final at = text.indexOf(word);
      final box = paragraph
          .getBoxesForSelection(
              TextSelection(baseOffset: at, extentOffset: at + word.length))
          .first;
      await tester.tapAt(paragraph.localToGlobal(box.toRect().center));
      await settle(tester);
    }

    testWidgets('tells what each word means and keeps it', (tester) async {
      phoneSize(tester);
      const text = 'He doesn’t borrow books, zzqx.';
      final app = await stateWith();
      await tester.pumpWidget(appWith(app, const LookUpPage(text)));
      await settle(tester);
      expect(find.text('แตะคำในข้อความเพื่อดูความหมาย'), findsOneWidget);
      expect(find.text('คำน่ารู้ 2 คำ'), findsOneWidget,
          reason: 'borrow and book, but not everyday words');

      await tapWord(tester, text, 'borrow');
      expect(find.text('borrow'), findsNWidgets(2));
      await tester.tap(find.byTooltip('เก็บคำนี้').first);
      await tester.pump();
      expect(app.isFavorite('borrow'), isTrue);

      await tapWord(tester, text, 'zzqx');
      expect(find.text('ไม่มีคำว่า zzqx ในพจนานุกรม'), findsOneWidget);

      await tester.tap(find.text('book'));
      await settle(tester);
      expect(find.byType(WordDetailPage), findsOneWidget);
      await leave(tester);
    });

    testWidgets('offers words spelled like one it does not know',
        (tester) async {
      phoneSize(tester);
      await tester.pumpWidget(
          appWith(await stateWith(), const LookUpPage('hesitatte')));
      await settle(tester);
      expect(find.text('คำใกล้เคียง'), findsOneWidget);
      expect(find.text('hesitate'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('fits a small phone, however long the text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 2;
      for (final size in const [Size(640, 1136), Size(1136, 640)]) {
        tester.view.physicalSize = size;
        for (final (text, note) in [
          ('😀 ' * 9, find.text('ไม่มีคำให้แปล')),
          (
            'A generous habit. สวัสดี ' * 300,
            find.text('ข้อความยาวเกินไป เลยแสดงแค่ 4000 ตัวอักษรแรก',
                skipOffstage: false)
          ),
        ]) {
          await tester.pumpWidget(appWith(await stateWith(), LookUpPage(text)));
          await settle(tester);
          expect(tester.takeException(), isNull);
          expect(note, findsOneWidget);
          await leave(tester);
        }
      }
    });
  });

  group('coming from another app', () {
    testWidgets('opens the word, and leads back there', (tester) async {
      phoneSize(tester);
      visit = {'text': 'hesitated', 'leave': true};
      await tester.pumpWidget(appWith(await stateWith(), const HomeShell()));
      await settle(tester);
      expect(find.byType(WordDetailPage), findsOneWidget);
      expect(asked, isNot(contains('leave')));
      await tester.pageBack();
      await settle(tester);
      expect(find.byType(WordDetailPage), findsNothing);
      expect(asked.last, 'leave');
      await leave(tester);
    }, variant: android);

    testWidgets('shows only the newest text', (tester) async {
      phoneSize(tester);
      await tester.pumpWidget(appWith(await stateWith(), const HomeShell()));
      await settle(tester);
      expect(find.byType(LookUpPage), findsNothing);
      await send(tester, 'The first text.');
      await tester.tap(find.text('text').last); // its page, on top
      await settle(tester);
      await send(tester, 'And the second one.');
      expect(find.byType(LookUpPage, skipOffstage: false), findsOneWidget);
      expect(find.byType(WordDetailPage, skipOffstage: false), findsNothing);
      expect(asked, isNot(contains('leave')));
      await tester.pageBack();
      await settle(tester);
      expect(asked.where((a) => a == 'leave'), hasLength(1));
      await leave(tester);
    }, variant: android);

    testWidgets('with text of this app stays here', (tester) async {
      phoneSize(tester);
      await tester.pumpWidget(appWith(await stateWith(), const HomeShell()));
      await settle(tester);
      await send(tester, 'happy', leave: false);
      await tester.pageBack();
      await settle(tester);
      expect(asked, isNot(contains('leave')));
      await leave(tester);
    }, variant: android);

    testWidgets('from the due words of the widget starts the review',
        (tester) async {
      phoneSize(tester);
      await tester.pumpWidget(
          appWith(await stateWith(saved: ['happy']), const HomeShell()));
      await settle(tester);
      await send(tester, '');
      expect(find.byType(ReviewPage), findsOneWidget);
      await send(tester, '');
      expect(find.byType(ReviewPage, skipOffstage: false), findsOneWidget);
      await leave(tester);
    }, variant: android);

    testWidgets('does not exist on an iPhone', (tester) async {
      phoneSize(tester);
      visit = {'text': 'happy', 'leave': true};
      await tester.pumpWidget(appWith(await stateWith(), const HomeShell()));
      await settle(tester);
      expect(find.byType(WordDetailPage), findsNothing);
      expect(asked, isEmpty);
      await leave(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('survives an answer that makes no sense', (tester) async {
      phoneSize(tester);
      await tester.pumpWidget(appWith(await stateWith(), const HomeShell()));
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              _outside, (_) async => throw PlatformException(code: 'no'));
      expect(await Outside.instance.take(), isNull);
      await Outside.instance.leave();
      await leave(tester);
    }, variant: android);
  });

  group('the widget', () {
    test('gets the words of the coming days and what is due by then', () async {
      final day = dayNumber(AppState.clock());
      List<num> card(int due) =>
          ReviewCard(due: day + due, stability: 3, difficulty: 5, last: day - 1)
              .toJson();
      final app = await stateWith(saved: [
        'happy',
        'borrow',
        'arduous'
      ], more: {
        'review_cards': jsonEncode(
            {'happy': card(-2), 'borrow': card(2), 'arduous': card(400)}),
      });
      final lists = await WordLists.load();
      final content = WordWidget.content(app, lists);
      expect(content['title'], 'คำวันนี้');
      expect(content['from'], day);
      final days = content['days']! as List;
      expect(days, hasLength(WordWidget.days));
      expect([for (final d in days.take(4)) (d as List)[2]],
          ['รอทบทวน 1 คำ', 'รอทบทวน 1 คำ', 'รอทบทวน 2 คำ', 'รอทบทวน 2 คำ']);
      // The same words as in the app, into the next month.
      for (final (i, date) in [
        DateTime(2027, 1, 30),
        DateTime(2027, 1, 31),
        DateTime(2027, 2)
      ].indexed) {
        final word = lists.wordOfDay(date);
        expect((days[i] as List).take(2), [word.word, word.meaning]);
      }

      app.languageCode = 'en';
      final english = WordWidget.content(app, lists);
      expect(english['title'], 'Word of the day');
      expect(((english['days']! as List)[0] as List)[2], '1 word to review');
    });

    testWidgets('is told again when the app is left or changes its language',
        (tester) async {
      final app = await stateWith();
      await tester.runAsync(() => WordWidget.instance.start(app));
      expect(shown, hasLength(1));
      expect(((shown[0]['days'] as List)[0] as List)[2], '');
      app.toggleFavorite('happy');
      app.languageCode = 'en';
      await tester
          .runAsync(() => Future.delayed(const Duration(milliseconds: 20)));
      expect(shown, hasLength(2));
      expect(shown[1]['title'], 'Word of the day');
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester
          .runAsync(() => Future.delayed(const Duration(milliseconds: 20)));
      expect(shown, hasLength(3));
    }, variant: android);

    testWidgets('can be added from the settings', (tester) async {
      phoneSize(tester);
      await tester.pumpWidget(appWith(await stateWith(), const SettingsPage()));
      await settle(tester);
      Future<void> add() async {
        await tester.tap(find.text('วิดเจ็ตคำวันนี้'));
        await settle(tester);
      }

      await tester.scrollUntilVisible(find.text('วิดเจ็ตคำวันนี้'), 100);
      await add();
      expect(asked.last, 'add');
      expect(find.byType(SnackBar), findsNothing);
      for (offered in [false, PlatformException(code: 'no')]) {
        await add();
        expect(find.textContaining('แตะค้างที่หน้าจอหลัก'), findsOneWidget);
        await tester.pump(const Duration(seconds: 4));
        await settle(tester);
      }
      await leave(tester);
    }, variant: android);

    testWidgets('is not offered on an iPhone', (tester) async {
      phoneSize(tester);
      await tester.pumpWidget(appWith(await stateWith(), const SettingsPage()));
      await settle(tester);
      expect(find.text('วิดเจ็ตคำวันนี้'), findsNothing);
      await tester
          .runAsync(() async => WordWidget.instance.start(await stateWith()));
      expect(asked, isEmpty);
      await leave(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });
}
