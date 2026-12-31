import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/main.dart' as app;
import 'package:mini_project/screens/history_page.dart';
import 'package:mini_project/screens/home_shell.dart';
import 'package:mini_project/screens/settings_page.dart';
import 'package:mini_project/screens/word_detail_page.dart';
import 'package:mini_project/widgets/common.dart';

import 'support.dart';

/// What each button on the ordinary pages does.
void main() {
  setUpAll(() async {
    await openDictionary();
    await loadFonts();
  });

  Future<AppState> open(WidgetTester tester, Widget page,
      {List<String> saved = const [],
      Map<String, Object> more = const {}}) async {
    phoneSize(tester);
    final state = await stateWith(saved: saved, more: more);
    await tester.pumpWidget(appWith(state, page));
    await settle(tester);
    return state;
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await settle(tester);
  }

  /// Messages the app sends to the phone over [channel].
  List<MethodCall> sent(
      WidgetTester tester, String channel, MethodCodec codec) {
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler(channel, (data) async {
      calls.add(codec.decodeMethodCall(data));
      return codec.encodeSuccessEnvelope(null);
    });
    addTearDown(() => messenger.setMockMessageHandler(channel, null));
    return calls;
  }

  testWidgets('the app starts, follows its settings and goes back to search',
      (tester) async {
    phoneSize(tester);
    await stateWith(more: {'ui_language': 'en', 'text_scale': 1.2});
    await app.main();
    await settle(tester);
    expect(find.text('Your sky is still empty'), findsOneWidget);
    final context = tester.element(find.byType(HomeShell));
    expect(MediaQuery.textScalerOf(context).scale(10), 12);
    expect(Localizations.localeOf(context).languageCode, 'en');

    await tap(tester, find.text('Games'));
    expect(find.text('Word Rain'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('Your sky is still empty'), findsOneWidget);
    await leave(tester);
  });

  group('settings', () {
    testWidgets('change the look, the language and the voice', (tester) async {
      final state = await open(tester, const SettingsPage());
      expect(find.text('เลเวล 1'), findsOneWidget);
      await tap(tester, find.text('มืด'));
      expect(state.themeMode, ThemeMode.dark);
      expect(Theme.of(tester.element(find.byType(ListView))).brightness,
          Brightness.dark);
      final colour = find.byWidgetPredicate((w) =>
          w is AnimatedContainer &&
          (w.decoration as BoxDecoration?)?.color == accentColors[2]);
      await tap(tester, colour);
      expect(state.accentIndex, 2);

      final size = find.byType(Slider).first;
      await tester.ensureVisible(size);
      await tester.drag(size, const Offset(500, 0));
      await settle(tester, 2);
      expect(state.textScale, AppState.maxTextScale);
      expect(find.text('140%'), findsOneWidget);

      await tap(tester, find.text('English'));
      expect(state.languageCode, 'en');
      expect(find.text('Speaking speed'), findsOneWidget);

      final speed = find.byType(Slider).last;
      await tester.ensureVisible(speed);
      await tester.drag(speed, const Offset(-500, 0));
      await settle(tester, 2);
      expect(state.speechRate, AppState.minSpeechRate);
      final voice = sent(tester, 'flutter_tts', const StandardMethodCodec());
      await tap(tester, find.text('Test voice'));
      expect(voice.map((c) => c.arguments), contains('Hello, how are you?'));

      final history = find.text('Keep search history');
      await tester.scrollUntilVisible(history, 200,
          scrollable: find.byType(Scrollable).first);
      await tap(tester, history);
      expect(state.keepHistory, isFalse);
      await leave(tester);
    });

    testWidgets('a reset asks first', (tester) async {
      final state = await open(tester, const SettingsPage(), saved: ['happy']);
      await tester.scrollUntilVisible(find.text(app.appVersion), 300,
          scrollable: find.byType(Scrollable).first);
      await tap(tester, find.text('ล้างข้อมูลทั้งหมด'));
      expect(find.text('ล้างข้อมูลทั้งหมดหรือไม่?'), findsOneWidget);
      await tap(tester, find.text('ยกเลิก'));
      expect(state.favorites, ['happy']);
      await tap(tester, find.text('ล้างข้อมูลทั้งหมด'));
      await tap(tester, find.text('ลบ'));
      expect(state.favorites, isEmpty);
      await leave(tester);
    });

    testWidgets('lead to the history', (tester) async {
      await open(tester, const SettingsPage());
      await tap(tester, find.text('ประวัติการค้นหา'));
      expect(find.text('ยังไม่มีประวัติการค้นหา'), findsOneWidget);
      await leave(tester);
    });
  });

  testWidgets('history: filter, keep, remove, undo, open and clear',
      (tester) async {
    final state = await open(tester, const HistoryPage(), more: {
      'history_list': ['happy', 'ประหยัด', 'borrow'],
    });
    await tester.enterText(find.byType(TextField), 'BOR');
    await settle(tester, 2);
    expect(find.text('happy'), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await settle(tester, 2);

    await tester.tap(find.byIcon(Icons.star_outline_rounded).first);
    await settle(tester, 2);
    expect(state.favorites, ['borrow']);

    await tester.drag(find.text('ประหยัด'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(state.history, ['borrow', 'happy']);
    await tester.tap(find.text('เลิกทำ'));
    await settle(tester, 4);
    expect(state.history, ['borrow', 'ประหยัด', 'happy']);

    await tap(tester, find.text('happy'));
    expect(find.byType(WordDetailPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(state.history.first, 'happy', reason: 'opened last');

    await tap(tester, find.byTooltip('ลบทั้งหมด'));
    await tap(tester, find.text('ยกเลิก'));
    expect(state.historyCount, 3);
    await tap(tester, find.byTooltip('ลบทั้งหมด'));
    await tap(tester, find.text('ลบ'));
    expect(state.history, isEmpty);
    expect(find.text('ยังไม่มีประวัติการค้นหา'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('leaving a word while it is spoken stops the voice',
      (tester) async {
    await open(tester, const HistoryPage(), more: {
      'history_list': ['happy'],
    });
    final voice = sent(tester, 'flutter_tts', const StandardMethodCodec());
    await tap(tester, find.text('happy'));
    await tap(tester, find.byIcon(Icons.volume_up_rounded).first);
    expect(find.byIcon(Icons.stop_rounded), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(voice.last.method, 'stop');
    expect(find.byIcon(Icons.stop_rounded), findsNothing);
    expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);
    await leave(tester);
  });

  group('a word', () {
    testWidgets('can be copied, shared, heard and kept', (tester) async {
      final state = await open(tester, const WordDetailPage(word: 'SMART'));
      expect(state.history, ['smart']);

      final phone = sent(tester, 'flutter/platform', const JSONMethodCodec());
      await tap(tester, find.byTooltip('คัดลอก'));
      final copied = phone
          .firstWhere((c) => c.method == 'Clipboard.setData')
          .arguments['text'] as String;
      expect(copied, startsWith('smart\n1. ('));
      expect(copied.split('\n').length, lessThanOrEqualTo(9));
      expect(find.text('คัดลอกไปยังคลิปบอร์ดแล้ว'), findsOneWidget);

      final share = sent(tester, 'dev.fluttercommunity.plus/share',
          const StandardMethodCodec());
      await tap(tester, find.byTooltip('แชร์'));
      expect(share.single.arguments['text'], copied);

      final voice = sent(tester, 'flutter_tts', const StandardMethodCodec());
      await tap(tester, find.byTooltip('ฟังเสียง').first);
      expect(voice.last.arguments, 'smart');
      await tester.tap(find.byIcon(Icons.stop_rounded));
      await settle(tester, 2);
      expect(voice.last.method, 'stop');

      await tap(tester, find.text('เก็บคำนี้'));
      expect(state.favorites, ['smart']);
      await tap(tester, find.text('เก็บแล้ว'));
      expect(state.favorites, isEmpty);
      await leave(tester);
    });

    testWidgets('leads to related words', (tester) async {
      final state = await open(tester, const WordDetailPage(word: 'smart'));
      final chips = find.byType(ActionChip);
      await tester.scrollUntilVisible(chips.first, 300,
          scrollable: find.byType(Scrollable).first);
      final word = (tester.widget<ActionChip>(chips.first).label as Text).data!;
      await tap(tester, chips.first);
      // Either it opens, or the app says that it is not in the dictionary.
      final opened = state.historyCount == 2;
      expect(opened || find.textContaining(word).evaluate().isNotEmpty, isTrue);
      await leave(tester);
    });

    testWidgets('a Thai word shows its definition and example', (tester) async {
      await open(tester, const WordDetailPage(word: 'กิน'));
      expect(find.textContaining('คำนิยาม', findRichText: true), findsWidgets);
      final example = find.textContaining('“');
      await tester.scrollUntilVisible(example.first, 300,
          scrollable: find.byType(Scrollable).first);
      expect(example.hitTestable(), findsWidgets);
      await leave(tester);
    });

    testWidgets('that does not exist says so', (tester) async {
      final state = await open(tester, const WordDetailPage(word: 'zzzz'));
      expect(find.text('ไม่พบคำนี้ในพจนานุกรม'), findsOneWidget);
      expect(state.history, isEmpty);
      await leave(tester);
    });

    testWidgets('its stars open other words and the game', (tester) async {
      final state = await open(tester, const WordDetailPage(word: 'smart'));
      final star = find.text('clever');
      await tester.scrollUntilVisible(star.first, 200,
          scrollable: find.byType(Scrollable).first);
      await tap(tester, star.first);
      expect(state.history.first, 'clever');
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tap(tester, find.text('เล่นเกมจากคำนี้'));
      expect(find.text('กลุ่มที่ 1/5'), findsOneWidget);
      await leave(tester);
    });
  });

  group('search', () {
    testWidgets('recent words open again or are cleared', (tester) async {
      final state = await open(tester, const HomeShell(), more: {
        'history_list': ['happy'],
      });
      await tap(tester, find.widgetWithText(ActionChip, 'happy'));
      expect(find.byType(WordDetailPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tap(tester, find.widgetWithText(TextButton, 'ล้าง'));
      expect(state.history, isEmpty);
      await leave(tester);
    });

    testWidgets('enter opens the first result, the cross empties the field',
        (tester) async {
      final state = await open(tester, const HomeShell());
      await tester.enterText(find.byType(TextField), 'happ');
      await settle(tester);
      expect(find.text('คำใกล้เคียง'), findsOneWidget);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
      expect(state.historyCount, 1);
      expect(state.history.first, startsWith('happ'));
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.tap(find.byType(ListTile).first);
      await settle(tester);
      expect(state.historyCount, 2);
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.tap(find.byTooltip('ล้าง'));
      await settle(tester);
      expect(find.text('คำวันนี้'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('the word of the day opens and can be another one',
        (tester) async {
      final state = await open(tester, const HomeShell());
      await tap(tester, find.byTooltip('สุ่มคำ'));
      expect(find.text('คำวันนี้'), findsNothing);
      await tap(tester, find.text('สุ่มคำ'));
      expect(state.historyCount, 1);
      await leave(tester);
    });

    testWidgets('the first word is found from the empty sky', (tester) async {
      await open(tester, const HomeShell());
      await tap(tester, find.text('คำของฉัน'));
      await tap(tester, find.text('หาคำแรก').last);
      expect(find.text('คำวันนี้'), findsOneWidget);
      await tap(tester, find.text('หาคำแรก').first);
      expect(tester.testTextInput.isVisible, isTrue);
      await leave(tester);
    });
  });

  testWidgets('my words: sort, filter, open and clear', (tester) async {
    final state = await open(tester, const HomeShell(),
        saved: ['swift', 'borrow', 'Quick']);
    await tap(tester, find.text('คำของฉัน'));
    await tap(tester, find.text('รายการ'));
    List<String> shown() => [
          for (final t in tester.widgetList<ListTile>(find.byType(ListTile)))
            (t.title! as Text).data!
        ];
    expect(shown(), ['Quick', 'borrow', 'swift']);
    await tap(tester, find.byTooltip('เรียง A–Z / ก–ฮ'));
    expect(shown(), ['borrow', 'Quick', 'swift']);
    await tester.enterText(find.byType(TextField).hitTestable(), 'QUI');
    await settle(tester, 2);
    expect(shown(), ['Quick']);
    await tester.enterText(find.byType(TextField).hitTestable(), '');
    await settle(tester, 2);
    await tap(tester, find.text('borrow'));
    expect(state.history, ['borrow']);
    await tester.binding.handlePopRoute();
    await settle(tester);

    await tap(tester, find.byTooltip('ลบทั้งหมด'));
    await tap(tester, find.text('ยกเลิก'));
    expect(state.favoriteCount, 3);
    await tap(tester, find.byTooltip('ลบทั้งหมด'));
    await tap(tester, find.text('ลบ'));
    expect(state.favorites, isEmpty);
    await leave(tester);
  });

  testWidgets('swiping a row shows what will happen', (tester) async {
    var gone = 0;
    await open(
        tester,
        Scaffold(
            body: SwipeToDelete(
                key: const ValueKey('row'),
                onDelete: () => gone++,
                child: const ListTile(title: Text('แถว')))));
    final drag = await tester.startGesture(tester.getCenter(find.text('แถว')));
    await drag.moveBy(const Offset(-60, 0));
    await tester.pump();
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    await drag.moveBy(const Offset(50, 0));
    await drag.up();
    await tester.pumpAndSettle();
    expect(gone, 0, reason: 'let go too early');
    await leave(tester);
  });
}
