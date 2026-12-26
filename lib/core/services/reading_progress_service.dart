import '../constants/app_constants.dart';
import 'storage_service.dart';

class DailyReadingActivity {
  final DateTime date;
  final bool active;

  const DailyReadingActivity({
    required this.date,
    required this.active,
  });
}

class ReadingProgressSnapshot {
  final int totalChaptersRead;
  final int oldTestamentRead;
  final int newTestamentRead;
  final int currentStreak;
  final int longestStreak;
  final List<DailyReadingActivity> recentDays;

  const ReadingProgressSnapshot({
    required this.totalChaptersRead,
    required this.oldTestamentRead,
    required this.newTestamentRead,
    required this.currentStreak,
    required this.longestStreak,
    required this.recentDays,
  });

  double get overallProgress =>
      (totalChaptersRead / ReadingProgressService.totalBibleChapters)
          .clamp(0.0, 1.0);

  double get oldTestamentProgress =>
      (oldTestamentRead / ReadingProgressService.oldTestamentChapters)
          .clamp(0.0, 1.0);

  double get newTestamentProgress =>
      (newTestamentRead / ReadingProgressService.newTestamentChapters)
          .clamp(0.0, 1.0);
}

// Tracks chapters marked read and daily reading streaks inside readingPlansBox
// so no extra Hive box needs to be opened at startup or in tests.
class ReadingProgressService {
  static const String readChaptersKey = '_readChapters';
  static const String readingDatesKey = '_readingDates';

  static const int oldTestamentChapters = 929;
  static const int newTestamentChapters = 260;
  static const int totalBibleChapters = 1189;

  // Canonical chapter counts for all 66 books in order.
  static const Map<String, int> canonicalBookChapters = {
    'Genesis': 50,
    'Exodus': 40,
    'Leviticus': 27,
    'Numbers': 36,
    'Deuteronomy': 34,
    'Joshua': 24,
    'Judges': 21,
    'Ruth': 4,
    '1 Samuel': 31,
    '2 Samuel': 24,
    '1 Kings': 22,
    '2 Kings': 25,
    '1 Chronicles': 29,
    '2 Chronicles': 36,
    'Ezra': 10,
    'Nehemiah': 13,
    'Esther': 10,
    'Job': 42,
    'Psalms': 150,
    'Proverbs': 31,
    'Ecclesiastes': 12,
    'Song of Solomon': 8,
    'Isaiah': 66,
    'Jeremiah': 52,
    'Lamentations': 5,
    'Ezekiel': 48,
    'Daniel': 12,
    'Hosea': 14,
    'Joel': 3,
    'Amos': 9,
    'Obadiah': 1,
    'Jonah': 4,
    'Micah': 7,
    'Nahum': 3,
    'Habakkuk': 3,
    'Zephaniah': 3,
    'Haggai': 2,
    'Zechariah': 14,
    'Malachi': 4,
    'Matthew': 28,
    'Mark': 16,
    'Luke': 24,
    'John': 21,
    'Acts': 28,
    'Romans': 16,
    '1 Corinthians': 16,
    '2 Corinthians': 13,
    'Galatians': 6,
    'Ephesians': 6,
    'Philippians': 4,
    'Colossians': 4,
    '1 Thessalonians': 5,
    '2 Thessalonians': 3,
    '1 Timothy': 6,
    '2 Timothy': 4,
    'Titus': 3,
    'Philemon': 1,
    'Hebrews': 13,
    'James': 5,
    '1 Peter': 5,
    '2 Peter': 3,
    '1 John': 5,
    '2 John': 1,
    '3 John': 1,
    'Jude': 1,
    'Revelation': 22,
  };

  static final List<String> canonicalBooks =
      List<String>.unmodifiable(canonicalBookChapters.keys);

  static final Set<String> oldTestamentBooks =
      Set<String>.unmodifiable(canonicalBooks.take(39));

  static String chapterKey(String book, int chapter) => '$book:$chapter';

  static String dateKey(DateTime dt) {
    final local = DateTime(dt.year, dt.month, dt.day);
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '${local.year}-$m-$d';
  }

  static Set<String> getReadChapters() {
    try {
      final raw = StorageService.readingPlansBox
          .get(readChaptersKey, defaultValue: <dynamic>[]);
      if (raw is List) {
        return raw
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toSet();
      }
    } catch (_) {
      // Box may not be initialized in minimal widget tests.
    }
    return <String>{};
  }

  static Set<String> getReadingDates() {
    try {
      final raw = StorageService.readingPlansBox
          .get(readingDatesKey, defaultValue: <dynamic>[]);
      if (raw is List) {
        return raw
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toSet();
      }
    } catch (_) {
      // Box may not be initialized in minimal widget tests.
    }
    return <String>{};
  }

  static bool isChapterRead(String book, int chapter) {
    return getReadChapters().contains(chapterKey(book, chapter));
  }

  static int readCountForBook(String book) {
    final prefix = '$book:';
    return getReadChapters().where((k) => k.startsWith(prefix)).length;
  }

  static Future<void> markChapterRead(
    String book,
    int chapter, {
    DateTime? now,
  }) async {
    final read = getReadChapters();
    final key = chapterKey(book, chapter);
    if (!read.contains(key)) {
      read.add(key);
      await _writeList(readChaptersKey, read.toList()..sort());
    }
    await recordReadingActivity(now: now);
  }

  static Future<bool> toggleChapterRead(
    String book,
    int chapter, {
    DateTime? now,
  }) async {
    final read = getReadChapters();
    final key = chapterKey(book, chapter);
    final bool nowRead;
    if (read.contains(key)) {
      read.remove(key);
      nowRead = false;
    } else {
      read.add(key);
      nowRead = true;
    }
    await _writeList(readChaptersKey, read.toList()..sort());
    if (nowRead) {
      await recordReadingActivity(now: now);
    }
    return nowRead;
  }

  static Future<void> recordReadingActivity({DateTime? now}) async {
    final dates = getReadingDates();
    final todayKey = dateKey(now ?? DateTime.now());
    if (dates.add(todayKey)) {
      await _writeList(readingDatesKey, dates.toList()..sort());
    }
  }

  static Future<void> _writeList(String key, List<String> values) async {
    try {
      await StorageService.readingPlansBox.put(key, values);
    } catch (_) {
      // Safe no-op if storage is unavailable in minimal unit tests.
    }
  }

  static ReadingProgressSnapshot snapshot(
      {DateTime? now, int recentCount = 14}) {
    final today = now ?? DateTime.now();
    final read = getReadChapters();
    var otCount = 0;
    var ntCount = 0;
    for (final key in read) {
      final sep = key.lastIndexOf(':');
      if (sep <= 0) continue;
      final book = key.substring(0, sep);
      if (oldTestamentBooks.contains(book)) {
        otCount++;
      } else if (canonicalBookChapters.containsKey(book)) {
        ntCount++;
      }
    }

    final dates = getReadingDates();
    final current = computeCurrentStreak(dates, today: today);
    final longest = computeLongestStreak(dates);

    final baseDay = DateTime(today.year, today.month, today.day);
    final recent = List<DailyReadingActivity>.generate(recentCount, (index) {
      final offset = recentCount - 1 - index;
      final day = baseDay.subtract(Duration(days: offset));
      return DailyReadingActivity(
        date: day,
        active: dates.contains(dateKey(day)),
      );
    });

    return ReadingProgressSnapshot(
      totalChaptersRead: otCount + ntCount,
      oldTestamentRead: otCount,
      newTestamentRead: ntCount,
      currentStreak: current,
      longestStreak: longest,
      recentDays: recent,
    );
  }

  // Counts consecutive reading days ending today, or ending yesterday so a
  // streak stays intact until a full calendar day is missed.
  static int computeCurrentStreak(Set<String> dateKeys, {DateTime? today}) {
    if (dateKeys.isEmpty) return 0;
    final ref = today ?? DateTime.now();
    var cursor = DateTime(ref.year, ref.month, ref.day);
    if (!dateKeys.contains(dateKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!dateKeys.contains(dateKey(cursor))) {
        return 0;
      }
    }

    var streak = 0;
    while (dateKeys.contains(dateKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  static int computeLongestStreak(Set<String> dateKeys) {
    if (dateKeys.isEmpty) return 0;
    final parsed = <DateTime>[];
    for (final raw in dateKeys) {
      final dt = DateTime.tryParse(raw);
      if (dt != null) {
        parsed.add(DateTime(dt.year, dt.month, dt.day));
      }
    }
    if (parsed.isEmpty) return 0;
    parsed.sort();

    var best = 1;
    var run = 1;
    for (var i = 1; i < parsed.length; i++) {
      final diff = parsed[i].difference(parsed[i - 1]).inDays;
      if (diff == 1) {
        run++;
        if (run > best) best = run;
      } else if (diff > 1) {
        run = 1;
      }
    }
    return best;
  }

  // Recent chapter history persisted in settingsBox for quick jumping back
  // across studied passages.
  static const String recentPassagesKey = 'recentPassages';
  static const int maxRecentPassages = 8;

  static List<String> getRecentPassages() {
    try {
      final raw = StorageService.getSetting<dynamic>(recentPassagesKey, null);
      if (raw is List) {
        return raw
            .map((e) => e.toString())
            .where((e) => e.contains(':'))
            .toList();
      }
    } catch (_) {}
    return <String>[];
  }

  static Future<void> recordRecentPassage(String book, int chapter) async {
    if (book.isEmpty || chapter <= 0) return;
    final key = chapterKey(book, chapter);
    final current = getRecentPassages()..remove(key);
    current.insert(0, key);
    if (current.length > maxRecentPassages) {
      current.removeRange(maxRecentPassages, current.length);
    }
    try {
      await StorageService.setSetting<List<String>>(recentPassagesKey, current);
    } catch (_) {}
  }

  // Safe helper for reading app settings outside controller tests.
  static String get defaultVersion => AppConstants.defaultBibleVersion;
}
