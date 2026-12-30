# 📖 Mini Project Dictionary Application

A bilingual **English ↔ Thai** dictionary app built with Flutter and the offline LEXiTRON word list (83,000+ English and 40,000+ Thai entries). Look up words, hear them read aloud, save the ones you want to remember, and practise them with a quiz.

---

## ✨ Features

- 🔍 **Instant search**: results appear as you type, with automatic English/Thai detection and highlighted matches
- 📚 **Full word pages**: every meaning, grouped by part of speech, with definitions, example sentences, classifiers, synonyms and antonyms
- 🔗 **Tap to explore**: tap any synonym, antonym or related word to open it
- 🌟 **Word of the day** and 🎲 **random word**
- 🔊 **Text-to-speech** for headwords, meanings and example sentences, with adjustable speed
- ⭐ **Saved words** and 🕓 **history**: filter, sort A–Z, swipe to delete with undo
- 🎮 **Word games** with 2D animation:
  - **Word Rain**: Thai meanings fall as bubbles; pop the one that matches the English word before it hits the ground. Lives, combos, levels that speed up, particle bursts
  - **Spell It**: unscramble the English word from its Thai meaning in 60 seconds. Letter tiles fly into place; hints, shuffle and skip
  - **Quiz**: 10 multiple-choice questions
  - Games mix in your saved words, and show the words you missed at the end
- ⚡ **XP, levels and a daily streak** to keep you coming back
- 📋 **Copy and share** a word with its meanings
- 🌗 **Light / dark / system theme**, 6 accent colours, adjustable text size
- 🌐 **Thai and English interface**
- 📴 Works fully **offline**
- 📱 **Android and iOS**

---

## 📱 Screenshots

<p align="left">
  <img src="screenshot/v2/games_hub.png" width="180">
  <img src="screenshot/v2/game_word_rain.png" width="180">
  <img src="screenshot/v2/game_spell.png" width="180">
  <img src="screenshot/v2/game_over.png" width="180">
</p>
<p align="left">
  <img src="screenshot/v2/light_home.png" width="180">
  <img src="screenshot/v2/light_search.png" width="180">
  <img src="screenshot/v2/light_detail_th.png" width="180">
  <img src="screenshot/v2/light_quiz_q.png" width="180">
</p>
<p align="left">
  <img src="screenshot/v2/dark_home.png" width="180">
  <img src="screenshot/v2/dark_detail_en.png" width="180">
  <img src="screenshot/v2/dark_saved.png" width="180">
  <img src="screenshot/v2/dark_settings.png" width="180">
</p>

---

## 🛠️ Tech Stack

| Category | Technology |
|----------|-----------|
| Framework | Flutter 3 (Material 3, null-safe Dart 3) |
| State | `ChangeNotifier` + `InheritedNotifier` (no extra packages) |
| Database | SQLite (`sqflite`), LEXiTRON dictionary |
| Storage | `shared_preferences` |
| Speech | `flutter_tts` |
| Sharing | `share_plus` |
| Font | LINE Seed Sans TH (SIL OFL 1.1) |

---

## 🚀 Getting Started

```bash
git clone https://github.com/MonDevx/Mini-project-dictionary-application.git
cd Mini-project-dictionary-application
flutter pub get
flutter run
```

Requires Flutter 3.24 or newer (CI builds use 3.50.4), plus the Android SDK for Android or macOS with Xcode for iOS.

### Build an APK

```bash
flutter build apk --release
# → build/app/outputs/flutter-apk/app-release.apk
```

### Release builds on GitHub

Pushing a version tag builds the Android APK and an unsigned iOS IPA in GitHub Actions and attaches both to a GitHub Release:

```bash
git tag -a v2.1.0 -m "v2.1.0"
git push origin v2.1.0
```

See `.github/workflows/release-apk.yml`. Pushes to `claude/**` branches run the same builds and keep the files as workflow artifacts. The release is published once the Android build passes; if the iOS build fails (for example when no macOS runner is free), re-run the failed job in the Actions tab and the IPA is added to the same release.

- **Android:** the APK is signed with the debug key; add your own keystore before publishing to Google Play.
- **iOS:** the IPA is **not signed**, so an iPhone will not install it as-is. Sign it with an Apple ID (for example with Sideloadly or AltStore), or build from Xcode with your Apple Developer account. Publishing to the App Store or TestFlight needs a paid Apple Developer account and signing certificates.

### Build for iOS locally (macOS + Xcode)

```bash
flutter build ios --release          # needs a signing team set in Xcode
open ios/Runner.xcworkspace          # or run from Xcode
```

---

## 📂 Project Structure

```
lib/
├── core/
│   ├── app_state.dart     # Settings, saved words, history (persisted)
│   ├── strings.dart       # Thai / English UI text
│   ├── theme.dart         # Material 3 theme
│   └── tts.dart           # Text-to-speech service
├── data/
│   ├── dictionary_db.dart # Search, lookup, random words (SQLite)
│   └── models.dart        # WordEntry, Sense, WordHit
├── games/
│   ├── games_hub_page.dart  # Game list, level / XP / streak
│   ├── word_rain_game.dart  # Falling-bubble game
│   ├── spell_game.dart      # Letter-tile spelling game
│   ├── game_fx.dart         # Particles, shake, animated backgrounds
│   ├── game_over_sheet.dart # Countdown and results card
│   └── word_pool.dart       # Word/meaning supply for games
├── screens/
│   ├── home_shell.dart    # Bottom navigation
│   ├── search_page.dart   # Search, word of the day, recent searches
│   ├── word_detail_page.dart
│   ├── word_list_page.dart  # Saved words and history
│   ├── quiz_page.dart
│   └── settings_page.dart
├── widgets/common.dart
└── main.dart
```

---

## 📦 Version

**Current version: 2.1.0+4**

### Changelog

#### v2.1.0
- New floating pill navigation bar with animated selection
- App font changed to LINE Seed Sans TH (SIL OFL 1.1)
- iOS project added; CI builds an unsigned iOS IPA alongside the APK
- New **Games** tab with two animated 2D games, Word Rain and Spell It, alongside the quiz
- XP, levels and daily streak, shown on the home screen and games hub
- Modernised UX: greeting header, animated counters, staggered entrance animations, tab and page transitions, pressable cards
- Game results list missed words, which open the word page

#### v2.0.0
- Complete UI redesign with Material 3, bottom navigation, and dark mode
- Migrated to Flutter 3 / Dart 3 with null safety; new Android Gradle project and adaptive launcher icon
- New word detail page showing **all** meanings grouped by part of speech (v1 showed only the first)
- Fixed search: v1 matched word *endings* (`LIKE '%text'`) and showed 5 results; v2 matches word beginnings, ranks exact matches first, and shows up to 30 with previews
- Added database indexes for fast lookups
- New: word of the day, random word, tappable synonyms/antonyms, share, practice quiz, filter/sort lists, undo on delete, theme and accent colour, text size, speech speed, history toggle, reset data
- Removed GetX, GetStorage, clipboard, typeahead and sheet-localization dependencies
- Saved words and history from v1 are kept
- GitHub Actions workflow builds and releases the APK when a `v*` tag is pushed

#### v1.1.0
- Replace deprecated `FlatButton` / `RaisedButton` with `TextButton` / `ElevatedButton`
- Replace deprecated `FlatButton.icon` in drawer with `ListTile` (standard drawer pattern)
- Rename widget classes to follow Dart `UpperCamelCase` naming convention
- Add clear (✕) button to the search input field
- Improve empty states in History and Favorites with descriptive icons
- Add delete icon to swipe-to-dismiss background in History and Favorites
- Reduce excessive top padding on word result cards
- Remove unnecessary `new` keyword usage (Dart 2 style)
- Fix typo: `patttern` → `pattern`
- Update project description in `pubspec.yaml`

#### v1.0.0
- Initial release

---

## 📄 License

MIT License — see [LICENSE](LICENSE) for details.

© 2020 peemapod neamkur
