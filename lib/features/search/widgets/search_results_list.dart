import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:substring_highlight/substring_highlight.dart';
import '../../../core/controllers/app_controller.dart';
import '../../bible/controllers/bible_controller.dart';
import '../../bible/models/book_model.dart';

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

        return ScrollablePositionedList.builder(
          physics: const BouncingScrollPhysics(),
          itemCount: controller.searchResults.length,
          padding: const EdgeInsets.only(top: 10.0),
          itemBuilder: (context, index) {
            final verse = controller.searchResults[index];

            return Card(
              child: GetBuilder<AppController>(
                builder: (appCtrl) {
                  return ListTile(
                    title: SubstringHighlight(
                      text: '${verse.book} ${verse.chapter}:${verse.verse}',
                      term: query,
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
                      term: query,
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
        );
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
