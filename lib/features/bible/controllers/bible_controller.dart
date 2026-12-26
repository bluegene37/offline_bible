import 'dart:async';
import 'package:flutter/material.dart' hide DateUtils;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:get/get.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import '../../../core/controllers/app_controller.dart';
// Gene - Dec, 26, 2026: import reading progress service to log recent passages
import '../../../core/services/reading_progress_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/services/bible_audio_handler.dart';
import '../../../core/services/tts_service.dart';
import '../../../core/utils/date_utils.dart';
import '../models/book_model.dart';
import '../services/bible_service.dart';
import '../../notes/controllers/notes_controller.dart';

class BibleController extends GetxController {
  final AppController appController = Get.find<AppController>();
  final BibleService _bibleService = BibleService();
  final BibleAudioHandler _audio = Get.find<BibleAudioHandler>();

  ItemScrollController itemScrollController = ItemScrollController();
  ItemPositionsListener itemPositionsListener = ItemPositionsListener.create();
  final TextEditingController notesController = TextEditingController();

  final RxList<Book> currentVerses = <Book>[].obs;
  final RxList<Book> searchResults = <Book>[].obs;
  final RxList<Book> chapterList = <Book>[].obs;
  final RxDouble bottomPadding = 0.0.obs;
  final RxBool isLoading = false.obs;
  // Gene - Dec, 25, 2026: separate chapter list and search loading flags, and sequence searches to ignore stale results
  final RxBool isLoadingChapters = false.obs;
  final RxBool isSearching = false.obs;
  int _chapterLoadSeq = 0;
  int _searchRequestSeq = 0;
  String? _inFlightChapterKey;

  // TTS Audio State
  final RxBool isAudioPlaying = false.obs;
  final RxBool isAudioPaused = false.obs;
  final RxInt activeAudioVerseIndex = (-1).obs;
  final RxDouble audioSpeechRate = 0.5.obs;
  // Gene - Dec, 26, 2026: add audio pitch, auto-advance chapter, voice selection, sleep timer, scroll progress, and passage return stack
  final RxDouble audioPitch = 1.0.obs;
  final RxBool audioAutoAdvance = true.obs;
  final RxString audioVoiceName = ''.obs;
  final RxInt sleepTimerRemainingSeconds = 0.obs;
  Timer? _sleepTimer;
  final RxDouble chapterScrollProgress = 0.0.obs;
  final List<ChapterLocation> _returnStack = <ChapterLocation>[];
  final Rxn<ChapterLocation> returnPassage = Rxn<ChapterLocation>();

  int? pendingScrollVerseIndex;

  @override
  void onInit() {
    super.onInit();
    _setupScrollListener();
    final savedRate = StorageService.getSetting('audioSpeechRate', 0.5);
    audioSpeechRate.value = savedRate;
    TtsService().setRate(savedRate);

    final savedPitch = StorageService.getSetting('audioPitch', 1.0);
    audioPitch.value = savedPitch;
    TtsService().setPitch(savedPitch);

    audioAutoAdvance.value =
        StorageService.getSetting('audioAutoAdvance', true);
    final savedVoiceName = StorageService.getSetting('audioVoiceName', '');
    final savedVoiceLocale = StorageService.getSetting('audioVoiceLocale', '');
    audioVoiceName.value = savedVoiceName;
    if (savedVoiceName.isNotEmpty && savedVoiceLocale.isNotEmpty) {
      TtsService().setVoice({
        'name': savedVoiceName,
        'locale': savedVoiceLocale,
      });
    }

    // Playback can also be driven from the lock screen or a headset button,
    // so the reader mirrors the handler rather than owning the state.
    _audio.onVerseChanged = (index) {
      activeAudioVerseIndex.value = index;
      jumpToVerse(index);
      update();
    };
    _audio.onStateChanged = (state) {
      isAudioPlaying.value = state == TtsState.playing;
      isAudioPaused.value = state == TtsState.paused;
      if (state == TtsState.stopped) activeAudioVerseIndex.value = -1;
      update();
    };
    _audio.onChapterCompleted = _handleChapterAudioCompleted;
  }

  @override
  void onClose() {
    _cancelSleepTimer();
    stopAudio();
    notesController.dispose();
    super.onClose();
  }

  void _resetScrollControllers() {
    itemScrollController = ItemScrollController();
    itemPositionsListener = ItemPositionsListener.create();
    chapterScrollProgress.value = 0.0;
    _setupScrollListener();
    update();
  }

  void _setupScrollListener() {
    itemPositionsListener.itemPositions.addListener(() {
      final positions = itemPositionsListener.itemPositions.value;
      if (positions.isNotEmpty && currentVerses.isNotEmpty) {
        // Gene - Dec, 26, 2026: compute chapter reading scroll progress from visible verse indices
        var maxVisibleIndex = 0;
        for (final pos in positions) {
          if (pos.index > maxVisibleIndex) {
            maxVisibleIndex = pos.index;
          }
        }
        final denom = currentVerses.length > 1 ? currentVerses.length - 1 : 1;
        final nextProgress = (maxVisibleIndex / denom).clamp(0.0, 1.0);
        if ((nextProgress - chapterScrollProgress.value).abs() >= 0.01) {
          chapterScrollProgress.value = nextProgress;
        }
      }
    });
  }

  void recordReturnPassage(String book, int chapter) {
    if (book.isEmpty || chapter <= 0) return;
    final entry = ChapterLocation(book, chapter);
    _returnStack.add(entry);
    if (_returnStack.length > 25) {
      _returnStack.removeAt(0);
    }
    returnPassage.value = entry;
  }

  Future<void> goBackToReturnPassage() async {
    if (_returnStack.isEmpty) {
      returnPassage.value = null;
      return;
    }
    final target = _returnStack.removeLast();
    returnPassage.value = _returnStack.isEmpty ? null : _returnStack.last;
    await loadChapter(target.book, target.chapter);
  }

  void dismissReturnPassage() {
    _returnStack.clear();
    returnPassage.value = null;
  }

  void _cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
  }

  // Minutes: 0 = off, -1 = end of current chapter, >0 = countdown in minutes.
  void setSleepTimerMinutes(int minutes) {
    _cancelSleepTimer();
    if (minutes == 0) {
      sleepTimerRemainingSeconds.value = 0;
      update();
      return;
    }
    if (minutes < 0) {
      sleepTimerRemainingSeconds.value = -1;
      update();
      return;
    }
    sleepTimerRemainingSeconds.value = minutes * 60;
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final remaining = sleepTimerRemainingSeconds.value;
      if (remaining <= 1) {
        timer.cancel();
        _sleepTimer = null;
        sleepTimerRemainingSeconds.value = 0;
        stopAudio();
      } else {
        sleepTimerRemainingSeconds.value = remaining - 1;
      }
    });
    update();
  }

  Future<void> _handleChapterAudioCompleted() async {
    if (sleepTimerRemainingSeconds.value == -1) {
      sleepTimerRemainingSeconds.value = 0;
      update();
      return;
    }
    if (!audioAutoAdvance.value) return;
    final next = nextChapterLocation;
    if (next == null) return;
    await loadChapter(next.book, next.chapter);
    if (currentVerses.isNotEmpty) {
      await startChapterAudio(startIndex: 0);
    }
  }

  Future<void> setAudioPitch(double pitch) async {
    final clamped = pitch.clamp(0.7, 1.3);
    audioPitch.value = clamped;
    StorageService.setSetting('audioPitch', clamped);
    await TtsService().setPitch(clamped);
    update();
  }

  void setAudioAutoAdvance(bool enabled) {
    audioAutoAdvance.value = enabled;
    StorageService.setSetting('audioAutoAdvance', enabled);
    update();
  }

  Future<void> setAudioVoice(Map<String, String>? voice) async {
    if (voice == null) {
      audioVoiceName.value = '';
      StorageService.setSetting('audioVoiceName', '');
      StorageService.setSetting('audioVoiceLocale', '');
      await TtsService().setVoice(null);
    } else {
      audioVoiceName.value = voice['name'] ?? '';
      StorageService.setSetting('audioVoiceName', voice['name'] ?? '');
      StorageService.setSetting('audioVoiceLocale', voice['locale'] ?? '');
      await TtsService().setVoice(voice);
    }
    update();
  }

  // Audio. All of it goes through the media session so the lock screen,
  // headset buttons and the in-app bar stay in agreement.
  Future<void> toggleChapterAudio() async {
    if (isAudioPlaying.value) {
      await _audio.pause();
    } else {
      await _audio.play();
    }
  }

  Future<void> startChapterAudio({int startIndex = 0}) async {
    if (currentVerses.isEmpty) return;
    _publishChapterToAudio();
    await _audio.startFrom(startIndex);
  }

  Future<void> pauseAudio() => _audio.pause();

  Future<void> resumeAudio() => _audio.play();

  Future<void> stopAudio() async {
    _cancelSleepTimer();
    if (sleepTimerRemainingSeconds.value != 0) {
      sleepTimerRemainingSeconds.value = 0;
    }
    await _audio.stop();
    isAudioPlaying.value = false;
    isAudioPaused.value = false;
    activeAudioVerseIndex.value = -1;
    update();
  }

  Future<void> skipToNextVerse() => _audio.skipToNext();

  Future<void> skipToPreviousVerse() => _audio.skipToPrevious();

  Future<void> setAudioRate(double rate) async {
    audioSpeechRate.value = rate;
    StorageService.setSetting('audioSpeechRate', rate);
    await TtsService().setRate(rate);
    update();
  }

  /// Hands the loaded chapter to the media session so the notification and
  /// lock screen show the right reference before playback starts.
  void _publishChapterToAudio() {
    _audio.setChapter(
      verses: currentVerses
          .map((v) => 'Verse ${v.verse}. ${v.text}')
          .toList(growable: false),
      reference:
          '${appController.bookSelected.value} ${appController.selectedChapter.value}',
      version: appController.bibleVersion.value,
    );
  }

  void deleteHighlight(String verseKey) {
    deleteHighlights([verseKey]);
  }

  void deleteHighlights(List<String> verseKeys) {
    for (final key in verseKeys) {
      StorageService.highlightBox.delete(key);
      StorageService.textsBox.delete(key);
    }
    appController.clearTextSelection();
    if (Get.isRegistered<NotesController>()) {
      Get.find<NotesController>().loadHighlights();
    }
    appController.update();
  }

  /// True when [book]/[chapter] is already the loaded chapter, so a rebuild
  /// does not need to reload (which would reset scroll and stop audio).
  bool isChapterLoaded(String book, int chapter) {
    return currentVerses.isNotEmpty &&
        appController.bookSelected.value == book &&
        appController.selectedChapter.value == chapter &&
        currentVerses.first.book == book &&
        currentVerses.first.chapter == chapter;
  }

  // Gene - Dec, 25, 2026: expose in-flight check and safe pending scroll consumer for BiblePage
  bool isLoadingChapterKey(String book, int chapter) =>
      _inFlightChapterKey == '$book:$chapter';

  void consumePendingScroll() {
    final targetIndex = pendingScrollVerseIndex;
    if (targetIndex == null) return;
    pendingScrollVerseIndex = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      jumpToVerse(targetIndex);
    });
  }

  Future<void> loadChapter(String book, int chapter) async {
    final loadSeq = ++_chapterLoadSeq;
    _inFlightChapterKey = '$book:$chapter';
    stopAudio();
    // Wait for the Bible data to finish loading; getVerses retries and
    // reports the error if initialization failed.
    try {
      await BibleService.ready;
    } catch (_) {}
    try {
      isLoading.value = true;
      _resetScrollControllers();
      final verses = await _bibleService.getVerses(book, chapter);
      if (loadSeq != _chapterLoadSeq) return;
      currentVerses.value = verses;
      appController.updateBookSelection(book, chapter);
      // Gene - Dec, 26, 2026: record visited chapter in recent passage history
      unawaited(ReadingProgressService.recordRecentPassage(book, chapter));
      _publishChapterToAudio();
    } catch (e) {
      if (loadSeq == _chapterLoadSeq) {
        Get.snackbar('Error', 'Failed to load chapter: $e');
      }
    } finally {
      if (loadSeq == _chapterLoadSeq) {
        _inFlightChapterKey = null;
        isLoading.value = false;

        // Gene - Dec, 25, 2026: capture and clear pendingScrollVerseIndex before scheduling post-frame jump so overlapping loads never throw a null check error
        // // Handle pending scroll if any
        // if (pendingScrollVerseIndex != null) {
        //   WidgetsBinding.instance.addPostFrameCallback((_) {
        //     jumpToVerse(pendingScrollVerseIndex!);
        //     pendingScrollVerseIndex = null;
        //   });
        // }
        consumePendingScroll();
      }
    }
  }

  Future<void> loadChapters(String book) async {
    try {
      // Gene - Dec, 25, 2026: use dedicated isLoadingChapters flag so chapter list loads do not toggle BiblePage's spinner
      // isLoading.value = true;
      isLoadingChapters.value = true;
      final chapters = await _bibleService.getChapters(book);
      chapterList.value = chapters;
    } catch (e) {
      Get.snackbar('Error', 'Failed to load chapters: $e');
    } finally {
      // isLoading.value = false;
      isLoadingChapters.value = false;
    }
  }

  // Gene - Dec, 25, 2026: cancel stale in-flight searches when clearing or starting a new query
  void cancelSearch() {
    _searchRequestSeq++;
    isSearching.value = false;
    searchResults.clear();
    update();
  }

  // Gene - Dec, 26, 2026: support whole-word mode and current-book scope in verse search
  // Future<void> searchVerses(String query, {String scope = 'All'}) async {
  Future<void> searchVerses(
    String query, {
    String scope = 'All',
    bool wholeWordsOnly = false,
  }) async {
    final requestSeq = ++_searchRequestSeq;
    if (query.trim().isEmpty) {
      isSearching.value = false;
      searchResults.clear();
      update();
      return;
    }

    try {
      // Gene - Dec, 25, 2026: use isSearching flag and discard stale search results if a newer query arrived
      // isLoading.value = true;
      isSearching.value = true;
      update();
      // final results = await _bibleService.searchVerses(query, scope: scope);
      final results = await _bibleService.searchVerses(
        query,
        scope: scope,
        currentBook: appController.bookSelected.value,
        wholeWordsOnly: wholeWordsOnly,
      );
      if (requestSeq != _searchRequestSeq) return;
      searchResults.value = results;

      // Update bar title counter AFTER results are ready
      final count = searchResults.length;
      appController.barTitle.value =
          count > 0 ? 'Search result: $count' : 'Search';

      // Notify GetBuilder listeners that results changed
      update();
    } catch (e) {
      if (requestSeq == _searchRequestSeq) {
        Get.snackbar('Error', 'Search failed: $e');
      }
    } finally {
      if (requestSeq == _searchRequestSeq) {
        // isLoading.value = false;
        isSearching.value = false;
        update();
      }
    }
  }

  void jumpToVerse(int verseIndex) {
    if (verseIndex >= 0 && verseIndex < currentVerses.length) {
      if (itemScrollController.isAttached) {
        itemScrollController.jumpTo(index: verseIndex);
      }
    }
  }

  // Gene - Dec, 26, 2026: allow prev/next navigation to cross book boundaries from Genesis 1 through Revelation 22
  // void navigateToNextChapter() {
  //   if (appController.selectedChapter.value < appController.lastChapter) {
  //     final nextChapter = appController.selectedChapter.value + 1;
  //     loadChapter(appController.bookSelected.value, nextChapter);
  //   }
  // }
  //
  // void navigateToPreviousChapter() {
  //   if (appController.selectedChapter.value > 1) {
  //     final prevChapter = appController.selectedChapter.value - 1;
  //     loadChapter(appController.bookSelected.value, prevChapter);
  //   }
  // }
  ChapterLocation? get nextChapterLocation => BibleService.nextChapterOf(
        appController.bookSelected.value,
        appController.selectedChapter.value,
      );

  ChapterLocation? get previousChapterLocation =>
      BibleService.previousChapterOf(
        appController.bookSelected.value,
        appController.selectedChapter.value,
      );

  void navigateToNextChapter() {
    final next = nextChapterLocation;
    if (next != null) {
      loadChapter(next.book, next.chapter);
    }
  }

  void navigateToPreviousChapter() {
    final prev = previousChapterLocation;
    if (prev != null) {
      loadChapter(prev.book, prev.chapter);
    }
  }

  void toggleVerseSelection(String verseKey) {
    if (appController.textUnderline.contains(verseKey)) {
      appController.textUnderline.remove(verseKey);
    } else {
      appController.textUnderline.add(verseKey);
    }
    appController.update();
  }

  void saveHighlight(List<String> verseKeys, int colorIndex) {
    if (colorIndex == -1) {
      deleteHighlights(verseKeys);
      return;
    }
    final timestamp = DateUtils.timestampNow();

    for (final key in verseKeys) {
      StorageService.highlightBox.put(key, colorIndex);

      final verse = currentVerses
          .firstWhereOrNull((v) => '${v.book}:${v.chapter}:${v.verse}' == key);

      if (verse != null) {
        final highlightData = {
          'datetime': timestamp,
          'text': verse.text,
          'version': appController.bibleVersion.value,
          'color': colorIndex,
        };
        StorageService.textsBox.put(key, highlightData);
      }
    }

    appController.clearTextSelection();
    if (Get.isRegistered<NotesController>()) {
      Get.find<NotesController>().loadHighlights();
    }
    appController.update();
  }

  // Gene - Dec, 26, 2026: store optional note tags while staying backwards-compatible with existing callers
  // void saveNotes(List<String> verseKeys, String notes) {
  void saveNotes(
    List<String> verseKeys,
    String notes, {
    List<String> tags = const <String>[],
  }) {
    final timestamp = DateUtils.timestampNow();
    final noteId = DateUtils.generateUniqueId();
    final cleanTags =
        tags.map((t) => t.trim()).where((t) => t.isNotEmpty).toSet().toList();

    final noteData = {
      // 'verses' is the canonical reference list; 'book' keeps the legacy
      // stringified format so data written by newer builds stays readable
      // if the app is downgraded.
      'verses': verseKeys,
      'book': verseKeys.toString(),
      'stamp': timestamp,
      'notes': notes,
      // The translation the note was written against. Without it the list
      // labelled every note with whatever version happened to be loaded, so
      // switching translations silently relabelled the whole history.
      'version': appController.bibleVersion.value,
      if (cleanTags.isNotEmpty) 'tags': cleanTags,
    };

    StorageService.notesBox.put(noteId, noteData);
    appController.clearTextSelection();
    notesController.clear();
    // Refresh verse tiles so the note icon appears immediately
    appController.update();
    if (Get.isRegistered<NotesController>()) {
      Get.find<NotesController>().loadNotes();
    }
  }

  void toggleBookmarks(List<String> verseKeys) {
    final timestamp = DateUtils.timestampNow();
    int added = 0;

    for (final key in verseKeys) {
      if (StorageService.bookmarksBox.containsKey(key)) {
        StorageService.bookmarksBox.delete(key);
      } else {
        final verse = currentVerses.firstWhereOrNull(
            (v) => '${v.book}:${v.chapter}:${v.verse}' == key);
        if (verse != null) {
          final bookmarkData = {
            'datetime': timestamp,
            'text': verse.text,
            'version': appController.bibleVersion.value,
            'book': verse.book,
            'chapter': verse.chapter,
            'verse': verse.verse,
          };
          StorageService.bookmarksBox.put(key, bookmarkData);
          added++;
        }
      }
    }

    appController.clearTextSelection();
    Get.snackbar('Bookmarks',
        added > 0 ? 'Added to bookmarks' : 'Removed from bookmarks',
        snackPosition: SnackPosition.BOTTOM);
    appController.update();
    if (Get.isRegistered<NotesController>()) {
      Get.find<NotesController>().loadBookmarks();
    }
  }

  void copyVerses(List<String> verseKeys) {
    final text = _formatVerses(verseKeys);
    if (text == null) return;
    Clipboard.setData(ClipboardData(text: text));
    Get.snackbar('Copied', 'Verses copied to clipboard');
    appController.clearTextSelection();
  }

  // Gene - Dec, 2, 2026: Accept optional sharePositionOrigin so iPadOS share sheets anchor to the tapped button
  // void shareVerses(List<String> verseKeys) {
  //   final text = _formatVerses(verseKeys);
  //   if (text == null) return;
  //   SharePlus.instance.share(ShareParams(text: text));
  //   appController.clearTextSelection();
  // }
  void shareVerses(List<String> verseKeys, {Rect? sharePositionOrigin}) {
    final text = _formatVerses(verseKeys);
    if (text == null) return;
    SharePlus.instance.share(
      ShareParams(
        text: text,
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
    appController.clearTextSelection();
  }

  String? _formatVerses(List<String> verseKeys) {
    if (verseKeys.isEmpty) return null;

    final sortedKeys = List<String>.from(verseKeys)
      ..sort((a, b) {
        final indexA = currentVerses
            .indexWhere((v) => '${v.book}:${v.chapter}:${v.verse}' == a);
        final indexB = currentVerses
            .indexWhere((v) => '${v.book}:${v.chapter}:${v.verse}' == b);
        return indexA.compareTo(indexB);
      });

    final StringBuffer buffer = StringBuffer();
    String? currentBook;
    int? currentChapter;

    final firstKey = sortedKeys.first;
    final firstVerse = currentVerses.firstWhereOrNull(
        (v) => '${v.book}:${v.chapter}:${v.verse}' == firstKey);

    if (firstVerse != null) {
      buffer.writeln(
          '${firstVerse.book} ${firstVerse.chapter} (${appController.bibleVersion.value})\n');
      currentBook = firstVerse.book;
      currentChapter = firstVerse.chapter;
    }

    for (final key in sortedKeys) {
      final verse = currentVerses
          .firstWhereOrNull((v) => '${v.book}:${v.chapter}:${v.verse}' == key);
      if (verse != null) {
        if (verse.book != currentBook || verse.chapter != currentChapter) {
          buffer.writeln('\n${verse.book} ${verse.chapter}\n');
          currentBook = verse.book;
          currentChapter = verse.chapter;
        }
        buffer.write('[${verse.verse}] ${verse.text} ');
      }
    }
    return buffer.toString().trim();
  }
}
