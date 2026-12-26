import 'dart:convert';

import 'reading_progress_service.dart';
import 'storage_service.dart';

enum BackupRestoreMode { merge, replace }

class BackupPreview {
  final int schemaVersion;
  final String? exportedAt;
  final int notesCount;
  final int highlightsCount;
  final int bookmarksCount;
  final int readingPlansCount;
  final int chaptersReadCount;
  final bool hasSettings;

  const BackupPreview({
    required this.schemaVersion,
    required this.exportedAt,
    required this.notesCount,
    required this.highlightsCount,
    required this.bookmarksCount,
    required this.readingPlansCount,
    required this.chaptersReadCount,
    required this.hasSettings,
  });

  int get totalStudyItems =>
      notesCount + highlightsCount + bookmarksCount + chaptersReadCount;
}

// Serializes and restores strictly local study data (notes, highlights,
// bookmarks, reading plans, reading progress, and reading display preferences).
// No credentials or device tokens exist in this app or in backups.
class BackupService {
  static const int currentSchemaVersion = 1;

  static const List<String> _exportedSettingKeys = [
    'colorThemeName',
    'globalFont',
    'fontSizePx',
    'lineHeight',
    'themePref',
    'keepScreenOn',
    'redLetter',
    'paragraphMode',
    'readerSurface',
    'audioSpeechRate',
    'audioPitch',
    'audioAutoAdvance',
    'lastReadBook',
    'lastReadChapter',
  ];

  static Map<String, dynamic> buildExportMap() {
    final notes = <String, dynamic>{};
    for (final entry in StorageService.notesBox.toMap().entries) {
      if (entry.value is Map) {
        notes[entry.key.toString()] = _sanitizeMap(entry.value as Map);
      }
    }

    final highlights = <String, dynamic>{};
    final textsMap = StorageService.textsBox.toMap();
    final colorMap = StorageService.highlightBox.toMap();
    final allHighlightKeys = <String>{
      ...colorMap.keys.map((k) => k.toString()),
      ...textsMap.keys.map((k) => k.toString()),
    };
    for (final key in allHighlightKeys) {
      final rawDetail = textsMap[key];
      final detail =
          rawDetail is Map ? _sanitizeMap(rawDetail) : <String, dynamic>{};
      final color = colorMap[key] is int
          ? colorMap[key] as int
          : (detail['color'] is int ? detail['color'] as int : 0);
      detail['color'] = color;
      highlights[key] = detail;
    }

    final bookmarks = <String, dynamic>{};
    for (final entry in StorageService.bookmarksBox.toMap().entries) {
      if (entry.value is Map) {
        bookmarks[entry.key.toString()] = _sanitizeMap(entry.value as Map);
      }
    }

    final readingPlans = <String, dynamic>{};
    for (final entry in StorageService.readingPlansBox.toMap().entries) {
      final key = entry.key.toString();
      if (key == ReadingProgressService.readChaptersKey ||
          key == ReadingProgressService.readingDatesKey) {
        continue;
      }
      readingPlans[key] = _sanitizeValue(entry.value);
    }

    final settings = <String, dynamic>{};
    for (final key in _exportedSettingKeys) {
      final val = StorageService.getSetting<dynamic>(key, null);
      if (val != null) {
        settings[key] = val;
      }
    }

    return <String, dynamic>{
      'app': 'Offline Bible',
      'schemaVersion': currentSchemaVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'notes': notes,
      'highlights': highlights,
      'bookmarks': bookmarks,
      'readingPlans': readingPlans,
      'readChapters': ReadingProgressService.getReadChapters().toList()..sort(),
      'readingDates': ReadingProgressService.getReadingDates().toList()..sort(),
      'settings': settings,
    };
  }

  static String exportToJsonString({bool pretty = true}) {
    final map = buildExportMap();
    if (pretty) {
      return const JsonEncoder.withIndent('  ').convert(map);
    }
    return jsonEncode(map);
  }

  static BackupPreview currentStats() {
    final notes = StorageService.notesBox.length;
    final highlights = StorageService.highlightBox.length;
    final bookmarks = StorageService.bookmarksBox.length;
    final plans = StorageService.readingPlansBox.keys
        .map((k) => k.toString())
        .where((k) =>
            k != ReadingProgressService.readChaptersKey &&
            k != ReadingProgressService.readingDatesKey &&
            !k.startsWith('_'))
        .length;
    final chaptersRead = ReadingProgressService.getReadChapters().length;
    return BackupPreview(
      schemaVersion: currentSchemaVersion,
      exportedAt: null,
      notesCount: notes,
      highlightsCount: highlights,
      bookmarksCount: bookmarks,
      readingPlansCount: plans,
      chaptersReadCount: chaptersRead,
      hasSettings: true,
    );
  }

  static BackupPreview parseAndPreview(String rawJson) {
    final decoded = _decodeAndValidate(rawJson);
    final schemaVersion = decoded['schemaVersion'] as int;
    final notes = decoded['notes'] as Map<String, dynamic>;
    final highlights = decoded['highlights'] as Map<String, dynamic>;
    final bookmarks = decoded['bookmarks'] as Map<String, dynamic>;
    final readingPlans = decoded['readingPlans'] as Map<String, dynamic>;
    final readChapters = decoded['readChapters'] as List<dynamic>;
    final settings = decoded['settings'] as Map<String, dynamic>;

    final planProgressCount =
        readingPlans.keys.where((k) => !k.startsWith('_')).length;

    return BackupPreview(
      schemaVersion: schemaVersion,
      exportedAt: decoded['exportedAt']?.toString(),
      notesCount: notes.length,
      highlightsCount: highlights.length,
      bookmarksCount: bookmarks.length,
      readingPlansCount: planProgressCount,
      chaptersReadCount: readChapters.length,
      hasSettings: settings.isNotEmpty,
    );
  }

  static Future<BackupPreview> restoreFromJson(
    String rawJson, {
    required BackupRestoreMode mode,
    bool restoreSettings = true,
  }) async {
    final decoded = _decodeAndValidate(rawJson);
    final preview = parseAndPreview(rawJson);

    final notes = decoded['notes'] as Map<String, dynamic>;
    final highlights = decoded['highlights'] as Map<String, dynamic>;
    final bookmarks = decoded['bookmarks'] as Map<String, dynamic>;
    final readingPlans = decoded['readingPlans'] as Map<String, dynamic>;
    final readChapters = (decoded['readChapters'] as List<dynamic>)
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final readingDates = (decoded['readingDates'] as List<dynamic>)
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final settings = decoded['settings'] as Map<String, dynamic>;

    if (mode == BackupRestoreMode.replace) {
      await StorageService.notesBox.clear();
      await StorageService.highlightBox.clear();
      await StorageService.textsBox.clear();
      await StorageService.bookmarksBox.clear();
      await StorageService.readingPlansBox.clear();
    }

    for (final entry in notes.entries) {
      if (entry.value is Map) {
        await StorageService.notesBox
            .put(entry.key, Map<String, dynamic>.from(entry.value as Map));
      }
    }

    for (final entry in highlights.entries) {
      if (entry.value is Map) {
        final map = Map<String, dynamic>.from(entry.value as Map);
        final color = map['color'] is int ? map['color'] as int : 0;
        await StorageService.highlightBox.put(entry.key, color);
        if (map.containsKey('text') || map.containsKey('datetime')) {
          await StorageService.textsBox.put(entry.key, map);
        }
      } else if (entry.value is int) {
        await StorageService.highlightBox.put(entry.key, entry.value as int);
      }
    }

    for (final entry in bookmarks.entries) {
      if (entry.value is Map) {
        await StorageService.bookmarksBox
            .put(entry.key, Map<String, dynamic>.from(entry.value as Map));
      }
    }

    for (final entry in readingPlans.entries) {
      final key = entry.key;
      if (mode == BackupRestoreMode.merge &&
          !key.startsWith('_') &&
          entry.value is List) {
        final existing =
            StorageService.readingPlansBox.get(key, defaultValue: <dynamic>[]);
        final merged = <int>{
          if (existing is List)
            ...existing
                .map((e) => int.tryParse(e.toString()) ?? 0)
                .where((d) => d > 0),
          ...(entry.value as List)
              .map((e) => int.tryParse(e.toString()) ?? 0)
              .where((d) => d > 0),
        }.toList()
          ..sort();
        await StorageService.readingPlansBox.put(key, merged);
      } else {
        await StorageService.readingPlansBox.put(key, entry.value);
      }
    }

    if (mode == BackupRestoreMode.merge) {
      final mergedChapters = <String>{
        ...ReadingProgressService.getReadChapters(),
        ...readChapters,
      }.toList()
        ..sort();
      final mergedDates = <String>{
        ...ReadingProgressService.getReadingDates(),
        ...readingDates,
      }.toList()
        ..sort();
      await StorageService.readingPlansBox
          .put(ReadingProgressService.readChaptersKey, mergedChapters);
      await StorageService.readingPlansBox
          .put(ReadingProgressService.readingDatesKey, mergedDates);
    } else {
      await StorageService.readingPlansBox
          .put(ReadingProgressService.readChaptersKey, readChapters);
      await StorageService.readingPlansBox
          .put(ReadingProgressService.readingDatesKey, readingDates);
    }

    if (restoreSettings) {
      for (final key in _exportedSettingKeys) {
        if (settings.containsKey(key)) {
          await StorageService.setSetting<dynamic>(key, settings[key]);
        }
      }
    }

    return preview;
  }

  static Map<String, dynamic> _decodeAndValidate(String rawJson) {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Backup text is empty.');
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      throw const FormatException('Invalid JSON format.');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup must be a JSON object.');
    }

    final version = decoded['schemaVersion'];
    if (version is! int || version < 1 || version > currentSchemaVersion) {
      throw const FormatException(
          'Unsupported or missing backup schema version.');
    }

    Map<String, dynamic> asMap(String key) {
      final value = decoded[key];
      if (value == null) return <String, dynamic>{};
      if (value is Map<String, dynamic>) return value;
      throw FormatException('Invalid "$key" section in backup.');
    }

    List<dynamic> asList(String key) {
      final value = decoded[key];
      if (value == null) return <dynamic>[];
      if (value is List<dynamic>) return value;
      throw FormatException('Invalid "$key" section in backup.');
    }

    return <String, dynamic>{
      'schemaVersion': version,
      'exportedAt': decoded['exportedAt'],
      'notes': asMap('notes'),
      'highlights': asMap('highlights'),
      'bookmarks': asMap('bookmarks'),
      'readingPlans': asMap('readingPlans'),
      'readChapters': asList('readChapters'),
      'readingDates': asList('readingDates'),
      'settings': asMap('settings'),
    };
  }

  static Map<String, dynamic> _sanitizeMap(Map<dynamic, dynamic> raw) {
    final out = <String, dynamic>{};
    for (final entry in raw.entries) {
      out[entry.key.toString()] = _sanitizeValue(entry.value);
    }
    return out;
  }

  static dynamic _sanitizeValue(dynamic value) {
    if (value is Map) return _sanitizeMap(value);
    if (value is List) return value.map(_sanitizeValue).toList();
    if (value is num || value is String || value is bool || value == null) {
      return value;
    }
    return value.toString();
  }
}
