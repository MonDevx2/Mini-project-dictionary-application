import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/core/theme.dart';
import 'package:mini_project/data/dictionary_db.dart';
import 'package:mini_project/data/sentences.dart';
import 'package:mini_project/data/word_lists.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Opens the real dictionary that ships with the app, in a scratch folder.
Future<void> openDictionary() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  final dir = await Directory.systemTemp.createTemp('dictionary_test');
  await databaseFactory.setDatabasesPath(dir.path);
  await DictionaryDb.instance.warmUp();
  await WordLists.load();
  await Sentences.load();
}

/// App state with these words saved.
Future<AppState> stateWith(
    {List<String> saved = const [], Map<String, Object> more = const {}}) {
  SharedPreferences.setMockInitialValues(
      {'favorite_list': saved, 'ui_language': 'th', ...more});
  return AppState.load();
}

/// [child] inside the parts of the app it needs.
Widget appWith(AppState state, Widget child) => AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(state.accent, Brightness.light),
          darkTheme: buildTheme(state.accent, Brightness.dark),
          themeMode: state.themeMode,
          home: child,
        ),
      ),
    );

/// A phone screen of 390 × 844.
void phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

/// The app's own fonts, so that text takes its real size.
Future<void> loadFonts() async {
  final line = FontLoader('LINESeedSansTH');
  for (final f in Directory('assets/fonts/LINESeedSansTH').listSync()) {
    if (f.path.endsWith('.ttf') || f.path.endsWith('.otf')) {
      line.addFont(File(f.path)
          .readAsBytes()
          .then((b) => ByteData.view(Uint8List.fromList(b).buffer)));
    }
  }
  await line.load();
}

/// Lets database reads finish and animations run for [frames] × 120 ms.
Future<void> settle(WidgetTester tester, [int frames = 12]) async {
  for (var i = 0; i < frames; i++) {
    await tester
        .runAsync(() => Future.delayed(const Duration(milliseconds: 2)));
    await tester.pump(const Duration(milliseconds: 120));
  }
}
