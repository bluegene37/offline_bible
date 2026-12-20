import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/controllers/app_controller.dart';
import '../../bible/services/bible_service.dart';
import '../../bible/services/verse_of_the_day_service.dart';
import '../services/bible_trivia_service.dart';

// Gene - Dec, 20, 2026: trivia screen showing Bible stats, records, and facts
class TriviaPage extends StatefulWidget {
  final BibleTriviaSnapshot? initialSnapshot;
  final void Function(VerseReference ref)? onOpenReference;

  const TriviaPage({
    super.key,
    this.initialSnapshot,
    this.onOpenReference,
  });

  @override
  State<TriviaPage> createState() => _TriviaPageState();
}

class _TriviaPageState extends State<TriviaPage> {
  static const int _collapseThreshold = 180;
  static const List<TriviaCategory> _orderedSections = <TriviaCategory>[
    TriviaCategory.verses,
    TriviaCategory.chapters,
    TriviaCategory.books,
    TriviaCategory.facts,
  ];

  TriviaCategory _selectedCategory = TriviaCategory.all;
  final Set<String> _expandedIds = <String>{};
  bool _isLoading = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    if (widget.initialSnapshot == null && !BibleService.isInitialized) {
      _loadBibleData();
    }
  }

  Future<void> _loadBibleData() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      await BibleService().getBookTitles('all');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Could not load Bible data for trivia.';
      });
    }
  }

  void _openReference(AppController appController, VerseReference ref) {
    final handler = widget.onOpenReference;
    if (handler != null) {
      handler(ref);
      return;
    }
    appController.navigateToVerse(ref.book, ref.chapter, ref.verse);
  }

  @override
  Widget build(BuildContext context) {
    final appController = Get.find<AppController>();

    return PopScope(
      canPop: Navigator.of(context).canPop(),
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) {
          appController.navigateToPage(AppConstants.settingsPageIndex);
        }
      },
      child: Scaffold(
        body: GetBuilder<AppController>(
          builder: (AppController controller) {
            return Obx(() {
              // Touch bibleVersion so switching translations recomputes trivia.
              controller.bibleVersion.value;
              final fontFamily = controller.globalFont.value;
              final accentColor = controller.activeThemeColor;
              final isDark = Theme.of(context).brightness == Brightness.dark;

              final snapshot = widget.initialSnapshot ??
                  BibleTriviaService.forCurrentBible();

              if (_isLoading) {
                return const Center(child: CircularProgressIndicator());
              }

              if (_loadError != null || snapshot == null) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lightbulb_outline_rounded,
                          size: 48,
                          color: isDark ? Colors.white54 : Colors.black45,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _loadError ?? 'Bible data is not ready yet.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _loadBibleData,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final mutedColor =
                  isDark ? Colors.grey.shade400 : Colors.grey.shade600;
              final cardColor = Theme.of(context).cardTheme.color ??
                  (isDark ? const Color(0xFF1E1E1E) : Colors.white);
              final borderColor = isDark
                  ? Colors.white12
                  : Colors.black.withValues(alpha: 0.06);

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  _buildHeader(snapshot, accentColor, mutedColor),
                  const SizedBox(height: 14),
                  _buildCategoryChips(accentColor, isDark),
                  if (_selectedCategory == TriviaCategory.all) ...[
                    const SizedBox(height: 16),
                    _buildOverviewGrid(
                      snapshot.overview,
                      accentColor,
                      mutedColor,
                      cardColor,
                      borderColor,
                    ),
                  ],
                  const SizedBox(height: 8),
                  ..._buildTriviaSections(
                    snapshot: snapshot,
                    appController: controller,
                    fontFamily: fontFamily,
                    accentColor: accentColor,
                    mutedColor: mutedColor,
                    cardColor: cardColor,
                    borderColor: borderColor,
                    isDark: isDark,
                  ),
                ],
              );
            });
          },
        ),
      ),
    );
  }

  Widget _buildHeader(
    BibleTriviaSnapshot snapshot,
    Color accentColor,
    Color mutedColor,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(Icons.lightbulb_rounded, color: accentColor, size: 26),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Bible Trivia',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                snapshot.versionAbbrev.toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: accentColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Records, counts, and notable facts from your active translation.',
          style: TextStyle(fontSize: 14, color: mutedColor),
        ),
      ],
    );
  }

  Widget _buildCategoryChips(Color accentColor, bool isDark) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: TriviaCategory.values.map((TriviaCategory category) {
        final isSelected = _selectedCategory == category;
        return FilterChip(
          label: Text(category.label),
          selected: isSelected,
          onSelected: (bool selected) {
            if (selected) {
              setState(() {
                _selectedCategory = category;
              });
            }
          },
          backgroundColor: Colors.transparent,
          selectedColor: accentColor.withValues(alpha: 0.2),
          checkmarkColor: accentColor,
          labelStyle: TextStyle(
            color: isSelected
                ? accentColor
                : (isDark ? Colors.white70 : Colors.black54),
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: isSelected
                  ? accentColor
                  : (isDark ? Colors.white24 : Colors.black26),
            ),
          ),
        );
      }).toList(growable: false),
    );
  }

  Widget _buildOverviewGrid(
    BibleOverviewStats overview,
    Color accentColor,
    Color mutedColor,
    Color cardColor,
    Color borderColor,
  ) {
    final fmt = NumberFormat.decimalPattern();
    final cards = <Widget>[
      _OverviewStatCard(
        icon: Icons.library_books_outlined,
        label: 'Books',
        value: fmt.format(overview.books),
        subtitle:
            '${fmt.format(overview.otBooks)} OT, ${fmt.format(overview.ntBooks)} NT',
        accentColor: accentColor,
        mutedColor: mutedColor,
        cardColor: cardColor,
        borderColor: borderColor,
      ),
      _OverviewStatCard(
        icon: Icons.grid_view_outlined,
        label: 'Chapters',
        value: fmt.format(overview.chapters),
        subtitle:
            '${fmt.format(overview.otChapters)} OT, ${fmt.format(overview.ntChapters)} NT',
        accentColor: accentColor,
        mutedColor: mutedColor,
        cardColor: cardColor,
        borderColor: borderColor,
      ),
      _OverviewStatCard(
        icon: Icons.format_list_numbered_rounded,
        label: 'Verses',
        value: fmt.format(overview.verses),
        subtitle:
            '${fmt.format(overview.otVerses)} OT, ${fmt.format(overview.ntVerses)} NT',
        accentColor: accentColor,
        mutedColor: mutedColor,
        cardColor: cardColor,
        borderColor: borderColor,
      ),
      _OverviewStatCard(
        icon: Icons.subject_rounded,
        label: 'Words',
        value: fmt.format(overview.words),
        subtitle: 'Total word count',
        accentColor: accentColor,
        mutedColor: mutedColor,
        cardColor: cardColor,
        borderColor: borderColor,
      ),
    ];

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth < 260) {
          return Column(
            children: [
              cards[0],
              const SizedBox(height: 10),
              cards[1],
              const SizedBox(height: 10),
              cards[2],
              const SizedBox(height: 10),
              cards[3],
            ],
          );
        }

        return Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 10),
                  Expanded(child: cards[1]),
                ],
              ),
            ),
            const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[2]),
                  const SizedBox(width: 10),
                  Expanded(child: cards[3]),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _buildTriviaSections({
    required BibleTriviaSnapshot snapshot,
    required AppController appController,
    required String fontFamily,
    required Color accentColor,
    required Color mutedColor,
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
  }) {
    final widgets = <Widget>[];
    if (_selectedCategory == TriviaCategory.all) {
      for (final section in _orderedSections) {
        final sectionItems = snapshot.itemsForCategory(section);
        if (sectionItems.isEmpty) continue;
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 8),
            child: Text(
              section.label,
              style: TextStyle(
                color: accentColor,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        );
        for (final item in sectionItems) {
          widgets.add(
            _buildTriviaCard(
              item: item,
              appController: appController,
              fontFamily: fontFamily,
              accentColor: accentColor,
              mutedColor: mutedColor,
              cardColor: cardColor,
              borderColor: borderColor,
              isDark: isDark,
            ),
          );
        }
      }
      return widgets;
    }

    final filtered = snapshot.itemsForCategory(_selectedCategory);
    widgets.add(const SizedBox(height: 8));
    for (final item in filtered) {
      widgets.add(
        _buildTriviaCard(
          item: item,
          appController: appController,
          fontFamily: fontFamily,
          accentColor: accentColor,
          mutedColor: mutedColor,
          cardColor: cardColor,
          borderColor: borderColor,
          isDark: isDark,
        ),
      );
    }
    return widgets;
  }

  Widget _buildTriviaCard({
    required TriviaItem item,
    required AppController appController,
    required String fontFamily,
    required Color accentColor,
    required Color mutedColor,
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
  }) {
    final preview = item.versePreview;
    final hasLongPreview =
        preview != null && preview.length > _collapseThreshold;
    final isExpanded = _expandedIds.contains(item.id);
    final primaryRef = item.primaryRef;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: cardColor,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    item.metric,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: accentColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              item.answer,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: accentColor,
              ),
            ),
            if (preview != null && preview.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.only(left: 12, top: 2, bottom: 2),
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: accentColor.withValues(alpha: 0.6),
                      width: 3,
                    ),
                  ),
                ),
                child: Text(
                  preview,
                  maxLines: hasLongPreview && !isExpanded ? 4 : null,
                  overflow: hasLongPreview && !isExpanded
                      ? TextOverflow.ellipsis
                      : TextOverflow.visible,
                  style: TextStyle(
                    fontFamily: fontFamily,
                    fontSize: 14.5,
                    fontStyle: FontStyle.italic,
                    height: 1.4,
                  ),
                ),
              ),
              if (hasLongPreview)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      minimumSize: const Size(0, 36),
                    ),
                    onPressed: () {
                      setState(() {
                        if (isExpanded) {
                          _expandedIds.remove(item.id);
                        } else {
                          _expandedIds.add(item.id);
                        }
                      });
                    },
                    child: Text(
                      isExpanded ? 'Show less' : 'Show full verse',
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 8),
            Text(
              item.detail,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.35,
                color: mutedColor,
              ),
            ),
            if (item.links.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: item.links.map((TriviaLink link) {
                  return ActionChip(
                    avatar: Icon(
                      Icons.menu_book_outlined,
                      size: 16,
                      color: accentColor,
                    ),
                    label: Text(link.label),
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : accentColor.withValues(alpha: 0.06),
                    side: BorderSide(color: borderColor),
                    onPressed: () => _openReference(appController, link.ref),
                  );
                }).toList(growable: false),
              ),
            ],
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.copy_rounded, size: 20),
                    tooltip: 'Copy trivia',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: item.shareText));
                      Get.snackbar('Copied', 'Trivia copied');
                    },
                  ),
                  Builder(
                    builder: (BuildContext buttonContext) => IconButton(
                      icon: const Icon(Icons.share_rounded, size: 20),
                      tooltip: 'Share trivia',
                      onPressed: () {
                        final box =
                            buttonContext.findRenderObject() as RenderBox?;
                        final origin = box != null && box.hasSize
                            ? box.localToGlobal(Offset.zero) & box.size
                            : null;
                        SharePlus.instance.share(
                          ShareParams(
                            text: item.shareText,
                            sharePositionOrigin: origin,
                          ),
                        );
                      },
                    ),
                  ),
                  if (item.links.isEmpty && primaryRef != null)
                    TextButton.icon(
                      onPressed: () =>
                          _openReference(appController, primaryRef),
                      icon: const Icon(Icons.read_more_rounded, size: 18),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Read'),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewStatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  final Color accentColor;
  final Color mutedColor;
  final Color cardColor;
  final Color borderColor;

  const _OverviewStatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.accentColor,
    required this.mutedColor,
    required this.cardColor,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: accentColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: mutedColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11.5,
              color: mutedColor,
            ),
          ),
        ],
      ),
    );
  }
}
