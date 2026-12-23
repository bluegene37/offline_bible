import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_bible/features/bible/models/book_model.dart';
import 'package:offline_bible/features/bible/services/bible_data.dart';
import 'package:offline_bible/features/trivia/services/bible_trivia_quiz_service.dart';
import 'package:offline_bible/features/trivia/services/bible_trivia_service.dart';

// Gene - Dec, 20, 2026: unit and KJV asset tests for BibleTriviaService
void main() {
  group('BibleTriviaService.countWords', () {
    test('handles empty text, curly apostrophes, and en-dashes', () {
      expect(BibleTriviaService.countWords(''), 0);
      expect(BibleTriviaService.countWords('   \n\t  '), 0);
      expect(BibleTriviaService.countWords('Jesus wept.'), 2);
      expect(
          BibleTriviaService.countWords('Then were the king\u2019s scribes.'),
          5);
      expect(
        BibleTriviaService.countWords(
            'concerning Maher\u2013shalal\u2013hash\u2013baz.'),
        2,
      );
      expect(BibleTriviaService.countWords('... ---'), 0);
    });
  });

  group('BibleTriviaService.compute synthetic fixtures', () {
    test('returns null for empty BibleData', () {
      final data = BibleData.fromVerses(const <Book>[]);
      final snapshot = BibleTriviaService.compute(
        data,
        const <BookTitle>[],
        versionAbbrev: 'kjv',
      );
      expect(snapshot, isNull);
    });

    test(
        'computes odd middle chapter and verse, tie-breaking, and books without God',
        () {
      final titles = const <BookTitle>[
        BookTitle(testament: 'old', key: 'Genesis', val: ''),
        BookTitle(testament: 'old', key: 'Ruth', val: ''),
        BookTitle(testament: 'new', key: 'Jude', val: ''),
      ];
      final data = BibleData.fromVerses(const <Book>[
        Book(
            id: 'Gen',
            book: 'Genesis',
            chapter: 1,
            verse: 1,
            text: 'God spoke.'),
        Book(
            id: 'Gen',
            book: 'Genesis',
            chapter: 1,
            verse: 2,
            text: 'Alpha beta'),
        Book(id: 'Rut', book: 'Ruth', chapter: 1, verse: 1, text: 'Quiet.'),
        Book(
            id: 'Jud',
            book: 'Jude',
            chapter: 1,
            verse: 1,
            text: 'One two three.'),
        Book(
            id: 'Jud',
            book: 'Jude',
            chapter: 2,
            verse: 1,
            text: 'Alpha gamma delta.'),
      ]);

      final snapshot = BibleTriviaService.compute(
        data,
        titles,
        versionAbbrev: 'test',
      )!;
      final byId = <String, TriviaItem>{
        for (final item in snapshot.items) item.id: item,
      };

      expect(snapshot.overview.books, 3);
      expect(snapshot.overview.otBooks, 2);
      expect(snapshot.overview.ntBooks, 1);
      expect(snapshot.overview.chapters, 4);
      expect(snapshot.overview.verses, 5);

      expect(byId['shortest_verse']!.answer, 'Ruth 1:1');
      expect(byId['longest_verse']!.answer, 'Jude 2:1');
      // 5 verses -> single middle verse at index 2 (Ruth 1:1)
      expect(byId['middle_verse']!.answer, 'Ruth 1:1');
      expect(byId['middle_verse']!.primaryRef, isNotNull);
      // 4 chapters -> even middle chapters share center (Ruth 1 & Jude 1)
      expect(byId['middle_chapter']!.answer, 'Ruth 1 & Jude 1');
      expect(byId['middle_chapter']!.links.length, 2);
      expect(byId['books_without_god']!.answer, 'Ruth, Jude');
      expect(byId['single_chapter_books']!.answer, 'Genesis, Ruth');
      // Jude 2:1 is longest NT verse AND longest overall, so duplicate card is omitted
      expect(byId.containsKey('longest_nt_verse'), isFalse);
      // Ruth 1:1 is shortest OT verse AND shortest overall, so duplicate card is omitted
      expect(byId.containsKey('shortest_ot_verse'), isFalse);
    });
  });

  group('BibleTriviaService with bundled KJV assets', () {
    late BibleTriviaSnapshot snapshot;
    late Map<String, TriviaItem> byId;

    setUpAll(() {
      final rawVerses = jsonDecode(File('assets/kjv.json').readAsStringSync())
          as List<dynamic>;
      final rawTitles =
          jsonDecode(File('assets/booktitle.json').readAsStringSync())
              as List<dynamic>;
      final data = BibleData.fromFlatJson(rawVerses);
      final titles = rawTitles
          .map((dynamic e) => BookTitle.fromJson(e as Map<String, dynamic>))
          .toList(growable: false);

      snapshot = BibleTriviaService.compute(
        data,
        titles,
        versionAbbrev: 'kjv',
      )!;
      byId = <String, TriviaItem>{
        for (final item in snapshot.items) item.id: item,
      };
    });

    test('computes exact KJV overview counts', () {
      expect(snapshot.overview.books, 66);
      expect(snapshot.overview.otBooks, 39);
      expect(snapshot.overview.ntBooks, 27);
      expect(snapshot.overview.chapters, 1189);
      expect(snapshot.overview.otChapters, 929);
      expect(snapshot.overview.ntChapters, 260);
      expect(snapshot.overview.verses, 31102);
      expect(snapshot.overview.otVerses, 23145);
      expect(snapshot.overview.ntVerses, 7957);
      expect(snapshot.overview.words, 789814);
    });

    test('computes expected verse, chapter, book, and fun fact records', () {
      expect(byId['longest_verse']!.answer, 'Esther 8:9');
      expect(byId['longest_verse']!.metric, '90 words, 528 chars');

      expect(byId['shortest_verse']!.answer, 'John 11:35');
      expect(byId['shortest_verse']!.versePreview, 'Jesus wept.');

      expect(byId['longest_nt_verse']!.answer, 'Revelation 20:4');
      expect(byId['shortest_ot_verse']!.answer, '1 Chronicles 1:25');

      expect(byId['middle_verse']!.answer, 'Psalms 103:1-2');
      expect(byId['middle_verse']!.links.length, 2);

      expect(
          byId['longest_word']!.answer, 'Maher\u2013shalal\u2013hash\u2013baz');
      expect(byId['longest_word']!.metric, '18 letters');
      expect(byId['longest_word']!.detail, contains('Isaiah 8:1'));

      expect(byId['longest_chapter']!.answer, 'Psalms 119');
      expect(byId['longest_chapter']!.metric, '176 verses');

      expect(byId['shortest_chapter']!.answer, 'Psalms 117');
      expect(byId['shortest_chapter']!.metric, '2 verses');

      expect(byId['middle_chapter']!.answer, 'Psalms 117');
      expect(byId['middle_chapter']!.metric, 'Chapter 595 of 1,189');

      expect(
        byId['single_chapter_books']!
            .links
            .map((TriviaLink l) => l.label)
            .toList(),
        <String>['Obadiah', 'Philemon', '2 John', '3 John', 'Jude'],
      );

      expect(byId['longest_book_verses']!.answer, 'Psalms');
      // Whitespace word count keeps contractions and en-dashes intact, so
      // Psalms (42,682) narrowly edges out Jeremiah (42,654).
      expect(byId['longest_book_words']!.answer, 'Psalms');
      expect(byId['longest_book_words']!.metric, '42,682 words, 150 chapters');
      expect(byId['shortest_book_verses']!.answer, '2 John');
      expect(byId['shortest_book_words']!.answer, '3 John');
      expect(byId['shortest_book_words']!.metric, '294 words, 1 chapter');

      expect(
        byId['books_without_god']!
            .links
            .map((TriviaLink l) => l.label)
            .toList(),
        <String>['Esther', 'Song of Solomon'],
      );

      expect(byId['ezra_alphabet']!.metric, '25 of 26 letters');
      expect(byId['ezra_alphabet']!.detail, contains('J'));
      expect(byId['psalm_119_acrostic']!.answer, 'Psalms 119');
      expect(byId['psalm_136_refrain']!.metric, '26 verses');
      expect(byId['parallel_chapters']!.links.length, 2);
      expect(byId['methuselah_age']!.metric, '969 years');
      expect(byId['shortest_greek_verse']!.answer, '1 Thessalonians 5:16');

      // Gene - Dec, 23, 2026: verify the 12 added curated fun facts against bundled KJV
      expect(byId['parallel_psalms']!.answer, 'Psalms 14 & Psalms 53');
      expect(byId['parallel_psalms']!.metric, '7 & 6 verses');
      expect(byId['books_named_after_women']!.answer, 'Ruth & Esther');
      expect(byId['never_died']!.links.length, 2);
      expect(byId['youngest_king']!.metric, '7 years old');
      expect(byId['first_divine_question']!.answer, 'Genesis 3:9');
      expect(byId['first_recorded_song']!.answer, 'Exodus 15:1');
      expect(byId['lamentations_acrostics']!.metric, '22, 22, 66, 22 verses');
      expect(byId['proverbs_31_acrostic']!.answer, 'Proverbs 31:10-31');
      expect(byId['psalm_107_refrain']!.links.length, 4);
      expect(byId['first_miracle_of_jesus']!.answer, 'John 2:1-11');
      expect(byId['seven_i_am_statements']!.links.length, 7);
      expect(byId['longest_prayer_of_jesus']!.metric, '26 verses');
    });
  });

  // Gene - Dec, 23, 2026: validate bundled MIT trivia quiz dataset against kjv.json
  group('BibleTriviaQuizService', () {
    late BibleData kjvData;
    late List<TriviaQuizQuestion> questions;

    setUpAll(() {
      final rawVerses = jsonDecode(File('assets/kjv.json').readAsStringSync())
          as List<dynamic>;
      kjvData = BibleData.fromFlatJson(rawVerses);
      final rawQuiz = File('assets/bible_trivia.json').readAsStringSync();
      questions = BibleTriviaQuizService.parseJson(rawQuiz);
    });

    test('loads over 1,000 valid unique quiz questions backed by KJV', () {
      expect(questions.length, greaterThanOrEqualTo(1000));

      final ids = <String>{};
      final texts = <String>{};
      var otCount = 0;
      var ntCount = 0;

      for (final q in questions) {
        expect(ids.add(q.id), isTrue, reason: 'Duplicate id ${q.id}');
        expect(
          texts.add(q.question.toLowerCase()),
          isTrue,
          reason: 'Duplicate question ${q.question}',
        );
        expect(q.options.length, 4);
        expect(
          q.options.map((String o) => o.toLowerCase()).toSet().length,
          4,
          reason: 'Duplicate options in ${q.id}',
        );
        expect(q.answerIndex, inInclusiveRange(0, 3));
        expect(q.testament, anyOf('old', 'new'));
        if (q.testament == 'old') {
          otCount++;
        } else {
          ntCount++;
        }

        final verses = kjvData.chapterVerses(q.ref.book, q.ref.chapter);
        final exists = verses.any((Book v) => v.verse == q.ref.verse);
        expect(
          exists,
          isTrue,
          reason: 'Missing verse ${q.ref.label} for ${q.id}',
        );
      }

      expect(otCount, greaterThan(0));
      expect(ntCount, greaterThan(0));
    });

    test('filters questions by testament', () {
      final ot = BibleTriviaQuizService.filter(
        questions,
        QuizTestamentFilter.oldTestament,
      );
      final nt = BibleTriviaQuizService.filter(
        questions,
        QuizTestamentFilter.newTestament,
      );
      final all = BibleTriviaQuizService.filter(
        questions,
        QuizTestamentFilter.all,
      );

      expect(all.length, questions.length);
      expect(ot.length + nt.length, questions.length);
      expect(ot.every((TriviaQuizQuestion q) => q.testament == 'old'), isTrue);
      expect(nt.every((TriviaQuizQuestion q) => q.testament == 'new'), isTrue);
    });
  });
}
