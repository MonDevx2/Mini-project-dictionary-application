import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/core/updater.dart';
import 'package:mini_project/main.dart' show appVersion;
import 'package:mini_project/screens/home_shell.dart';
import 'package:mini_project/screens/settings_page.dart';
import 'package:mini_project/widgets/update_card.dart';

import 'support.dart';

const _channel = MethodChannel('dictionary/update');

/// GitHub, on this computer.
class _GitHub {
  _GitHub(this._server) {
    _server.listen((r) async {
      asked.add(r.uri.path);
      try {
        await _answer(r);
      } catch (_) {
        // The app hung up.
      }
    });
  }

  static Future<_GitHub> open() async =>
      _GitHub(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;
  final asked = <String>[];
  String get address => 'http://127.0.0.1:${_server.port}';

  String tag = 'v9.0.0';
  List<int> apk = List.generate(300000, (i) => i * 7 % 256);
  String? digest;
  int? size;
  int status = 200;
  bool online = true;

  /// What is sent of the APK before the line goes quiet.
  int? stopAt;
  Completer<void>? goOn;

  Future<void> close() => _server.close(force: true);

  Map<String, Object?> get release => {
        'tag_name': tag,
        'assets': [
          {
            'name': 'dictionary-$tag-ios-unsigned.ipa',
            'browser_download_url': '$address/files/$tag/ios.ipa',
            'size': 5,
            'digest': 'sha256:${'0' * 64}',
          },
          {
            'name': 'dictionary-$tag.apk',
            'browser_download_url': '$address/files/$tag/android.apk',
            'size': size ?? apk.length,
            'digest': digest ?? 'sha256:${sha256.convert(apk)}',
          },
        ],
      };

  Future<void> _answer(HttpRequest r) async {
    final out = r.response;
    if (!online) {
      (await out.detachSocket(writeHeaders: false)).destroy();
      return;
    }
    out.statusCode = status;
    if (r.uri.path == '/latest') {
      out.write(jsonEncode(release));
    } else if (r.uri.path.startsWith('/files')) {
      // GitHub sends downloads on to another address.
      out.statusCode = 302;
      out.headers.set('location', '$address/store');
    } else {
      out.bufferOutput = false;
      out.add(apk.sublist(0, stopAt));
      await out.flush();
      if (stopAt case final n?) {
        await goOn?.future;
        out.add(apk.sublist(n));
      }
    }
    await out.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final updater = Updater.instance;
  final folder = Directory('${Directory.systemTemp.path}/update');

  late _GitHub gitHub;
  late AppState state;

  /// What Android is asked, and how it answers.
  late List<MethodCall> calls;
  late bool temporaryKey, allowed;
  late Object? Function() install;

  setUp(() async {
    HttpOverrides.global = null;
    gitHub = await _GitHub.open();
    Updater.source =
        (latest: '${gitHub.address}/latest', files: '${gitHub.address}/files/');
    state = await stateWith(more: {'ui_language': 'en'});
    calls = [];
    temporaryKey = false;
    allowed = true;
    install = () => null;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'temporaryKey' => temporaryKey,
        'allowed' => allowed,
        'install' => install(),
        _ => null,
      };
    });
    if (folder.existsSync()) folder.deleteSync(recursive: true);
  });
  tearDown(() async {
    updater.cancel();
    messenger.setMockMethodCallHandler(_channel, null);
    Updater.source = (latest: Updater.latest, files: Updater.files);
    await gitHub.close();
    if (folder.existsSync()) folder.deleteSync(recursive: true);
  });

  Iterable<String> asks() => calls.map((c) => c.method);

  group('a release', () {
    Map<String, Object?> json(
            {Object? tag = 'v3.5.0',
            Object? name = 'dictionary-v3.5.0.apk',
            Object? url = '${Updater.files}v3.5.0/dictionary-v3.5.0.apk',
            Object? size = 65000000,
            Object? digest}) =>
        {
          'tag_name': tag,
          'assets': [
            {
              'name': name,
              'browser_download_url': url,
              'size': size,
              'digest': digest ?? 'sha256:${'ab' * 32}',
            }
          ],
        };

    test('is read from what GitHub says', () {
      final r = Release.fromJson(json())!;
      expect(r.version, '3.5.0');
      expect(r.size, 65000000);
      expect(r.sha256, 'ab' * 32);
    });

    test('is left alone if anything about it is odd', () {
      for (final (why, odd) in [
        ('nothing', null),
        ('a list', []),
        ('no files', {'tag_name': 'v3.5.0', 'assets': []}),
        ('no tag', json(tag: null)),
        ('a tag that is a path', json(tag: 'v3.5.0/../../x')),
        ('a test version', json(tag: 'v3.5.0-beta')),
        ('only an IPA', json(name: 'dictionary.ipa')),
        ('another site', json(url: 'https://example.com/dictionary.apk')),
        (
          'a site that looks like GitHub',
          json(url: 'https://github.com.example.com/dictionary.apk')
        ),
        ('no encryption', json(url: 'http://github.com/dictionary.apk')),
        ('empty', json(size: 0)),
        ('huge', json(size: 1 << 40)),
        ('a size in words', json(size: 'big')),
        ('no fingerprint', json(digest: 7)),
        ('another fingerprint', json(digest: 'md5:${'ab' * 16}')),
      ]) {
        expect(Release.fromJson(odd), isNull, reason: why);
      }
    });

    test('is newer by its numbers, not by its letters', () {
      bool newer(String a, String b) => Release(a, '', 1, '').isNewerThan(b);
      expect(newer('3.10.0', '3.9.9'), isTrue);
      expect(newer('4.0.0', '3.9.9'), isTrue);
      expect(newer('3.4.1', '3.4.0'), isTrue);
      expect(newer('3.4.0', '3.4.0'), isFalse);
      expect(newer('3.3.9', '3.4.0'), isFalse);
    });

    test('of this version is one that others can be compared with', () {
      expect(Release.parts(appVersion), hasLength(3));
      expect(File('pubspec.yaml').readAsStringSync(),
          contains('\nversion: $appVersion+'));
    });
  });

  group('looking for a new version', () {
    test('finds it when the app starts', () async {
      await updater.start(state, '3.4.0');
      expect(updater.found!.version, '9.0.0');
      expect(updater.worthTelling, isTrue);
      expect(gitHub.asked, ['/latest']);
    });

    test('says nothing about this version or an older one', () async {
      for (final tag in ['v3.4.0', 'v3.3.0']) {
        gitHub.tag = tag;
        await updater.start(state, '3.4.0');
        expect(updater.found, isNull);
        expect(updater.worthTelling, isFalse);
      }
    });

    test('is not done if the user turned it off, unless asked', () async {
      state.checkUpdates = false;
      await updater.start(state, '3.4.0');
      expect(gitHub.asked, isEmpty);
      expect(await updater.check(), isTrue);
      expect(updater.found, isNotNull);
      expect((await AppState.load()).checkUpdates, isFalse);
    });

    test('is not done on an iPhone', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await updater.start(state, '3.4.0');
      expect(await updater.check(), isFalse);
      debugDefaultTargetPlatformOverride = null;
      expect(gitHub.asked, isEmpty);
    });

    test('does no harm without a connection or with a strange answer',
        () async {
      gitHub.online = false;
      await updater.start(state, '3.4.0');
      expect(await updater.check(), isFalse);
      gitHub
        ..online = true
        ..status = 403;
      expect(await updater.check(), isFalse);
      gitHub
        ..status = 200
        ..tag = 'x' * (2 << 20);
      expect(await updater.check(), isFalse);
      expect(updater.found, isNull);
    });

    test('a version that was put away is not told again, the next one is',
        () async {
      await updater.start(state, '3.4.0');
      state.skippedVersion = '9.0.0';
      expect(updater.worthTelling, isFalse);
      gitHub.tag = 'v9.0.1';
      await updater.check();
      expect(updater.worthTelling, isTrue);
      expect((await AppState.load()).skippedVersion, '9.0.0');
      state.skippedVersion = null;
      expect((await AppState.load()).skippedVersion, isNull);
    });
  });

  group('the update', () {
    setUp(() => updater.start(state, '3.4.0'));
    File apk() => File('${folder.path}/dictionary-9.0.0.apk');

    test('is downloaded, checked and given to Android', () async {
      final steps = <double>[];
      void look() {
        if (updater.progress case final p?) steps.add(p);
      }

      updater.addListener(look);
      await updater.update();
      updater.removeListener(look);
      expect(asks(), ['temporaryKey', 'allowed', 'install']);
      expect(calls.last.arguments, apk().path);
      expect(apk().readAsBytesSync(), gitHub.apk);
      expect(steps.first, 0);
      expect(steps, orderedEquals([...steps]..sort()));
      expect(updater.progress, isNull);
      expect(updater.problem, isNull);
    });

    test('is not downloaded a second time', () async {
      await updater.update();
      await updater.update();
      expect(gitHub.asked.where((p) => p == '/store'), hasLength(1));
      expect(asks().where((m) => m == 'install'), hasLength(2));
      // Unless the file was damaged since.
      apk().writeAsStringSync('?');
      await updater.update();
      expect(gitHub.asked.where((p) => p == '/store'), hasLength(2));
      expect(apk().readAsBytesSync(), gitHub.apk);
    });

    test('that is not the file GitHub described is never installed', () async {
      for (final change in <void Function()>[
        () => gitHub.apk[1000] ^= 1,
        () => gitHub.apk.add(0),
        () => gitHub.apk.length = 1000,
        () => gitHub.apk.length = 0,
      ]) {
        gitHub.apk = List.generate(300000, (i) => i * 7 % 256);
        await updater.check();
        change();
        await updater.update();
        expect(updater.problem, UpdateProblem.download);
        expect(asks(), isNot(contains('install')));
        expect(apk().existsSync(), isFalse);
      }
    });

    test('that fails can be tried again', () async {
      gitHub.online = false;
      await updater.update();
      expect(updater.problem, UpdateProblem.download);
      gitHub.online = true;
      await updater.update();
      expect(updater.problem, isNull);
      expect(asks().last, 'install');
    });

    test('can be stopped halfway', () async {
      gitHub
        ..stopAt = 150000
        ..goOn = Completer();
      final done = updater.update();
      while ((updater.progress ?? 0) < 0.4) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(updater.progress, closeTo(0.5, 0.1));
      await updater.update(); // a second tap changes nothing
      updater.cancel();
      expect(updater.progress, isNull);
      gitHub.goOn!.complete();
      await done;
      expect(updater.progress, isNull);
      expect(updater.problem, isNull);
      expect(asks(), isNot(contains('install')));
    });

    test('waits until the user lets the app install apps', () async {
      allowed = false;
      await updater.update();
      expect(updater.problem, UpdateProblem.notAllowed);
      expect(gitHub.asked, ['/latest']);
      await updater.openSettings();
      expect(asks().last, 'openSettings');

      Future<void> comeBack() async {
        final binding = TestWidgetsFlutterBinding.instance;
        for (final s in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          binding.handleAppLifecycleStateChanged(s);
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
        while (updater.progress != null || updater.installing) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      }

      await comeBack(); // without having allowed it
      expect(updater.problem, UpdateProblem.notAllowed);
      allowed = true;
      await comeBack();
      expect(updater.problem, isNull);
      expect(asks().last, 'install');
    });

    test('goes on after Android closed the app in its settings', () async {
      allowed = false;
      await updater.update();
      await updater.openSettings();
      expect(state.wantsUpdate, isTrue);

      // Opened again, without having allowed it: nothing starts by itself.
      await updater.start(await AppState.load(), '3.4.0');
      expect(updater.found, isNotNull);
      expect(asks(), isNot(contains('install')));
      await updater.start(await AppState.load(), '3.4.0');
      allowed = true;
      await updater.start(await AppState.load(), '3.4.0');
      expect(asks(), isNot(contains('install')), reason: 'that was long ago');

      allowed = false;
      await updater.update();
      await updater.openSettings();
      allowed = true;
      final app = await AppState.load();
      app
        ..checkUpdates = false
        ..skippedVersion = '9.0.0';
      final told = <bool>{};
      void listen() => told.add(updater.worthTelling);
      updater.addListener(listen);
      await updater.start(app, '3.4.0');
      updater.removeListener(listen);
      expect(asks().last, 'install');
      expect(told, contains(true), reason: 'the first page shows it');
      expect(app.wantsUpdate, isFalse);
    });

    test('is not downloaded if it could not go over this version', () async {
      temporaryKey = true;
      await updater.update();
      expect(updater.problem, UpdateProblem.otherKey);
      expect(gitHub.asked, ['/latest']);
      await updater.openPage();
      expect(asks().last, 'openPage');
    });

    test('tells why Android did not install it', () async {
      for (final (code, why) in [
        ('otherKey', UpdateProblem.otherKey),
        ('failed', UpdateProblem.install),
        ('cancelled', UpdateProblem.cancelled),
      ]) {
        install = () => throw PlatformException(code: code);
        await updater.update();
        expect(updater.problem, why, reason: code);
        expect(updater.installing, isFalse);
      }
    });

    test('does no harm where Android knows nothing of it', () async {
      messenger.setMockMethodCallHandler(_channel, null);
      await updater.update();
      expect(updater.problem, UpdateProblem.notAllowed);
      await updater.openSettings();
      messenger.setMockMethodCallHandler(_channel, (call) async {
        if (call.method == 'install') throw MissingPluginException();
        return call.method == 'allowed';
      });
      await updater.update();
      expect(updater.problem, UpdateProblem.install);
    });

    test('leaves no old downloads behind', () async {
      await updater.update();
      expect(folder.listSync(), hasLength(1));
      gitHub.tag = 'v9.0.1';
      await updater.check();
      expect(folder.listSync(), isEmpty);
      await updater.update();
      await updater.check();
      expect(folder.listSync().single.path, endsWith('dictionary-9.0.1.apk'));
      await updater.start(state, '9.0.1'); // now it is this version
      expect(folder.listSync(), isEmpty);
    });
  });

  group('on the screen', () {
    setUpAll(() async {
      await openDictionary();
      await loadFonts();
    });

    Future<void> open(WidgetTester tester, Widget page) async {
      phoneSize(tester);
      await tester.runAsync(() => updater.start(state, '3.4.0'));
      await tester.pumpWidget(appWith(state, page));
      await settle(tester);
    }

    Future<void> leave(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
    }

    /// What comes over the connection takes as long as the computer needs, so
    /// this waits [until] it is there.
    Future<void> tap(WidgetTester tester, Finder f, {Finder? until}) async {
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      await settle(tester, 20);
      for (var i = 0; i < 1000 && until?.evaluate().isEmpty == true; i++) {
        await tester
            .runAsync(() => Future.delayed(const Duration(milliseconds: 10)));
        await tester.pump();
      }
    }

    testWidgets('the first page tells about it until it is put away',
        (tester) async {
      await open(tester, const HomeShell());
      final title = find.text('Version 9.0.0 is out');
      expect(title, findsOneWidget);
      await tap(tester, find.byTooltip('Not now'));
      expect(title, findsNothing);
      expect(state.skippedVersion, '9.0.0');
      // It is still there for whoever looks for it.
      await tap(tester, find.text('Me'));
      await tester.scrollUntilVisible(
          find.text('Check when the app opens'), 200,
          scrollable: find
              .descendant(
                  of: find.byType(SettingsPage),
                  matching: find.byType(Scrollable))
              .first);
      expect(find.text('Version 9.0.0 is out'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('each step and each problem has its words and its button',
        (tester) async {
      await open(tester, const Scaffold(body: UpdateCard()));
      expect(
          find.text('1 MB. Your kept words stay as they are'), findsOneWidget);
      allowed = false;
      await tap(tester, find.text('Update'));
      expect(find.textContaining('allow this app to install'), findsOneWidget);
      await tap(tester, find.text('Settings'));
      expect(asks().last, 'openSettings');

      allowed = true;
      gitHub.online = false;
      await tester.runAsync(updater.update);
      await tester.pump();
      expect(find.textContaining('The download failed'), findsOneWidget);

      gitHub
        ..online = true
        ..stopAt = 150000
        ..goOn = Completer();
      final downloading = find.textContaining('Downloading');
      await tap(tester, find.text('Try again'), until: downloading);
      expect(downloading, findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await tap(tester, find.text('Stop'));
      expect(find.text('Update'), findsOneWidget);
      gitHub.goOn!.complete();
      gitHub.stopAt = null;

      final busy = Completer<void>();
      messenger.setMockMethodCallHandler(_channel, (call) async {
        if (call.method == 'install') await busy.future;
        return call.method == 'allowed';
      });
      final installing = find.textContaining('Installing');
      await tap(tester, find.text('Update'), until: installing);
      expect(installing, findsOneWidget);
      busy.completeError(PlatformException(code: 'failed'));
      await settle(tester);
      expect(find.textContaining('could not install'), findsOneWidget);
      messenger.setMockMethodCallHandler(_channel, (call) async {
        if (call.method == 'install') {
          throw PlatformException(code: 'cancelled');
        }
        return call.method == 'allowed';
      });
      await tester.runAsync(updater.update);
      await tester.pump();
      expect(find.textContaining('was cancelled'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      await tester.runAsync(() async {
        messenger.setMockMethodCallHandler(_channel, (call) async {
          if (call.method == 'install') throw PlatformException(code: 'failed');
          return call.method == 'allowed';
        });
        await updater.update();
      });
      await tester.pump();
      expect(find.text('Open the download page'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('settings look for it, and say what came of it',
        (tester) async {
      gitHub.tag = 'v3.4.0';
      await open(tester, const SettingsPage());
      final check = find.text('Check for a new version');
      await tester.scrollUntilVisible(check, 300,
          scrollable: find.byType(Scrollable).first);
      final latest = find.text('This is the latest');
      await tap(tester, check, until: latest);
      expect(latest, findsOneWidget);
      gitHub.online = false;
      final noAnswer = find.text('Could not check. Try again when online');
      await tap(tester, check, until: noAnswer);
      expect(noAnswer, findsOneWidget);
      gitHub
        ..online = true
        ..tag = 'v9.0.0';
      final found = find.text('Version 9.0.0 is out', skipOffstage: false);
      await tap(tester, check, until: found);
      expect(found, findsOneWidget);
      await tap(tester, find.text('Check when the app opens'));
      expect(state.checkUpdates, isFalse);

      await tap(tester, find.text('Licences'));
      expect(find.byType(LicensePage), findsOneWidget);
      await leave(tester);
    });

    testWidgets('an iPhone has none of it', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await open(tester, const SettingsPage());
      await tester.scrollUntilVisible(find.text('Licences'), 300,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('Check for a new version'), findsNothing);
      await leave(tester);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
