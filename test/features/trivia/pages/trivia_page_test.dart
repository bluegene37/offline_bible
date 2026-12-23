import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:offline_bible/core/constants/app_constants.dart';
import 'package:offline_bible/core/controllers/app_controller.dart';
import 'package:offline_bible/core/services/storage_service.dart';
import 'package:offline_bible/features/bible/services/verse_of_the_day_service.dart';
import 'package:offline_bible/features/trivia/pages/trivia_page.dart';
import 'package:offline_bible/features/trivia/services/bible_trivia_quiz_service.dart';
import 'package:offline_bible/features/trivia/services/bible_trivia_service.dart';

// Gene - Dec, 20, 2026: widget tests for TriviaPage filtering, actions, and narrow layouts
BibleTriviaSnapshot _sampleSnapshot() {
  final longVerse = List<String>.filled(
    18,
    'Then were the scribes called at that time unto every province',
  ).join(' ');

  return BibleTriviaSnapshot(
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
    items: <TriviaItem>[
      TriviaItem(
        id: 'longest_verse',
        category: TriviaCategory.verses,
        title: 'Longest Verse',
        answer: 'Esther 8:9',
        metric: '90 words, 528 chars',
        detail: 'Longest verse in KJV by character and word count.',
        versePreview: longVerse,
        primaryRef: const VerseReference('Esther', 8, 9),
      ),
      const TriviaItem(
        id: 'shortest_verse',
        category: TriviaCategory.verses,
        title: 'Shortest Verse',
        answer: 'John 11:35',
        metric: '2 words, 11 chars',
        detail: 'Shortest verse in KJV by word count.',
        versePreview: 'Jesus wept.',
        primaryRef: VerseReference('John', 11, 35),
      ),
      const TriviaItem(
        id: 'longest_book_verses',
        category: TriviaCategory.books,
        title: 'Longest Book (by Verses)',
        answer: 'Psalms',
        metric: '2,461 verses, 150 chapters',
        detail: 'Book with the most verses in this translation.',
        primaryRef: VerseReference('Psalms', 1, 1),
      ),
      const TriviaItem(
        id: 'books_without_god',
        category: TriviaCategory.books,
        title: 'Books Without the Word "God"',
        answer: 'Esther, Song of Solomon',
        metric: '2 books',
        detail: 'None of the verses in these books use the word "God" in KJV.',
        links: <TriviaLink>[
          TriviaLink(label: 'Esther', ref: VerseReference('Esther', 1, 1)),
          TriviaLink(
            label: 'Song of Solomon',
            ref: VerseReference('Song of Solomon', 1, 1),
          ),
        ],
      ),
      const TriviaItem(
        id: 'ezra_alphabet',
        category: TriviaCategory.facts,
        title: 'Almost Every Letter of the Alphabet',
        answer: 'Ezra 7:21',
        metric: '25 of 26 letters',
        detail: 'Missing only J in KJV.',
        versePreview: 'And I, even I Artaxerxes the king...',
        primaryRef: VerseReference('Ezra', 7, 21),
      ),
    ],
  );
}

// Gene - Dec, 23, 2026: small quiz fixture for widget tests
List<TriviaQuizQuestion> _sampleQuizQuestions() {
  return const <TriviaQuizQuestion>[
    TriviaQuizQuestion(
      id: 'q1',
      question: 'Which city had walls that fell down after Joshua marched?',
      options: <String>['Bethel', 'Jericho', 'Hebron', 'Shiloh'],
      answerIndex: 1,
      ref: VerseReference('Joshua', 6, 20),
      refLabel: 'Joshua 6:20',
      testament: 'old',
    ),
    TriviaQuizQuestion(
      id: 'q2',
      question: 'Where did Jesus perform his first recorded miracle?',
      options: <String>['Cana', 'Nazareth', 'Bethany', 'Capernaum'],
      answerIndex: 0,
      ref: VerseReference('John', 2, 11),
      refLabel: 'John 2:11',
      testament: 'new',
    ),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TriviaPage', () {
    late Directory tempDir;
    late Box<dynamic> settingsBox;
    late Box<dynamic> historyBox;

    setUp(() async {
      Get.reset();
      tempDir = await Directory.systemTemp.createTemp('trivia_page_test_');
      Hive.init(tempDir.path);
      // Gene - Dec, 23, 2026: use an in-memory settings box so Hive writes never stall in FakeAsync teardown
      // settingsBox = await Hive.openBox(AppConstants.settingsBox);
      settingsBox = await Hive.openBox(
        AppConstants.settingsBox,
        bytes: Uint8List(0),
      );
      historyBox = await Hive.openBox(AppConstants.historyBox);
      StorageService.initForTesting(
        settingsBox: settingsBox,
        historyBox: historyBox,
      );
      Get.put(AppController());
    });

    tearDown(() async {
      Get.reset();
      await settingsBox.close();
      await historyBox.close();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<void> scrollListTo(WidgetTester tester, Finder target) async {
      final listScrollable = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      for (var i = 0; i < 40 && target.evaluate().isEmpty; i++) {
        final next = (listScrollable.position.pixels + 220).clamp(
          0.0,
          listScrollable.position.maxScrollExtent,
        );
        listScrollable.position.jumpTo(next);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (next >= listScrollable.position.maxScrollExtent) break;
      }
      if (target.evaluate().isNotEmpty) {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
      }
    }

    testWidgets('renders overview stats and supports light and dark themes',
        (WidgetTester tester) async {
      final snapshot = _sampleSnapshot();

      await tester.pumpWidget(
        GetMaterialApp(
          theme: ThemeData.light(useMaterial3: true),
          home: TriviaPage(initialSnapshot: snapshot),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Bible Trivia'), findsOneWidget);
      expect(find.text('KJV'), findsOneWidget);
      expect(find.text('66'), findsOneWidget);
      expect(find.text('1,189'), findsOneWidget);
      expect(find.text('31,102'), findsOneWidget);
      expect(find.text('789,814'), findsOneWidget);
      await scrollListTo(tester, find.text('Longest Verse'));
      expect(find.text('Longest Verse'), findsOneWidget);

      await tester.pumpWidget(
        GetMaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: TriviaPage(initialSnapshot: snapshot),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // Gene - Dec, 23, 2026: scroll back to the top after checking the light-mode card
      tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      expect(find.text('Bible Trivia'), findsOneWidget);
    });

    testWidgets('filters items when selecting category chips',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          home: TriviaPage(initialSnapshot: _sampleSnapshot()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilterChip, 'Books'));
      await tester.pumpAndSettle();
      expect(find.text('789,814'), findsNothing);
      expect(find.text('Longest Book (by Verses)'), findsOneWidget);
      expect(find.text('Longest Verse'), findsNothing);

      await tester.tap(find.widgetWithText(FilterChip, 'Fun Facts'));
      await tester.pumpAndSettle();
      expect(find.text('Almost Every Letter of the Alphabet'), findsOneWidget);
      expect(find.text('Longest Book (by Verses)'), findsNothing);

      await tester.tap(find.widgetWithText(FilterChip, 'Verses'));
      await tester.pumpAndSettle();
      expect(find.text('Longest Verse'), findsOneWidget);
      expect(find.text('Shortest Verse'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'All'));
      await tester.pumpAndSettle();
      expect(find.text('789,814'), findsOneWidget);
    });

    testWidgets('toggles long verse preview expansion',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          home: TriviaPage(initialSnapshot: _sampleSnapshot()),
        ),
      );
      await tester.pumpAndSettle();

      await scrollListTo(tester, find.text('Show full verse'));
      expect(find.text('Show full verse'), findsOneWidget);

      await tester.tap(find.text('Show full verse'));
      await tester.pumpAndSettle();
      expect(find.text('Show less'), findsOneWidget);

      await tester.tap(find.text('Show less'));
      await tester.pumpAndSettle();
      expect(find.text('Show full verse'), findsOneWidget);
    });

    testWidgets('invokes onOpenReference for Read button and link chips',
        (WidgetTester tester) async {
      final openedRefs = <VerseReference>[];

      await tester.pumpWidget(
        GetMaterialApp(
          home: TriviaPage(
            initialSnapshot: _sampleSnapshot(),
            onOpenReference: openedRefs.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Gene - Dec, 23, 2026: defer .first until after scrolling so lazy ListView builds the card
      final readButton = find.widgetWithText(TextButton, 'Read');
      await scrollListTo(tester, readButton);
      await tester.tap(readButton.first);
      await tester.pumpAndSettle();
      expect(
          openedRefs, <VerseReference>[const VerseReference('Esther', 8, 9)]);

      await scrollListTo(
        tester,
        find.widgetWithText(ActionChip, 'Song of Solomon'),
      );
      await tester.tap(find.widgetWithText(ActionChip, 'Song of Solomon'));
      await tester.pumpAndSettle();
      expect(
        openedRefs.last,
        const VerseReference('Song of Solomon', 1, 1),
      );
    });

    testWidgets('renders without overflow at 320px width and 1.6x text scale',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        GetMaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(1.6),
            ),
            child: TriviaPage(initialSnapshot: _sampleSnapshot()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await scrollListTo(
          tester, find.text('Almost Every Letter of the Alphabet'));
      expect(tester.takeException(), isNull);
      expect(find.text('Almost Every Letter of the Alphabet'), findsOneWidget);
    });

    // Gene - Dec, 23, 2026: test quiz entry CTA, answering, filtering, and narrow layout
    testWidgets('opens quiz from Start Quiz button and tracks score and streak',
        (WidgetTester tester) async {
      final openedRefs = <VerseReference>[];

      await tester.pumpWidget(
        GetMaterialApp(
          home: TriviaPage(
            initialSnapshot: _sampleSnapshot(),
            initialQuizQuestions: _sampleQuizQuestions(),
            quizRandomSeed: 7,
            onOpenReference: openedRefs.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await scrollListTo(tester, find.text('Start Quiz'));
      await tester.tap(find.text('Start Quiz'));
      await tester.pumpAndSettle();

      expect(find.text('2 questions'), findsOneWidget);
      expect(find.text('0 / 0'), findsOneWidget);

      final isFirstOt = find.text('Jericho').evaluate().isNotEmpty;
      final correctOpt = isFirstOt ? 'Jericho' : 'Cana';
      final expectedRef = isFirstOt
          ? const VerseReference('Joshua', 6, 20)
          : const VerseReference('John', 2, 11);

      await scrollListTo(tester, find.text(correctOpt));
      await tester.tap(find.text(correctOpt));
      await tester.pumpAndSettle();

      expect(find.text('1 / 1'), findsOneWidget);
      expect(find.text('1'), findsNWidgets(2));

      await scrollListTo(tester, find.text('Read in Bible'));
      await tester.tap(find.text('Read in Bible'));
      await tester.pumpAndSettle();
      expect(openedRefs, <VerseReference>[expectedRef]);

      await scrollListTo(tester, find.text('Next Question'));
      await tester.tap(find.text('Next Question'));
      await tester.pumpAndSettle();

      final secondWrongOpt = isFirstOt ? 'Nazareth' : 'Bethel';
      await scrollListTo(tester, find.text(secondWrongOpt));
      await tester.tap(find.text(secondWrongOpt));
      await tester.pumpAndSettle();

      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('filters quiz questions by Old and New Testament',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          home: TriviaPage(
            initialSnapshot: _sampleSnapshot(),
            initialQuizQuestions: _sampleQuizQuestions(),
            quizRandomSeed: 3,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilterChip, 'Quiz'));
      await tester.pumpAndSettle();
      expect(find.text('2 questions'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Old Testament'));
      await tester.pumpAndSettle();
      expect(find.text('1 question'), findsOneWidget);
      expect(find.text('Jericho'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'New Testament'));
      await tester.pumpAndSettle();
      expect(find.text('1 question'), findsOneWidget);
      expect(find.text('Cana'), findsOneWidget);
    });

    testWidgets('renders quiz mode without overflow at 320px and 1.6x scale',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        GetMaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(1.6),
            ),
            child: TriviaPage(
              initialSnapshot: _sampleSnapshot(),
              initialQuizQuestions: _sampleQuizQuestions(),
              quizRandomSeed: 7,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilterChip, 'Quiz'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final answerLabel =
          find.text('Jericho').evaluate().isNotEmpty ? 'Jericho' : 'Cana';
      await scrollListTo(tester, find.text(answerLabel));
      expect(tester.takeException(), isNull);

      await tester.tap(find.text(answerLabel));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await scrollListTo(tester, find.text('Next Question'));
      expect(tester.takeException(), isNull);
    });
  });
}
