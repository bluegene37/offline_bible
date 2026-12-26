import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/controllers/app_controller.dart';
import '../../../core/services/reading_progress_service.dart';
import '../controllers/bible_controller.dart';
import '../services/version_service.dart';

class ChapterFooter extends StatelessWidget {
  const ChapterFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final appController = Get.find<AppController>();
    final bibleController = Get.find<BibleController>();

    return Obx(() {
      appController.readingProgressTick.value;
      final book = appController.bookSelected.value;
      final chapter = appController.selectedChapter.value;
      final isRead = ReadingProgressService.isChapterRead(book, chapter);
      final nextChapter = bibleController.nextChapterLocation;
      final version = VersionService.byAbbrev(appController.bibleVersion.value);

      final brightness = Theme.of(context).brightness;
      final isDarkSurface = appController.readerIsDarkSurface(brightness);
      final ink = appController.readerInkColor(brightness);
      final accent = appController.activeThemeColor;

      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 36),
        child: Column(
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: isRead
                      ? FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor:
                                appController.textColorDynamic.value,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                          ),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            appController.toggleCurrentChapterRead();
                          },
                          icon: const Icon(Icons.check_circle_outline_rounded,
                              size: 20),
                          label: const Text('Chapter Read'),
                        )
                      : OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: ink,
                            side: BorderSide(
                              color: isDarkSurface
                                  ? Colors.white38
                                  : Colors.black38,
                            ),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                          ),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            appController.toggleCurrentChapterRead();
                          },
                          icon: const Icon(Icons.check_circle_outline_rounded,
                              size: 20),
                          label: const Text('Mark Chapter Read'),
                        ),
                ),
                if (nextChapter != null)
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: accent,
                        side: BorderSide(color: accent.withValues(alpha: 0.7)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        bibleController.navigateToNextChapter();
                      },
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      label: Text('Next: ${nextChapter.label}'),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              '${version.name} - ${version.copyright}',
              style: TextStyle(
                fontStyle: FontStyle.italic,
                fontSize: 11,
                color: ink.withValues(alpha: 0.72),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    });
  }
}
