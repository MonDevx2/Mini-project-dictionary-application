import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/core/reminders.dart';
import 'package:mini_project/core/review.dart';
import 'package:mini_project/games/games_hub_page.dart';
import 'package:mini_project/games/spell_game.dart';
import 'package:mini_project/screens/home_shell.dart';
import 'package:mini_project/screens/review_page.dart';
import 'package:mini_project/screens/settings_page.dart';

import 'support.dart';

const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

void main() {
  setUpAll(() async {
    await openDictionary();
    await loadFonts();
  });

  /// What was asked of the phone, which allows notifications or not.
  late List<MethodCall> calls;
  late bool allowed;
  late bool opened; // the app, by tapping a reminder
  late bool broken;

  setUp(() {
    AppState.clock = () => DateTime(2096, 12, 31, 9);
    calls = [];
    allowed = true;
    opened = broken = false;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      if (broken) throw PlatformException(code: 'broken');
      return switch (call.method) {
        'initialize' => true,
        'requestNotificationsPermission' || 'requestPermissions' => allowed,
        'getNotificationAppLaunchDetails' => {
            'notificationLaunchedApp': opened
          },
        _ => null,
      };
    });
  });
  tearDown(() {
    AppState.clock = DateTime.now;
    Reminders.instance.tapped.value = false;
  });

  List<Map<Object?, Object?>> planned() => [
        for (final c in calls)
          if (c.method == 'zonedSchedule') c.arguments as Map<Object?, Object?>
      ];

  /// The reminder is tapped while the app runs.
  Future<void> tapReminder(WidgetTester tester) =>
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          _channel.name,
          _channel.codec.encodeMethodCall(const MethodCall(
              'didReceiveNotificationResponse',
              {'notificationId': 0, 'notificationResponseType': 0})),
          (_) {});

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  group('the plan', () {
    final today = dayNumber(DateTime(2096, 12, 31));

    Future<AppState> withDue(List<int> inDays,
            {Map<String, Object> more = const {}}) =>
        stateWith(saved: [
          for (var i = 0; i < inDays.length; i++) 'w$i'
        ], more: {
          'remind': true,
          'review_cards': '{${[
            for (final (i, d) in inDays.indexed) '"w$i":[1,${today + d},1]'
          ].join(',')}}',
          ...more,
        });

    test('counts what is due on each day', () async {
      final app = await withDue([-3, 0, 2, 2, 5, 40]);
      expect(app.reminders.length, AppState.reminderDays);
      expect(app.reminders.first, (at: DateTime(2096, 12, 31, 19), words: 2));
      expect(app.reminders[1], (at: DateTime(2097, 1, 1, 19), words: 2));
      expect(app.reminders[2], (at: DateTime(2097, 1, 2, 19), words: 4));
      expect(app.reminders.last, (at: DateTime(2097, 1, 13, 19), words: 5));
    });

    test('leaves out days without words and times that have passed', () async {
      final app = await withDue([3], more: {'remind_at': 8 * 60 + 30});
      expect(app.reminders.first, (at: DateTime(2097, 1, 3, 8, 30), words: 1));
      app.rateReview('w0', Recall.remembered);
      app.toggleFavorite('w0');
      expect(app.reminders, isEmpty);

      final late = await withDue([0], more: {'remind_at': 9 * 60});
      expect(late.reminders.first.at, DateTime(2097, 1, 1, 9),
          reason: 'it is nine already');
    });

    test('is empty until reminders are turned on', () async {
      final app = await withDue([0], more: {'remind': 'x', 'remind_at': 99999});
      expect(app.remind, isFalse);
      expect(app.remindChosen, isFalse);
      expect(app.remindAt, 24 * 60 - 1);
      expect(app.reminders, isEmpty);
      app
        ..remind = true
        ..remindAt = 600;
      final again = await AppState.load();
      expect(again.remind, isTrue);
      expect(again.reminders.first.at, DateTime(2096, 12, 31, 10));
      await again.resetAll();
      expect(again.remindChosen, isFalse);
      expect(again.remindAt, 19 * 60);
    });
  });

  group('the phone', () {
    test('gets all reminders, and new ones when something changes', () async {
      final app =
          await stateWith(saved: ['happy', 'borrow'], more: {'remind': true});
      await Reminders.instance.start(app);
      expect(calls.first.method, 'initialize');
      expect(calls.map((c) => c.method), contains('cancelAll'));
      expect(planned(), hasLength(AppState.reminderDays));
      final first = planned().first;
      expect(first['title'], 'ได้เวลาทบทวน 2 คำ');
      expect(first['body'], contains('1 นาที'));
      expect(first['timeZoneName'], 'Etc/UTC');
      expect(
          DateTime.parse('${first['scheduledDateTime']}Z')
              .isAtSameMomentAs(DateTime(2096, 12, 31, 19)),
          isTrue);
      expect(planned().map((p) => p['id']).toSet(),
          hasLength(AppState.reminderDays));

      for (final (change, days) in <(void Function(), int)>[
        (() => app.remindAt = 8 * 60, AppState.reminderDays - 1),
        (() => app.languageCode = 'en', AppState.reminderDays - 1),
        (() => app.remind = false, 0),
      ]) {
        calls.clear();
        change();
        await pumpEventQueue();
        expect(calls.first.method, 'cancelAll');
        expect(planned(), hasLength(days));
        if (app.languageCode == 'en' && days > 0) {
          expect(planned().first['title'], '2 words are fading');
        }
      }

      calls.clear();
      app.addHistory('happy');
      await pumpEventQueue();
      expect(calls, isEmpty, reason: 'other changes wait until the app closes');
    });

    testWidgets('gets the words as they are when the app is left',
        (tester) async {
      final app = await stateWith(saved: ['happy'], more: {'remind': true});
      await Reminders.instance.start(app);
      app.missed('borrow');
      await tester.pumpWidget(appWith(app, const ReviewPage()));
      await settle(tester);
      calls.clear();
      await leave(tester);
      expect(planned()[1]['title'], 'ได้เวลาทบทวน 2 คำ',
          reason: 'after a review too');
      calls.clear();
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      expect(planned()[0]['title'], 'ได้เวลาทบทวน 1 คำ');
      expect(planned()[1]['title'], 'ได้เวลาทบทวน 2 คำ');
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
    });

    test('may refuse everything', () async {
      broken = true;
      final app = await stateWith(saved: ['happy'], more: {'remind': true});
      await Reminders.instance.start(app);
      expect(await Reminders.instance.allow(), isFalse);
      await Reminders.instance.openSettings();
      expect(Reminders.instance.tapped.value, isFalse);
    });

    test('may be an iPhone', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      IOSFlutterLocalNotificationsPlugin.registerWith();
      try {
        expect(await Reminders.instance.allow(), isTrue);
        allowed = false;
        expect(await Reminders.instance.allow(), isFalse);
        final app = await stateWith(saved: ['happy'], more: {'remind': true});
        calls.clear();
        await Reminders.instance.start(app);
        final asked = calls.first.arguments as Map;
        expect(asked['requestAlertPermission'], isFalse,
            reason: 'not before the user turns it on');
        expect(planned(), hasLength(AppState.reminderDays));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });

  group('a tapped reminder', () {
    testWidgets('opens the review, once', (tester) async {
      phoneSize(tester);
      final app = await stateWith(saved: ['happy'], more: {'remind': true});
      await Reminders.instance.start(app);
      await tester.pumpWidget(appWith(app, const HomeShell()));
      await settle(tester);
      expect(find.byType(ReviewPage), findsNothing);
      await tapReminder(tester);
      await settle(tester);
      expect(find.byType(ReviewPage), findsOneWidget);
      await tapReminder(tester);
      await settle(tester);
      expect(find.byType(ReviewPage, skipOffstage: false), findsOneWidget);

      await tester.tap(find.text('เฉลย'));
      await settle(tester, 3);
      await tester.tap(find.text('จำได้'));
      await settle(tester, 3);
      await tester.tap(find.text('ไปเล่นเกมต่อ'));
      await settle(tester);
      expect(find.byType(GamesHubPage).hitTestable(), findsOneWidget);
      await leave(tester);
    });

    testWidgets('stops the clock of a game', (tester) async {
      phoneSize(tester);
      final app = await stateWith(saved: ['happy'], more: {'remind': true});
      await Reminders.instance.start(app);
      await tester.pumpWidget(appWith(app, const HomeShell()));
      await settle(tester, 3);
      final shell = tester.element(find.byType(HomeShell));
      Navigator.push(
          shell, MaterialPageRoute<void>(builder: (_) => const SpellGame()));
      Finder clock() => find.byWidgetPredicate(
          (w) => w is Text && RegExp(r'^\d\d$').hasMatch(w.data ?? ''),
          skipOffstage: false);
      for (var i = 0; i < 20 && find.text('57').evaluate().isEmpty; i++) {
        await settle(tester, 2);
      }
      expect(clock(), findsOneWidget);
      await tapReminder(tester);
      await settle(tester);
      expect(find.byType(ReviewPage), findsOneWidget);
      final time = tester.widget<Text>(clock()).data;
      await tester.pump(const Duration(seconds: 5));
      expect(tester.widget<Text>(clock()).data, time);
      await leave(tester);
    });

    testWidgets('opens the app at the review', (tester) async {
      phoneSize(tester);
      opened = true;
      final app = await stateWith(saved: ['happy'], more: {'remind': true});
      await Reminders.instance.start(app);
      await tester.pumpWidget(appWith(app, const HomeShell()));
      await settle(tester);
      expect(find.byType(ReviewPage), findsOneWidget);
      await leave(tester);
      expect(ReviewPage.isOpen, isFalse);
    });
  });

  group('the user', () {
    testWidgets('turns reminders on, picks a time and turns them off',
        (tester) async {
      phoneSize(tester);
      final app = await stateWith(saved: ['happy']);
      await Reminders.instance.start(app);
      await tester.pumpWidget(appWith(app, const SettingsPage()));
      await settle(tester, 3);
      expect(find.text('เวลาเตือน'), findsNothing);
      await tester.tap(find.text('เตือนให้ทบทวน'));
      await settle(tester, 4);
      expect(app.remind, isTrue);
      expect(find.textContaining('จะเตือนประมาณ'), findsOneWidget);
      expect(planned(), hasLength(AppState.reminderDays));

      await tester.tap(find.text('เวลาเตือน'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '8');
      await tester.enterText(find.byType(TextField).last, '05');
      await tester.tap(find.text('ตกลง'));
      await tester.pumpAndSettle();
      expect(app.remindAt % 60, 5);
      expect(app.remindAt ~/ 60 % 12, 8);

      await tester.tap(find.text('เตือนให้ทบทวน'));
      await settle(tester, 4);
      expect(app.remind, isFalse);
      expect(find.text('เวลาเตือน'), findsNothing);
      await leave(tester);
    });

    testWidgets('is shown the way when the phone blocks them', (tester) async {
      phoneSize(tester);
      allowed = false;
      final app = await stateWith(saved: ['happy']);
      await tester.pumpWidget(appWith(app, const SettingsPage()));
      await settle(tester, 3);
      await tester.tap(find.text('เตือนให้ทบทวน'));
      await settle(tester, 6);
      expect(app.remind, isFalse);
      await tester.tap(find.text('ตั้งค่า'));
      await settle(tester, 2);
      expect(calls.last.method, 'openAppNotificationSettings');
      await leave(tester);
    });

    testWidgets('is asked after a review until they have chosen',
        (tester) async {
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final app = await stateWith(saved: ['happy']);
      await tester.pumpWidget(appWith(app, const ReviewPage()));
      await settle(tester);
      await tester.tap(find.text('เฉลย'));
      await settle(tester, 3);
      await tester.tap(find.text('จำได้'));
      await settle(tester, 3);
      expect(find.text('ให้แอปเตือนเมื่อถึงเวลาทบทวนไหม'), findsOneWidget);
      await tester.tap(find.text('เปิดเตือน'));
      await settle(tester, 4);
      expect(app.remind, isTrue);
      expect(find.text('ให้แอปเตือนเมื่อถึงเวลาทบทวนไหม'), findsNothing);
      await leave(tester);

      app.remind = false;
      await tester.pumpWidget(appWith(app, const ReviewPage()));
      await settle(tester);
      expect(find.text('ให้แอปเตือนเมื่อถึงเวลาทบทวนไหม'), findsNothing);
      await leave(tester);
    });
  });
}
