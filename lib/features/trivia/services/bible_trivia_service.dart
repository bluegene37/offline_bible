import 'package:intl/intl.dart';

import '../../bible/models/book_model.dart';
import '../../bible/services/bible_data.dart';
import '../../bible/services/bible_service.dart';
import '../../bible/services/verse_of_the_day_service.dart';

// Gene - Dec, 20, 2026: compute live Bible stats, records, and curated facts from loaded data
// enum TriviaCategory {
//   all,
//   verses,
//   chapters,
//   books,
//   facts;
//
//   String get label {
//     switch (this) {
//       case TriviaCategory.all:
//         return 'All';
//       case TriviaCategory.verses:
//         return 'Verses';
//       case TriviaCategory.chapters:
//         return 'Chapters';
//       case TriviaCategory.books:
//         return 'Books';
//       case TriviaCategory.facts:
//         return 'Fun Facts';
//     }
//   }
// }
// Gene - Dec, 23, 2026: add Quiz tab for bundled multiple-choice trivia questions
enum TriviaCategory {
  all,
  quiz,
  verses,
  chapters,
  books,
  facts;

  String get label {
    switch (this) {
      case TriviaCategory.all:
        return 'All';
      case TriviaCategory.quiz:
        return 'Quiz';
      case TriviaCategory.verses:
        return 'Verses';
      case TriviaCategory.chapters:
        return 'Chapters';
      case TriviaCategory.books:
        return 'Books';
      case TriviaCategory.facts:
        return 'Fun Facts';
    }
  }
}

class TriviaLink {
  final String label;
  final VerseReference ref;

  const TriviaLink({
    required this.label,
    required this.ref,
  });
}

class BibleOverviewStats {
  final int books;
  final int otBooks;
  final int ntBooks;
  final int chapters;
  final int otChapters;
  final int ntChapters;
  final int verses;
  final int otVerses;
  final int ntVerses;
  final int words;

  const BibleOverviewStats({
    required this.books,
    required this.otBooks,
    required this.ntBooks,
    required this.chapters,
    required this.otChapters,
    required this.ntChapters,
    required this.verses,
    required this.otVerses,
    required this.ntVerses,
    required this.words,
  });
}

class TriviaItem {
  final String id;
  final TriviaCategory category;
  final String title;
  final String answer;
  final String metric;
  final String detail;
  final String? versePreview;
  final VerseReference? primaryRef;
  final List<TriviaLink> links;

  const TriviaItem({
    required this.id,
    required this.category,
    required this.title,
    required this.answer,
    required this.metric,
    required this.detail,
    this.versePreview,
    this.primaryRef,
    this.links = const <TriviaLink>[],
  });

  String get shareText {
    final buffer = StringBuffer()..writeln('$title: $answer ($metric)');
    final preview = versePreview;
    if (preview != null && preview.isNotEmpty) {
      buffer.writeln('"$preview"');
    }
    buffer.write(detail);
    return buffer.toString();
  }
}

class BibleTriviaSnapshot {
  final String versionAbbrev;
  final BibleOverviewStats overview;
  final List<TriviaItem> items;

  const BibleTriviaSnapshot({
    required this.versionAbbrev,
    required this.overview,
    required this.items,
  });

  List<TriviaItem> itemsForCategory(TriviaCategory category) {
    if (category == TriviaCategory.all) return items;
    return items
        .where((TriviaItem item) => item.category == category)
        .toList(growable: false);
  }
}

class _ChapterKey {
  final String book;
  final int chapter;

  const _ChapterKey(this.book, this.chapter);

  @override
  bool operator ==(Object other) {
    return other is _ChapterKey &&
        other.book == book &&
        other.chapter == chapter;
  }

  @override
  int get hashCode => Object.hash(book, chapter);
}

class _BookAccumulator {
  final String book;
  final Set<int> chapters = <int>{};
  int verseCount = 0;
  int wordCount = 0;
  bool hasGod = false;

  _BookAccumulator(this.book);
}

class BibleTriviaService {
  static final RegExp _whitespacePattern = RegExp(r'\s+');
  static final RegExp _wordCharPattern = RegExp(r'[\p{L}\p{N}]', unicode: true);
  static final RegExp _letterPattern = RegExp(r'\p{L}', unicode: true);
  static final RegExp _godWordPattern =
      RegExp(r'\bgod\b', caseSensitive: false);
  static final RegExp _tokenSplitPattern = RegExp(r'[\s\u2014]+');
  static final RegExp _edgePunctuationPattern = RegExp(
    r'^[.,;:!?"\x27()\[\]{}\u201C\u201D\u2018\u2019\u2013-]+'
    r'|[.,;:!?"\x27()\[\]{}\u201C\u201D\u2018\u2019\u2013-]+$',
  );
  static final RegExp _asciiLetterPattern = RegExp(r'[a-z]');

  static String? _cachedVersion;
  static BibleData? _cachedData;
  static BibleTriviaSnapshot? _cachedSnapshot;

  static void clearCache() {
    _cachedVersion = null;
    _cachedData = null;
    _cachedSnapshot = null;
  }

  static BibleTriviaSnapshot? forCurrentBible() {
    final data = BibleService.currentData;
    if (data == null) return null;
    final version = BibleService.loadedVersion;
    if (_cachedSnapshot != null &&
        _cachedVersion == version &&
        identical(_cachedData, data)) {
      return _cachedSnapshot;
    }
    final snapshot = compute(
      data,
      BibleService.currentBookTitles,
      versionAbbrev: version,
    );
    _cachedVersion = version;
    _cachedData = data;
    _cachedSnapshot = snapshot;
    return snapshot;
  }

  /// Counts words separated by whitespace, keeping contractions and hyphenated
  /// names intact (like king's or Maher-shalal-hash-baz in the bundled KJV).
  static int countWords(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0;
    var count = 0;
    for (final token in trimmed.split(_whitespacePattern)) {
      if (_wordCharPattern.hasMatch(token)) {
        count++;
      }
    }
    return count;
  }

  static BibleTriviaSnapshot? compute(
    BibleData data,
    List<BookTitle> bookTitles, {
    required String versionAbbrev,
  }) {
    final verses = data.verses;
    if (verses.isEmpty) return null;

    final fmt = NumberFormat.decimalPattern();
    final otBooks = <String>{
      for (final b in bookTitles)
        if (b.testament == 'old') b.key,
    };
    final ntBooks = <String>{
      for (final b in bookTitles)
        if (b.testament == 'new') b.key,
    };

    var totalWords = 0;
    var otVerses = 0;
    var ntVerses = 0;
    var otChapters = 0;
    var ntChapters = 0;

    final orderedChapters = <_ChapterKey>[];
    final chapterVerseCounts = <_ChapterKey, int>{};
    final bookOrder = <String>[];
    final bookStats = <String, _BookAccumulator>{};

    Book longestVerse = verses.first;
    var longestVerseChars = verses.first.text.trim().length;
    var longestVerseWords = countWords(verses.first.text);

    Book? shortestVerse;
    var shortestVerseWords = 0;
    var shortestVerseChars = 0;

    Book? longestNtVerse;
    var longestNtChars = -1;
    var longestNtWords = -1;

    Book? shortestOtVerse;
    var shortestOtWords = 0;
    var shortestOtChars = 0;

    String? longestWord;
    var longestWordLetters = 0;
    Book? longestWordVerse;

    for (final verse in verses) {
      final trimmed = verse.text.trim();
      final wordCount = countWords(trimmed);
      final charCount = trimmed.length;
      totalWords += wordCount;

      final isOt = otBooks.contains(verse.book);
      final isNt = ntBooks.contains(verse.book);
      if (isOt) otVerses++;
      if (isNt) ntVerses++;

      final chapKey = _ChapterKey(verse.book, verse.chapter);
      if (!chapterVerseCounts.containsKey(chapKey)) {
        orderedChapters.add(chapKey);
        chapterVerseCounts[chapKey] = 0;
        if (isOt) otChapters++;
        if (isNt) ntChapters++;
      }
      chapterVerseCounts[chapKey] = chapterVerseCounts[chapKey]! + 1;

      var acc = bookStats[verse.book];
      if (acc == null) {
        acc = _BookAccumulator(verse.book);
        bookStats[verse.book] = acc;
        bookOrder.add(verse.book);
      }
      acc.chapters.add(verse.chapter);
      acc.verseCount++;
      acc.wordCount += wordCount;
      if (!acc.hasGod && _godWordPattern.hasMatch(trimmed)) {
        acc.hasGod = true;
      }

      if (charCount > longestVerseChars ||
          (charCount == longestVerseChars && wordCount > longestVerseWords)) {
        longestVerse = verse;
        longestVerseChars = charCount;
        longestVerseWords = wordCount;
      }

      if (trimmed.isNotEmpty &&
          (shortestVerse == null ||
              wordCount < shortestVerseWords ||
              (wordCount == shortestVerseWords &&
                  charCount < shortestVerseChars))) {
        shortestVerse = verse;
        shortestVerseWords = wordCount;
        shortestVerseChars = charCount;
      }

      if (isNt &&
          (longestNtVerse == null ||
              charCount > longestNtChars ||
              (charCount == longestNtChars && wordCount > longestNtWords))) {
        longestNtVerse = verse;
        longestNtChars = charCount;
        longestNtWords = wordCount;
      }

      if (isOt &&
          trimmed.isNotEmpty &&
          (shortestOtVerse == null ||
              wordCount < shortestOtWords ||
              (wordCount == shortestOtWords && charCount < shortestOtChars))) {
        shortestOtVerse = verse;
        shortestOtWords = wordCount;
        shortestOtChars = charCount;
      }

      for (final rawToken in trimmed.split(_tokenSplitPattern)) {
        final cleaned = rawToken.replaceAll(_edgePunctuationPattern, '');
        if (cleaned.isEmpty) continue;
        final letterCount = _letterPattern.allMatches(cleaned).length;
        if (letterCount > longestWordLetters) {
          longestWordLetters = letterCount;
          longestWord = cleaned;
          longestWordVerse = verse;
        }
      }
    }

    final otBookCount =
        bookOrder.where((String name) => otBooks.contains(name)).length;
    final ntBookCount =
        bookOrder.where((String name) => ntBooks.contains(name)).length;

    final overview = BibleOverviewStats(
      books: bookOrder.length,
      otBooks: otBookCount,
      ntBooks: ntBookCount,
      chapters: orderedChapters.length,
      otChapters: otChapters,
      ntChapters: ntChapters,
      verses: verses.length,
      otVerses: otVerses,
      ntVerses: ntVerses,
      words: totalWords,
    );

    final items = <TriviaItem>[];

    // Verses
    items.add(
      TriviaItem(
        id: 'longest_verse',
        category: TriviaCategory.verses,
        title: 'Longest Verse',
        answer: _refLabel(longestVerse),
        metric:
            '${fmt.format(longestVerseWords)} ${_plural(longestVerseWords, 'word')}, '
            '${fmt.format(longestVerseChars)} ${_plural(longestVerseChars, 'char')}',
        detail:
            'Longest verse in ${versionAbbrev.toUpperCase()} by character and word count.',
        versePreview: longestVerse.text.trim(),
        primaryRef: VerseReference(
          longestVerse.book,
          longestVerse.chapter,
          longestVerse.verse,
        ),
      ),
    );

    final effectiveShortestVerse = shortestVerse ?? verses.first;
    items.add(
      TriviaItem(
        id: 'shortest_verse',
        category: TriviaCategory.verses,
        title: 'Shortest Verse',
        answer: _refLabel(effectiveShortestVerse),
        metric:
            '${fmt.format(shortestVerseWords)} ${_plural(shortestVerseWords, 'word')}, '
            '${fmt.format(shortestVerseChars)} ${_plural(shortestVerseChars, 'char')}',
        detail:
            'Shortest verse in ${versionAbbrev.toUpperCase()} by word count.',
        versePreview: effectiveShortestVerse.text.trim(),
        primaryRef: VerseReference(
          effectiveShortestVerse.book,
          effectiveShortestVerse.chapter,
          effectiveShortestVerse.verse,
        ),
      ),
    );

    if (longestNtVerse != null &&
        longestNtVerse.verseKey != longestVerse.verseKey) {
      items.add(
        TriviaItem(
          id: 'longest_nt_verse',
          category: TriviaCategory.verses,
          title: 'Longest New Testament Verse',
          answer: _refLabel(longestNtVerse),
          metric:
              '${fmt.format(longestNtWords)} ${_plural(longestNtWords, 'word')}, '
              '${fmt.format(longestNtChars)} ${_plural(longestNtChars, 'char')}',
          detail: 'Longest single verse in the New Testament.',
          versePreview: longestNtVerse.text.trim(),
          primaryRef: VerseReference(
            longestNtVerse.book,
            longestNtVerse.chapter,
            longestNtVerse.verse,
          ),
        ),
      );
    }

    if (shortestOtVerse != null &&
        shortestOtVerse.verseKey != effectiveShortestVerse.verseKey) {
      items.add(
        TriviaItem(
          id: 'shortest_ot_verse',
          category: TriviaCategory.verses,
          title: 'Shortest Old Testament Verse',
          answer: _refLabel(shortestOtVerse),
          metric:
              '${fmt.format(shortestOtWords)} ${_plural(shortestOtWords, 'word')}, '
              '${fmt.format(shortestOtChars)} ${_plural(shortestOtChars, 'char')}',
          detail: 'Shortest verse in the Old Testament.',
          versePreview: shortestOtVerse.text.trim(),
          primaryRef: VerseReference(
            shortestOtVerse.book,
            shortestOtVerse.chapter,
            shortestOtVerse.verse,
          ),
        ),
      );
    }

    if (verses.length.isEven) {
      final firstMidIdx = (verses.length ~/ 2) - 1;
      final secondMidIdx = verses.length ~/ 2;
      final firstMid = verses[firstMidIdx];
      final secondMid = verses[secondMidIdx];
      final answer = firstMid.book == secondMid.book &&
              firstMid.chapter == secondMid.chapter
          ? '${firstMid.book} ${firstMid.chapter}:${firstMid.verse}-${secondMid.verse}'
          : '${_refLabel(firstMid)} & ${_refLabel(secondMid)}';
      items.add(
        TriviaItem(
          id: 'middle_verse',
          category: TriviaCategory.verses,
          title: 'Middle Verses of the Bible',
          answer: answer,
          metric:
              '${fmt.format(firstMidIdx + 1)} & ${fmt.format(secondMidIdx + 1)} '
              'of ${fmt.format(verses.length)}',
          detail:
              'Because there is an even number of verses, these two sit at the center '
              'with ${fmt.format(firstMidIdx)} verses before and after.',
          versePreview:
              '${firstMid.verse} ${firstMid.text.trim()} ${secondMid.verse} ${secondMid.text.trim()}',
          links: <TriviaLink>[
            TriviaLink(
              label: _refLabel(firstMid),
              ref: VerseReference(
                firstMid.book,
                firstMid.chapter,
                firstMid.verse,
              ),
            ),
            TriviaLink(
              label: _refLabel(secondMid),
              ref: VerseReference(
                secondMid.book,
                secondMid.chapter,
                secondMid.verse,
              ),
            ),
          ],
        ),
      );
    } else {
      final midIdx = verses.length ~/ 2;
      final mid = verses[midIdx];
      items.add(
        TriviaItem(
          id: 'middle_verse',
          category: TriviaCategory.verses,
          title: 'Middle Verse of the Bible',
          answer: _refLabel(mid),
          metric: '${fmt.format(midIdx + 1)} of ${fmt.format(verses.length)}',
          detail:
              'Exact center verse with ${fmt.format(midIdx)} verses before and after.',
          versePreview: mid.text.trim(),
          primaryRef: VerseReference(mid.book, mid.chapter, mid.verse),
        ),
      );
    }

    if (longestWord != null && longestWordVerse != null) {
      final wordRef = longestWordVerse;
      items.add(
        TriviaItem(
          id: 'longest_word',
          category: TriviaCategory.verses,
          title: 'Longest Word',
          answer: longestWord,
          metric:
              '${fmt.format(longestWordLetters)} ${_plural(longestWordLetters, 'letter')}',
          detail:
              'First appears in ${_refLabel(wordRef)}. Hyphenated names count as one word.',
          versePreview: wordRef.text.trim(),
          primaryRef: VerseReference(
            wordRef.book,
            wordRef.chapter,
            wordRef.verse,
          ),
        ),
      );
    }

    // Chapters
    _ChapterKey longestChapter = orderedChapters.first;
    var longestChapterCount = chapterVerseCounts[longestChapter]!;
    _ChapterKey shortestChapter = orderedChapters.first;
    var shortestChapterCount = chapterVerseCounts[shortestChapter]!;

    for (final chap in orderedChapters) {
      final count = chapterVerseCounts[chap]!;
      if (count > longestChapterCount) {
        longestChapter = chap;
        longestChapterCount = count;
      }
      if (count < shortestChapterCount) {
        shortestChapter = chap;
        shortestChapterCount = count;
      }
    }

    items.add(
      TriviaItem(
        id: 'longest_chapter',
        category: TriviaCategory.chapters,
        title: 'Longest Chapter',
        answer: '${longestChapter.book} ${longestChapter.chapter}',
        metric:
            '${fmt.format(longestChapterCount)} ${_plural(longestChapterCount, 'verse')}',
        detail: 'Chapter with the highest verse count in this translation.',
        primaryRef: VerseReference(
          longestChapter.book,
          longestChapter.chapter,
          1,
        ),
      ),
    );

    String? shortestChapterPreview;
    if (shortestChapterCount <= 3) {
      final chapterVerses =
          data.chapterVerses(shortestChapter.book, shortestChapter.chapter);
      if (chapterVerses.isNotEmpty) {
        shortestChapterPreview = chapterVerses
            .map((Book v) => '${v.verse} ${v.text.trim()}')
            .join(' ');
      }
    }

    items.add(
      TriviaItem(
        id: 'shortest_chapter',
        category: TriviaCategory.chapters,
        title: 'Shortest Chapter',
        answer: '${shortestChapter.book} ${shortestChapter.chapter}',
        metric:
            '${fmt.format(shortestChapterCount)} ${_plural(shortestChapterCount, 'verse')}',
        detail: 'Chapter with the fewest verses in this translation.',
        versePreview: shortestChapterPreview,
        primaryRef: VerseReference(
          shortestChapter.book,
          shortestChapter.chapter,
          1,
        ),
      ),
    );

    if (orderedChapters.length.isOdd) {
      final midChapIdx = orderedChapters.length ~/ 2;
      final midChap = orderedChapters[midChapIdx];
      final alsoShortest = midChap == shortestChapter;
      final extraNote =
          alsoShortest ? ' It is also the shortest chapter in the Bible.' : '';
      items.add(
        TriviaItem(
          id: 'middle_chapter',
          category: TriviaCategory.chapters,
          title: 'Middle Chapter',
          answer: '${midChap.book} ${midChap.chapter}',
          metric:
              'Chapter ${fmt.format(midChapIdx + 1)} of ${fmt.format(orderedChapters.length)}',
          detail:
              'Exact center chapter with ${fmt.format(midChapIdx)} chapters before and '
              '${fmt.format(midChapIdx)} after.$extraNote',
          primaryRef: VerseReference(midChap.book, midChap.chapter, 1),
        ),
      );
    } else {
      final firstMidChapIdx = (orderedChapters.length ~/ 2) - 1;
      final secondMidChapIdx = orderedChapters.length ~/ 2;
      final firstMidChap = orderedChapters[firstMidChapIdx];
      final secondMidChap = orderedChapters[secondMidChapIdx];
      final firstLabel = '${firstMidChap.book} ${firstMidChap.chapter}';
      final secondLabel = '${secondMidChap.book} ${secondMidChap.chapter}';
      items.add(
        TriviaItem(
          id: 'middle_chapter',
          category: TriviaCategory.chapters,
          title: 'Middle Chapters',
          answer: '$firstLabel & $secondLabel',
          metric:
              '${fmt.format(firstMidChapIdx + 1)} & ${fmt.format(secondMidChapIdx + 1)} '
              'of ${fmt.format(orderedChapters.length)}',
          detail:
              'Because there is an even number of chapters, these two share the center.',
          links: <TriviaLink>[
            TriviaLink(
              label: firstLabel,
              ref: VerseReference(firstMidChap.book, firstMidChap.chapter, 1),
            ),
            TriviaLink(
              label: secondLabel,
              ref: VerseReference(secondMidChap.book, secondMidChap.chapter, 1),
            ),
          ],
        ),
      );
    }

    final singleChapterBooks = bookOrder
        .where((String name) => bookStats[name]!.chapters.length == 1)
        .toList(growable: false);
    if (singleChapterBooks.isNotEmpty) {
      items.add(
        TriviaItem(
          id: 'single_chapter_books',
          category: TriviaCategory.chapters,
          title: 'Single-Chapter Books',
          answer: singleChapterBooks.join(', '),
          metric:
              '${fmt.format(singleChapterBooks.length)} ${_plural(singleChapterBooks.length, 'book')}',
          detail:
              'Books that consist of a single chapter from start to finish.',
          links: <TriviaLink>[
            for (final name in singleChapterBooks)
              TriviaLink(label: name, ref: VerseReference(name, 1, 1)),
          ],
        ),
      );
    }

    // Books
    _BookAccumulator longestBookVerses = bookStats[bookOrder.first]!;
    _BookAccumulator longestBookWords = bookStats[bookOrder.first]!;
    _BookAccumulator shortestBookVerses = bookStats[bookOrder.first]!;
    _BookAccumulator shortestBookWords = bookStats[bookOrder.first]!;

    for (final name in bookOrder) {
      final stat = bookStats[name]!;
      if (stat.verseCount > longestBookVerses.verseCount) {
        longestBookVerses = stat;
      }
      if (stat.wordCount > longestBookWords.wordCount) {
        longestBookWords = stat;
      }
      if (stat.verseCount < shortestBookVerses.verseCount) {
        shortestBookVerses = stat;
      }
      if (stat.wordCount < shortestBookWords.wordCount) {
        shortestBookWords = stat;
      }
    }

    items.add(
      TriviaItem(
        id: 'longest_book_verses',
        category: TriviaCategory.books,
        title: 'Longest Book (by Verses)',
        answer: longestBookVerses.book,
        metric:
            '${fmt.format(longestBookVerses.verseCount)} ${_plural(longestBookVerses.verseCount, 'verse')}, '
            '${fmt.format(longestBookVerses.chapters.length)} ${_plural(longestBookVerses.chapters.length, 'chapter')}',
        detail: 'Book with the most verses in this translation.',
        primaryRef: VerseReference(longestBookVerses.book, 1, 1),
      ),
    );

    items.add(
      TriviaItem(
        id: 'longest_book_words',
        category: TriviaCategory.books,
        title: 'Longest Book (by Words)',
        answer: longestBookWords.book,
        metric:
            '${fmt.format(longestBookWords.wordCount)} ${_plural(longestBookWords.wordCount, 'word')}, '
            '${fmt.format(longestBookWords.chapters.length)} ${_plural(longestBookWords.chapters.length, 'chapter')}',
        detail: 'Book with the largest total word count.',
        primaryRef: VerseReference(longestBookWords.book, 1, 1),
      ),
    );

    items.add(
      TriviaItem(
        id: 'shortest_book_verses',
        category: TriviaCategory.books,
        title: 'Shortest Book (by Verses)',
        answer: shortestBookVerses.book,
        metric:
            '${fmt.format(shortestBookVerses.verseCount)} ${_plural(shortestBookVerses.verseCount, 'verse')}, '
            '${fmt.format(shortestBookVerses.chapters.length)} ${_plural(shortestBookVerses.chapters.length, 'chapter')}',
        detail: 'Book with the fewest verses.',
        primaryRef: VerseReference(shortestBookVerses.book, 1, 1),
      ),
    );

    items.add(
      TriviaItem(
        id: 'shortest_book_words',
        category: TriviaCategory.books,
        title: 'Shortest Book (by Words)',
        answer: shortestBookWords.book,
        metric:
            '${fmt.format(shortestBookWords.wordCount)} ${_plural(shortestBookWords.wordCount, 'word')}, '
            '${fmt.format(shortestBookWords.chapters.length)} ${_plural(shortestBookWords.chapters.length, 'chapter')}',
        detail: 'Book with the smallest total word count.',
        primaryRef: VerseReference(shortestBookWords.book, 1, 1),
      ),
    );

    final booksWithoutGod = bookOrder
        .where((String name) => !bookStats[name]!.hasGod)
        .toList(growable: false);
    if (booksWithoutGod.isNotEmpty) {
      items.add(
        TriviaItem(
          id: 'books_without_god',
          category: TriviaCategory.books,
          title: 'Books Without the Word "God"',
          answer: booksWithoutGod.join(', '),
          metric:
              '${fmt.format(booksWithoutGod.length)} ${_plural(booksWithoutGod.length, 'book')}',
          detail:
              'None of the verses in ${booksWithoutGod.length == 1 ? 'this book' : 'these books'} '
              'use the word "God" in ${versionAbbrev.toUpperCase()}.',
          links: <TriviaLink>[
            for (final name in booksWithoutGod)
              TriviaLink(label: name, ref: VerseReference(name, 1, 1)),
          ],
        ),
      );
    }

    // Curated fun facts backed by live verses from the loaded translation.
    final ezra721 = _findVerse(data, 'Ezra', 7, 21);
    if (ezra721 != null) {
      final text = ezra721.text.trim();
      final presentLetters = _asciiLetterPattern
          .allMatches(text.toLowerCase())
          .map((Match m) => m.group(0)!)
          .toSet();
      final missingLetters = <String>[
        for (var code = 97; code <= 122; code++)
          if (!presentLetters.contains(String.fromCharCode(code)))
            String.fromCharCode(code).toUpperCase(),
      ];
      final missingSummary = missingLetters.isEmpty
          ? 'Contains all 26 letters of the English alphabet.'
          : 'Missing only ${missingLetters.join(', ')} in ${versionAbbrev.toUpperCase()}.';
      items.add(
        TriviaItem(
          id: 'ezra_alphabet',
          category: TriviaCategory.facts,
          title: 'Almost Every Letter of the Alphabet',
          answer: 'Ezra 7:21',
          metric: '${presentLetters.length} of 26 letters',
          detail: missingSummary,
          versePreview: text,
          primaryRef: const VerseReference('Ezra', 7, 21),
        ),
      );
    }

    final psalm119v1 = _findVerse(data, 'Psalms', 119, 1);
    if (psalm119v1 != null) {
      final psalm119Len = data.chapterVerses('Psalms', 119).length;
      items.add(
        TriviaItem(
          id: 'psalm_119_acrostic',
          category: TriviaCategory.facts,
          title: 'Hebrew Alphabet Acrostic',
          answer: 'Psalms 119',
          metric: '22 sections, $psalm119Len verses',
          detail:
              'Organized into 22 eight-verse sections, one for each letter of the Hebrew alphabet.',
          versePreview: psalm119v1.text.trim(),
          primaryRef: const VerseReference('Psalms', 119, 1),
        ),
      );
    }

    final psalm136v1 = _findVerse(data, 'Psalms', 136, 1);
    if (psalm136v1 != null) {
      final psalm136Len = data.chapterVerses('Psalms', 136).length;
      items.add(
        TriviaItem(
          id: 'psalm_136_refrain',
          category: TriviaCategory.facts,
          title: 'Repeated Refrain',
          answer: 'Psalms 136',
          metric: '$psalm136Len verses',
          detail:
              'All $psalm136Len verses close with the same refrain celebrating God\'s enduring mercy.',
          versePreview: psalm136v1.text.trim(),
          primaryRef: const VerseReference('Psalms', 136, 1),
        ),
      );
    }

    final kings19 = data.chapterVerses('2 Kings', 19);
    final isaiah37 = data.chapterVerses('Isaiah', 37);
    if (kings19.isNotEmpty && isaiah37.isNotEmpty) {
      items.add(
        TriviaItem(
          id: 'parallel_chapters',
          category: TriviaCategory.facts,
          title: 'Nearly Identical Chapters',
          answer: '2 Kings 19 & Isaiah 37',
          metric: '${kings19.length} & ${isaiah37.length} verses',
          detail:
              'Both chapters recount the deliverance of Jerusalem with nearly matching passages.',
          links: const <TriviaLink>[
            TriviaLink(
                label: '2 Kings 19', ref: VerseReference('2 Kings', 19, 1)),
            TriviaLink(
                label: 'Isaiah 37', ref: VerseReference('Isaiah', 37, 1)),
          ],
        ),
      );
    }

    final genesis527 = _findVerse(data, 'Genesis', 5, 27);
    if (genesis527 != null) {
      items.add(
        TriviaItem(
          id: 'methuselah_age',
          category: TriviaCategory.facts,
          title: 'Longest Recorded Lifespan',
          answer: 'Methuselah (Genesis 5:27)',
          metric: '969 years',
          detail:
              'Methuselah holds the longest lifespan recorded in the Bible at 969 years.',
          versePreview: genesis527.text.trim(),
          primaryRef: const VerseReference('Genesis', 5, 27),
        ),
      );
    }

    final thess516 = _findVerse(data, '1 Thessalonians', 5, 16);
    if (thess516 != null) {
      items.add(
        TriviaItem(
          id: 'shortest_greek_verse',
          category: TriviaCategory.facts,
          title: 'Shortest Verse in Original Greek',
          answer: '1 Thessalonians 5:16',
          metric: '2 words, 14 letters',
          detail: 'Shorter than John 11:35 in the original Greek text.',
          versePreview: thess516.text.trim(),
          primaryRef: const VerseReference('1 Thessalonians', 5, 16),
        ),
      );
    }

    // Gene - Dec, 23, 2026: add more curated fun facts checked against loaded books and verses
    final psalm14 = data.chapterVerses('Psalms', 14);
    final psalm53 = data.chapterVerses('Psalms', 53);
    if (psalm14.isNotEmpty && psalm53.isNotEmpty) {
      items.add(
        TriviaItem(
          id: 'parallel_psalms',
          category: TriviaCategory.facts,
          title: 'Twin Psalms',
          answer: 'Psalms 14 & Psalms 53',
          metric: '${psalm14.length} & ${psalm53.length} verses',
          detail:
              'These two psalms repeat almost word for word in different books of the Psalter.',
          links: const <TriviaLink>[
            TriviaLink(
              label: 'Psalms 14',
              ref: VerseReference('Psalms', 14, 1),
            ),
            TriviaLink(
              label: 'Psalms 53',
              ref: VerseReference('Psalms', 53, 1),
            ),
          ],
        ),
      );
    }

    if (bookStats.containsKey('Ruth') && bookStats.containsKey('Esther')) {
      items.add(
        const TriviaItem(
          id: 'books_named_after_women',
          category: TriviaCategory.facts,
          title: 'Books Named After Women',
          answer: 'Ruth & Esther',
          metric: '2 books',
          detail:
              'Ruth and Esther are the only two books in the 66-book canon titled after women.',
          links: <TriviaLink>[
            TriviaLink(label: 'Ruth', ref: VerseReference('Ruth', 1, 1)),
            TriviaLink(label: 'Esther', ref: VerseReference('Esther', 1, 1)),
          ],
        ),
      );
    }

    final gen524 = _findVerse(data, 'Genesis', 5, 24);
    final kings211 = _findVerse(data, '2 Kings', 2, 11);
    if (gen524 != null && kings211 != null) {
      items.add(
        const TriviaItem(
          id: 'never_died',
          category: TriviaCategory.facts,
          title: 'Taken Without Dying',
          answer: 'Enoch & Elijah',
          metric: '2 accounts',
          detail:
              'Enoch walked with God until God took him, and Elijah went up by a whirlwind.',
          links: <TriviaLink>[
            TriviaLink(
              label: 'Genesis 5:24',
              ref: VerseReference('Genesis', 5, 24),
            ),
            TriviaLink(
              label: '2 Kings 2:11',
              ref: VerseReference('2 Kings', 2, 11),
            ),
          ],
        ),
      );
    }

    final kings1121 = _findVerse(data, '2 Kings', 11, 21);
    final chron241 = _findVerse(data, '2 Chronicles', 24, 1);
    if (kings1121 != null && chron241 != null) {
      items.add(
        TriviaItem(
          id: 'youngest_king',
          category: TriviaCategory.facts,
          title: 'Youngest King in the Bible',
          answer: 'Joash (2 Kings 11:21)',
          metric: '7 years old',
          detail:
              'Jehoash (also called Joash) began reigning over Judah at age seven.',
          versePreview: kings1121.text.trim(),
          links: const <TriviaLink>[
            TriviaLink(
              label: '2 Kings 11:21',
              ref: VerseReference('2 Kings', 11, 21),
            ),
            TriviaLink(
              label: '2 Chronicles 24:1',
              ref: VerseReference('2 Chronicles', 24, 1),
            ),
          ],
        ),
      );
    }

    final gen39 = _findVerse(data, 'Genesis', 3, 9);
    if (gen39 != null) {
      items.add(
        TriviaItem(
          id: 'first_divine_question',
          category: TriviaCategory.facts,
          title: 'First Question God Asks',
          answer: 'Genesis 3:9',
          metric: 'First divine question',
          detail:
              'After Adam and Eve hid in the garden, God called out asking where Adam was.',
          versePreview: gen39.text.trim(),
          primaryRef: const VerseReference('Genesis', 3, 9),
        ),
      );
    }

    final exod151 = _findVerse(data, 'Exodus', 15, 1);
    if (exod151 != null) {
      items.add(
        TriviaItem(
          id: 'first_recorded_song',
          category: TriviaCategory.facts,
          title: 'First Recorded Song',
          answer: 'Exodus 15:1',
          metric: 'Song of the Sea',
          detail:
              'Moses and the Israelites sang this song after crossing the Red Sea.',
          versePreview: exod151.text.trim(),
          primaryRef: const VerseReference('Exodus', 15, 1),
        ),
      );
    }

    final lam1 = data.chapterVerses('Lamentations', 1).length;
    final lam2 = data.chapterVerses('Lamentations', 2).length;
    final lam3 = data.chapterVerses('Lamentations', 3).length;
    final lam4 = data.chapterVerses('Lamentations', 4).length;
    if (lam1 > 0 && lam2 > 0 && lam3 > 0 && lam4 > 0) {
      items.add(
        TriviaItem(
          id: 'lamentations_acrostics',
          category: TriviaCategory.facts,
          title: 'Four Acrostic Poems',
          answer: 'Lamentations 1-4',
          metric: '$lam1, $lam2, $lam3, $lam4 verses',
          detail:
              'Chapters 1, 2, and 4 follow the 22 Hebrew letters once each; chapter 3 triples each letter.',
          links: const <TriviaLink>[
            TriviaLink(
              label: 'Lam 1',
              ref: VerseReference('Lamentations', 1, 1),
            ),
            TriviaLink(
              label: 'Lam 2',
              ref: VerseReference('Lamentations', 2, 1),
            ),
            TriviaLink(
              label: 'Lam 3',
              ref: VerseReference('Lamentations', 3, 1),
            ),
            TriviaLink(
              label: 'Lam 4',
              ref: VerseReference('Lamentations', 4, 1),
            ),
          ],
        ),
      );
    }

    final prov3110 = _findVerse(data, 'Proverbs', 31, 10);
    if (prov3110 != null) {
      items.add(
        TriviaItem(
          id: 'proverbs_31_acrostic',
          category: TriviaCategory.facts,
          title: 'Hidden Alphabet Poem',
          answer: 'Proverbs 31:10-31',
          metric: '22 verses',
          detail:
              'Each verse in this passage starts with the next letter of the Hebrew alphabet.',
          versePreview: prov3110.text.trim(),
          primaryRef: const VerseReference('Proverbs', 31, 10),
        ),
      );
    }

    final ps1078 = _findVerse(data, 'Psalms', 107, 8);
    if (ps1078 != null &&
        _findVerse(data, 'Psalms', 107, 15) != null &&
        _findVerse(data, 'Psalms', 107, 21) != null &&
        _findVerse(data, 'Psalms', 107, 31) != null) {
      items.add(
        TriviaItem(
          id: 'psalm_107_refrain',
          category: TriviaCategory.facts,
          title: 'Four-Part Refrain',
          answer: 'Psalms 107',
          metric: '4 refrains',
          detail:
              'A chorus praising God for his goodness repeats four times across this psalm.',
          versePreview: ps1078.text.trim(),
          links: const <TriviaLink>[
            TriviaLink(label: '107:8', ref: VerseReference('Psalms', 107, 8)),
            TriviaLink(label: '107:15', ref: VerseReference('Psalms', 107, 15)),
            TriviaLink(label: '107:21', ref: VerseReference('Psalms', 107, 21)),
            TriviaLink(label: '107:31', ref: VerseReference('Psalms', 107, 31)),
          ],
        ),
      );
    }

    final john211 = _findVerse(data, 'John', 2, 11);
    if (john211 != null && _findVerse(data, 'John', 2, 1) != null) {
      items.add(
        TriviaItem(
          id: 'first_miracle_of_jesus',
          category: TriviaCategory.facts,
          title: 'First Miracle of Jesus',
          answer: 'John 2:1-11',
          metric: 'Cana of Galilee',
          detail:
              'Jesus turned water into wine at a wedding feast in Cana, his first recorded sign.',
          versePreview: john211.text.trim(),
          primaryRef: const VerseReference('John', 2, 1),
        ),
      );
    }

    final iAmRefs = const <TriviaLink>[
      TriviaLink(label: 'John 6:35', ref: VerseReference('John', 6, 35)),
      TriviaLink(label: 'John 8:12', ref: VerseReference('John', 8, 12)),
      TriviaLink(label: 'John 10:9', ref: VerseReference('John', 10, 9)),
      TriviaLink(label: 'John 10:11', ref: VerseReference('John', 10, 11)),
      TriviaLink(label: 'John 11:25', ref: VerseReference('John', 11, 25)),
      TriviaLink(label: 'John 14:6', ref: VerseReference('John', 14, 6)),
      TriviaLink(label: 'John 15:1', ref: VerseReference('John', 15, 1)),
    ];
    if (iAmRefs.every(
      (TriviaLink link) =>
          _findVerse(data, link.ref.book, link.ref.chapter, link.ref.verse) !=
          null,
    )) {
      items.add(
        const TriviaItem(
          id: 'seven_i_am_statements',
          category: TriviaCategory.facts,
          title: 'Seven "I Am" Statements',
          answer: 'Gospel of John',
          metric: '7 statements',
          detail:
              'John records seven metaphors where Jesus describes himself: bread, light, door, shepherd, resurrection, way, and vine.',
          links: <TriviaLink>[
            TriviaLink(label: 'John 6:35', ref: VerseReference('John', 6, 35)),
            TriviaLink(label: 'John 8:12', ref: VerseReference('John', 8, 12)),
            TriviaLink(label: 'John 10:9', ref: VerseReference('John', 10, 9)),
            TriviaLink(
              label: 'John 10:11',
              ref: VerseReference('John', 10, 11),
            ),
            TriviaLink(
              label: 'John 11:25',
              ref: VerseReference('John', 11, 25),
            ),
            TriviaLink(label: 'John 14:6', ref: VerseReference('John', 14, 6)),
            TriviaLink(label: 'John 15:1', ref: VerseReference('John', 15, 1)),
          ],
        ),
      );
    }

    final john17 = data.chapterVerses('John', 17);
    final john171 = _findVerse(data, 'John', 17, 1);
    if (john17.isNotEmpty && john171 != null) {
      items.add(
        TriviaItem(
          id: 'longest_prayer_of_jesus',
          category: TriviaCategory.facts,
          title: 'Longest Recorded Prayer of Jesus',
          answer: 'John 17',
          metric: '${john17.length} verses',
          detail:
              'Recorded just before Gethsemane, Jesus prays for himself, his disciples, and future believers.',
          versePreview: john171.text.trim(),
          primaryRef: const VerseReference('John', 17, 1),
        ),
      );
    }

    return BibleTriviaSnapshot(
      versionAbbrev: versionAbbrev,
      overview: overview,
      items: items,
    );
  }

  static Book? _findVerse(BibleData data, String book, int chapter, int verse) {
    for (final candidate in data.chapterVerses(book, chapter)) {
      if (candidate.verse == verse) return candidate;
    }
    return null;
  }

  static String _refLabel(Book verse) =>
      '${verse.book} ${verse.chapter}:${verse.verse}';

  static String _plural(int count, String singular) =>
      count == 1 ? singular : '${singular}s';
}
