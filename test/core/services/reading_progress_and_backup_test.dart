import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:offline_bible/core/constants/app_constants.dart';
import 'package:offline_bible/core/services/backup_service.dart';
import 'package:offline_bible/core/services/reading_plan_service.dart';
import 'package:offline_bible/core/services/reading_progress_service.dart';
import 'package:offline_bible/core/services/storage_service.dart';

void main() {
  late Directory tempDir;
  late Box<dynamic> settingsBox;
  late Box<dynamic> highlightBox;
  late Box<dynamic> historyBox;
  late Box<dynamic> notesBox;
  late Box<dynamic> textsBox;
  late Box<dynamic> bookmarksBox;
  late Box<dynamic> readingPlansBox;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('progress_backup_test_');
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
  });

  tearDown(() async {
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

  group('ReadingProgressService', () {
    test('tracks read chapters by testament, book, and daily streak', () async {
      final day1 = DateTime(2026, 12, 24);
      final day2 = DateTime(2026, 12, 25);
      final day3 = DateTime(2026, 12, 26);

      await ReadingProgressService.markChapterRead('Genesis', 1, now: day1);
      await ReadingProgressService.markChapterRead('Genesis', 2, now: day2);
      await ReadingProgressService.markChapterRead('John', 3, now: day3);

      expect(ReadingProgressService.isChapterRead('Genesis', 1), isTrue);
      expect(ReadingProgressService.readCountForBook('Genesis'), 2);
      expect(ReadingProgressService.readCountForBook('John'), 1);

      final snap = ReadingProgressService.snapshot(now: day3);
      expect(snap.totalChaptersRead, 3);
      expect(snap.oldTestamentRead, 2);
      expect(snap.newTestamentRead, 1);
      expect(snap.currentStreak, 3);
      expect(snap.longestStreak, 3);
      expect(snap.recentDays.length, 14);
      expect(snap.recentDays.last.active, isTrue);

      // Streak stays alive on the next calendar day before reading today.
      final nextDaySnap = ReadingProgressService.snapshot(
        now: DateTime(2026, 12, 27),
      );
      expect(nextDaySnap.currentStreak, 3);

      // Missing a full calendar day resets current streak while preserving longest.
      final missedSnap = ReadingProgressService.snapshot(
        now: DateTime(2026, 12, 28),
      );
      expect(missedSnap.currentStreak, 0);
      expect(missedSnap.longestStreak, 3);
    });

    test('caps recent passage history to 8 entries newest first', () async {
      for (var ch = 1; ch <= 12; ch++) {
        await ReadingProgressService.recordRecentPassage('Psalms', ch);
      }
      final recent = ReadingProgressService.getRecentPassages();
      expect(recent.length, 8);
      expect(recent.first, 'Psalms:12');
      expect(recent.last, 'Psalms:5');
    });
  });

  group('Custom Reading Plans', () {
    test('creates, lists, looks up, and deletes a custom book plan', () async {
      final created = await ReadingPlanService.createCustomBookPlan(
        book: 'Psalms',
        chaptersPerDay: 5,
        title: 'Psalms in a Month',
      );
      expect(created.isCustom, isTrue);
      expect(created.totalDays, 30);
      expect(created.days.first.title, 'Psalms Chapters 1-5');
      expect(ReadingPlanService.getPlanById(created.id), isNotNull);

      await created.toggleDayCompletion(1);
      expect(created.isDayCompleted(1), isTrue);

      await ReadingPlanService.deleteCustomPlan(created.id);
      expect(ReadingPlanService.getPlanById(created.id), isNull);
    });
  });

  group('BackupService', () {
    test('exports, validates, merges, and replaces study data cleanly',
        () async {
      await notesBox.put('n1', {
        'verses': ['John:3:16'],
        'book': '[John:3:16]',
        'notes': 'Grace note',
        'stamp': '2026-12-26T00:00:00Z',
        'version': 'kjv',
        'tags': ['Study'],
      });
      await highlightBox.put('John:3:16', 2);
      await textsBox.put('John:3:16', {
        'text': 'For God so loved the world...',
        'color': 2,
        'version': 'kjv',
        'datetime': '2026-12-26T00:00:00Z',
      });
      await bookmarksBox.put('Psalms:23:1', {
        'book': 'Psalms',
        'chapter': 23,
        'verse': 1,
        'text': 'The LORD is my shepherd; I shall not want.',
        'version': 'kjv',
        'datetime': '2026-12-26T00:00:00Z',
      });
      await ReadingProgressService.markChapterRead('John', 3);
      await settingsBox.put('paragraphMode', true);
      await settingsBox.put('readerSurface', 'sepia');

      final exported = BackupService.exportToJsonString();
      final preview = BackupService.parseAndPreview(exported);
      expect(preview.notesCount, 1);
      expect(preview.highlightsCount, 1);
      expect(preview.bookmarksCount, 1);
      expect(preview.chaptersReadCount, 1);

      // Clear local data and seed one local note to verify merge keeps both.
      await notesBox.clear();
      await highlightBox.clear();
      await textsBox.clear();
      await bookmarksBox.clear();
      await readingPlansBox.clear();
      await notesBox.put('local_only', {
        'verses': ['Romans:8:28'],
        'book': '[Romans:8:28]',
        'notes': 'Local thought',
        'stamp': '2026-12-26T01:00:00Z',
      });

      await BackupService.restoreFromJson(
        exported,
        mode: BackupRestoreMode.merge,
      );
      expect(notesBox.length, 2);
      expect(highlightBox.get('John:3:16'), 2);
      expect(bookmarksBox.containsKey('Psalms:23:1'), isTrue);
      expect(ReadingProgressService.isChapterRead('John', 3), isTrue);
      expect(settingsBox.get('paragraphMode'), isTrue);
      expect(settingsBox.get('readerSurface'), 'sepia');

      // Replace mode clears local-only entries and leaves only the backup.
      await BackupService.restoreFromJson(
        exported,
        mode: BackupRestoreMode.replace,
      );
      expect(notesBox.length, 1);
      expect(notesBox.containsKey('local_only'), isFalse);
      expect(notesBox.containsKey('n1'), isTrue);
    });

    test('rejects invalid or unsupported backup JSON', () {
      expect(() => BackupService.parseAndPreview(''), throwsFormatException);
      expect(
        () => BackupService.parseAndPreview('not json'),
        throwsFormatException,
      );
      expect(
        () => BackupService.parseAndPreview('{"schemaVersion": 99}'),
        throwsFormatException,
      );
    });
  });
}
