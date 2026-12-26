import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:offline_bible/core/constants/app_constants.dart';
import 'package:offline_bible/core/controllers/app_controller.dart';
import 'package:offline_bible/core/services/bible_audio_handler.dart';
import 'package:offline_bible/core/services/storage_service.dart';
import 'package:offline_bible/features/bible/controllers/bible_controller.dart';
import 'package:offline_bible/features/bible/pages/bible_page.dart';
import 'package:offline_bible/features/bible/services/bible_service.dart';
import 'package:offline_bible/features/bible/services/red_letter_service.dart';
import 'package:offline_bible/features/bible/services/verse_of_the_day_service.dart';
import 'package:offline_bible/features/bible/widgets/audio_settings_sheet.dart';
import 'package:offline_bible/features/bible/widgets/compare_sheet.dart';
import 'package:offline_bible/features/bible/widgets/quick_display_sheet.dart';
import 'package:offline_bible/features/bible/widgets/quick_picker_sheet.dart';
import 'package:offline_bible/features/bible/widgets/verse_card_sheet.dart';
import 'package:offline_bible/features/notes/controllers/notes_controller.dart';
import 'package:offline_bible/features/notes/pages/notes_page.dart';
import 'package:offline_bible/features/search/controllers/search_controller.dart';
import 'package:offline_bible/features/search/pages/search_page.dart';
import 'package:offline_bible/features/settings/widgets/backup_restore_sheet.dart';
import 'package:offline_bible/features/trivia/pages/trivia_page.dart';
import 'package:offline_bible/features/trivia/services/bible_trivia_quiz_service.dart';
import 'package:offline_bible/features/trivia/services/bible_trivia_service.dart';
import 'package:offline_bible/main.dart';

class _TestAudioHandler extends BibleAudioHandler {
  @override
  void setChapter({
    required List<String> verses,
    required String reference,
    required String version,
  }) {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> startFrom(int index) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Box<dynamic> settingsBox;
  late Box<dynamic> highlightBox;
  late Box<dynamic> historyBox;
  late Box<dynamic> notesBox;
  late Box<dynamic> textsBox;
  late Box<dynamic> bookmarksBox;
  late Box<dynamic> readingPlansBox;

  setUp(() async {
    Get.reset();
    tempDir = await Directory.systemTemp.createTemp('upgrades_widget_test_');
    Hive.init(tempDir.path);
    settingsBox =
        await Hive.openBox(AppConstants.settingsBox, bytes: Uint8List(0));
    highlightBox =
        await Hive.openBox(AppConstants.highlightBox, bytes: Uint8List(0));
    historyBox =
        await Hive.openBox(AppConstants.historyBox, bytes: Uint8List(0));
    notesBox = await Hive.openBox(AppConstants.notesBox, bytes: Uint8List(0));
    textsBox = await Hive.openBox(AppConstants.textsBox, bytes: Uint8List(0));
    bookmarksBox =
        await Hive.openBox(AppConstants.bookmarksBox, bytes: Uint8List(0));
    readingPlansBox =
        await Hive.openBox(AppConstants.readingPlansBox, bytes: Uint8List(0));

    StorageService.initForTesting(
      settingsBox: settingsBox,
      highlightBox: highlightBox,
      historyBox: historyBox,
      notesBox: notesBox,
      textsBox: textsBox,
      bookmarksBox: bookmarksBox,
      readingPlansBox: readingPlansBox,
    );

    Get.put<BibleAudioHandler>(_TestAudioHandler(), permanent: true);
    final appController = Get.put(AppController());
    Get.put(BibleController());
    Get.put(NotesController());
    if (!BibleService.isInitialized) {
      await BibleService.initialize(appController);
      await RedLetterService.load();
    }
  });

  tearDown(() async {
    Get.reset();
    await settingsBox.close();
    await highlightBox.close();
    await historyBox.close();
    await notesBox.close();
    await textsBox.close();
    await bookmarksBox.close();
    await readingPlansBox.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group(
      'Reader upgrades (Paragraph, Sepia/OLED, QuickPicker, Compare, VerseCard)',
      () {
    testWidgets(
        'BiblePage renders Paragraph mode and Sepia/OLED surfaces cleanly',
        (tester) async {
      final app = Get.find<AppController>();
      final bible = Get.find<BibleController>();
      await tester.runAsync(() => bible.loadChapter('John', 3));

      app.toggleParagraphMode(true);
      app.setReaderSurface('sepia');

      await tester.pumpWidget(
        GetMaterialApp(
          theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
          home: const BiblePage(bookTitle: 'John', chapter: 3),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      app.setReaderSurface('oled');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('QuickDisplaySheet toggles Reading Surface and Reading Layout',
        (tester) async {
      final app = Get.find<AppController>();
      await tester.pumpWidget(
        GetMaterialApp(
          theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
          home: const Scaffold(body: QuickDisplaySheet()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sepia'));
      await tester.pumpAndSettle();
      expect(app.readerSurface.value, 'sepia');

      await tester.tap(find.text('Paragraph'));
      await tester.pumpAndSettle();
      expect(app.paragraphMode.value, isTrue);
    });

    testWidgets(
        'QuickPickerSheet switches cleanly across Book, Chapter, and Verse tabs',
        (tester) async {
      final app = Get.find<AppController>();
      app.bookSelected.value = 'John';
      app.selectedChapter.value = 3;

      await tester.pumpWidget(
        GetMaterialApp(
          theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
          home: const Scaffold(body: QuickPickerSheet()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Book'), findsOneWidget);
      expect(find.text('Chapter'), findsOneWidget);
      expect(find.text('Verse'), findsOneWidget);

      await tester.tap(find.text('Book'));
      await tester.pumpAndSettle();
      expect(find.text('Genesis'), findsOneWidget);

      await tester.tap(find.text('Verse'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('CompareSheet displays active translation for selected verse',
        (tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
          home: const Scaffold(
            body: CompareSheet(verseKeys: ['John:3:16']),
          ),
        ),
      );
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Compare Translations'), findsOneWidget);
      expect(find.text('King James Version'), findsOneWidget);
    });

    testWidgets(
        'VerseCardSheet renders preview and switches styles without overflow',
        (tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
          home: const Scaffold(
            body: VerseCardSheet(
              verseText: 'For God so loved the world.',
              reference: 'John 3:16',
              versionLabel: 'kjv',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Share Verse Card'), findsOneWidget);
      expect(find.text('John 3:16 (KJV)'), findsOneWidget);

      await tester.ensureVisible(find.text('Portrait'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Portrait'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('Search, Audio, Backup, Highlights, and Trivia upgrades', () {
    testWidgets(
        'SearchPage shows instant Jump to John 3:16 card when typing reference',
        (tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
          home: const SearchPage(),
        ),
      );
      await tester.pumpAndSettle();

      final searchCtrl = Get.find<BibleSearchController>();
      searchCtrl.updateQuery('John 3:16');
      await tester.pumpAndSettle();

      expect(find.text('Jump to John 3:16'), findsOneWidget);
    });

    testWidgets('AudioSettingsSheet updates sleep timer and auto-advance',
        (tester) async {
      final bible = Get.find<BibleController>();
      await tester.pumpWidget(
        GetMaterialApp(
          theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
          home: const Scaffold(body: AudioSettingsSheet()),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('End of chapter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('End of chapter'));
      await tester.pumpAndSettle();
      expect(bible.sleepTimerRemainingSeconds.value, -1);

      await tester.ensureVisible(find.text('Off'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Off'));
      await tester.pumpAndSettle();
      expect(bible.sleepTimerRemainingSeconds.value, 0);
    });

    testWidgets('BackupRestoreSheet renders stats and validates bad JSON',
        (tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
          home: const Scaffold(body: BackupRestoreSheet()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Backup & Restore'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '{bad');
      await tester.tap(find.text('Inspect Backup'));
      await tester.pumpAndSettle();
      expect(find.text('Invalid JSON format.'), findsOneWidget);
    });

    testWidgets('HighlightsList filters by highlight color chip',
        (tester) async {
      final notesCtrl = Get.find<NotesController>();
      await highlightBox.put('John:3:16', 0);
      await textsBox.put('John:3:16', {
        'text': 'For God so loved the world',
        'color': 0,
        'version': 'kjv',
        'datetime': DateTime.now().toIso8601String(),
      });
      await highlightBox.put('Psalms:23:1', 1);
      await textsBox.put('Psalms:23:1', {
        'text': 'The LORD is my shepherd',
        'color': 1,
        'version': 'kjv',
        'datetime': DateTime.now().toIso8601String(),
      });
      notesCtrl.loadHighlights();
      notesCtrl.switchTab(1);

      await tester.pumpWidget(
        GetMaterialApp(
          theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
          home: const NotesPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Yellow (1)'), findsOneWidget);
      expect(find.text('Mint (1)'), findsOneWidget);

      await tester.tap(find.text('Mint (1)'));
      await tester.pumpAndSettle();
      expect(notesCtrl.filteredHighlights.length, 1);
      expect(notesCtrl.filteredHighlights.first['id'], 'Psalms:23:1');
    });

    testWidgets('TriviaPage 10-Q Sprint reaches Sprint Complete summary',
        (tester) async {
      final snapshot = BibleTriviaSnapshot(
        versionAbbrev: 'kjv',
        overview: const BibleOverviewStats(
          books: 66,
          otBooks: 39,
          ntBooks: 27,
          chapters: 1189,
          otChapters: 929,
          ntChapters: 260,
          verses: 31102,
          otVerses: 23145,
          ntVerses: 7957,
          words: 789814,
        ),
        items: const [],
      );
      const questions = [
        TriviaQuizQuestion(
          id: 'q1',
          question: 'Who built the ark?',
          options: ['Noah', 'Moses', 'David', 'Elijah'],
          answerIndex: 0,
          ref: VerseReference('Genesis', 6, 14),
          refLabel: 'Genesis 6:14',
          testament: 'old',
        ),
      ];

      await tester.pumpWidget(
        GetMaterialApp(
          theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
          home: TriviaPage(
            initialSnapshot: snapshot,
            initialQuizQuestions: questions,
            quizRandomSeed: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilterChip, 'Quiz'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('10-Q Sprint'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Moses'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Moses'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('See Results'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('See Results'));
      await tester.pumpAndSettle();

      expect(find.text('Sprint Complete'), findsOneWidget);
      expect(find.text('Review missed questions'), findsOneWidget);
    });

    testWidgets(
      'New study sheets render cleanly without overflow at 320x568 @ 1.5x scale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 568));
        tester.view.physicalSize = const Size(640, 1136);
        tester.view.devicePixelRatio = 2.0;
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(() async {
          await tester.binding.setSurfaceSize(null);
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });

        final sheets = <Widget>[
          const QuickDisplaySheet(),
          const CompareSheet(verseKeys: ['John:3:16']),
          const VerseCardSheet(
            verseText: 'For God so loved the world.',
            reference: 'John 3:16',
            versionLabel: 'kjv',
          ),
          const BackupRestoreSheet(),
          const AudioSettingsSheet(),
        ];

        for (final sheet in sheets) {
          await tester.pumpWidget(
            GetMaterialApp(
              theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
              home: Scaffold(body: sheet),
            ),
          );
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow in ${sheet.runtimeType}',
          );
        }
      },
    );
  });
}
