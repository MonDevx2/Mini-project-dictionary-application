import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:mini_project/core/scan.dart';
import 'package:mini_project/data/dictionary_db.dart';
import 'package:mini_project/data/word_lists.dart';
import 'package:mini_project/screens/home_shell.dart';
import 'package:mini_project/screens/scan_page.dart';
import 'package:mini_project/screens/word_detail_page.dart';

import 'support.dart';

const _channel = MethodChannel('dictionary/scan');

/// Gives the picture at [path], or fails.
class _Pictures extends ImagePickerPlatform {
  _Pictures(this.path);
  final String? path;
  final asked = <ImageSource>[];
  bool broken = false;
  bool lost = false;

  @override
  Future<XFile?> getImageFromSource(
      {required ImageSource source,
      ImagePickerOptions options = const ImagePickerOptions()}) async {
    asked.add(source);
    if (broken) throw PlatformException(code: 'camera_access_denied');
    return path == null ? null : XFile(path!);
  }

  @override
  Future<LostDataResponse> getLostData() async =>
      lost ? LostDataResponse(file: XFile(path!)) : LostDataResponse.empty();
}

void main() {
  late Directory dir;
  setUpAll(() async {
    await openDictionary();
    await loadFonts();
    dir = await Directory.systemTemp.createTemp('scan_test');
  });
  tearDownAll(() => dir.delete(recursive: true));

  /// What the phone reads in the next picture.
  Object? answer;
  setUp(() {
    answer = [
      ['The', 0.10, 0.10, 0.18, 0.15],
      ['quixotic', 0.20, 0.10, 0.40, 0.15],
      ['travellers', 0.45, 0.10, 0.70, 0.15],
      ['“borrowed”,', 0.10, 0.30, 0.30, 0.35],
      ['happy', 0.35, 0.30, 0.50, 0.35],
      ['zzqx', 0.60, 0.30, 0.70, 0.35],
      ['2026', 0.75, 0.30, 0.85, 0.35],
    ];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
      expect(call.method, 'read');
      if (answer is Exception) throw PlatformException(code: 'unreadable');
      return answer;
    });
  });

  /// A white picture of 400 × 300.
  Future<String> picture(String name) async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(Colors.white, BlendMode.src);
    final image = await recorder.endRecording().toImage(400, 300);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('${dir.path}/$name.png');
    await file.writeAsBytes(png!.buffer.asUint8List());
    return file.path;
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  group('the words', () {
    test('come without punctuation, and numbers are left out', () async {
      answer = [
        ['(don’t', 0, 0, 1, 1],
        ['well-known.', 0, 0, 1, 1],
        ['12:30', 0, 0, 1, 1],
        ['ไทย', 0, 0, 1, 1],
        ['--', 0, 0, 1, 1],
        ['odd', 0, 0],
        7,
      ];
      expect([for (final w in await readWords('x')) w.text],
          ["don't", 'well-known']);
      answer = null;
      expect(await readWords('x'), isEmpty);
    });

    test('are found where they are tapped, or close to it', () {
      const words = [
        (text: 'left', box: Rect.fromLTRB(0.1, 0.1, 0.2, 0.2)),
        (text: 'right', box: Rect.fromLTRB(0.5, 0.1, 0.6, 0.2)),
      ];
      const size = Size(300, 200);
      String? at(double x, double y) => wordAt(words, Offset(x, y), size)?.text;
      expect(at(45, 30), 'left');
      expect(at(70, 30), 'left');
      expect(at(140, 45), 'right');
      expect(at(105, 30), isNull);
      expect(wordAt(const [], Offset.zero, size), isNull);
    });

    test('lead to their entry in the dictionary', () async {
      final found = await DictionaryDb.instance.headwordsOf([
        'Studies', 'HAPPY', 'monday', 'zzqx', 'a', '', 'x' * 500, //
      ]);
      expect(found.keys, ['Studies', 'HAPPY', 'monday']);
      expect(found['Studies']!.word, 'study');
      expect(found['HAPPY']!.word, 'happy');
      expect(found['HAPPY']!.preview, 'มีความสุข');
      expect(found['monday']!.preview, isNotEmpty);
      // More than SQLite takes in one statement.
      final many = await DictionaryDb.instance.headwordsOf(
          [for (final w in (await WordLists.load()).words.take(3000)) w.word]);
      expect(many, hasLength(3000));
    });

    test('worth knowing are the less common ones first', () async {
      final db = DictionaryDb.instance;
      final hits = await db.headwordsOf(
          ['which', 'happy', 'Happy', 'the', 'sustain', 'quixotic', 'th']);
      final lists = await WordLists.load();
      List<String> from(int level) => [
            for (final h in lists.worthKnowing(hits.values, level: level))
              h.word
          ];
      expect(from(1), ['sustain', 'happy', 'quixotic']);
      expect(from(2), ['sustain', 'quixotic']);
    });
  });

  group('the page', () {
    testWidgets('tells what a tapped word means and keeps it', (tester) async {
      phoneSize(tester);
      final path = (await tester.runAsync(() => picture('page')))!;
      final app = await stateWith();
      await tester.pumpWidget(appWith(app, ScanPage(path)));
      await settle(tester);
      expect(find.text('แตะคำในรูปเพื่อดูความหมาย'), findsOneWidget);
      expect(find.textContaining('คำน่ารู้ '), findsOneWidget);
      expect(File(path).existsSync(), isFalse, reason: 'nothing is left');

      final view = tester.getRect(find.byType(RawImage));
      Offset at(double x, double y) =>
          view.topLeft + Offset(view.width * x, view.height * y);
      await tester.tapAt(at(0.2, 0.32)); // borrowed
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('borrow'), findsWidgets);
      await tester.tap(find.byTooltip('เก็บคำนี้').first);
      await tester.pump();
      expect(app.isFavorite('borrow'), isTrue);

      await tester.tapAt(at(0.65, 0.32));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('ไม่มีคำว่า zzqx ในพจนานุกรม'), findsOneWidget);
      await tester.tapAt(at(0.5, 0.95));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('ไม่มีคำว่า zzqx ในพจนานุกรม'), findsOneWidget,
          reason: 'no word there');

      await tester.tap(find.text('happy'));
      await settle(tester);
      expect(find.byType(WordDetailPage), findsOneWidget);
      await leave(tester);
    });

    testWidgets('fits a small phone, upright and on its side', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 2;
      for (final (i, size)
          in const [Size(640, 1136), Size(1136, 640)].indexed) {
        for (final words in [answer, const <Object>[]]) {
          answer = words;
          tester.view.physicalSize = size;
          final path = (await tester.runAsync(() => picture('small$i')))!;
          await tester.pumpWidget(appWith(await stateWith(), ScanPage(path)));
          await settle(tester);
          expect(tester.takeException(), isNull);
          expect(find.text('ไม่เจอคำภาษาอังกฤษในรูปนี้'),
              words is List && words.isEmpty ? findsOneWidget : findsNothing);
          await leave(tester);
        }
        answer = [
          ['happy', 0.35, 0.30, 0.50, 0.35]
        ];
      }
    });

    testWidgets('takes another picture after one it cannot read',
        (tester) async {
      phoneSize(tester);
      final good = (await tester.runAsync(() => picture('good')))!;
      final pictures = _Pictures(good);
      ImagePickerPlatform.instance = pictures;
      final words = answer;
      answer = Exception();
      final bad = (await tester.runAsync(() => picture('bad')))!;
      await tester.pumpWidget(appWith(await stateWith(), ScanPage(bad)));
      await settle(tester);
      expect(find.text('อ่านข้อความในรูปนี้ไม่ได้'), findsOneWidget);
      answer = words;
      await tester.tap(find.byTooltip('เลือกรูปอื่น'));
      await settle(tester, 4);
      await tester.tap(find.text('เลือกจากคลังรูป'));
      await settle(tester);
      expect(pictures.asked, [ImageSource.gallery]);
      expect(find.text('happy'), findsOneWidget);
      await leave(tester);

      await tester.pumpWidget(
          appWith(await stateWith(), ScanPage('${dir.path}/none.png')));
      await settle(tester);
      expect(find.text('อ่านข้อความในรูปนี้ไม่ได้'), findsOneWidget);
      await leave(tester);
    });
  });

  group('the search page', () {
    testWidgets('opens the camera', (tester) async {
      phoneSize(tester);
      final path = (await tester.runAsync(() => picture('camera')))!;
      final pictures = _Pictures(path);
      ImagePickerPlatform.instance = pictures;
      await tester.pumpWidget(appWith(await stateWith(), const HomeShell()));
      await settle(tester);

      Future<void> take() async {
        await tester.tap(find.byTooltip('สแกนคำ'));
        await settle(tester, 4);
        await tester.tap(find.text('ถ่ายรูป'));
        await settle(tester);
      }

      pictures.broken = true;
      await take();
      expect(find.text('เปิดกล้องหรือคลังรูปไม่ได้'), findsOneWidget);
      expect(find.byType(ScanPage), findsNothing);
      pictures.broken = false;
      await tester.pump(const Duration(seconds: 5));
      await take();
      expect(find.byType(ScanPage), findsOneWidget);
      await leave(tester);

      // Closing the sheet asks for nothing.
      await tester.pumpWidget(appWith(await stateWith(), const HomeShell()));
      await settle(tester);
      await tester.tap(find.byTooltip('สแกนคำ'));
      await settle(tester, 4);
      await tester.tapAt(const Offset(200, 60));
      await settle(tester, 4);
      expect(pictures.asked, hasLength(2));
      await leave(tester);
    });

    testWidgets('shows a picture taken before the app was closed',
        (tester) async {
      phoneSize(tester);
      final path = (await tester.runAsync(() => picture('lost')))!;
      ImagePickerPlatform.instance = _Pictures(path)..lost = true;
      await tester.pumpWidget(appWith(await stateWith(), const HomeShell()));
      await settle(tester);
      expect(find.byType(ScanPage), findsOneWidget);
      await leave(tester);
    });
  });
}
