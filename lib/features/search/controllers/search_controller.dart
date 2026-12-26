import 'package:flutter/material.dart' hide DateUtils;
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/controllers/app_controller.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/utils/date_utils.dart';
import '../../bible/controllers/bible_controller.dart';
// Gene - Dec, 26, 2026: parse direct Scripture references like "John 3:16" from search queries
import '../services/reference_parser.dart';

class BibleSearchController extends GetxController {
  final TextEditingController textController = TextEditingController();
  final RxString searchQuery = ''.obs;
  final RxBool hideHistory = false.obs;
  final RxList<Map<String, dynamic>> searchHistory =
      <Map<String, dynamic>>[].obs;
  final RxString searchScope = 'All'.obs;
  // Gene - Dec, 26, 2026: track whole-word mode, live parsed reference, and active book result filter
  final RxBool wholeWordsOnly = false.obs;
  final Rxn<ParsedReference> parsedReference = Rxn<ParsedReference>();
  final RxString selectedResultBook = ''.obs;

  @override
  void onInit() {
    super.onInit();
    _loadSearchHistory();
  }

  @override
  void onClose() {
    textController.dispose();
    super.onClose();
  }

  /// Most recent searches only. Unbounded history was both a slow read and a
  /// list nobody scrolls to the bottom of.
  static const int _maxHistoryEntries = 50;

  void _loadSearchHistory() {
    final historyMap = StorageService.historyBox.toMap();
    // Keys are monotonic, so insertion order is chronological — newest first.
    searchHistory.value = historyMap.entries
        .map((entry) => {'id': entry.key, 'query': entry.value})
        .toList()
        .reversed
        .toList();
  }

  // Gene - Dec, 26, 2026: parse references, reset book filter, and forward whole-word option to searchVerses
  // void performSearch(String query) {
  //   if (query.trim().isEmpty) return;
  //
  //   searchQuery.value = query;
  //   hideHistory.value = true;
  //
  //   final bibleController = Get.find<BibleController>();
  //   bibleController.searchVerses(query, scope: searchScope.value);
  //
  //   _saveToHistory(query);
  // }
  void performSearch(String query) {
    if (query.trim().isEmpty) return;

    searchQuery.value = query;
    hideHistory.value = true;
    selectedResultBook.value = '';
    parsedReference.value = ReferenceParser.parse(query);

    final bibleController = Get.find<BibleController>();
    bibleController.searchVerses(
      query,
      scope: searchScope.value,
      wholeWordsOnly: wholeWordsOnly.value,
    );

    _saveToHistory(query);
  }

  void clearSearch(BuildContext context) {
    searchQuery.value = '';
    textController.clear();
    hideHistory.value = false;
    // Gene - Dec, 26, 2026: clear live reference preview and book filter on reset
    parsedReference.value = null;
    selectedResultBook.value = '';

    // Gene - Dec, 25, 2026: cancel any in-flight search so stale results do not overwrite the cleared state
    if (Get.isRegistered<BibleController>()) {
      Get.find<BibleController>().cancelSearch();
    }

    final appController = Get.find<AppController>();
    appController.barTitle.value = "Search";

    SystemChannels.textInput.invokeMethod('TextInput.hide');
    FocusScope.of(context).unfocus();
  }

  // Gene - Dec, 26, 2026: update live direct reference preview as user types
  // void updateQuery(String query) {
  //   if (query.isEmpty) {
  //     searchQuery.value = query;
  //     hideHistory.value = false;
  //   }
  // }
  void updateQuery(String query) {
    parsedReference.value = ReferenceParser.parse(query);
    if (query.isEmpty) {
      searchQuery.value = query;
      hideHistory.value = false;
      selectedResultBook.value = '';
    }
  }

  void _saveToHistory(String query) {
    final box = StorageService.historyBox;

    // Drop any earlier entry for the same query so it re-enters as newest.
    final duplicateKeys = box
        .toMap()
        .entries
        .where((entry) => entry.value == query)
        .map((entry) => entry.key)
        .toList();
    for (final key in duplicateKeys) {
      box.delete(key);
    }

    // A unique key, not a timestamp: two searches within the same second used
    // to collide and overwrite one another.
    box.put(DateUtils.generateUniqueId(), query);

    if (box.length > _maxHistoryEntries) {
      final excess = box.keys.take(box.length - _maxHistoryEntries).toList();
      for (final key in excess) {
        box.delete(key);
      }
    }

    _loadSearchHistory();
  }

  // Gene - Dec, 26, 2026: keep reference parse, book filter, and whole-word option in sync on history tap
  // void selectHistoryItem(String query) {
  //   searchQuery.value = query;
  //   textController.text = query;
  //   hideHistory.value = true;
  //
  //   final bibleController = Get.find<BibleController>();
  //   bibleController.searchVerses(query, scope: searchScope.value);
  //
  //   _saveToHistory(query);
  // }
  void selectHistoryItem(String query) {
    searchQuery.value = query;
    textController.text = query;
    hideHistory.value = true;
    selectedResultBook.value = '';
    parsedReference.value = ReferenceParser.parse(query);

    final bibleController = Get.find<BibleController>();
    bibleController.searchVerses(
      query,
      scope: searchScope.value,
      wholeWordsOnly: wholeWordsOnly.value,
    );

    _saveToHistory(query);
  }

  // Gene - Dec, 25, 2026: await Hive delete and clear calls before reloading searchHistory so the UI updates immediately
  // void deleteHistoryItem(String key) {
  //   StorageService.historyBox.delete(key);
  //   _loadSearchHistory();
  // }
  //
  // void clearAllHistory() {
  //   StorageService.historyBox.clear();
  //   _loadSearchHistory();
  // }
  Future<void> deleteHistoryItem(String key) async {
    await StorageService.historyBox.delete(key);
    _loadSearchHistory();
  }

  Future<void> clearAllHistory() async {
    await StorageService.historyBox.clear();
    _loadSearchHistory();
  }

  void setSearchScope(String scope) {
    searchScope.value = scope;
    if (searchQuery.isNotEmpty) {
      performSearch(searchQuery.value);
    }
  }

  // Gene - Dec, 26, 2026: toggle whole-word matching and filter results by book
  void toggleWholeWords() {
    wholeWordsOnly.value = !wholeWordsOnly.value;
    if (searchQuery.isNotEmpty) {
      performSearch(searchQuery.value);
    }
  }

  void setResultBookFilter(String book) {
    selectedResultBook.value = selectedResultBook.value == book ? '' : book;
  }
}
