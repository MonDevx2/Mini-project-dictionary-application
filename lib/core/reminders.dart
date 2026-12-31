import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'app_state.dart';
import 'strings.dart';

/// Tells the user once a day when kept words are due. The phone shows the
/// reminders by itself, so they are planned ahead each time the app is left.
class Reminders {
  Reminders._();
  static final Reminders instance = Reminders._();

  final _plugin = FlutterLocalNotificationsPlugin();

  /// True from the moment a reminder is tapped until its review is opened.
  final ValueNotifier<bool> tapped = ValueNotifier(false);

  AppState? _app;
  AppLifecycleListener? _lifecycle;
  Object? _settings;
  Future<void> _planning = Future.value();

  Future<void> start(AppState app) async {
    _app?.removeListener(_onChanged);
    _lifecycle?.dispose();
    _app = app..addListener(_onChanged);
    _lifecycle = AppLifecycleListener(onHide: plan);
    _settings = _settingsNow;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_reminder'),
          // Asked for when the user turns reminders on.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (_) => tapped.value = true,
      );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) tapped.value = true;
    } catch (e) {
      debugPrint('Reminders error: $e');
    }
    await (_planning = _plan());
  }

  /// Asks the user to allow notifications, unless they did already.
  Future<bool> allow() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        return await android.requestNotificationsPermission() ?? false;
      }
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(alert: true, sound: true) ?? false;
    } catch (e) {
      debugPrint('Reminders error: $e');
      return false;
    }
  }

  /// Opens the phone's settings for notifications from this app.
  Future<void> openSettings() async {
    try {
      await _plugin.openAppNotificationSettings();
    } catch (e) {
      debugPrint('Reminders error: $e');
    }
  }

  Object? get _settingsNow =>
      _app == null ? null : (_app!.remind, _app!.remindAt, _app!.languageCode);

  void _onChanged() {
    if (_settings == _settingsNow) return;
    _settings = _settingsNow;
    plan();
  }

  /// Replaces all reminders with those that fit the words as they are now.
  Future<void> plan() => _planning = _planning.then((_) => _plan());

  Future<void> _plan() async {
    final app = _app;
    if (app == null) return;
    final s = S.inLanguage(app.languageCode);
    try {
      await _plugin.cancelAll();
      for (final (i, r) in app.reminders.indexed) {
        await _plugin.zonedSchedule(
          id: i,
          title: s.wordsFading(r.words),
          body: s.reviewTime(min(r.words, AppState.reviewSize)),
          // A moment in time, so the time zone does not matter.
          scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails('review', s.remindTitle,
                channelDescription: s.remindSub),
            iOS: const DarwinNotificationDetails(),
          ),
          // To the minute would need one more permission.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      debugPrint('Reminders error: $e');
    }
  }
}
