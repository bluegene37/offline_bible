import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/notes_controller.dart';
import '../../../core/controllers/app_controller.dart';
import '../../../core/utils/date_utils.dart' as du;
import '../../../core/utils/ui_utils.dart'; // For showConfirmationDialog

class BookmarksList extends StatelessWidget {
  const BookmarksList({super.key});

  @override
  Widget build(BuildContext context) {
    final notesController = Get.find<NotesController>();
    final appController = Get.find<AppController>();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Gene - Dec, 26, 2026: use theme-aware high-contrast muted text for bookmark empty states and dates
    final mutedColor = isDark ? Colors.grey.shade300 : Colors.grey.shade800;

    return Obx(() {
      if (notesController.bookmarks.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.bookmark_border,
                  size: 64, color: Colors.grey.shade400),
              const SizedBox(height: 16),
              // Text(
              //   'No bookmarks yet',
              //   style: TextStyle(
              //     fontSize: 18,
              //     color: Colors.grey.shade600,
              //     fontWeight: FontWeight.w500,
              //   ),
              // ),
              // const SizedBox(height: 8),
              // Text(
              //   'Bookmark verses to quickly find them later.',
              //   style: TextStyle(color: Colors.grey.shade500),
              // )
              Text(
                'No bookmarks yet',
                style: TextStyle(
                  fontSize: 18,
                  color: mutedColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Bookmark verses to quickly find them later.',
                style: TextStyle(
                  color: mutedColor,
                  fontWeight: FontWeight.w600,
                ),
              )
            ],
          ),
        );
      }

      // Gene - Dec, 26, 2026: add filter input above bookmarks list
      final filtered = notesController.filteredBookmarks;
      // final isDark = Theme.of(context).brightness == Brightness.dark;

      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Filter bookmarks...',
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                filled: true,
                fillColor: isDark ? Colors.white10 : Colors.grey.shade100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: notesController.setBookmarkQuery,
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                // Gene - Dec, 26, 2026: match mutedColor and w600 for WCAG AA contrast on light/dark backgrounds
                // ? Center(
                //     child: Text(
                //       'No matching bookmarks.',
                //       style: TextStyle(color: Colors.grey.shade600),
                //     ),
                //   )
                ? Center(
                    child: Text(
                      'No matching bookmarks.',
                      style: TextStyle(
                        color: mutedColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final bookmark = filtered[index];
                      final String key = bookmark['id']?.toString() ?? '';
                      final String text = bookmark['text']?.toString() ?? '';
                      final String date = du.DateUtils.formatForDisplay(
                          bookmark['datetime']?.toString());
                      final String book = bookmark['book']?.toString() ?? '';
                      final int chapter = bookmark['chapter'] is int
                          ? bookmark['chapter'] as int
                          : 0;
                      final int verse = bookmark['verse'] is int
                          ? bookmark['verse'] as int
                          : 0;
                      final String reference = '$book $chapter:$verse';

                      return Card(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        child: InkWell(
                          onTap: () {
                            appController.navigateToVerse(book, chapter, verse);
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        reference,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: appController.activeThemeColor,
                                        ),
                                      ),
                                    ),
                                    // Gene - Dec, 25, 2026: add delete tooltip and keep standard 48dp IconButton hit target
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline,
                                          size: 20),
                                      tooltip: 'Delete bookmark',
                                      onPressed: () {
                                        UiUtils.showConfirmationDialog(
                                          title: 'Delete Bookmark',
                                          content:
                                              'Are you sure you want to delete this bookmark?',
                                          onConfirm: () => notesController
                                              .deleteBookmark(key),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  text,
                                  style: const TextStyle(fontSize: 15),
                                ),
                                const SizedBox(height: 8),
                                // Gene - Dec, 26, 2026: darken 12px date label and bump weight for WCAG AA contrast
                                // Text(
                                //   date,
                                //   style: TextStyle(
                                //     fontSize: 12,
                                //     color: Colors.grey.shade600,
                                //   ),
                                // ),
                                Text(
                                  date,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: mutedColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    });
  }
}
