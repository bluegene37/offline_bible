import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/controllers/app_controller.dart';
import '../../../core/widgets/outline_search_bar.dart';
// Gene - Dec, 26, 2026: import BibleService and ReferenceParser for instant direct passage jump card
import '../../bible/services/bible_service.dart';
import '../controllers/search_controller.dart';
import '../services/reference_parser.dart';
import '../widgets/search_results_list.dart';
import '../widgets/search_history_list.dart';

class SearchPage extends StatelessWidget {
  const SearchPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Registered once. Calling Get.put here would build (and leak) a fresh
    // controller on every rebuild, since GetX keeps the first registration.
    final searchController = Get.isRegistered<BibleSearchController>()
        ? Get.find<BibleSearchController>()
        : Get.put(BibleSearchController());

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: GetBuilder<AppController>(
        builder: (controller) {
          return Column(
            children: [
              _buildSearchBar(controller, searchController, context),
              _buildFilterChips(controller, searchController),
              // Gene - Dec, 26, 2026: show instant jump card when query matches a Scripture reference
              _buildDirectReferenceCard(controller, searchController, context),
              Expanded(
                child: Obx(() => searchController.hideHistory.value
                    ? SearchResultsList(
                        query: searchController.searchQuery.value)
                    : const SearchHistoryList()),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSearchBar(AppController appController,
      BibleSearchController searchController, BuildContext context) {
    return Obx(() => OutlineSearchBar(
          clearButtonColor: _getClearButtonColor(appController),
          cursorColor: _getCursorColor(appController),
          searchButtonIconColor: _getSearchIconColor(appController),
          borderColor: _getBorderColor(appController),
          margin: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          textEditingController: searchController.textController,
          initText: searchController.searchQuery.value,
          // Gene - Dec, 26, 2026: hint at phrase search and direct reference jump
          // hintText: 'Search here...',
          hintText: 'Search words, "phrases", or John 3:16...',
          onSearchButtonPressed: (query) =>
              searchController.performSearch(query),
          onClearButtonPressed: (query) =>
              searchController.clearSearch(context),
          onKeywordChanged: (query) => searchController.updateQuery(query),
        ));
  }

  // Gene - Nov, 27, 2026: Replace fixed Row with Wrap so filter chips wrap cleanly on narrow phones and large Dynamic Type scales
  // Widget _buildFilterChips(
  //     AppController appController, BibleSearchController searchController) {
  //   return Container(
  //     padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  //     child: Row(
  //       children: [
  //         _buildFilterChip('All', searchController, appController),
  //         const SizedBox(width: 8),
  //         _buildFilterChip('Old Testament', searchController, appController),
  //         const SizedBox(width: 8),
  //         _buildFilterChip('New Testament', searchController, appController),
  //       ],
  //     ),
  //   );
  // }
  Widget _buildFilterChips(
      AppController appController, BibleSearchController searchController) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          _buildFilterChip('All', searchController, appController),
          _buildFilterChip('Old Testament', searchController, appController),
          _buildFilterChip('New Testament', searchController, appController),
          // Gene - Dec, 26, 2026: add Current Book scope and Whole Words toggle chips
          _buildFilterChip('Current Book', searchController, appController),
          _buildWholeWordsChip(searchController, appController),
        ],
      ),
    );
  }

  Widget _buildWholeWordsChip(
      BibleSearchController searchController, AppController appController) {
    return Obx(() {
      final isSelected = searchController.wholeWordsOnly.value;
      final themeColor = appController.activeThemeColor;
      final isDark = appController.themeMode.value;

      return FilterChip(
        label: const Text('Whole Words'),
        selected: isSelected,
        onSelected: (_) => searchController.toggleWholeWords(),
        backgroundColor: Colors.transparent,
        selectedColor: themeColor.withValues(alpha: 0.2),
        checkmarkColor: themeColor,
        // Gene - Dec, 26, 2026: match TriviaPage w600 black/white unselected labels so Raleway meets WCAG AA on Linux and Windows CI
        // labelStyle: TextStyle(
        //   color: isSelected
        //       ? themeColor
        //       : (isDark ? Colors.white70 : Colors.black87),
        //   fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        // ),
        labelStyle: TextStyle(
          color:
              isSelected ? themeColor : (isDark ? Colors.white : Colors.black),
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        side: BorderSide(
          color: isSelected
              ? themeColor
              : (isDark ? Colors.white38 : Colors.grey.shade700),
        ),
      );
    });
  }

  Widget _buildDirectReferenceCard(
    AppController appController,
    BibleSearchController searchController,
    BuildContext context,
  ) {
    return Obx(() {
      final ParsedReference? ref = searchController.parsedReference.value;
      if (ref == null) return const SizedBox.shrink();

      final verse = BibleService.verseOrNull(
        ref.book,
        ref.chapter,
        ref.targetVerse,
      );
      final accent = appController.activeThemeColor;
      final isDark = Theme.of(context).brightness == Brightness.dark;

      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Card(
          margin: EdgeInsets.zero,
          color: accent.withValues(alpha: isDark ? 0.16 : 0.08),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: accent.withValues(alpha: 0.4)),
          ),
          child: ListTile(
            leading: Icon(Icons.bolt_rounded, color: accent),
            title: Text(
              'Jump to ${ref.label}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: accent,
              ),
            ),
            subtitle: verse != null
                ? Text(
                    verse.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: appController.globalFont.value,
                      fontSize: 13.5,
                    ),
                  )
                : const Text('Open passage directly in the reader'),
            trailing: Icon(Icons.arrow_forward_rounded, color: accent),
            onTap: () {
              FocusScope.of(context).unfocus();
              appController.navigateToVerse(
                ref.book,
                ref.chapter,
                ref.targetVerse,
              );
            },
          ),
        ),
      );
    });
  }

  Widget _buildFilterChip(String label, BibleSearchController searchController,
      AppController appController) {
    return Obx(() {
      final isSelected = searchController.searchScope.value == label;
      final themeColor = appController.activeThemeColor;
      final isDark = appController.themeMode.value;

      return FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (selected) {
          if (selected) searchController.setSearchScope(label);
        },
        backgroundColor: Colors.transparent,
        selectedColor: themeColor.withValues(alpha: 0.2),
        checkmarkColor: themeColor,
        // Gene - Dec, 25, 2026: use black87 instead of black54 on unselected light search scope chips
        // labelStyle: TextStyle(
        //   color: isSelected
        //       ? themeColor
        //       : (isDark ? Colors.white70 : Colors.black54),
        //   fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        // ),
        // Gene - Dec, 26, 2026: match TriviaPage w600 black/white unselected labels so Raleway meets WCAG AA on Linux and Windows CI
        // labelStyle: TextStyle(
        //   color: isSelected
        //       ? themeColor
        //       : (isDark ? Colors.white70 : Colors.black87),
        //   fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        // ),
        labelStyle: TextStyle(
          color:
              isSelected ? themeColor : (isDark ? Colors.white : Colors.black),
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        side: BorderSide(
          // Gene - Dec, 25, 2026: pass side directly on FilterChip with WCAG-compliant border contrast
          // color: isSelected
          //     ? themeColor
          //     : (isDark ? Colors.white24 : Colors.black26),
          color: isSelected
              ? themeColor
              : (isDark ? Colors.white38 : Colors.grey.shade700),
        ),
      );
    });
  }

  Color _getClearButtonColor(AppController controller) {
    return controller.activeThemeColor;
  }

  Color _getCursorColor(AppController controller) {
    return controller.activeThemeColor;
  }

  Color _getSearchIconColor(AppController controller) {
    return controller.activeThemeColor;
  }

  Color _getBorderColor(AppController controller) {
    return controller.activeThemeColor;
  }
}
