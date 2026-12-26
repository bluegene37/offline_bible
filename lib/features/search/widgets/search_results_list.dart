import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:substring_highlight/substring_highlight.dart';
import '../../../core/controllers/app_controller.dart';
import '../../bible/controllers/bible_controller.dart';
import '../../bible/models/book_model.dart';
// Gene - Dec, 26, 2026: import search controller and query parser for multi-term highlights and per-book result chips
import '../controllers/search_controller.dart';
import '../services/bible_search_index.dart';

class SearchResultsList extends StatelessWidget {
  final String query;

  const SearchResultsList({
    super.key,
    required this.query,
  });

  @override
  Widget build(BuildContext context) {
    return GetBuilder<BibleController>(
      builder: (controller) {
        // Gene - Dec, 25, 2026: read dedicated isSearching flag instead of shared chapter loading flag
        // if (controller.isLoading.value) {
        if (controller.isSearching.value) {
          return const Center(child: CircularProgressIndicator());
        }

        if (controller.searchResults.isEmpty && query.isNotEmpty) {
          // Gene - Dec, 26, 2026: avoid showing a confusing empty state when the direct reference jump card already matched
          final hasDirectRef = Get.isRegistered<BibleSearchController>() &&
              Get.find<BibleSearchController>().parsedReference.value != null;
          if (hasDirectRef) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(20.0),
                child: Text(
                  'Tap the passage card above to jump straight there, or search by keywords.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14),
                ),
              ),
            );
          }
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(15.0),
              child: Text(
                'No Result for: $query',
                style: const TextStyle(fontSize: 20),
              ),
            ),
          );
        }

        if (controller.searchResults.isEmpty) {
          return const Center(child: Text(' '));
        }

        // Gene - Dec, 26, 2026: show match count summary, per-book drilldown chips, and multi-term highlighting
        // return ScrollablePositionedList.builder(
        //   physics: const BouncingScrollPhysics(),
        //   itemCount: controller.searchResults.length,
        //   padding: const EdgeInsets.only(top: 10.0),
        //   itemBuilder: (context, index) {
        //     final verse = controller.searchResults[index];
        //     return Card(...);
        //   },
        // );
        final searchCtrl = Get.isRegistered<BibleSearchController>()
            ? Get.find<BibleSearchController>()
            : null;
        final highlightTerms = ParsedSearchQuery.parse(query).highlightTerms;
        final bookCounts = <String, int>{};
        for (final v in controller.searchResults) {
          bookCounts[v.book] = (bookCounts[v.book] ?? 0) + 1;
        }

        return Obx(() {
          final activeBookFilter = searchCtrl?.selectedResultBook.value ?? '';
          final displayedResults = activeBookFilter.isEmpty
              ? controller.searchResults
              : controller.searchResults
                  .where((v) => v.book == activeBookFilter)
                  .toList(growable: false);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Text(
                  '${controller.searchResults.length} '
                  '${controller.searchResults.length == 1 ? 'verse' : 'verses'} '
                  'across ${bookCounts.length} '
                  '${bookCounts.length == 1 ? 'book' : 'books'}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.grey.shade400
                        : Colors.grey.shade700,
                  ),
                ),
              ),
              if (bookCounts.length > 1 && searchCtrl != null)
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      for (final entry in bookCounts.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text('${entry.key} (${entry.value})'),
                            selected: activeBookFilter == entry.key,
                            onSelected: (_) =>
                                searchCtrl.setResultBookFilter(entry.key),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: ScrollablePositionedList.builder(
                  physics: const BouncingScrollPhysics(),
                  itemCount: displayedResults.length,
                  padding: const EdgeInsets.only(top: 6.0),
                  itemBuilder: (context, index) {
                    final verse = displayedResults[index];

                    return Card(
                      child: GetBuilder<AppController>(
                        builder: (appCtrl) {
                          return ListTile(
                            title: SubstringHighlight(
                              text:
                                  '${verse.book} ${verse.chapter}:${verse.verse}',
                              terms: highlightTerms.isEmpty
                                  ? [query]
                                  : highlightTerms,
                              textStyle: TextStyle(
                                fontSize: 15,
                                color: appCtrl.themeMode.value
                                    ? Colors.white
                                    : Colors.black87,
                                fontWeight: FontWeight.w400,
                                fontStyle: FontStyle.italic,
                              ),
                              textStyleHighlight: TextStyle(
                                color: _getHighlightColor(appCtrl),
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                            subtitle: SubstringHighlight(
                              text: verse.text,
                              terms: highlightTerms.isEmpty
                                  ? [query]
                                  : highlightTerms,
                              textStyle: TextStyle(
                                fontSize: 17,
                                color: appCtrl.themeMode.value
                                    ? Colors.white
                                    : Colors.black87,
                                fontWeight: FontWeight.w300,
                              ),
                              textStyleHighlight: TextStyle(
                                color: _getHighlightColor(appCtrl),
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                            onTap: () => _navigateToVerse(verse, appCtrl),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        });
      },
    );
  }

  Color _getHighlightColor(AppController controller) {
    return controller.activeThemeColor;
  }

  void _navigateToVerse(Book verse, AppController controller) {
    // navigateToVerse queues the scroll against the chapter load itself. The
    // old fixed 500ms delay raced it and silently did nothing on slow devices.
    controller.navigateToVerse(verse.book, verse.chapter, verse.verse);
  }
}
