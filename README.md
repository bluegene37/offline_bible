<div align="center">

<img src="branding/app_logo.png" alt="Offline Bible Logo" width="128" height="128" />

# Offline Bible

**A fast, elegant, and 100% offline Holy Bible app built with Flutter.**  
*Read, listen, search, and study Scripture anywhere — no internet required.*

[![CI Status](https://github.com/bluegene37/offline_bible/actions/workflows/ci.yml/badge.svg)](https://github.com/bluegene37/offline_bible/actions/workflows/ci.yml)
[![Release](https://github.com/bluegene37/offline_bible/actions/workflows/release.yml/badge.svg)](https://github.com/bluegene37/offline_bible/actions/workflows/release.yml)
[![Flutter Version](https://img.shields.io/badge/Flutter-3.24%2B-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart Version](https://img.shields.io/badge/Dart-3.5%2B-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform Compatibility](https://img.shields.io/badge/Platform-Android%20%7C%20iOS%20%7C%20macOS%20%7C%20Web-lightgrey.svg)](#-platform-support--download-matrix)

</div>

---

## 📖 Overview

**Offline Bible** is an open-source, zero-telemetry Bible application crafted for a distraction-free, privacy-first reading and devotional experience. The entire King James Version (all 66 books, 1,189 chapters, and 31,102 verses) is bundled directly within the app, allowing you to study anywhere — during commutes, in flight mode, or in remote regions.

---

## ✨ Features & Highlights

### ⚡ 100% Offline by Design
- **Complete KJV Canon**: All 66 books of the Old and New Testaments bundled directly in local JSON.
- **Zero Internet Required**: Read, search, take notes, and listen without cellular data or Wi-Fi.

### 🎧 Audio Bible (Text-to-Speech)
- **Verse-by-Verse Recitation**: High-quality natural text-to-speech with real-time synchronized highlighting.
- **Background & Lock-Screen Playback**: Seamless playback controls via Android foreground media service and iOS audio session.
<!-- Gene - Dec, 25, 2026: align feature details with shipped audio speeds, 8 highlight colors, trivia quiz, widgets, and Auto/Light/Dark themes -->
<!-- - **Adjustable Speed**: Fine-tune reading speed from `0.5x` up to `2.0x`. -->
<!-- Gene - Dec, 26, 2026: document 0.5x-2.0x audio speeds, pitch/voice controls, sleep timer, and chapter auto-advance -->
<!-- - **Adjustable Speed**: Choose reading speed between `0.75x`, `1.0x`, `1.25x`, and `1.5x`. -->
- **Full Playback Controls**: Choose speeds from `0.5x` to `2.0x`, adjust voice pitch, pick device voices, set a sleep timer (10 to 60 min or end of chapter), and auto-advance across chapters.

### 📝 Deep Study & Annotation Suite
<!-- Gene - Dec, 25, 2026: match the 8 shipped highlight colors -->
<!-- - **Multi-Color Highlights**: Mark verses in vivid colors (Yellow, Green, Blue, Pink, Orange) stored persistently. -->
- **Multi-Color Highlights**: Mark verses in 8 pastel colors (Yellow, Mint, Sky, Peach, Lavender, Rose, Jade, Cyan) stored locally, with color and text filters.
- **Tagged Verse Notes**: Write study notes linked to single or multi-verse passages, organize with custom tags, and jump back or share anytime.
- **Instant Bookmarks**: Pin and search passages to quickly return to your study point.
- **Translation Comparison**: View selected verses across all installed offline translations side by side with word-difference highlighting.
- **Shareable Verse Cards**: Render offline Scripture image cards in 6 styles and 3 aspect ratios using your chosen reading font.
- **Offline Backup & Restore**: Export your notes, highlights, bookmarks, reading plans, and progress as plain JSON and merge or restore anytime.
- **Red-Letter Edition**: Spoken words of Jesus Christ rendered in distinguished red text.
- **Cross-Reference Navigation**: Integrated scripture cross-reference index connecting related passages, with one-tap "Back to" passage history.

### 🔍 Lightning-Fast Search
- **Instant Keyword & Phrase Search**: Inverted offline word index supports multi-word queries, exact `"phrases"`, `-exclusions`, and whole-word matching.
- **Direct Reference Jump**: Type `John 3:16`, `1 Cor 13:4-7`, or `Ps 23` to jump straight to the passage with a live preview.
- **Scope & Book Filters**: Filter by All, Old Testament, New Testament, Current Book, and per-book match chips.
- **Search History**: Instant access to recent queries with one-tap clearing.

### 📅 Reading Plans, Streaks & Verse of the Day
- **8 Built-in & Custom Plans**: Structured schedules across Proverbs, Psalms, John, Romans, Acts, the Gospels, and Epistles, plus a custom book plan builder.
- **Reading Streaks & Progress**: Mark chapters read, track daily reading streaks, view 14-day activity, and monitor Old/New Testament completion across all 1,189 chapters.
<!-- Gene - Dec, 25, 2026: document shipped Verse of the Day widgets and Bible Trivia & Quiz, and match actual theme modes -->
<!-- - **Verse of the Day**: Curated daily inspiration with one-tap copy and social share.

### 🎨 Typography & OLED Theming
- **10 Bundled Fonts**: Carefully selected reading typefaces (Atkinson Hyperlegible, EB Garamond, Lato, Literata, Lora, Merriweather, OpenDyslexic, Open Sans, Quattrocento, Raleway).
- **Themes**: Pure Black (OLED battery saver), Dark, Light, Warm Sepia, and Midnight.
- **Reading Controls**: Adjustable font scale, line spacing, and continuous scroll or chapter pagination. -->
- **Verse of the Day & Home Screen Widgets**: 365-day daily verse rotation with copy, share, image card studio, and Android/iOS home screen widgets.
- **Bible Trivia & Offline Quiz**: Live translation stats, records, fun facts, and 1,100+ offline questions across Endless, 10-Question Sprint (with missed-question review), and Timed Blitz modes.

### Typography & Theming
- **10 Bundled Fonts**: Atkinson Hyperlegible, EB Garamond, Lato, Literata, Lora, Merriweather, OpenDyslexic, Open Sans, Quattrocento, and Raleway.
- **Themes & Reading Surfaces**: Auto (system), Light, and Dark modes paired with 12 accent themes plus Default, Warm Sepia, and OLED Black reader surfaces.
- **Reading Controls**: Verse-by-verse or continuous Paragraph mode, cross-book chapter navigation, 3-step Book/Chapter/Verse quick picker with recent history, desktop keyboard shortcuts, font size (13 to 30 pt), line spacing (1.2 to 2.0), and keep-screen-on toggle.

### 🌐 Optional Translation Manager
- Download additional public-domain translations on-demand via the getbible API.

---

## 📦 Platform Support & Download Matrix

| Platform | Distribution Channel | Format | Status |
| :--- | :--- | :--- | :--- |
| **Android** | [Google Play Store](#) / [GitHub Releases](https://github.com/bluegene37/offline_bible/releases) | `.aab` / `.apk` | [![Android](https://img.shields.io/badge/Android-SDK%2026%2B-green.svg?logo=android)]() |
<!-- Gene - Dec, 25, 2026: match actual iOS 15.0+ deployment target in Podfile and Xcode project -->
<!-- | **iOS** | [Apple App Store](#) / TestFlight | `.ipa` / `.xcarchive` | [![iOS](https://img.shields.io/badge/iOS-12.0%2B-black.svg?logo=apple)]() | -->
| **iOS** | [Apple App Store](#) / TestFlight | `.ipa` / `.xcarchive` | [![iOS](https://img.shields.io/badge/iOS-15.0%2B-black.svg?logo=apple)]() |
| **macOS** | [GitHub Releases](https://github.com/bluegene37/offline_bible/releases) | `.zip` | [![macOS](https://img.shields.io/badge/macOS-10.15%2B-lightgrey.svg?logo=apple)]() |
| **Web** | [Static PWA Hosting](#) | Web Bundle | [![Web](https://img.shields.io/badge/Web-PWA%20Ready-orange.svg?logo=googlechrome)]() |

---

## ⌨️ CLI & Developer Command Cheat Sheet

| Task | Command |
| :--- | :--- |
| **Install Dependencies** | `flutter pub get` |
| **Code Formatting** | `dart format .` (or check with `dart format --output=none --set-exit-if-changed .`) |
| **Static Analysis** | `flutter analyze --fatal-infos` |
| **Run Unit & Widget Tests** | `flutter test` |
| **Generate Icons & Splash** | `dart run flutter_launcher_icons && dart run flutter_native_splash:create` |
| **Build Android App Bundle** | `flutter build appbundle --release --obfuscate --split-debug-info=build/symbols/android` |
| **Build Android APK** | `flutter build apk --release --obfuscate --split-debug-info=build/symbols/android` |
| **Build iOS Archive** | `flutter build ipa --release --obfuscate --split-debug-info=build/symbols/ios` |
| **Build macOS App** | `flutter build macos --release --obfuscate --split-debug-info=build/symbols/macos` |
| **Build Web Bundle** | `flutter build web --release` |

---

## 🛠️ Local Development & Setup

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`>= 3.24.0`)
- [Dart SDK](https://dart.dev/get-dart) (`>= 3.5.0`)
- OpenJDK 21 (for Android compilation)
- Xcode 15+ (for iOS/macOS compilation)

### Getting Started
```bash
# 1. Clone the repository
git clone https://github.com/bluegene37/offline_bible.git
cd offline_bible

# 2. Fetch packages
flutter pub get

# 3. Verify toolchain health
flutter doctor

# 4. Run test suite
flutter test

# 5. Launch the application
flutter run
```

---

## 📁 Repository Structure

```
offline_bible/
├── .github/
│   ├── workflows/             # CI (ci.yml) & Release (release.yml) Actions
│   └── ISSUE_TEMPLATE/        # GitHub issue & PR templates
├── android/                   # Android native wrapper & Gradle configuration
├── assets/                    # Bundled Scripture JSON, cross references, and OFL fonts
│   ├── fonts/                 # 10 bundled offline reading typefaces
│   ├── kjv.json               # Complete 66-book King James Version index
│   └── red_letter.json        # Words of Christ ranges
├── branding/                  # Vector SVG logo sources and icon generators
├── ios/                       # iOS native wrapper, Info.plist, and Xcode project
├── lib/
│   ├── core/                  # Global controllers, themes, TTS service, Hive storage
│   ├── features/
│   │   ├── bible/             # Bible reading pages, verse selection, audio toolbar
│   │   ├── home/              # Main dashboard and continue-reading tile
│   │   ├── navigation/        # Bottom navigation bar
│   │   ├── notes/             # Highlights, bookmarks, and note editor
│   │   ├── plans/             # Reading plans and progress trackers
│   │   ├── search/            # Full-text Scripture search engine
│   │   └── settings/          # Font scaling, themes, and version manager
│   └── main.dart              # Application entry point & Hive initialization
├── macos/                     # macOS desktop platform wrapper
├── store/                     # Store listings, metadata, and description copy
├── test/                      # Unit, widget, and service test suite
└── web/                       # Web platform shell & PWA manifest
```

---

## 🛡️ Privacy & Security

Offline Bible is **100% offline-first**:
- 🔒 **Zero Data Collection**: No telemetry, analytics, tracking, or crash logging SDKs.
- 📱 **Local-Only Storage**: All user notes, highlights, and reading stats are stored locally in Hive CE.
- 🌐 **Minimal Network Footprint**: Network access is only used if you explicitly trigger an additional translation download from `api.getbible.net`.

<!-- Gene - Dec, 25, 2026: replace broken SECURITY.md and CONTRIBUTING.md links with existing privacy policy and issue link -->
<!-- See [SECURITY.md](SECURITY.md) for vulnerability reporting and our privacy disclosure.

---

## 🤝 Contributing

Contributions are welcome! Please check out [CONTRIBUTING.md](CONTRIBUTING.md) for development setup, branching guidelines, commit conventions, and pull request procedures. -->
See [store/privacy_policy.md](store/privacy_policy.md) for the full privacy policy.

---

## Contributing

Bug reports and pull requests are welcome. Run `dart format --output=none --set-exit-if-changed .`, `flutter analyze --fatal-infos`, and `flutter test` before opening a PR.

---

## 📜 License & Acknowledgements

- **Code & Application**: Released under the [MIT License](LICENSE).
- **Scripture Text**: Rights in the Authorized (King James) Version in the United Kingdom are vested in the Crown. Published by permission of the Crown's patentee, Cambridge University Press.
- **Typography**: Bundled fonts are licensed under the [SIL Open Font License 1.1](assets/fonts/OFL.txt).
<!-- Gene - Dec, 23, 2026: credit open-source quiz questions bundled in assets/bible_trivia.json -->
- **Bible Trivia Quiz**: Adapted from [samuel-adekunle/bible-quiz](https://github.com/samuel-adekunle/bible-quiz) (MIT License, Copyright (c) 2026 Samuel Adekunle).
