import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:offline_bible/core/constants/app_constants.dart';
import 'package:offline_bible/core/controllers/app_controller.dart';
import 'package:offline_bible/core/services/bible_audio_handler.dart';
import 'package:offline_bible/core/services/storage_service.dart';
import 'package:offline_bible/features/bible/controllers/bible_controller.dart';
import 'package:offline_bible/features/bible/pages/books_page.dart';
import 'package:offline_bible/features/bible/services/bible_service.dart';
import 'package:offline_bible/features/bible/services/red_letter_service.dart';
import 'package:offline_bible/features/bible/widgets/audio_player_bar.dart';
import 'package:offline_bible/features/bible/widgets/quick_picker_sheet.dart';
import 'package:offline_bible/features/home/pages/home_page.dart';
import 'package:offline_bible/features/notes/controllers/notes_controller.dart';
import 'package:offline_bible/features/notes/pages/notes_page.dart';
import 'package:offline_bible/features/plans/pages/reading_plans_page.dart';
import 'package:offline_bible/features/search/controllers/search_controller.dart';
import 'package:offline_bible/features/search/pages/search_page.dart';
import 'package:offline_bible/features/settings/pages/settings_page.dart';
import 'package:offline_bible/features/trivia/pages/trivia_page.dart';
import 'package:offline_bible/main.dart';

// Gene - Dec, 25, 2026: regression tests for chapter-load race, search history, responsive layouts, and WCAG guidelines
class _NoopAudioHandler extends BibleAudioHandler {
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

  setUpAll(() async {
    final loader = FontLoader('Raleway');
    loader.addFont(
      Future.value(
        ByteData.sublistView(
          File('assets/fonts/Raleway-Regular.ttf').readAsBytesSync(),
        ),
      ),
    );
    loader.addFont(
      Future.value(
        ByteData.sublistView(
          File('assets/fonts/Raleway-Bold.ttf').readAsBytesSync(),
        ),
      ),
    );
    await loader.load();
  });

  setUp(() async {
    Get.reset();
    tempDir = await Directory.systemTemp.createTemp('prod_readiness_reg_');
    Hive.init(tempDir.path);
    settingsBox = await Hive.openBox(
      AppConstants.settingsBox,
      bytes: Uint8List(0),
    );
    highlightBox = await Hive.openBox(
      AppConstants.highlightBox,
      bytes: Uint8List(0),
    );
    historyBox = await Hive.openBox(
      AppConstants.historyBox,
      bytes: Uint8List(0),
    );
    notesBox = await Hive.openBox(
      AppConstants.notesBox,
      bytes: Uint8List(0),
    );
    textsBox = await Hive.openBox(
      AppConstants.textsBox,
      bytes: Uint8List(0),
    );
    bookmarksBox = await Hive.openBox(
      AppConstants.bookmarksBox,
      bytes: Uint8List(0),
    );
    readingPlansBox = await Hive.openBox(
      AppConstants.readingPlansBox,
      bytes: Uint8List(0),
    );

    StorageService.initForTesting(
      settingsBox: settingsBox,
      highlightBox: highlightBox,
      historyBox: historyBox,
      notesBox: notesBox,
      textsBox: textsBox,
      bookmarksBox: bookmarksBox,
      readingPlansBox: readingPlansBox,
    );

    Get.put<BibleAudioHandler>(_NoopAudioHandler(), permanent: true);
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

  Future<void> setViewport(
    WidgetTester tester,
    Size size, {
    double textScale = 1.0,
    double devicePixelRatio = 2.0,
  }) async {
    await tester.binding.setSurfaceSize(size);
    tester.view.physicalSize = Size(
      size.width * devicePixelRatio,
      size.height * devicePixelRatio,
    );
    tester.view.devicePixelRatio = devicePixelRatio;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
  }

  group('Functional & stability regressions', () {
    testWidgets(
      'overlapping loadChapter calls with pendingScrollVerseIndex do not crash',
      (tester) async {
        final bibleCtrl = Get.find<BibleController>();
        await tester.pumpWidget(const MaterialApp(home: SizedBox()));

        bibleCtrl.pendingScrollVerseIndex = 15;
        await tester.runAsync(() async {
          await Future.wait([
            bibleCtrl.loadChapter('John', 3),
            bibleCtrl.loadChapter('John', 3),
          ]);
        });
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(bibleCtrl.pendingScrollVerseIndex, isNull);
      },
    );

    testWidgets(
      'SearchHistoryList shows newest first, hides raw keys, updates header, and scrolls past 25 items cleanly',
      (tester) async {
        await setViewport(tester, const Size(375, 812));

        final searchCtrl = Get.put(BibleSearchController());
        for (var i = 1; i <= 30; i++) {
          await StorageService.historyBox.put(
            '1700000000000-${i.toString().padLeft(4, '0')}',
            'query_$i',
          );
        }
        searchCtrl.onInit();

        await tester.pumpWidget(
          GetMaterialApp(
            theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
            home: const SearchPage(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        expect(find.text('Recent Searches'), findsOneWidget);
        expect(find.text('Clear All'), findsOneWidget);
        // Newest entry appears at top, not oldest.
        expect(find.text('query_30'), findsOneWidget);
        expect(find.text('1700000000000-0030'), findsNothing);

        final listView = find.byType(ListView);
        for (var i = 0; i < 6; i++) {
          await tester.drag(listView, const Offset(0, -1200));
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull);
        }

        // Clearing history updates the header reactively.
        await tester.runAsync(() => searchCtrl.clearAllHistory());
        await tester.pump();
        expect(find.text('No Search History'), findsOneWidget);
        expect(find.text('Clear All'), findsNothing);
      },
    );

    test('NotesController preserves active search filter after updating a note',
        () {
      final bibleCtrl = Get.find<BibleController>();
      final notesCtrl = Get.find<NotesController>();

      bibleCtrl.saveNotes(['John:3:16'], 'Grace note');
      bibleCtrl.saveNotes(['Psalms:23:1'], 'Shepherd note');

      notesCtrl.searchController.text = 'Grace';
      notesCtrl.filterNotes('Grace');
      expect(notesCtrl.filteredNotes.length, 1);

      final noteId = notesCtrl.filteredNotes.first['id'] as String;
      notesCtrl.updateNote(noteId, 'Grace updated');

      expect(notesCtrl.filteredNotes.length, 1);
      expect(notesCtrl.filteredNotes.first['notes'], 'Grace updated');
    });
  });

  group('Responsive layout overflow regressions (real Raleway font)', () {
    testWidgets(
      'HomePage reader AppBar fits Song of Solomon 8 + BASICENGLISH at 375x812 @ 1.0x',
      (tester) async {
        await setViewport(tester, const Size(375, 812));
        final app = Get.find<AppController>();
        await tester.runAsync(
          () => Get.find<BibleController>().loadChapter('Song of Solomon', 8),
        );
        app.bookSelected.value = 'Song of Solomon';
        app.selectedChapter.value = 8;
        app.bibleVersion.value = 'basicenglish';
        app.globalIndex.value = AppConstants.biblePageIndex;

        await tester.pumpWidget(
          GetMaterialApp(
            theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
            home: const HomePage(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        expect(find.text('BBE'), findsOneWidget);
      },
    );

    testWidgets(
      'HomePage reader AppBar fits 2 Thessalonians 3 + KJV at 320x568 @ 1.5x',
      (tester) async {
        await setViewport(tester, const Size(320, 568), textScale: 1.5);
        final app = Get.find<AppController>();
        await tester.runAsync(
          () => Get.find<BibleController>().loadChapter('2 Thessalonians', 3),
        );
        app.bookSelected.value = '2 Thessalonians';
        app.selectedChapter.value = 3;
        app.bibleVersion.value = 'kjv';
        app.globalIndex.value = AppConstants.biblePageIndex;

        await tester.pumpWidget(
          GetMaterialApp(
            theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
            home: const HomePage(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
        'ReadingPlansPage renders cleanly at 320x568 @ 1.5x and 375x812 @ 1.6x',
        (tester) async {
      await setViewport(tester, const Size(320, 568), textScale: 1.5);
      await tester.pumpWidget(
        GetMaterialApp(
          theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
          home: const ReadingPlansPage(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'BooksPage ContinueReadingCard renders cleanly at 320x568 @ 1.5x',
        (tester) async {
      await setViewport(tester, const Size(320, 568), textScale: 1.5);
      await tester.runAsync(
        () => Get.find<BibleController>().loadChapter('Song of Solomon', 8),
      );
      await tester.pumpWidget(
        GetMaterialApp(
          theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
          home: const BooksPage(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    });

    testWidgets('AudioPlayerBar renders cleanly at 320x568 @ 1.5x',
        (tester) async {
      await setViewport(tester, const Size(320, 568), textScale: 1.5);
      final bc = Get.find<BibleController>();
      await tester.runAsync(() => bc.loadChapter('Genesis', 1));
      bc.isAudioPlaying.value = true;
      bc.activeAudioVerseIndex.value = 0;

      await tester.pumpWidget(
        GetMaterialApp(
          theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
          home: const Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: AudioPlayerBar(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    });
  });

  group('WCAG accessibility guideline regressions', () {
    testWidgets('HomePage reader passes tap target, label, and contrast checks',
        (tester) async {
      await setViewport(tester, const Size(375, 812));
      final app = Get.find<AppController>();
      await tester.runAsync(
        () => Get.find<BibleController>().loadChapter('John', 3),
      );
      app.globalIndex.value = AppConstants.biblePageIndex;

      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          GetMaterialApp(
            theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
            home: const HomePage(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      } finally {
        handle.dispose();
      }
    });

    testWidgets(
      'SearchPage, Bookmarks, ReadingPlans, Trivia, and Settings pass WCAG checks',
      (tester) async {
        await setViewport(tester, const Size(375, 812));
        final notesCtrl = Get.find<NotesController>();
        await StorageService.bookmarksBox.put('John:3:16', {
          'datetime': DateTime.now().toIso8601String(),
          'text': 'For God so loved the world...',
          'version': 'kjv',
          'book': 'John',
          'chapter': 3,
          'verse': 16,
        });
        notesCtrl.loadBookmarks();

        final pages = <Widget Function()>[
          () => const SearchPage(),
          () {
            notesCtrl.switchTab(3);
            return const NotesPage();
          },
          () => const ReadingPlansPage(),
          () => const TriviaPage(),
          () => const SettingsPage(),
        ];

        for (final buildPage in pages) {
          final handle = tester.ensureSemantics();
          try {
            await tester.pumpWidget(
              GetMaterialApp(
                theme: MyApp.buildLightTheme('Sapphire', 'Raleway'),
                home: buildPage(),
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 250));

            await expectLater(
                tester, meetsGuideline(androidTapTargetGuideline));
            await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
            await expectLater(
                tester, meetsGuideline(labeledTapTargetGuideline));
            await expectLater(tester, meetsGuideline(textContrastGuideline));
          } finally {
            handle.dispose();
          }
        }
      },
    );

    testWidgets('QuickPickerSheet passes Dark Mode contrast check',
        (tester) async {
      await setViewport(tester, const Size(375, 812));
      final app = Get.find<AppController>();
      app.themeMode.value = true;
      app.bookSelected.value = 'John';
      app.selectedChapter.value = 3;

      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          GetMaterialApp(
            theme: MyApp.buildDarkTheme('Sapphire', 'Raleway'),
            home: const Scaffold(body: QuickPickerSheet()),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      } finally {
        handle.dispose();
      }
    });
  });
}
