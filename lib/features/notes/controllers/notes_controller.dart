import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/controllers/app_controller.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/text_utils.dart';
import '../../../core/utils/date_utils.dart' as du;

class NotesController extends GetxController {
  final TextEditingController searchController = TextEditingController();
  final RxInt currentTab = 2.obs;
  final RxList<Map<String, dynamic>> notes = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> highlights = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> bookmarks = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> filteredNotes =
      <Map<String, dynamic>>[].obs;
  // Gene - Dec, 26, 2026: support note tag filter, highlight color/text filters, and bookmark search
  final RxString selectedNoteTag = ''.obs;
  final RxnInt selectedHighlightColor = RxnInt();
  final RxString highlightQuery = ''.obs;
  final RxString bookmarkQuery = ''.obs;

  /// verseKey -> noteId index rebuilt on every load, so verse tiles can
  /// check for notes in O(1) instead of scanning the whole notes box.
  final Map<String, String> _noteIdByVerse = {};

  /// verseKey -> highlight colour index, and the set of bookmarked verses.
  /// Verse tiles rebuild on every AppController update — a slider drag, a
  /// theme switch — and reading Hive per verse per rebuild made that cost
  /// scale with the length of the chapter.
  final Map<String, int> _highlightColorByVerse = {};
  final Set<String> _bookmarkedVerses = {};

  bool hasNoteFor(String verseKey) => _noteIdByVerse.containsKey(verseKey);

  String? noteIdForVerse(String verseKey) => _noteIdByVerse[verseKey];

  bool hasHighlightFor(String verseKey) =>
      _highlightColorByVerse.containsKey(verseKey);

  /// Highlight colour index for [verseKey], already clamped to the palette.
  int? highlightColorFor(String verseKey) {
    final index = _highlightColorByVerse[verseKey];
    if (index == null) return null;
    return (index >= 0 && index < AppColors.highlightColors.length) ? index : 0;
  }

  bool hasBookmarkFor(String verseKey) => _bookmarkedVerses.contains(verseKey);

  /// Reads a note's verse references, supporting both the current list
  /// format ('verses') and the legacy stringified format ('book').
  static List<String> verseKeysOfNote(Map<String, dynamic> note) {
    final verses = note['verses'];
    if (verses is List) {
      return verses.map((v) => v.toString()).toList();
    }
    final legacy = note['book']?.toString() ?? '';
    return TextUtils.cleanNotesText(legacy)
        .split(',')
        .map((k) => k.trim())
        .where((k) => k.isNotEmpty)
        .toList();
  }

  /// The translation a note was written against. Notes saved before the
  /// version was recorded carry no 'version', so they fall back to [fallback]
  /// (the active translation), which is what they always displayed.
  static String versionOfNote(Map<String, dynamic> note, String fallback) {
    final stored = note['version']?.toString().trim();
    final version = (stored == null || stored.isEmpty) ? fallback : stored;
    return version.toUpperCase();
  }

  // Gene - Dec, 26, 2026: read optional tags stored on a note cleanly
  static List<String> tagsOfNote(Map<String, dynamic> note) {
    final raw = note['tags'];
    if (raw is List) {
      return raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    }
    return const <String>[];
  }

  List<String> get allNoteTags {
    final tagSet = <String>{};
    for (final note in notes) {
      tagSet.addAll(tagsOfNote(note));
    }
    return tagSet.toList()..sort();
  }

  List<Map<String, dynamic>> get filteredHighlights {
    final colorFilter = selectedHighlightColor.value;
    final query = highlightQuery.value.trim().toLowerCase();
    return highlights.where((h) {
      if (colorFilter != null) {
        final raw = h['color'];
        final idx = raw is int ? raw : 0;
        if (idx != colorFilter) return false;
      }
      if (query.isNotEmpty) {
        final text = h['text']?.toString().toLowerCase() ?? '';
        final id = h['id']?.toString().toLowerCase() ?? '';
        if (!text.contains(query) && !id.contains(query)) return false;
      }
      return true;
    }).toList(growable: false);
  }

  List<Map<String, dynamic>> get filteredBookmarks {
    final query = bookmarkQuery.value.trim().toLowerCase();
    if (query.isEmpty) return bookmarks;
    return bookmarks.where((b) {
      final text = b['text']?.toString().toLowerCase() ?? '';
      final book = b['book']?.toString().toLowerCase() ?? '';
      final chapter = b['chapter']?.toString() ?? '';
      final verse = b['verse']?.toString() ?? '';
      final ref = '$book $chapter:$verse';
      return text.contains(query) || ref.contains(query);
    }).toList(growable: false);
  }

  @override
  void onInit() {
    super.onInit();
    loadNotes();
    loadHighlights();
    loadBookmarks();
  }

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }

  void switchTab(int tab) {
    currentTab.value = tab;
    update();
  }

  void loadNotes() {
    final Map<dynamic, dynamic> rawNotes = StorageService.notesBox.toMap();
    _noteIdByVerse.clear();
    notes.value = rawNotes.entries.map((entry) {
      final note = Map<String, dynamic>.from(entry.value as Map);
      note['id'] = entry.key.toString();
      for (final verseKey in verseKeysOfNote(note)) {
        _noteIdByVerse[verseKey] = note['id'] as String;
      }
      return note;
    }).toList();

    // Sort by timestamp descending (newest first)
    notes.sort((a, b) {
      final String? timeA = a['stamp'] as String?;
      final String? timeB = b['stamp'] as String?;

      final dtA = du.DateUtils.parseDateTime(timeA);
      final dtB = du.DateUtils.parseDateTime(timeB);

      if (dtA == null && dtB == null) return 0;
      if (dtA == null) return 1; // Nulls last
      if (dtB == null) return -1;

      return dtB.compareTo(dtA);
    });

    // Gene - Dec, 25, 2026: keep active notes search filter applied after editing or deleting a note
    // filteredNotes.value = notes;
    // update();
    // Gene - Dec, 26, 2026: keep active text and tag filters applied after reload
    if (searchController.text.trim().isNotEmpty ||
        selectedNoteTag.value.isNotEmpty) {
      filterNotes(searchController.text);
    } else {
      filteredNotes.value = notes;
      update();
    }
    if (Get.isRegistered<AppController>()) {
      Get.find<AppController>().update();
    }
  }

  void loadHighlights() {
    _highlightColorByVerse
      ..clear()
      ..addEntries(
        StorageService.highlightBox.toMap().entries.map(
              (e) => MapEntry(
                e.key.toString(),
                e.value is int ? e.value as int : 0,
              ),
            ),
      );

    final Map<dynamic, dynamic> rawHighlights = StorageService.textsBox.toMap();
    highlights.value = rawHighlights.entries.map((entry) {
      final highlight = Map<String, dynamic>.from(entry.value as Map);
      highlight['id'] = entry.key.toString();
      return highlight;
    }).toList();

    // Sort by timestamp descending
    highlights.sort((a, b) {
      final String? timeA = a['datetime'] as String?;
      final String? timeB = b['datetime'] as String?;

      final dtA = du.DateUtils.parseDateTime(timeA);
      final dtB = du.DateUtils.parseDateTime(timeB);

      if (dtA == null && dtB == null) return 0;
      if (dtA == null) return 1;
      if (dtB == null) return -1;

      return dtB.compareTo(dtA);
    });
    update();
    if (Get.isRegistered<AppController>()) {
      Get.find<AppController>().update();
    }
  }

  void loadBookmarks() {
    _bookmarkedVerses
      ..clear()
      ..addAll(StorageService.bookmarksBox.keys.map((k) => k.toString()));

    final Map<dynamic, dynamic> rawBookmarks =
        StorageService.bookmarksBox.toMap();
    bookmarks.value = rawBookmarks.entries.map((entry) {
      final bookmark = Map<String, dynamic>.from(entry.value as Map);
      bookmark['id'] = entry.key.toString();
      return bookmark;
    }).toList();

    bookmarks.sort((a, b) {
      final String? timeA = a['datetime'] as String?;
      final String? timeB = b['datetime'] as String?;

      final dtA = du.DateUtils.parseDateTime(timeA);
      final dtB = du.DateUtils.parseDateTime(timeB);

      if (dtA == null && dtB == null) return 0;
      if (dtA == null) return 1;
      if (dtB == null) return -1;

      return dtB.compareTo(dtA);
    });
    update();
    if (Get.isRegistered<AppController>()) {
      Get.find<AppController>().update();
    }
  }

  // Gene - Dec, 26, 2026: filter notes by text, reference, and active tag chip
  // void filterNotes(String query) {
  //   if (query.trim().isEmpty) {
  //     filteredNotes.value = notes;
  //     update();
  //     return;
  //   }
  //
  //   final lowerQuery = query.toLowerCase();
  //   filteredNotes.value = notes.where((note) {
  //     final noteText = note['notes']?.toString().toLowerCase() ?? '';
  //     final bookText = TextUtils.cleanNotesText(note['book']?.toString() ?? '')
  //         .toLowerCase();
  //     return noteText.contains(lowerQuery) || bookText.contains(lowerQuery);
  //   }).toList();
  //   update();
  // }
  void filterNotes(String query) {
    final lowerQuery = query.trim().toLowerCase();
    final activeTag = selectedNoteTag.value;
    if (lowerQuery.isEmpty && activeTag.isEmpty) {
      filteredNotes.value = notes;
      update();
      return;
    }

    filteredNotes.value = notes.where((note) {
      final tags = tagsOfNote(note);
      if (activeTag.isNotEmpty && !tags.contains(activeTag)) {
        return false;
      }
      if (lowerQuery.isEmpty) return true;
      final noteText = note['notes']?.toString().toLowerCase() ?? '';
      final bookText = TextUtils.cleanNotesText(note['book']?.toString() ?? '')
          .toLowerCase();
      final tagMatch = tags.any((t) => t.toLowerCase().contains(lowerQuery));
      return noteText.contains(lowerQuery) ||
          bookText.contains(lowerQuery) ||
          tagMatch;
    }).toList();
    update();
  }

  void setNoteTagFilter(String tag) {
    selectedNoteTag.value = selectedNoteTag.value == tag ? '' : tag;
    filterNotes(searchController.text);
  }

  void setHighlightColorFilter(int? colorIndex) {
    selectedHighlightColor.value =
        selectedHighlightColor.value == colorIndex ? null : colorIndex;
    update();
  }

  void setHighlightQuery(String query) {
    highlightQuery.value = query;
    update();
  }

  void setBookmarkQuery(String query) {
    bookmarkQuery.value = query;
    update();
  }

  void deleteNote(String noteId) {
    StorageService.notesBox.delete(noteId);
    loadNotes();
  }

  void deleteHighlight(String highlightKey) {
    StorageService.highlightBox.delete(highlightKey);
    StorageService.textsBox.delete(highlightKey);
    loadHighlights();
  }

  void deleteBookmark(String key) {
    StorageService.bookmarksBox.delete(key);
    loadBookmarks();
  }

  // Gene - Dec, 26, 2026: persist optional note tags when updating an existing note
  // void updateNote(String noteId, String newNotes) {
  //   final existingNote = StorageService.notesBox.get(noteId);
  //   if (existingNote != null) {
  //     existingNote['notes'] = newNotes;
  //     existingNote['stamp'] = du.DateUtils.timestampNow();
  //     StorageService.notesBox.put(noteId, existingNote);
  //     loadNotes();
  //   }
  // }
  void updateNote(
    String noteId,
    String newNotes, {
    List<String>? tags,
  }) {
    final existingNote = StorageService.notesBox.get(noteId);
    if (existingNote != null) {
      existingNote['notes'] = newNotes;
      existingNote['stamp'] = du.DateUtils.timestampNow();
      if (tags != null) {
        final cleanTags = tags
            .map((t) => t.trim())
            .where((t) => t.isNotEmpty)
            .toSet()
            .toList();
        if (cleanTags.isEmpty) {
          existingNote.remove('tags');
        } else {
          existingNote['tags'] = cleanTags;
        }
      }
      StorageService.notesBox.put(noteId, existingNote);
      loadNotes();
    }
  }
}
