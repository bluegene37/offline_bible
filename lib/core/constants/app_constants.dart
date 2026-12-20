class AppConstants {
  static const String appName = 'Offline Bible';
  // Gene - Dec, 8, 2026: developer site label and URL shown in Settings About
  static const String developerWebsiteLabel = 'genexis.dev';
  static const String developerWebsiteUrl = 'https://genexis.dev';
  static const String defaultBibleVersion = 'kjv';
  static const String defaultBook = 'Genesis';
  static const int defaultChapter = 1;
  static const double defaultFontSize = 17.0;
  static const double minFontSize = 13.0;
  static const double maxFontSize = 30.0;
  static const double defaultLineHeight = 1.5;
  static const double minLineHeight = 1.2;
  static const double maxLineHeight = 2.0;
  static const String defaultFont = 'Raleway';
  // Gene - Nov, 27, 2026: Align default accent color key with AppColors.themeColors so ColorPicker shows an active selection on fresh install
  // static const String defaultColorTheme = 'Black';
  static const String defaultColorTheme = 'Sapphire';
  // Gene - Nov 05, 2026: Default theme preference set to light mode
  static const String defaultThemePref = 'light';

  // Database box names
  static const String settingsBox = 'settingsDB';
  static const String highlightBox = 'hiLightDB';
  static const String historyBox = 'searchHistoryDB';
  static const String notesBox = 'notesBoxDB';
  static const String textsBox = 'textsBoxDB';
  static const String bookmarksBox = 'bookmarksBoxDB';
  static const String readingPlansBox = 'readingPlansDB';

  // Navigation indices
  static const int booksPageIndex = 0;
  static const int chaptersPageIndex = 1;
  static const int biblePageIndex = 2;
  static const int plansPageIndex = 3;
  static const int searchPageIndex = 4;
  static const int notesPageIndex = 5;
  static const int settingsPageIndex = 6;
  // Gene - Dec, 20, 2026: add trivia page route index
  static const int triviaPageIndex = 7;

  // Curated reading fonts. Every name here must match a `family:` declared in
  // pubspec.yaml and backed by a .ttf in assets/fonts/, so the app never needs
  // the network to render text. Adding a name without its font file makes the
  // option silently fall back to the platform default.
  static const List<String> fontOptions = [
    // Serif faces first: they carry long passages better than sans.
    'Literata',
    'Merriweather',
    'EB Garamond',
    'Lora',
    'Quattrocento',
    'Lato',
    'Raleway',
    'Open Sans',
    // Accessibility faces. Atkinson Hyperlegible was designed by the Braille
    // Institute for low vision; OpenDyslexic weights letter bottoms to reduce
    // letter-swapping. Both belong in a reading app, not as novelties.
    'Atkinson Hyperlegible',
    'OpenDyslexic',
  ];
}
