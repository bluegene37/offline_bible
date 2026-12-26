import 'package:flutter_test/flutter_test.dart';
import 'package:offline_bible/features/bible/models/book_model.dart';
import 'package:offline_bible/features/bible/services/bible_data.dart';
import 'package:offline_bible/features/search/services/bible_search_index.dart';
import 'package:offline_bible/features/search/services/reference_parser.dart';

void main() {
  group('ReferenceParser', () {
    test('parses standard book, chapter, verse, and ranges', () {
      final single = ReferenceParser.parse('John 3:16');
      expect(single, isNotNull);
      expect(single!.book, 'John');
      expect(single.chapter, 3);
      expect(single.startVerse, 16);
      expect(single.endVerse, isNull);
      expect(single.label, 'John 3:16');

      final range = ReferenceParser.parse('1 Cor 13:4-7');
      expect(range, isNotNull);
      expect(range!.book, '1 Corinthians');
      expect(range.chapter, 13);
      expect(range.startVerse, 4);
      expect(range.endVerse, 7);
      expect(range.label, '1 Corinthians 13:4-7');

      final chapterOnly = ReferenceParser.parse('Ps 23');
      expect(chapterOnly, isNotNull);
      expect(chapterOnly!.book, 'Psalms');
      expect(chapterOnly.chapter, 23);
      expect(chapterOnly.startVerse, isNull);
      expect(chapterOnly.label, 'Psalms 23');
    });

    test(
        'supports Roman numerals, Song of Solomon aliases, and single-chapter shorthand',
        () {
      final roman = ReferenceParser.parse('II Tim 1:7');
      expect(roman, isNotNull);
      expect(roman!.book, '2 Timothy');
      expect(roman.chapter, 1);
      expect(roman.startVerse, 7);

      final song = ReferenceParser.parse('Song 2:1');
      expect(song, isNotNull);
      expect(song!.book, 'Song of Solomon');
      expect(song.chapter, 2);
      expect(song.startVerse, 1);

      final jude = ReferenceParser.parse('Jude 24');
      expect(jude, isNotNull);
      expect(jude!.book, 'Jude');
      expect(jude.chapter, 1);
      expect(jude.startVerse, 24);
    });

    test('rejects invalid chapter numbers and regular keyword phrases', () {
      expect(ReferenceParser.parse('Genesis 51'), isNull);
      expect(ReferenceParser.parse('faith hope love'), isNull);
      expect(ReferenceParser.parse(''), isNull);
    });
  });

  group('BibleSearchIndex', () {
    late BibleSearchIndex index;

    setUp(() {
      final data = BibleData.fromVerses(const [
        Book(
          id: '1',
          book: 'John',
          chapter: 3,
          verse: 16,
          text:
              'For God so loved the world, that he gave his only begotten Son.',
        ),
        Book(
          id: '2',
          book: '1 Corinthians',
          chapter: 13,
          verse: 13,
          text:
              'And now abideth faith, hope, charity, these three; but the greatest of these is charity.',
        ),
        Book(
          id: '3',
          book: 'John',
          chapter: 4,
          verse: 10,
          text: 'He would have given thee living water.',
        ),
        Book(
          id: '4',
          book: 'Romans',
          chapter: 6,
          verse: 23,
          text:
              'For the wages of sin is death; but the gift of God is eternal life.',
        ),
        Book(
          id: '5',
          book: 'Psalms',
          chapter: 96,
          verse: 1,
          text:
              'O sing unto the LORD a new song: sing unto the LORD, all the earth.',
        ),
      ]);
      index = BibleSearchIndex.build(data);
    });

    test('supports multi-word AND queries in any order', () {
      final results = index.search('charity faith hope');
      expect(results.length, 1);
      expect(results.first.verseKey, '1 Corinthians:13:13');
    });

    test('supports quoted exact phrases', () {
      final hit = index.search('"living water"');
      expect(hit.length, 1);
      expect(hit.first.verseKey, 'John:4:10');

      final miss = index.search('"water living"');
      expect(miss, isEmpty);
    });

    test('supports negated exclusions', () {
      final results = index.search('God -world');
      expect(results.length, 1);
      expect(results.first.verseKey, 'Romans:6:23');
    });

    test('distinguishes whole-word search from substring search', () {
      final substringMatches = index.search('sin', wholeWordsOnly: false);
      expect(substringMatches.length, 2); // sin + sing

      final wholeMatches = index.search('sin', wholeWordsOnly: true);
      expect(wholeMatches.length, 1);
      expect(wholeMatches.first.verseKey, 'Romans:6:23');
    });

    test('respects allowedBooks scope filter', () {
      final onlyJohn = index.search('God', allowedBooks: {'John'});
      expect(onlyJohn.length, 1);
      expect(onlyJohn.first.book, 'John');
    });
  });
}
