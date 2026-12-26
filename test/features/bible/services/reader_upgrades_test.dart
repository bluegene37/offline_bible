import 'package:flutter_test/flutter_test.dart';
import 'package:offline_bible/features/bible/services/bible_service.dart';
import 'package:offline_bible/features/bible/services/translation_compare_service.dart';
import 'package:offline_bible/features/bible/widgets/audio_settings_sheet.dart';

void main() {
  group('Cross-book chapter navigation', () {
    test('crosses from last chapter of a book to chapter 1 of next book', () {
      final afterGenesis = BibleService.nextChapterOf('Genesis', 50);
      expect(afterGenesis, isNotNull);
      expect(afterGenesis!.book, 'Exodus');
      expect(afterGenesis.chapter, 1);

      final otToNt = BibleService.nextChapterOf('Malachi', 4);
      expect(otToNt, isNotNull);
      expect(otToNt!.book, 'Matthew');
      expect(otToNt.chapter, 1);

      expect(BibleService.nextChapterOf('Revelation', 22), isNull);
    });

    test('crosses backwards from chapter 1 to last chapter of previous book',
        () {
      final beforeExodus = BibleService.previousChapterOf('Exodus', 1);
      expect(beforeExodus, isNotNull);
      expect(beforeExodus!.book, 'Genesis');
      expect(beforeExodus.chapter, 50);

      final beforeMatthew = BibleService.previousChapterOf('Matthew', 1);
      expect(beforeMatthew, isNotNull);
      expect(beforeMatthew!.book, 'Malachi');
      expect(beforeMatthew.chapter, 4);

      expect(BibleService.previousChapterOf('Genesis', 1), isNull);
    });
  });

  group('TranslationCompareService.computeWordDiff', () {
    test('marks words that differ from the primary translation', () {
      final tokens = TranslationCompareService.computeWordDiff(
        'For God so loved the world',
        'For God loved the earth deeply',
      );
      final diffWords =
          tokens.where((t) => t.isDifferent).map((t) => t.text).toList();
      expect(diffWords, containsAll(['earth', 'deeply']));
      expect(diffWords, isNot(contains('God')));
      expect(diffWords, isNot(contains('loved')));
    });
  });

  group('AudioSettingsSheet.formatSleepTimer', () {
    test('formats end-of-chapter and mm:ss countdowns cleanly', () {
      expect(AudioSettingsSheet.formatSleepTimer(-1), 'Ch end');
      expect(AudioSettingsSheet.formatSleepTimer(95), '1:35');
      expect(AudioSettingsSheet.formatSleepTimer(600), '10:00');
    });
  });
}
