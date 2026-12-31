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

const appVersion = '3.6.0';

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

class DictionaryApp extends StatelessWidget {
  const DictionaryApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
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
          home: const HomeShell(),
        ),
      ),
    );
  }
}
