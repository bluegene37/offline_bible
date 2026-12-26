import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import '../controllers/bible_controller.dart';
// Gene - Dec, 26, 2026: show ChapterFooter at end of chapter with mark-read and next-chapter controls
import 'chapter_footer.dart';
import 'verse_tile.dart';

class VerseList extends StatelessWidget {
  const VerseList({super.key});

  @override
  Widget build(BuildContext context) {
    final bibleController = Get.find<BibleController>();
    // Gene - Dec, 26, 2026: center reader measure on wide screens and append ChapterFooter after last verse
    // return Obx(() => ScrollablePositionedList.builder(
    //       physics: const BouncingScrollPhysics(),
    //       padding: EdgeInsets.only(
    //         top: 10.0,
    //         bottom: 80.0 + bibleController.bottomPadding.value,
    //       ),
    //       itemCount: bibleController.currentVerses.length,
    //       itemBuilder: (context, index) {
    //         final verse = bibleController.currentVerses[index];
    //         // No per-item entrance animation: in a builder-backed list it
    //         // re-runs every time a row scrolls back into view, and the Opacity
    //         // layer it needed cost a saveLayer per verse.
    //         return VerseTile(
    //           verse: verse,
    //           index: index,
    //           isLastVerse: index == bibleController.currentVerses.length - 1,
    //           onTap: () =>
    //               _handleVerseTap(context, verse.verseKey, bibleController),
    //         );
    //       },
    //       itemScrollController: bibleController.itemScrollController,
    //       itemPositionsListener: bibleController.itemPositionsListener,
    //     ));
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740),
        child: Obx(() {
          final verseCount = bibleController.currentVerses.length;
          return ScrollablePositionedList.builder(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.only(
              top: 10.0,
              bottom: 80.0 + bibleController.bottomPadding.value,
            ),
            itemCount: verseCount > 0 ? verseCount + 1 : 0,
            itemBuilder: (context, index) {
              if (index == verseCount) {
                return const ChapterFooter();
              }
              final verse = bibleController.currentVerses[index];
              return VerseTile(
                verse: verse,
                index: index,
                isLastVerse: false,
                onTap: () =>
                    _handleVerseTap(context, verse.verseKey, bibleController),
              );
            },
            itemScrollController: bibleController.itemScrollController,
            itemPositionsListener: bibleController.itemPositionsListener,
          );
        }),
      ),
    );
  }

  void _handleVerseTap(
      BuildContext context, String verseKey, BibleController controller) {
    controller.toggleVerseSelection(verseKey);
  }
}
