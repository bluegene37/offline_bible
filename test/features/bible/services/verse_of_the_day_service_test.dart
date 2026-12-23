import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_bible/core/services/home_widget_service.dart';
import 'package:offline_bible/features/bible/services/bible_data.dart';
import 'package:offline_bible/features/bible/services/verse_of_the_day_service.dart';

// Gene - Dec, 3, 2026: Unit tests for 365-day Verse of the Day schedule, payload, and tap parsing
void main() {
  late BibleData kjvData;

  setUpAll(() {
    final raw = File('assets/kjv.json').readAsStringSync();
    kjvData = BibleData.fromFlatJson(json.decode(raw) as List<dynamic>);
  });

  group('VerseOfTheDayService', () {
    test('has 365 unique references that exist in KJV and fit widget length',
        () {
      expect(VerseOfTheDayService.references.length, 365);
      expect(VerseOfTheDayService.references.toSet().length, 365);

      for (final ref in VerseOfTheDayService.references) {
        final verses = kjvData.chapterVerses(ref.book, ref.chapter);
        final match = verses.where((v) => v.verse == ref.verse).toList();
        expect(match, hasLength(1), reason: 'Missing ${ref.label} in kjv.json');
        final text = match.first.text.trim();
        expect(text, isNotEmpty, reason: 'Empty text for ${ref.label}');
        expect(text.length, lessThanOrEqualTo(280),
            reason: '${ref.label} is too long (${text.length} chars)');
      }
    });

    test('includes all 10 original Verse of the Day references', () {
      const originals = [
        VerseReference('John', 3, 16),
        VerseReference('Philippians', 4, 13),
        VerseReference('Psalms', 23, 1),
        VerseReference('Proverbs', 3, 5),
        VerseReference('Romans', 8, 28),
        VerseReference('Jeremiah', 29, 11),
        VerseReference('Isaiah', 41, 10),
        VerseReference('Matthew', 11, 28),
        VerseReference('2 Timothy', 1, 7),
        VerseReference('Joshua', 1, 9),
      ];
      for (final ref in originals) {
        expect(VerseOfTheDayService.references, contains(ref));
      }
    });

    test('covers 365 distinct verses in a non-leap year and wraps on leap day',
        () {
      final seen = <VerseReference>{};
      for (var i = 0; i < 365; i++) {
        final date = DateTime(2026, 1, 1 + i);
        seen.add(VerseOfTheDayService.referenceForDate(date));
      }
      expect(seen.length, 365);

      final leapEnd =
          VerseOfTheDayService.referenceForDate(DateTime(2024, 12, 31));
      expect(leapEnd, VerseOfTheDayService.references.first);
    });

    test('dayIndexForDate stays consecutive across DST transitions', () {
      final marBefore = DateTime(2026, 3, 7);
      final marSpring = DateTime(2026, 3, 8);
      final marAfter = DateTime(2026, 3, 9);
      expect(
        VerseOfTheDayService.dayIndexForDate(marSpring) -
            VerseOfTheDayService.dayIndexForDate(marBefore),
        1,
      );
      expect(
        VerseOfTheDayService.dayIndexForDate(marAfter) -
            VerseOfTheDayService.dayIndexForDate(marSpring),
        1,
      );

      final novBefore = DateTime(2026, 10, 31);
      final novFall = DateTime(2026, 11, 1);
      final novAfter = DateTime(2026, 11, 2);
      expect(
        VerseOfTheDayService.dayIndexForDate(novFall) -
            VerseOfTheDayService.dayIndexForDate(novBefore),
        1,
      );
      expect(
        VerseOfTheDayService.dayIndexForDate(novAfter) -
            VerseOfTheDayService.dayIndexForDate(novFall),
        1,
      );
    });

    test('buildWidgetPayload builds 61-day window and valid theme metadata',
        () {
      String? lookup(VerseReference ref) {
        for (final v in kjvData.chapterVerses(ref.book, ref.chapter)) {
          if (v.verse == ref.verse) return v.text;
        }
        return null;
      }

      final payload = VerseOfTheDayService.buildWidgetPayload(
        now: DateTime(2026, 12, 3, 10, 15),
        translation: 'kjv',
        themePref: 'light',
        isDark: false,
        colorThemeName: 'Sapphire',
        lightAccent: const Color(0xFF0F52BA),
        darkAccent: const Color(0xFFADC6FF),
        lightTint: const Color(0xFFE3ECFA),
        darkTint: const Color(0xFF242830),
        fontFamily: 'Lora',
        lookupText: lookup,
      );

      final entries = payload['entries'] as Map<String, Map<String, dynamic>>;
      expect(entries.length, 61);
      expect(entries.containsKey('2026-12-02'), isTrue);
      expect(entries.containsKey('2026-12-03'), isTrue);
      expect(entries.containsKey('2027-01-31'), isTrue);
      expect(payload['translation'], 'KJV');
      expect(payload['lightAccentHex'], '#0F52BA');
      expect(payload['darkAccentHex'], '#ADC6FF');
      expect(payload['isSerif'], isTrue);
      expect(payload['fallback'], isA<Map<String, dynamic>>());
      expect((payload['fallback'] as Map<String, dynamic>)['text'], isNotEmpty);

      final sansPayload = VerseOfTheDayService.buildWidgetPayload(
        now: DateTime(2026, 12, 3),
        translation: 'web',
        themePref: 'system',
        isDark: true,
        colorThemeName: 'Sapphire',
        lightAccent: const Color(0xFF0F52BA),
        darkAccent: const Color(0xFFADC6FF),
        lightTint: const Color(0xFFE3ECFA),
        darkTint: const Color(0xFF242830),
        fontFamily: 'Raleway',
        lookupText: lookup,
      );
      expect(sansPayload['isSerif'], isFalse);
    });
  });

  group('HomeWidgetService.parseRouteArguments', () {
    // Gene - Dec, 8, 2026: verify native home screen widget stays disabled until ready
    // test('keeps home widget disabled for release', () async {
    //   expect(HomeWidgetService.isEnabled, isFalse);
    //   expect(await HomeWidgetService.consumeInitialLaunchVerse(), isNull);
    // });
    // Gene - Dec, 23, 2026: verify home widget is enabled and fails safely in headless tests
    test('keeps home widget enabled and safe without native channel', () async {
      expect(HomeWidgetService.isEnabled, isTrue);
      expect(await HomeWidgetService.consumeInitialLaunchVerse(), isNull);
    });

    test('parses valid int and stringified route maps', () {
      expect(
        HomeWidgetService.parseRouteArguments({
          'book': 'John',
          'chapter': 3,
          'verse': 16,
        }),
        const VerseReference('John', 3, 16),
      );
      expect(
        HomeWidgetService.parseRouteArguments({
          'book': ' 1 Corinthians ',
          'chapter': '13',
          'verse': '4',
        }),
        const VerseReference('1 Corinthians', 13, 4),
      );
    });

    test('rejects invalid or incomplete route maps', () {
      expect(HomeWidgetService.parseRouteArguments(null), isNull);
      expect(HomeWidgetService.parseRouteArguments('bad'), isNull);
      expect(
        HomeWidgetService.parseRouteArguments({
          'book': '   ',
          'chapter': 1,
          'verse': 1,
        }),
        isNull,
      );
      expect(
        HomeWidgetService.parseRouteArguments({
          'book': 'John',
          'chapter': 0,
          'verse': 1,
        }),
        isNull,
      );
      expect(
        HomeWidgetService.parseRouteArguments({
          'book': 'John',
          'chapter': 3,
          'verse': -2,
        }),
        isNull,
      );
      expect(
        HomeWidgetService.parseRouteArguments({
          'book': 'John',
          'chapter': 'abc',
          'verse': 1,
        }),
        isNull,
      );
    });
  });
}
