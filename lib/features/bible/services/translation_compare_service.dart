import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show rootBundle;

import 'bible_data.dart';
import 'bible_service.dart';
import 'version_service.dart';

class TranslationComparisonEntry {
  final BibleVersion version;
  final String text;
  final bool isPrimary;
  final bool isAvailable;

  const TranslationComparisonEntry({
    required this.version,
    required this.text,
    required this.isPrimary,
    required this.isAvailable,
  });
}

class DiffWord {
  final String text;
  final bool isDifferent;

  const DiffWord(this.text, {required this.isDifferent});
}

// Loads and compares verse passages across all locally installed translations
// without mutating the user's active reading translation.
class TranslationCompareService {
  static const int _maxCacheEntries = 4;
  static final LinkedHashMap<String, BibleData> _cache =
      LinkedHashMap<String, BibleData>();

  static void clearCache() => _cache.clear();

  static Future<List<TranslationComparisonEntry>> compareVerses(
    List<String> verseKeys, {
    required String primaryAbbrev,
  }) async {
    if (verseKeys.isEmpty) return const <TranslationComparisonEntry>[];

    List<String> downloaded;
    try {
      downloaded = await VersionService.downloadedAbbrevs();
    } catch (_) {
      downloaded = const <String>[];
    }
    final availableAbbrevs = <String>{
      'kjv',
      ...downloaded,
    };

    // Put the active translation first, then catalog order for the rest.
    final ordered = <BibleVersion>[
      VersionService.byAbbrev(primaryAbbrev),
      ...VersionService.catalog.where(
        (v) => v.abbrev != primaryAbbrev && availableAbbrevs.contains(v.abbrev),
      ),
    ];

    final entries = <TranslationComparisonEntry>[];
    for (final version in ordered) {
      final data = await _loadData(version.abbrev);
      if (data == null) continue;
      final formatted = _readPassage(data, verseKeys);
      entries.add(
        TranslationComparisonEntry(
          version: version,
          text: formatted ?? 'Not available in this translation.',
          isPrimary: version.abbrev == primaryAbbrev,
          isAvailable: formatted != null,
        ),
      );
    }

    return entries;
  }

  static Future<BibleData?> _loadData(String abbrev) async {
    if (BibleService.isInitialized && BibleService.loadedVersion == abbrev) {
      return BibleService.currentData;
    }

    final cached = _cache.remove(abbrev);
    if (cached != null) {
      _cache[abbrev] = cached;
      return cached;
    }

    try {
      final String rawJson;
      if (VersionService.byAbbrev(abbrev).bundled) {
        rawJson = await rootBundle.loadString('assets/kjv.json');
      } else {
        if (!await VersionService.isAvailable(abbrev)) return null;
        final file = await VersionService.versionFile(abbrev);
        rawJson = await file.readAsString();
      }
      final parsed = await compute(_parseFlatJson, rawJson);
      _cache[abbrev] = parsed;
      while (_cache.length > _maxCacheEntries) {
        _cache.remove(_cache.keys.first);
      }
      return parsed;
    } catch (_) {
      return null;
    }
  }

  static BibleData _parseFlatJson(String raw) {
    return BibleData.fromFlatJson(json.decode(raw) as List<dynamic>);
  }

  static String? _readPassage(BibleData data, List<String> verseKeys) {
    final buffer = StringBuffer();
    final multiVerse = verseKeys.length > 1;

    for (final key in verseKeys) {
      final parts = key.split(':');
      if (parts.length < 3) continue;
      final verseNum = int.tryParse(parts.last);
      final chapterNum = int.tryParse(parts[parts.length - 2]);
      final bookName = parts.sublist(0, parts.length - 2).join(':');
      if (chapterNum == null || verseNum == null) continue;

      final chapterVerses = data.chapterVerses(bookName, chapterNum);
      for (final v in chapterVerses) {
        if (v.verse == verseNum) {
          if (buffer.isNotEmpty) buffer.write(' ');
          if (multiVerse) buffer.write('[${v.verse}] ');
          buffer.write(v.text);
          break;
        }
      }
    }

    return buffer.isEmpty ? null : buffer.toString();
  }

  // Highlights words in [otherText] that do not appear in [primaryText]
  // (ignoring case and punctuation) so wording shifts stand out cleanly.
  static List<DiffWord> computeWordDiff(String primaryText, String otherText) {
    final primaryWords = RegExp(r"[a-z0-9']+")
        .allMatches(primaryText.toLowerCase())
        .map((m) => m.group(0)!)
        .toSet();

    final tokens = <DiffWord>[];
    final splitter = RegExp(r"([A-Za-z0-9']+)|([^A-Za-z0-9']+)");
    for (final match in splitter.allMatches(otherText)) {
      final word = match.group(1);
      if (word != null) {
        final norm = word.toLowerCase();
        tokens.add(DiffWord(word, isDifferent: !primaryWords.contains(norm)));
      } else {
        tokens.add(DiffWord(match.group(2)!, isDifferent: false));
      }
    }
    return tokens;
  }
}
