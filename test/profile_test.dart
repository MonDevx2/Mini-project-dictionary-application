import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/core/profile_picture.dart';
import 'package:mini_project/screens/crop_page.dart';
import 'package:mini_project/screens/home_shell.dart';
import 'package:mini_project/screens/settings_page.dart';
import 'package:mini_project/widgets/profile_avatar.dart';
import 'package:sqflite/sqflite.dart';

import 'support.dart';

/// A phone on which every picture that is taken or chosen is [path].
class _Pictures extends ImagePickerPlatform {
  _Pictures(this.path);
  final String? path;
  bool lost = false;
  final asked = <ImageSource>[];

  @override
  Future<XFile?> getImageFromSource(
      {required ImageSource source,
      ImagePickerOptions options = const ImagePickerOptions()}) async {
    asked.add(source);
    return path == null ? null : XFile(path!);
  }

  @override
  Future<LostDataResponse> getLostData() async =>
      lost ? LostDataResponse(file: XFile(path!)) : LostDataResponse.empty();
}

const _red = Color(0xFFFF0000), _blue = Color(0xFF0000FF);

void main() {
  late Directory dir;
  final profile = ProfilePicture.instance;

  setUpAll(() async {
    await openDictionary();
    await loadFonts();
    dir = await Directory.systemTemp.createTemp('profile_test');
  });
  tearDownAll(() => dir.delete(recursive: true));
  setUp(() => profile.remove());

  Future<File> kept() async => File('${await getDatabasesPath()}/profile.png');

  /// The path of a picture: red on the left, blue on the right.
  Future<String> picture(String name,
      {int width = 400, int height = 200}) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (final (i, color) in const [_red, _blue].indexed) {
      canvas.drawRect(
          Rect.fromLTWH(i * width / 2, 0, width / 2, height.toDouble()),
          Paint()..color = color);
    }
    final image = await recorder.endRecording().toImage(width, height);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('${dir.path}/$name.png');
    await file.writeAsBytes(png!.buffer.asUint8List());
    return file.path;
  }

  /// The colours of the kept picture at these parts of its width.
  Future<List<Color>> colours(List<double> at) async {
    final codec = await ui.instantiateImageCodec(profile.value!);
    final image = (await codec.getNextFrame()).image;
    expect((image.width, image.height), (512, 512));
    final data = (await image.toByteData())!;
    return [
      for (final x in at)
        () {
          final i = (256 * 512 + (x * 511).round()) * 4;
          return Color.fromARGB(data.getUint8(i + 3), data.getUint8(i),
              data.getUint8(i + 1), data.getUint8(i + 2));
        }()
    ];
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  group('the picture', () {
    test('stays after the app was closed, until it is removed', () async {
      final png = Uint8List.fromList([1, 2, 3]);
      expect(await profile.save(png), isTrue);
      expect((await kept()).readAsBytesSync(), png);
      profile.value = null;
      await profile.load();
      expect(profile.value, png);
      await profile.remove();
      expect(profile.value, isNull);
      expect((await kept()).existsSync(), isFalse);
      await profile.load();
      expect(profile.value, isNull);
    });

    test('is not taken for kept when it could not be written', () async {
      // A folder is in the way.
      final part = Directory('${(await kept()).path}.part')..createSync();
      expect(await profile.save(Uint8List(3)), isFalse);
      expect(profile.value, isNull);
      part.deleteSync();
    });
  });

  group('choosing one', () {
    testWidgets('from the page about me keeps its middle', (tester) async {
      phoneSize(tester);
      final path = (await tester.runAsync(() => picture('wide')))!;
      final pictures = _Pictures(path);
      ImagePickerPlatform.instance = pictures;
      final app = await stateWith();
      await tester.pumpWidget(appWith(app, const SettingsPage()));
      await settle(tester);
      expect(find.byIcon(Icons.person_rounded), findsOneWidget);
      expect(find.bySemanticsLabel('เพิ่มรูปโปรไฟล์'), findsOneWidget,
          reason: 'read out by itself');

      await tester.tap(find.byType(ProfileAvatar));
      await settle(tester, 4);
      expect(find.text('ลบรูป'), findsNothing);
      expect(app.choosingProfile, isTrue);
      await tester.tap(find.text('เลือกจากคลังรูป'));
      await settle(tester);
      expect(pictures.asked, [ImageSource.gallery]);
      expect(app.choosingProfile, isFalse);
      expect(find.byType(CropPage), findsOneWidget);
      expect(File(path).existsSync(), isFalse, reason: 'nothing is left');

      await tester.tap(find.text('ใช้รูปนี้'));
      await settle(tester);
      expect(find.byType(CropPage), findsNothing);
      expect(find.byIcon(Icons.person_rounded), findsNothing);
      expect(await tester.runAsync(() => colours([0.02, 0.45, 0.55, 0.98])),
          [_red, _red, _blue, _blue]);

      await tester.tap(find.byType(ProfileAvatar));
      await settle(tester, 4);
      await tester.tap(find.text('ลบรูป'));
      await settle(tester);
      expect(profile.value, isNull);
      expect(find.byIcon(Icons.person_rounded), findsOneWidget);
      await leave(tester);
    });

    testWidgets('keeps the part that was moved into the window',
        (tester) async {
      phoneSize(tester);
      final path = (await tester.runAsync(() => picture('moved')))!;
      await tester.pumpWidget(appWith(await stateWith(), CropPage(path)));
      await settle(tester);
      await tester.drag(find.byType(InteractiveViewer), const Offset(-600, 0));
      await settle(tester);
      await tester.tap(find.text('ใช้รูปนี้'));
      await settle(tester);
      expect(
          await tester.runAsync(() => colours([0.02, 0.98])), [_blue, _blue]);
      await leave(tester);
    });

    testWidgets('and not taking one changes nothing', (tester) async {
      phoneSize(tester);
      ImagePickerPlatform.instance = _Pictures(null);
      final app = await stateWith();
      await tester.pumpWidget(appWith(app, const SettingsPage()));
      await settle(tester);
      await tester.tap(find.byType(ProfileAvatar));
      await settle(tester, 4);
      await tester.tap(find.text('ถ่ายรูป'));
      await settle(tester);
      expect(find.byType(CropPage), findsNothing);
      expect(app.choosingProfile, isFalse);
      await leave(tester);
    });

    testWidgets('goes on after Android closed the app', (tester) async {
      phoneSize(tester);
      final path = (await tester.runAsync(() => picture('lost')))!;
      ImagePickerPlatform.instance = _Pictures(path)..lost = true;
      final app = await stateWith(more: {'choosing_profile': true});
      await tester.pumpWidget(appWith(app, const HomeShell()));
      await settle(tester);
      expect(find.byType(CropPage), findsOneWidget);
      expect(app.choosingProfile, isFalse);
      await leave(tester);
    });

    testWidgets('says so when a picture cannot be read or kept',
        (tester) async {
      phoneSize(tester);
      final broken = File('${dir.path}/broken.jpg')..writeAsStringSync('no');
      await tester
          .pumpWidget(appWith(await stateWith(), CropPage(broken.path)));
      await settle(tester);
      expect(find.text('เปิดรูปนี้ไม่ได้'), findsOneWidget);
      await leave(tester);

      final part = Directory('${(await kept()).path}.part')..createSync();
      final path = (await tester.runAsync(() => picture('full')))!;
      await tester.pumpWidget(appWith(await stateWith(), CropPage(path)));
      await settle(tester);
      await tester.tap(find.text('ใช้รูปนี้'));
      await settle(tester);
      expect(find.textContaining('บันทึกรูปไม่สำเร็จ'), findsOneWidget);
      expect(find.byType(CropPage), findsOneWidget);
      part.deleteSync();
      await leave(tester);
    });

    testWidgets('fits a small phone, upright and on its side', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 2;
      final path = (await tester
          .runAsync(() => picture('small', width: 150, height: 900)))!;
      tester.view.physicalSize = const Size(640, 1136);
      await tester.pumpWidget(appWith(await stateWith(), CropPage(path)));
      await settle(tester);
      expect(tester.takeException(), isNull);
      // Turned while it is open.
      tester.view.physicalSize = const Size(1136, 640);
      await settle(tester);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('ใช้รูปนี้'));
      await settle(tester);
      expect(await tester.runAsync(() => colours([0.1, 0.9])), [_red, _blue]);
      await leave(tester);
      await tester.pumpWidget(appWith(await stateWith(), const SettingsPage()));
      await settle(tester);
      expect(tester.takeException(), isNull);
      await leave(tester);
    });
  });

  testWidgets('a damaged picture leaves the usual one', (tester) async {
    phoneSize(tester);
    profile.value = Uint8List.fromList([1, 2, 3]);
    await tester.pumpWidget(appWith(await stateWith(), const SettingsPage()));
    await settle(tester);
    expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    await leave(tester);
  });

  testWidgets('resetting the app removes it', (tester) async {
    phoneSize(tester);
    final AppState app = await stateWith();
    await tester.runAsync(() => profile.save(Uint8List(3)));
    await tester.pumpWidget(appWith(app, const SettingsPage()));
    await settle(tester);
    final reset = find.text('ล้างข้อมูลทั้งหมด');
    await tester.scrollUntilVisible(reset, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(reset);
    await settle(tester, 3);
    await tester.tap(reset);
    await settle(tester, 4);
    await tester.tap(find.text('ลบ'));
    await settle(tester);
    expect(profile.value, isNull);
    await leave(tester);
  });
}
