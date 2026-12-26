import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/controllers/app_controller.dart';
import '../controllers/bible_controller.dart';

class FloatingNavigation extends StatelessWidget {
  const FloatingNavigation({super.key});

  @override
  Widget build(BuildContext context) {
    final AppController appController = Get.find();
    final BibleController bibleController = Get.find();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Obx(() {
      // Gene - Dec, 26, 2026: show cross-book destination labels so readers can keep going past book edges
      // final int currentChapter = appController.selectedChapter.value;
      // final String currentBook = appController.bookSelected.value;
      // final int lastChapter = appController.lastChapter;
      //
      // final bool canGoBack = currentChapter > 1;
      // final bool canGoForward = currentChapter < lastChapter;
      // Touch reactive fields so this rebuilds on every chapter/book change.
      appController.selectedChapter.value;
      appController.bookSelected.value;
      final prevLocation = bibleController.previousChapterLocation;
      final nextLocation = bibleController.nextChapterLocation;

      final bool canGoBack = prevLocation != null;
      final bool canGoForward = nextLocation != null;

      // Gene - Dec, 25, 2026: use minHeight instead of fixed height so scaled text does not clip
      // return Container(
      //   height: 52,
      //   margin: const EdgeInsets.only(bottom: 24, left: 16, right: 16),
      return Container(
        constraints: const BoxConstraints(minHeight: 52),
        margin: const EdgeInsets.only(bottom: 24, left: 16, right: 16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF222222).withValues(alpha: 0.95)
                    : Colors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: isDark ? Colors.white24 : Colors.black12,
                  width: 0.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.1),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  )
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildNavButton(
                    context,
                    appController,
                    icon: Icons.arrow_back_ios_new,
                    label: canGoBack ? prevLocation.label : 'Start of Bible',
                    onPressed: canGoBack
                        ? () {
                            HapticFeedback.selectionClick();
                            bibleController.navigateToPreviousChapter();
                          }
                        : null,
                    isEnabled: canGoBack,
                  ),
                  Container(
                    width: 1,
                    height: 24,
                    color: isDark ? Colors.white24 : Colors.black12,
                  ),
                  // Audio Listen Button
                  IconButton(
                    tooltip: 'Listen to Chapter',
                    icon: Obx(() => Icon(
                          bibleController.isAudioPlaying.value
                              ? Icons.pause_circle_filled_rounded
                              : Icons.volume_up_rounded,
                          color: appController.activeThemeColor,
                          size: 26,
                        )),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      bibleController.toggleChapterAudio();
                    },
                  ),
                  Container(
                    width: 1,
                    height: 24,
                    color: isDark ? Colors.white24 : Colors.black12,
                  ),
                  _buildNavButton(
                    context,
                    appController,
                    icon: Icons.arrow_forward_ios,
                    label: canGoForward ? nextLocation.label : 'End of Bible',
                    onPressed: canGoForward
                        ? () {
                            HapticFeedback.selectionClick();
                            bibleController.navigateToNextChapter();
                          }
                        : null,
                    isEnabled: canGoForward,
                    isNext: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildNavButton(
    BuildContext context,
    AppController appController, {
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    required bool isEnabled,
    bool isNext = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = appController.activeThemeColor;
    final textColor =
        isEnabled ? primaryColor : (isDark ? Colors.white38 : Colors.black38);

    return Expanded(
      child: InkWell(
        onTap: onPressed,
        borderRadius: isNext
            ? const BorderRadius.horizontal(right: Radius.circular(26))
            : const BorderRadius.horizontal(left: Radius.circular(26)),
        // Gene - Dec, 25, 2026: keep prev/next chapter tap areas at least 52dp tall for Android/iOS touch target guidelines
        // child: Padding(
        //   padding: const EdgeInsets.symmetric(horizontal: 14.0),
        //   child: Row(
        //     mainAxisAlignment: MainAxisAlignment.center,
        //     children: [
        //       if (!isNext) Icon(icon, color: textColor, size: 16),
        //       if (!isNext) const SizedBox(width: 8),
        //       Expanded(
        //         child: Text(
        //           label,
        //           style: TextStyle(
        //             color: textColor,
        //             fontWeight: FontWeight.w600,
        //             fontSize: 13,
        //           ),
        //           textAlign: isNext ? TextAlign.end : TextAlign.start,
        //           overflow: TextOverflow.ellipsis,
        //         ),
        //       ),
        //       if (isNext) const SizedBox(width: 8),
        //       if (isNext) Icon(icon, color: textColor, size: 16),
        //     ],
        //   ),
        // ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (!isNext) Icon(icon, color: textColor, size: 16),
                if (!isNext) const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                    textAlign: isNext ? TextAlign.end : TextAlign.start,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isNext) const SizedBox(width: 8),
                if (isNext) Icon(icon, color: textColor, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
