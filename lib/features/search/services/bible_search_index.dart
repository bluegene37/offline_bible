import '../../bible/models/book_model.dart';
import '../../bible/services/bible_data.dart';

class ParsedSearchQuery {
  final String rawQuery;
  final List<String> phrases;
  final List<String> requiredTerms;
  final List<String> excludedTerms;

  const ParsedSearchQuery({
    required this.rawQuery,
    required this.phrases,
    required this.requiredTerms,
    required this.excludedTerms,
  });

  bool get isEmpty => phrases.isEmpty && requiredTerms.isEmpty;

  bool get isAdvanced =>
      phrases.isNotEmpty ||
      requiredTerms.length > 1 ||
      excludedTerms.isNotEmpty;

  // All positive terms and phrases for highlighting in result rows.
  List<String> get highlightTerms => <String>[
        ...phrases,
        ...requiredTerms,
      ];

  static ParsedSearchQuery parse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return const ParsedSearchQuery(
        rawQuery: '',
        phrases: [],
        requiredTerms: [],
        excludedTerms: [],
      );
    }

    final phrases = <String>[];
    final requiredTerms = <String>[];
    final excludedTerms = <String>[];

    // Pull out quoted exact phrases first.
    final remainder = trimmed.replaceAllMapped(
      RegExp(r'"([^"]+)"'),
      (match) {
        final phrase = match.group(1)?.trim() ?? '';
        if (phrase.isNotEmpty) {
          phrases.add(phrase);
        }
        return ' ';
      },
    );

    for (final rawToken in remainder.split(RegExp(r'\s+'))) {
      final token = rawToken.trim();
      if (token.isEmpty) continue;
      if (token.startsWith('-') && token.length > 1) {
        excludedTerms.add(token.substring(1));
      } else if (token.toLowerCase() != 'and') {
        requiredTerms.add(token);
      }
    }

    return ParsedSearchQuery(
      rawQuery: trimmed,
      phrases: List<String>.unmodifiable(phrases),
      requiredTerms: List<String>.unmodifiable(requiredTerms),
      excludedTerms: List<String>.unmodifiable(excludedTerms),
    );
  }
}

// Inverted word index over the loaded BibleData so multi-word queries,
// exact phrases, exclusions, and whole-word searches finish in a few ms.
class BibleSearchIndex {
  static final RegExp _tokenPattern = RegExp(r"[a-z0-9']+");

  final BibleData data;
  final Map<String, List<int>> _postings;
  final List<String> _lowerTexts;

  BibleSearchIndex._(this.data, this._postings, this._lowerTexts);

  factory BibleSearchIndex.build(BibleData data) {
    final postings = <String, List<int>>{};
    final verses = data.verses;
    final lowerTexts = List<String>.filled(verses.length, '', growable: false);

    for (var i = 0; i < verses.length; i++) {
      final lower = verses[i].text.toLowerCase();
      lowerTexts[i] = lower;

      final seenInVerse = <String>{};
      for (final match in _tokenPattern.allMatches(lower)) {
        final word = match.group(0)!;
        if (seenInVerse.add(word)) {
          postings.putIfAbsent(word, () => <int>[]).add(i);
        }
      }
    }

    return BibleSearchIndex._(data, postings, lowerTexts);
  }

  List<Book> search(
    String rawQuery, {
    Set<String>? allowedBooks,
    bool wholeWordsOnly = false,
  }) {
    final parsed = ParsedSearchQuery.parse(rawQuery);
    if (parsed.isEmpty) return const <Book>[];

    final verses = data.verses;
    final positiveTerms = <String>[
      ...parsed.requiredTerms,
      ...parsed.phrases,
    ];

    // Collect candidate indices using the inverted index whenever possible.
    List<int>? candidates;
    final indexTokens = <String>[];
    for (final phrase in parsed.phrases) {
      for (final m in _tokenPattern.allMatches(phrase.toLowerCase())) {
        indexTokens.add(m.group(0)!);
      }
    }
    if (wholeWordsOnly) {
      for (final term in parsed.requiredTerms) {
        for (final m in _tokenPattern.allMatches(term.toLowerCase())) {
          indexTokens.add(m.group(0)!);
        }
      }
    }

    if (indexTokens.isNotEmpty) {
      // Intersect smallest posting lists first for speed.
      final lists = <List<int>>[];
      for (final token in indexTokens.toSet()) {
        final list = _postings[token];
        if (list == null || list.isEmpty) {
          return const <Book>[];
        }
        lists.add(list);
      }
      lists.sort((a, b) => a.length.compareTo(b.length));
      candidates = lists.first;
      for (var i = 1; i < lists.length; i++) {
        candidates = _intersectSorted(candidates!, lists[i]);
        if (candidates.isEmpty) return const <Book>[];
      }
    }

    // Precompile matchers for verification.
    final phrasePatterns = parsed.phrases
        .map((p) => RegExp(RegExp.escape(p.toLowerCase())))
        .toList(growable: false);
    final requiredPatterns = parsed.requiredTerms
        .map((t) => wholeWordsOnly
            ? RegExp('\\b${RegExp.escape(t.toLowerCase())}\\b')
            : RegExp(RegExp.escape(t.toLowerCase())))
        .toList(growable: false);
    final excludedPatterns = parsed.excludedTerms
        .map((t) => wholeWordsOnly
            ? RegExp('\\b${RegExp.escape(t.toLowerCase())}\\b')
            : RegExp(RegExp.escape(t.toLowerCase())))
        .toList(growable: false);

    final bookNameMatcher =
        (!parsed.isAdvanced && !wholeWordsOnly && positiveTerms.length == 1)
            ? RegExp(RegExp.escape(positiveTerms.first), caseSensitive: false)
            : null;

    final results = <Book>[];
    final count = candidates?.length ?? verses.length;

    for (var pos = 0; pos < count; pos++) {
      final verseIndex = candidates != null ? candidates[pos] : pos;
      final verse = verses[verseIndex];
      if (allowedBooks != null && !allowedBooks.contains(verse.book)) {
        continue;
      }

      final lower = _lowerTexts[verseIndex];

      var excluded = false;
      for (final pat in excludedPatterns) {
        if (pat.hasMatch(lower)) {
          excluded = true;
          break;
        }
      }
      if (excluded) continue;

      var matched = true;
      for (final pat in phrasePatterns) {
        if (!pat.hasMatch(lower)) {
          matched = false;
          break;
        }
      }
      if (matched) {
        for (final pat in requiredPatterns) {
          if (!pat.hasMatch(lower)) {
            matched = false;
            break;
          }
        }
      }

      if (matched ||
          (bookNameMatcher != null &&
              verse.chapter == 1 &&
              verse.verse == 1 &&
              bookNameMatcher.hasMatch(verse.book))) {
        results.add(verse);
      }
    }

    return results;
  }

  static List<int> _intersectSorted(List<int> a, List<int> b) {
    final out = <int>[];
    var i = 0;
    var j = 0;
    while (i < a.length && j < b.length) {
      final va = a[i];
      final vb = b[j];
      if (va == vb) {
        out.add(va);
        i++;
        j++;
      } else if (va < vb) {
        i++;
      } else {
        j++;
      }
    }
    return out;
  }
}
