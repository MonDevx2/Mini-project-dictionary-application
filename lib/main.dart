import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/app_state.dart';
import 'core/profile_picture.dart';
import 'core/reminders.dart';
import 'core/theme.dart';
import 'core/updater.dart';
import 'core/word_widget.dart';
import 'data/dictionary_db.dart';
import 'screens/home_shell.dart';

const appVersion = '3.7.0';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = await AppState.load();
  // Copy/open the dictionary in the background while the UI starts.
  DictionaryDb.instance.warmUp();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['WordNet 3.1'],
        await rootBundle.loadString('assets/words/WORDNET-LICENSE.txt'));
  });
  unawaited(ProfilePicture.instance.load());
  runApp(DictionaryApp(state: state));
  unawaited(WordWidget.instance.start(state));
  await Reminders.instance.start(state);
  await Updater.instance.start(state, appVersion);
}

class DictionaryApp extends StatefulWidget {
  const DictionaryApp({super.key, required this.state});
  final AppState state;

  @override
  State<DictionaryApp> createState() => _DictionaryAppState();
}

class _DictionaryAppState extends State<DictionaryApp> {
  (Color, ThemeMode, String, double)? _look;
  late Widget _app;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          // Every answer in a game changes the state. Working out all colours
          // again is only needed when the look itself has changed.
          final look = (
            state.accent,
            state.themeMode,
            state.languageCode,
            state.textScale,
          );
          if (look != _look) {
            _look = look;
            _app = _build(state);
          }
          return _app;
        },
      ),
    );
  }

  static Widget _build(AppState state) => MaterialApp(
        title: 'Dictionary',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(state.accent, Brightness.light),
        darkTheme: buildTheme(state.accent, Brightness.dark),
        themeMode: state.themeMode,
        locale: Locale(state.languageCode),
        supportedLocales: const [Locale('th'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(state.textScale),
          ),
          child: child!,
        ),
        // A scope of its own, which rests while a game covers it.
        home: AppScope(state: state, child: const HomeShell()),
      );
}
