import '../../../core/services/reading_progress_service.dart';

class ParsedReference {
  final String book;
  final int chapter;
  final int? startVerse;
  final int? endVerse;

  const ParsedReference({
    required this.book,
    required this.chapter,
    this.startVerse,
    this.endVerse,
  });

  int get targetVerse => startVerse ?? 1;

  String get label {
    if (startVerse == null) return '$book $chapter';
    if (endVerse != null && endVerse! > startVerse!) {
      return '$book $chapter:$startVerse-$endVerse';
    }
    return '$book $chapter:$startVerse';
  }
}

// Parses direct Scripture references from search queries such as "John 3:16",
// "1 Cor 13:4-7", "Ps 23", "Gen 1", or "II Tim 1:7".
class ReferenceParser {
  static final Map<String, String> _aliases = _buildAliasMap();

  static final RegExp _refPattern = RegExp(
    r'^\s*(.+?)\s+(\d+)(?:\s*[:.,]\s*(\d+)(?:\s*[-–]\s*(\d+))?)?\s*$',
  );

  static ParsedReference? parse(String rawQuery) {
    final trimmed = rawQuery.trim();
    if (trimmed.isEmpty) return null;

    final match = _refPattern.firstMatch(trimmed);
    if (match != null) {
      final rawBook = match.group(1)!;
      final firstNum = int.tryParse(match.group(2)!);
      final secondNum =
          match.group(3) != null ? int.tryParse(match.group(3)!) : null;
      final thirdNum =
          match.group(4) != null ? int.tryParse(match.group(4)!) : null;

      final book = resolveBookName(rawBook);
      if (book == null || firstNum == null || firstNum <= 0) return null;

      final maxChapters =
          ReadingProgressService.canonicalBookChapters[book] ?? 150;

      // Single-chapter books like "Jude 24" or "Philemon 6" often omit "1:".
      if (maxChapters == 1 && secondNum == null && firstNum > 1) {
        return ParsedReference(
          book: book,
          chapter: 1,
          startVerse: firstNum,
        );
      }

      if (firstNum > maxChapters) return null;

      if (secondNum != null && secondNum <= 0) return null;
      final int? normalizedEnd;
      if (secondNum != null && thirdNum != null && thirdNum >= secondNum) {
        normalizedEnd = thirdNum;
      } else {
        normalizedEnd = null;
      }

      return ParsedReference(
        book: book,
        chapter: firstNum,
        startVerse: secondNum,
        endVerse: normalizedEnd,
      );
    }

    // Exact book name or well-known abbreviation alone -> jump to Chapter 1.
    final exactBook = resolveBookName(trimmed, allowPrefix: false);
    if (exactBook != null) {
      return ParsedReference(book: exactBook, chapter: 1);
    }

    return null;
  }

  static String? resolveBookName(String input, {bool allowPrefix = true}) {
    final key = _normalize(input);
    if (key.isEmpty) return null;

    final direct = _aliases[key];
    if (direct != null) return direct;

    if (!allowPrefix || key.length < 3) return null;

    // Fall back to unique prefix match against canonical names.
    String? matched;
    for (final canonical in ReadingProgressService.canonicalBooks) {
      final norm = _normalize(canonical);
      if (norm.startsWith(key)) {
        if (matched != null) return null; // Ambiguous prefix.
        matched = canonical;
      }
    }
    return matched;
  }

  static String _normalize(String raw) {
    var s = raw.toLowerCase().trim();
    // Convert leading Roman numerals to Arabic digits (e.g. "ii tim" -> "2 tim").
    s = s.replaceFirst(RegExp(r'^iii\s+'), '3 ');
    s = s.replaceFirst(RegExp(r'^ii\s+'), '2 ');
    s = s.replaceFirst(RegExp(r'^i\s+'), '1 ');
    s = s.replaceFirst(RegExp(r'^first\s+'), '1 ');
    s = s.replaceFirst(RegExp(r'^second\s+'), '2 ');
    s = s.replaceFirst(RegExp(r'^third\s+'), '3 ');
    s = s.replaceAll(RegExp(r'[^a-z0-9]'), '');
    return s;
  }

  static Map<String, String> _buildAliasMap() {
    final map = <String, String>{};
    for (final book in ReadingProgressService.canonicalBooks) {
      map[_normalize(book)] = book;
    }

    const extra = <String, List<String>>{
      'Genesis': ['gen', 'ge', 'gn'],
      'Exodus': ['ex', 'exo', 'exod'],
      'Leviticus': ['lev', 'le', 'lv'],
      'Numbers': ['num', 'nu', 'nm', 'nb'],
      'Deuteronomy': ['deut', 'deu', 'dt'],
      'Joshua': ['josh', 'jos', 'jsh'],
      'Judges': ['judg', 'jdg', 'jg', 'jdgs'],
      'Ruth': ['ru', 'rth'],
      '1 Samuel': ['1sam', '1sa', '1sm'],
      '2 Samuel': ['2sam', '2sa', '2sm'],
      '1 Kings': ['1kgs', '1ki', '1kg', '1kin'],
      '2 Kings': ['2kgs', '2ki', '2kg', '2kin'],
      '1 Chronicles': ['1chr', '1ch', '1chron'],
      '2 Chronicles': ['2chr', '2ch', '2chron'],
      'Ezra': ['ezr', 'ez'],
      'Nehemiah': ['neh', 'ne'],
      'Esther': ['est', 'esth', 'es'],
      'Job': ['jb'],
      'Psalms': ['ps', 'psa', 'psm', 'pss', 'psalm'],
      'Proverbs': ['prov', 'pro', 'prv', 'pr'],
      'Ecclesiastes': ['eccl', 'ecc', 'eccles', 'qoh'],
      'Song of Solomon': [
        'song',
        'sos',
        'sng',
        'cant',
        'canticles',
        'songofsongs',
      ],
      'Isaiah': ['isa', 'is'],
      'Jeremiah': ['jer', 'je', 'jr'],
      'Lamentations': ['lam', 'la'],
      'Ezekiel': ['ezek', 'eze', 'ezk'],
      'Daniel': ['dan', 'da', 'dn'],
      'Hosea': ['hos', 'ho'],
      'Joel': ['jl', 'joe'],
      'Amos': ['am', 'amo'],
      'Obadiah': ['obad', 'ob', 'oba'],
      'Jonah': ['jon', 'jnh'],
      'Micah': ['mic', 'mc'],
      'Nahum': ['nah', 'na'],
      'Habakkuk': ['hab', 'hb'],
      'Zephaniah': ['zeph', 'zep', 'zp'],
      'Haggai': ['hag', 'hg'],
      'Zechariah': ['zech', 'zec', 'zc'],
      'Malachi': ['mal', 'ml'],
      'Matthew': ['matt', 'mat', 'mt'],
      'Mark': ['mk', 'mrk', 'mar', 'mr'],
      'Luke': ['lk', 'luk', 'lu'],
      'John': ['jn', 'jhn', 'joh'],
      'Acts': ['act', 'ac'],
      'Romans': ['rom', 'ro', 'rm'],
      '1 Corinthians': ['1cor', '1co'],
      '2 Corinthians': ['2cor', '2co'],
      'Galatians': ['gal', 'ga'],
      'Ephesians': ['eph', 'ephes'],
      'Philippians': ['phil', 'php', 'pp'],
      'Colossians': ['col', 'co'],
      '1 Thessalonians': ['1thess', '1thes', '1th'],
      '2 Thessalonians': ['2thess', '2thes', '2th'],
      '1 Timothy': ['1tim', '1ti'],
      '2 Timothy': ['2tim', '2ti'],
      'Titus': ['tit', 'ti'],
      'Philemon': ['phlm', 'phm', 'philem', 'pm'],
      'Hebrews': ['heb', 'he'],
      'James': ['jas', 'jam', 'jm'],
      '1 Peter': ['1pet', '1pe', '1pt'],
      '2 Peter': ['2pet', '2pe', '2pt'],
      '1 John': ['1jn', '1jhn', '1jo'],
      '2 John': ['2jn', '2jhn', '2jo'],
      '3 John': ['3jn', '3jhn', '3jo'],
      'Jude': ['jud', 'jd'],
      'Revelation': ['rev', 're', 'revelations', 'apoc'],
    };

    for (final entry in extra.entries) {
      for (final alias in entry.value) {
        map[_normalize(alias)] = entry.key;
      }
    }
    return map;
  }
}
