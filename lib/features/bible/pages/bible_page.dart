import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/controllers/app_controller.dart';
// Gene - Dec, 26, 2026: import reading plan and progress services for inline plan completion bar
import '../../../core/services/reading_plan_service.dart';
import '../../../core/services/reading_progress_service.dart';
// import '../../../core/theme/app_colors.dart';
import '../controllers/bible_controller.dart';
import '../widgets/paragraph_verse_view.dart';
import '../widgets/verse_list.dart';
import '../widgets/selection_toolbar.dart';
import '../widgets/audio_player_bar.dart';

class BiblePage extends StatelessWidget {
  final String bookTitle;
  final int chapter;

  const BiblePage({
    super.key,
    required this.bookTitle,
    required this.chapter,
  });

  @override
  Widget build(BuildContext context) {
    final bibleController = Get.find<BibleController>();
    final appController = Get.find<AppController>();

    // Load chapter data when page is built, but skip when this chapter is
    // already loaded — a reload would reset scroll and stop chapter audio.
    // Gene - Dec, 25, 2026: skip duplicate loadChapter while same chapter is loading, and consume pending scroll directly when already loaded
    // WidgetsBinding.instance.addPostFrameCallback((_) {
    //   if (!bibleController.isChapterLoaded(bookTitle, chapter) ||
    //       bibleController.pendingScrollVerseIndex != null) {
    //     bibleController.loadChapter(bookTitle, chapter);
    //   }
    // });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!bibleController.isChapterLoaded(bookTitle, chapter)) {
        if (!bibleController.isLoadingChapterKey(bookTitle, chapter)) {
          bibleController.loadChapter(bookTitle, chapter);
        }
      } else if (bibleController.pendingScrollVerseIndex != null) {
        bibleController.consumePendingScroll();
      }
    });

    // Gene - Dec, 26, 2026: apply reader surface background, reading progress bar, paragraph view switch, and return/plan bars
    // final isDark = Theme.of(context).brightness == Brightness.dark;
    //
    // return Scaffold(
    //   // Paper, not the themed app surface — see AppColors.paperLight.
    //   backgroundColor: isDark ? AppColors.paperDark : AppColors.paperLight,
    //   body: GetBuilder<BibleController>(
    //     builder: (controller) {
    //       return GestureDetector(
    //         onHorizontalDragEnd: (details) {
    //           if (details.primaryVelocity == null) return;
    //           if (details.primaryVelocity! < -300) {
    //             // Swipe left -> Next chapter
    //             controller.navigateToNextChapter();
    //           } else if (details.primaryVelocity! > 300) {
    //             // Swipe right -> Previous chapter
    //             controller.navigateToPreviousChapter();
    //           }
    //         },
    //         child: Stack(
    //           children: [
    //             // The VerseList is always in the tree
    //             if (controller.currentVerses.isEmpty &&
    //                 !controller.isLoading.value)
    //               _buildEmptyState(context, controller, appController)
    //             else
    //               VerseList(
    //                 key: ValueKey(
    //                     '${appController.bookSelected.value}-${appController.selectedChapter.value}'),
    //               ),
    //
    //             // Show a loading indicator on top
    //             if (controller.isLoading.value)
    //               const Center(child: CircularProgressIndicator()),
    //
    //             // Selection Toolbar
    //             const SelectionToolbar(),
    //
    //             // Audio Player Bar
    //             const Align(
    //               alignment: Alignment.bottomCenter,
    //               child: AudioPlayerBar(),
    //             ),
    //           ],
    //         ),
    //       );
    //     },
    //   ),
    // );
    final brightness = Theme.of(context).brightness;

    return Obx(() {
      final bgColor = appController.readerBackgroundColor(brightness);
      final isParagraph = appController.paragraphMode.value;
      final scrollProgress = bibleController.chapterScrollProgress.value;
      final returnTarget = bibleController.returnPassage.value;
      final activePlan = appController.activePlanDay.value;
      final showPlanBanner = activePlan != null &&
          activePlan['book'] == appController.bookSelected.value &&
          activePlan['chapter'] == appController.selectedChapter.value;

      return Scaffold(
        backgroundColor: bgColor,
        body: GetBuilder<BibleController>(
          builder: (controller) {
            return GestureDetector(
              onHorizontalDragEnd: (details) {
                if (details.primaryVelocity == null) return;
                if (details.primaryVelocity! < -300) {
                  controller.navigateToNextChapter();
                } else if (details.primaryVelocity! > 300) {
                  controller.navigateToPreviousChapter();
                }
              },
              child: Column(
                children: [
                  SizedBox(
                    height: 2.5,
                    child: LinearProgressIndicator(
                      value: scrollProgress,
                      backgroundColor: Colors.transparent,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        appController.activeThemeColor.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                  if (showPlanBanner)
                    _buildPlanBanner(context, activePlan, appController),
                  Expanded(
                    child: Stack(
                      children: [
                        if (controller.currentVerses.isEmpty &&
                            !controller.isLoading.value)
                          _buildEmptyState(context, controller, appController)
                        else if (isParagraph)
                          ParagraphVerseView(
                            key: ValueKey(
                                'p-${appController.bookSelected.value}-${appController.selectedChapter.value}'),
                          )
                        else
                          VerseList(
                            key: ValueKey(
                                '${appController.bookSelected.value}-${appController.selectedChapter.value}'),
                          ),
                        if (controller.isLoading.value)
                          const Center(child: CircularProgressIndicator()),
                        if (returnTarget != null)
                          Positioned(
                            top: 8,
                            left: 16,
                            right: 16,
                            child: Center(
                              child: _buildReturnChip(
                                context,
                                returnTarget.label,
                                controller,
                                appController,
                              ),
                            ),
                          ),
                        const SelectionToolbar(),
                        const Align(
                          alignment: Alignment.bottomCenter,
                          child: AudioPlayerBar(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    });
  }

  Widget _buildReturnChip(
    BuildContext context,
    String label,
    BibleController controller,
    AppController appController,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = appController.activeThemeColor;

    return Material(
      elevation: 2,
      borderRadius: BorderRadius.circular(24),
      color: isDark ? const Color(0xFF262626) : Colors.white,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: accent.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              button: true,
              label: 'Return to $label',
              child: InkWell(
                borderRadius:
                    const BorderRadius.horizontal(left: Radius.circular(24)),
                onTap: () => controller.goBackToReturnPassage(),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 14, right: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.history_rounded, size: 18, color: accent),
                        const SizedBox(width: 6),
                        Text(
                          'Back to $label',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 18),
              tooltip: 'Dismiss return shortcut',
              onPressed: controller.dismissReturnPassage,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlanBanner(
    BuildContext context,
    Map<String, dynamic> activePlan,
    AppController appController,
  ) {
    final planId = activePlan['planId']?.toString() ?? '';
    final planTitle = activePlan['planTitle']?.toString() ?? 'Reading Plan';
    final dayNumber =
        activePlan['dayNumber'] is int ? activePlan['dayNumber'] as int : 1;
    final plan = ReadingPlanService.getPlanById(planId);
    final isDone = plan?.isDayCompleted(dayNumber) ?? false;
    final accent = appController.activeThemeColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.16 : 0.08),
        border: Border(
          bottom: BorderSide(color: accent.withValues(alpha: 0.2)),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.calendar_today_rounded, size: 16, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$planTitle - Day $dayNumber',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: plan == null
                ? null
                : () async {
                    await plan.toggleDayCompletion(dayNumber);
                    if (!isDone) {
                      await ReadingProgressService.markChapterRead(
                        appController.bookSelected.value,
                        appController.selectedChapter.value,
                      );
                    }
                    appController.notifyReadingProgressChanged();
                  },
            child: Text(isDone ? 'Completed' : 'Mark Done'),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            tooltip: 'Close plan bar',
            onPressed: appController.clearActivePlanDay,
          ),
        ],
      ),
    );
  }

  /// Shown when the reader has nothing to display. A failed load is a
  /// different problem from an empty chapter, and needs to say so — the
  /// startup path has no overlay to put a snackbar in.
  Widget _buildEmptyState(BuildContext context, BibleController controller,
      AppController appController) {
    return Obx(() {
      final error = appController.loadError.value;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                error == null ? Icons.menu_book_outlined : Icons.error_outline,
                size: 48,
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
              const SizedBox(height: 16),
              Text(
                error ?? 'No verses found for $bookTitle $chapter.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, height: 1.4),
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: () => error == null
                    ? controller.loadChapter(bookTitle, chapter)
                    : appController.retryLoad(),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    });
  }
}
