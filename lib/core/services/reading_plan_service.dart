import '../services/storage_service.dart';
// Gene - Dec, 26, 2026: link reading plans with daily reading streaks and canonical chapter counts
import 'reading_progress_service.dart';

class ReadingPlanDay {
  final int day;
  final String title;
  final String book;
  final int chapter;
  final String? verseRange;

  const ReadingPlanDay({
    required this.day,
    required this.title,
    required this.book,
    required this.chapter,
    this.verseRange,
  });
}

class ReadingPlan {
  final String id;
  final String title;
  final String description;
  final String category;
  final int totalDays;
  final List<ReadingPlanDay> days;
  // Gene - Dec, 26, 2026: distinguish user-created custom reading plans from built-in plans
  final bool isCustom;

  const ReadingPlan({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.totalDays,
    required this.days,
    this.isCustom = false,
  });

  bool isDayCompleted(int dayNumber) {
    final completedDays = getCompletedDays();
    return completedDays.contains(dayNumber);
  }

  Set<int> getCompletedDays() {
    final raw =
        StorageService.readingPlansBox.get(id, defaultValue: <dynamic>[]);
    if (raw is List) {
      return raw
          .map((e) => int.tryParse(e.toString()) ?? 0)
          .where((d) => d > 0)
          .toSet();
    }
    return {};
  }

  double get progressPercentage {
    final completed = getCompletedDays().length;
    if (totalDays == 0) return 0.0;
    return (completed / totalDays).clamp(0.0, 1.0);
  }

  // Gene - Dec, 26, 2026: log daily reading streak activity when a reading plan day is checked off
  // Future<void> toggleDayCompletion(int dayNumber) async {
  //   final completed = getCompletedDays();
  //   if (completed.contains(dayNumber)) {
  //     completed.remove(dayNumber);
  //   } else {
  //     completed.add(dayNumber);
  //   }
  //   await StorageService.readingPlansBox.put(id, completed.toList());
  // }
  Future<void> toggleDayCompletion(int dayNumber) async {
    final completed = getCompletedDays();
    final markedDone = !completed.contains(dayNumber);
    if (markedDone) {
      completed.add(dayNumber);
    } else {
      completed.remove(dayNumber);
    }
    await StorageService.readingPlansBox.put(id, completed.toList());
    if (markedDone) {
      await ReadingProgressService.recordReadingActivity();
    }
  }
}

class ReadingPlanService {
  static final List<ReadingPlan> availablePlans = [
    ReadingPlan(
      id: 'proverbs_31',
      title: '31 Days of Wisdom',
      description:
          'Read one chapter of Proverbs every day for month-long wisdom.',
      category: 'Wisdom',
      totalDays: 31,
      days: List.generate(
        31,
        (i) => ReadingPlanDay(
          day: i + 1,
          title: 'Proverbs Chapter ${i + 1}',
          book: 'Proverbs',
          chapter: i + 1,
        ),
      ),
    ),
    ReadingPlan(
      id: 'psalms_peace_14',
      title: '14 Days of Peace & Comfort',
      description:
          'Uplifting Psalms selected to bring peace, reassurance, and hope.',
      category: 'Psalms',
      totalDays: 14,
      days: const [
        ReadingPlanDay(
            day: 1,
            title: 'The Lord is My Shepherd',
            book: 'Psalms',
            chapter: 23),
        ReadingPlanDay(
            day: 2, title: 'God is Our Refuge', book: 'Psalms', chapter: 46),
        ReadingPlanDay(
            day: 3, title: 'Dwelling in Safety', book: 'Psalms', chapter: 91),
        ReadingPlanDay(
            day: 4, title: 'Praise the Lord', book: 'Psalms', chapter: 103),
        ReadingPlanDay(
            day: 5,
            title: 'My Help Comes From the Lord',
            book: 'Psalms',
            chapter: 121),
        ReadingPlanDay(
            day: 6,
            title: 'I Will Bless the Lord',
            book: 'Psalms',
            chapter: 34),
        ReadingPlanDay(
            day: 7,
            title: 'Create in Me a Clean Heart',
            book: 'Psalms',
            chapter: 51),
        ReadingPlanDay(
            day: 8,
            title: 'The Earth is the Lord\'s',
            book: 'Psalms',
            chapter: 24),
        ReadingPlanDay(
            day: 9, title: 'Wait on the Lord', book: 'Psalms', chapter: 27),
        ReadingPlanDay(
            day: 10, title: 'O Lord, Our Lord', book: 'Psalms', chapter: 8),
        ReadingPlanDay(
            day: 11,
            title: 'Delight Yourself in the Lord',
            book: 'Psalms',
            chapter: 37),
        ReadingPlanDay(
            day: 12,
            title: 'How Lovely is Your Dwelling Place',
            book: 'Psalms',
            chapter: 84),
        ReadingPlanDay(
            day: 13, title: 'Search Me, O God', book: 'Psalms', chapter: 139),
        ReadingPlanDay(
            day: 14,
            title: 'Praise Him with Everything',
            book: 'Psalms',
            chapter: 150),
      ],
    ),
    ReadingPlan(
      id: 'gospels_john_21',
      title: '21 Days with Jesus (Gospel of John)',
      description: 'Discover the life, miracles, and love of Jesus in John.',
      category: 'Gospels',
      totalDays: 21,
      days: List.generate(
        21,
        (i) => ReadingPlanDay(
          day: i + 1,
          title: 'John Chapter ${i + 1}',
          book: 'John',
          chapter: i + 1,
        ),
      ),
    ),
    ReadingPlan(
      id: 'epistles_paul_10',
      title: '10 Days in Philippians & Colossians',
      description:
          'Key epistles filled with joy, gratitude, and spiritual strength.',
      category: 'Epistles',
      totalDays: 10,
      days: const [
        ReadingPlanDay(
            day: 1,
            title: 'Philippians 1 - Joy in Circumstances',
            book: 'Philippians',
            chapter: 1),
        ReadingPlanDay(
            day: 2,
            title: 'Philippians 2 - The Mind of Christ',
            book: 'Philippians',
            chapter: 2),
        ReadingPlanDay(
            day: 3,
            title: 'Philippians 3 - Pressing Toward the Goal',
            book: 'Philippians',
            chapter: 3),
        ReadingPlanDay(
            day: 4,
            title: 'Philippians 4 - Rejoice & Be Anxious for Nothing',
            book: 'Philippians',
            chapter: 4),
        ReadingPlanDay(
            day: 5,
            title: 'Colossians 1 - The Preeminence of Christ',
            book: 'Colossians',
            chapter: 1),
        ReadingPlanDay(
            day: 6,
            title: 'Colossians 2 - Alive in Christ',
            book: 'Colossians',
            chapter: 2),
        ReadingPlanDay(
            day: 7,
            title: 'Colossians 3 - Put on the New Self',
            book: 'Colossians',
            chapter: 3),
        ReadingPlanDay(
            day: 8,
            title: 'Colossians 4 - Conduct Towards Others',
            book: 'Colossians',
            chapter: 4),
        ReadingPlanDay(
            day: 9,
            title: 'Ephesians 1 - Spiritual Blessings',
            book: 'Ephesians',
            chapter: 1),
        ReadingPlanDay(
            day: 10,
            title: 'Ephesians 6 - The Armor of God',
            book: 'Ephesians',
            chapter: 6),
      ],
    ),
    // Gene - Dec, 26, 2026: add 4 more offline devotional and book-study plans
    ReadingPlan(
      id: 'prayer_faith_7',
      title: '7 Days of Faith & Prayer',
      description:
          'A focused week on trusting God, praying boldly, and resting in grace.',
      category: 'Devotional',
      totalDays: 7,
      days: const [
        ReadingPlanDay(
            day: 1, title: 'The Lord\'s Prayer', book: 'Matthew', chapter: 6),
        ReadingPlanDay(
            day: 2, title: 'Ask, Seek, Knock', book: 'Luke', chapter: 11),
        ReadingPlanDay(
            day: 3, title: 'Heroes of Faith', book: 'Hebrews', chapter: 11),
        ReadingPlanDay(
            day: 4,
            title: 'Wisdom & Steadfast Faith',
            book: 'James',
            chapter: 1),
        ReadingPlanDay(
            day: 5, title: 'More Than Conquerors', book: 'Romans', chapter: 8),
        ReadingPlanDay(
            day: 6, title: 'Renewed Strength', book: 'Isaiah', chapter: 40),
        ReadingPlanDay(
            day: 7,
            title: 'Abiding in the True Vine',
            book: 'John',
            chapter: 15),
      ],
    ),
    ReadingPlan(
      id: 'romans_16',
      title: '16 Days Through Romans',
      description:
          'Walk chapter by chapter through Paul\'s clearest exposition of the Gospel.',
      category: 'Epistles',
      totalDays: 16,
      days: List.generate(
        16,
        (i) => ReadingPlanDay(
          day: i + 1,
          title: 'Romans Chapter ${i + 1}',
          book: 'Romans',
          chapter: i + 1,
        ),
      ),
    ),
    ReadingPlan(
      id: 'acts_28',
      title: '28 Days in the Early Church (Acts)',
      description:
          'Follow the Apostles from Pentecost to Rome one chapter each day.',
      category: 'History',
      totalDays: 28,
      days: List.generate(
        28,
        (i) => ReadingPlanDay(
          day: i + 1,
          title: 'Acts Chapter ${i + 1}',
          book: 'Acts',
          chapter: i + 1,
        ),
      ),
    ),
    ReadingPlan(
      id: 'gospels_30',
      title: '30 Days Through the Gospels',
      description: 'Thirty key chapters across Matthew, Mark, Luke, and John.',
      category: 'Gospels',
      totalDays: 30,
      days: const [
        ReadingPlanDay(
            day: 1, title: 'The Word Made Flesh', book: 'John', chapter: 1),
        ReadingPlanDay(
            day: 2, title: 'Birth of Jesus', book: 'Luke', chapter: 2),
        ReadingPlanDay(
            day: 3, title: 'Baptism & Temptation', book: 'Matthew', chapter: 3),
        ReadingPlanDay(
            day: 4,
            title: 'Temptation in the Wilderness',
            book: 'Matthew',
            chapter: 4),
        ReadingPlanDay(
            day: 5, title: 'The Beatitudes', book: 'Matthew', chapter: 5),
        ReadingPlanDay(
            day: 6, title: 'Treasures in Heaven', book: 'Matthew', chapter: 6),
        ReadingPlanDay(
            day: 7, title: 'Build on the Rock', book: 'Matthew', chapter: 7),
        ReadingPlanDay(
            day: 8, title: 'Authority Over Sickness', book: 'Mark', chapter: 1),
        ReadingPlanDay(
            day: 9,
            title: 'Parables of the Kingdom',
            book: 'Matthew',
            chapter: 13),
        ReadingPlanDay(
            day: 10, title: 'Calming the Storm', book: 'Mark', chapter: 4),
        ReadingPlanDay(day: 11, title: 'Born Again', book: 'John', chapter: 3),
        ReadingPlanDay(
            day: 12, title: 'The Woman at the Well', book: 'John', chapter: 4),
        ReadingPlanDay(
            day: 13, title: 'Bread of Life', book: 'John', chapter: 6),
        ReadingPlanDay(
            day: 14, title: 'The Good Samaritan', book: 'Luke', chapter: 10),
        ReadingPlanDay(
            day: 15, title: 'The Good Shepherd', book: 'John', chapter: 10),
        ReadingPlanDay(
            day: 16, title: 'The Prodigal Son', book: 'Luke', chapter: 15),
        ReadingPlanDay(
            day: 17, title: 'Lazarus Raised', book: 'John', chapter: 11),
        ReadingPlanDay(
            day: 18, title: 'The Transfiguration', book: 'Mark', chapter: 9),
        ReadingPlanDay(
            day: 19,
            title: 'Zacchaeus & the Kingdom',
            book: 'Luke',
            chapter: 19),
        ReadingPlanDay(
            day: 20, title: 'Triumphal Entry', book: 'Matthew', chapter: 21),
        ReadingPlanDay(
            day: 21,
            title: 'The Greatest Commandment',
            book: 'Mark',
            chapter: 12),
        ReadingPlanDay(
            day: 22,
            title: 'Washing the Disciples\' Feet',
            book: 'John',
            chapter: 13),
        ReadingPlanDay(
            day: 23,
            title: 'The Way, Truth, and Life',
            book: 'John',
            chapter: 14),
        ReadingPlanDay(
            day: 24,
            title: 'The High Priestly Prayer',
            book: 'John',
            chapter: 17),
        ReadingPlanDay(
            day: 25, title: 'Gethsemane', book: 'Matthew', chapter: 26),
        ReadingPlanDay(day: 26, title: 'The Cross', book: 'Luke', chapter: 23),
        ReadingPlanDay(
            day: 27, title: 'He Is Risen', book: 'Matthew', chapter: 28),
        ReadingPlanDay(
            day: 28, title: 'Road to Emmaus', book: 'Luke', chapter: 24),
        ReadingPlanDay(
            day: 29, title: 'Peace Be With You', book: 'John', chapter: 20),
        ReadingPlanDay(
            day: 30, title: 'Feed My Sheep', book: 'John', chapter: 21),
      ],
    ),
  ];

  static const String customPlansKey = '_customPlans';

  static List<ReadingPlan> get customPlans {
    try {
      final raw = StorageService.readingPlansBox
          .get(customPlansKey, defaultValue: <dynamic>[]);
      if (raw is! List) return const <ReadingPlan>[];
      final out = <ReadingPlan>[];
      for (final item in raw) {
        if (item is! Map) continue;
        final id = item['id']?.toString() ?? '';
        final title = item['title']?.toString() ?? '';
        final book = item['book']?.toString() ?? '';
        final chaptersPerDay = item['chaptersPerDay'] is int
            ? (item['chaptersPerDay'] as int).clamp(1, 20)
            : 1;
        if (id.isEmpty || title.isEmpty || book.isEmpty) continue;
        out.add(_buildCustomPlan(
          id: id,
          title: title,
          book: book,
          chaptersPerDay: chaptersPerDay,
        ));
      }
      return out;
    } catch (_) {
      return const <ReadingPlan>[];
    }
  }

  static List<ReadingPlan> get allPlans => [
        ...availablePlans,
        ...customPlans,
      ];

  static ReadingPlan _buildCustomPlan({
    required String id,
    required String title,
    required String book,
    required int chaptersPerDay,
  }) {
    final totalChapters =
        ReadingProgressService.canonicalBookChapters[book] ?? 1;
    final days = <ReadingPlanDay>[];
    var dayNum = 1;
    for (var ch = 1; ch <= totalChapters; ch += chaptersPerDay) {
      final endCh = (ch + chaptersPerDay - 1).clamp(ch, totalChapters);
      final label =
          endCh == ch ? '$book Chapter $ch' : '$book Chapters $ch-$endCh';
      days.add(ReadingPlanDay(
        day: dayNum++,
        title: label,
        book: book,
        chapter: ch,
      ));
    }
    return ReadingPlan(
      id: id,
      title: title,
      description:
          '$totalChapters ${totalChapters == 1 ? 'chapter' : 'chapters'} of $book, $chaptersPerDay per day.',
      category: 'Custom',
      totalDays: days.length,
      days: days,
      isCustom: true,
    );
  }

  static Future<ReadingPlan> createCustomBookPlan({
    required String book,
    int chaptersPerDay = 1,
    String? title,
  }) async {
    final safePerDay = chaptersPerDay.clamp(1, 20);
    final totalChapters =
        ReadingProgressService.canonicalBookChapters[book] ?? 1;
    final dayCount = (totalChapters / safePerDay).ceil();
    final cleanTitle = (title != null && title.trim().isNotEmpty)
        ? title.trim()
        : '$book in $dayCount ${dayCount == 1 ? 'Day' : 'Days'}';
    final id = 'custom_${DateTime.now().microsecondsSinceEpoch}';

    final existingRaw = StorageService.readingPlansBox
        .get(customPlansKey, defaultValue: <dynamic>[]);
    final list =
        existingRaw is List ? List<dynamic>.from(existingRaw) : <dynamic>[];
    list.add(<String, dynamic>{
      'id': id,
      'title': cleanTitle,
      'book': book,
      'chaptersPerDay': safePerDay,
    });
    await StorageService.readingPlansBox.put(customPlansKey, list);

    return _buildCustomPlan(
      id: id,
      title: cleanTitle,
      book: book,
      chaptersPerDay: safePerDay,
    );
  }

  static Future<void> deleteCustomPlan(String id) async {
    final existingRaw = StorageService.readingPlansBox
        .get(customPlansKey, defaultValue: <dynamic>[]);
    if (existingRaw is List) {
      final filtered = existingRaw
          .where((item) => item is! Map || item['id']?.toString() != id)
          .toList();
      await StorageService.readingPlansBox.put(customPlansKey, filtered);
    }
    await StorageService.readingPlansBox.delete(id);
  }

  // Gene - Dec, 26, 2026: look up both built-in and custom plans by id
  // static ReadingPlan? getPlanById(String id) {
  //   for (final plan in availablePlans) {
  //     if (plan.id == id) return plan;
  //   }
  //   return null;
  // }
  static ReadingPlan? getPlanById(String id) {
    for (final plan in allPlans) {
      if (plan.id == id) return plan;
    }
    return null;
  }
}
