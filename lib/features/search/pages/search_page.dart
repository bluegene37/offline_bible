import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/controllers/app_controller.dart';
import '../../../core/widgets/outline_search_bar.dart';
import '../controllers/search_controller.dart';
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
          hintText: 'Search here...',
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _buildFilterChip('All', searchController, appController),
          _buildFilterChip('Old Testament', searchController, appController),
          _buildFilterChip('New Testament', searchController, appController),
        ],
      ),
    );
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
        labelStyle: TextStyle(
          color: isSelected
              ? themeColor
              : (isDark ? Colors.white70 : Colors.black87),
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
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
