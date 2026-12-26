import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/controllers/app_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../notes/controllers/notes_controller.dart';
import '../controllers/bible_controller.dart';
import '../models/book_model.dart';
import '../services/red_letter_service.dart';
import 'chapter_footer.dart';

// Continuous book-style paragraph view. Groups verses into readable prose
// paragraphs while preserving verse taps, highlights, red-letter text,
// audio tracking, and bookmark/note markers.
class ParagraphVerseView extends StatefulWidget {
  const ParagraphVerseView({super.key});

  @override
  State<ParagraphVerseView> createState() => _ParagraphVerseViewState();
}

class _ParagraphVerseViewState extends State<ParagraphVerseView> {
  final ScrollController _scrollController = ScrollController();
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _clearRecognizers();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _clearRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final max = _scrollController.position.maxScrollExtent;
    final bibleCtrl = Get.find<BibleController>();
    if (max <= 0) {
      bibleCtrl.chapterScrollProgress.value = 1.0;
      return;
    }
    final progress = (_scrollController.offset / max).clamp(0.0, 1.0);
    if ((progress - bibleCtrl.chapterScrollProgress.value).abs() >= 0.01) {
      bibleCtrl.chapterScrollProgress.value = progress;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bibleController = Get.find<BibleController>();

    return GetBuilder<AppController>(
      builder: (appController) {
        return Obx(() {
          final verses = bibleController.currentVerses;
          final activeAudioIdx = bibleController.activeAudioVerseIndex.value;
          final notesCtrl = Get.isRegistered<NotesController>()
              ? Get.find<NotesController>()
              : null;

          // Recreate tap recognizers cleanly for this build pass.
          _clearRecognizers();

          final paragraphs = _groupIntoParagraphs(verses);
          final brightness = Theme.of(context).brightness;
          final isDarkSurface = appController.readerIsDarkSurface(brightness);
          final inkColor = appController.readerInkColor(brightness);

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 740),
              child: ListView.builder(
                controller: _scrollController,
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  20,
                  18,
                  20,
                  96 + bibleController.bottomPadding.value,
                ),
                itemCount: paragraphs.length + 1,
                itemBuilder: (context, pIndex) {
                  if (pIndex == paragraphs.length) {
                    return const ChapterFooter();
                  }

                  final group = paragraphs[pIndex];
                  final spans = <InlineSpan>[];

                  for (var i = 0; i < group.length; i++) {
                    final entry = group[i];
                    final verse = entry.verse;
                    final verseKey = verse.verseKey;
                    final isSelected =
                        appController.textUnderline.contains(verseKey);
                    final highlightIndex =
                        notesCtrl?.highlightColorFor(verseKey);
                    final hasNote = notesCtrl?.hasNoteFor(verseKey) ?? false;
                    final hasBookmark =
                        notesCtrl?.hasBookmarkFor(verseKey) ?? false;
                    final isAudioActive = activeAudioIdx == entry.globalIndex;

                    final tapRecognizer = TapGestureRecognizer()
                      ..onTap = () {
                        HapticFeedback.selectionClick();
                        bibleController.toggleVerseSelection(verseKey);
                      };
                    _recognizers.add(tapRecognizer);

                    final hasHighlight = highlightIndex != null;
                    final textColor = (hasHighlight && !isDarkSurface)
                        ? Colors.black
                        : inkColor;
                    final bgColor = isAudioActive
                        ? appController.activeThemeColor.withValues(alpha: 0.22)
                        : _highlightBg(highlightIndex, isDarkSurface);

                    final baseStyle = TextStyle(
                      fontFamily: appController.globalFont.value,
                      fontSize: appController.fontSize.value,
                      height: appController.lineHeight.value,
                      color: textColor,
                      fontWeight:
                          isAudioActive ? FontWeight.w500 : FontWeight.normal,
                      decoration: isSelected ? TextDecoration.underline : null,
                      decorationStyle:
                          isSelected ? TextDecorationStyle.dashed : null,
                      backgroundColor: bgColor,
                    );

                    // Superscript verse number inline.
                    spans.add(
                      WidgetSpan(
                        alignment: PlaceholderAlignment.top,
                        child: Padding(
                          padding: EdgeInsets.only(
                            left: i == 0 ? 0 : 4,
                            right: 4,
                            top: 2,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${verse.verse}',
                                style: TextStyle(
                                  fontFamily: appController.globalFont.value,
                                  fontSize: appController.fontSize.value * 0.62,
                                  fontWeight: FontWeight.w700,
                                  color: textColor.withValues(alpha: 0.72),
                                ),
                              ),
                              if (hasBookmark)
                                Padding(
                                  padding: const EdgeInsets.only(left: 2),
                                  child: Icon(
                                    Icons.bookmark,
                                    size: 11,
                                    color: appController.activeThemeColor,
                                  ),
                                ),
                              if (hasNote)
                                Padding(
                                  padding: const EdgeInsets.only(left: 2),
                                  child: Icon(
                                    Icons.note,
                                    size: 11,
                                    color: appController.activeThemeColor,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );

                    spans.addAll(
                      _verseBodySpans(
                        verse: verse,
                        controller: appController,
                        baseStyle: baseStyle,
                        isDarkSurface: isDarkSurface,
                        recognizer: tapRecognizer,
                        trailingSpace: i < group.length - 1,
                      ),
                    );
                  }

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text.rich(
                      TextSpan(children: spans),
                    ),
                  );
                },
              ),
            ),
          );
        });
      },
    );
  }

  List<List<_IndexedVerse>> _groupIntoParagraphs(List<Book> verses) {
    const int versesPerParagraph = 4;
    final groups = <List<_IndexedVerse>>[];
    for (var i = 0; i < verses.length; i += versesPerParagraph) {
      final end = (i + versesPerParagraph).clamp(0, verses.length);
      groups.add([
        for (var j = i; j < end; j++) _IndexedVerse(j, verses[j]),
      ]);
    }
    return groups;
  }

  List<InlineSpan> _verseBodySpans({
    required Book verse,
    required AppController controller,
    required TextStyle baseStyle,
    required bool isDarkSurface,
    required TapGestureRecognizer recognizer,
    required bool trailingSpace,
  }) {
    final text = verse.text;
    final suffix = trailingSpace ? ' ' : '';

    if (!controller.showRedLetter) {
      return [
        TextSpan(
          text: '$text$suffix',
          style: baseStyle,
          recognizer: recognizer,
        ),
      ];
    }

    final ranges = RedLetterService.spansFor(verse.verseKey, text.length);
    if (ranges.isEmpty) {
      return [
        TextSpan(
          text: '$text$suffix',
          style: baseStyle,
          recognizer: recognizer,
        ),
      ];
    }

    final redStyle = baseStyle.copyWith(
      color: isDarkSurface ? AppColors.redLetterDark : AppColors.redLetterLight,
    );

    final out = <InlineSpan>[];
    var cursor = 0;
    for (final range in ranges) {
      final start = range[0], end = range[1];
      if (start < cursor) continue;
      if (start > cursor) {
        out.add(TextSpan(
          text: text.substring(cursor, start),
          style: baseStyle,
          recognizer: recognizer,
        ));
      }
      out.add(TextSpan(
        text: text.substring(start, end),
        style: redStyle,
        recognizer: recognizer,
      ));
      cursor = end;
    }
    if (cursor < text.length) {
      out.add(TextSpan(
        text: text.substring(cursor),
        style: baseStyle,
        recognizer: recognizer,
      ));
    }
    if (suffix.isNotEmpty) {
      out.add(TextSpan(text: suffix, style: baseStyle));
    }
    return out;
  }

  Color? _highlightBg(int? highlightIndex, bool isDarkSurface) {
    if (highlightIndex == null) return null;
    final color = AppColors.highlightColors[highlightIndex];
    return isDarkSurface ? color.withValues(alpha: 0.30) : color;
  }
}

class _IndexedVerse {
  final int globalIndex;
  final Book verse;

  const _IndexedVerse(this.globalIndex, this.verse);
}
