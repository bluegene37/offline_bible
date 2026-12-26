import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/controllers/app_controller.dart';
import '../../../core/utils/text_utils.dart';
import '../../settings/widgets/version_manager_sheet.dart';
import '../services/translation_compare_service.dart';

class CompareSheet extends StatefulWidget {
  final List<String> verseKeys;

  const CompareSheet({super.key, required this.verseKeys});

  static void show(BuildContext context, List<String> verseKeys) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CompareSheet(verseKeys: verseKeys),
    );
  }

  @override
  State<CompareSheet> createState() => _CompareSheetState();
}

class _CompareSheetState extends State<CompareSheet> {
  late Future<List<TranslationComparisonEntry>> _future;
  bool _highlightDiffs = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final app = Get.find<AppController>();
    _future = TranslationCompareService.compareVerses(
      widget.verseKeys,
      primaryAbbrev: app.bibleVersion.value,
    );
  }

  String get _referenceLabel {
    final compact = TextUtils.formatVerseKeysCompact(widget.verseKeys);
    return compact.isNotEmpty ? compact : widget.verseKeys.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final appController = Get.find<AppController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = appController.activeThemeColor;

    return Material(
      color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.78,
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Compare Translations',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            _referenceLabel,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: FutureBuilder<List<TranslationComparisonEntry>>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final entries =
                        snapshot.data ?? const <TranslationComparisonEntry>[];
                    if (entries.isEmpty) {
                      return const Center(
                        child: Text('No translations available to compare.'),
                      );
                    }

                    final primaryText = entries.first.text;
                    final canDiff = entries.length > 1;

                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (canDiff)
                                FilterChip(
                                  label: const Text('Highlight Differences'),
                                  selected: _highlightDiffs,
                                  selectedColor: accent.withValues(alpha: 0.2),
                                  checkmarkColor: accent,
                                  onSelected: (value) {
                                    setState(() => _highlightDiffs = value);
                                  },
                                ),
                              OutlinedButton.icon(
                                onPressed: () => _copyComparison(entries),
                                icon: const Icon(Icons.copy_rounded, size: 16),
                                label: const Text('Copy All'),
                              ),
                              if (!kIsWeb)
                                TextButton.icon(
                                  onPressed: () async {
                                    await Get.bottomSheet<void>(
                                      const VersionManagerSheet(),
                                      isScrollControlled: true,
                                    );
                                    if (!mounted) return;
                                    setState(_load);
                                  },
                                  icon: const Icon(Icons.download_rounded,
                                      size: 16),
                                  label: const Text('More Versions'),
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                            itemCount: entries.length +
                                (!kIsWeb && entries.length == 1 ? 1 : 0),
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              if (index == entries.length) {
                                return _buildDownloadPrompt(
                                    context, accent, isDark);
                              }
                              return _buildTranslationCard(
                                context,
                                entries[index],
                                primaryText: primaryText,
                                appController: appController,
                                isDark: isDark,
                              );
                            },
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTranslationCard(
    BuildContext context,
    TranslationComparisonEntry entry, {
    required String primaryText,
    required AppController appController,
    required bool isDark,
  }) {
    final accent = appController.activeThemeColor;
    final bodyStyle = TextStyle(
      fontFamily: appController.globalFont.value,
      fontSize: 15.5,
      height: 1.5,
      color: isDark ? Colors.white : Colors.black87,
    );

    final Widget verseWidget;
    if (_highlightDiffs && !entry.isPrimary && entry.isAvailable) {
      final tokens =
          TranslationCompareService.computeWordDiff(primaryText, entry.text);
      verseWidget = Text.rich(
        TextSpan(
          children: tokens.map((token) {
            if (!token.isDifferent) {
              return TextSpan(text: token.text, style: bodyStyle);
            }
            return TextSpan(
              text: token.text,
              style: bodyStyle.copyWith(
                backgroundColor: accent.withValues(alpha: isDark ? 0.30 : 0.16),
                fontWeight: FontWeight.w600,
              ),
            );
          }).toList(growable: false),
        ),
      );
    } else {
      verseWidget = Text(entry.text, style: bodyStyle);
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF262626) : const Color(0xFFF8F8F8),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: entry.isPrimary
              ? accent.withValues(alpha: 0.6)
              : (isDark ? Colors.white12 : Colors.black12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  entry.version.abbrev == 'basicenglish'
                      ? 'BBE'
                      : entry.version.abbrev.toUpperCase(),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  entry.version.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (entry.isPrimary)
                Text(
                  'Active',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: accent,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          verseWidget,
        ],
      ),
    );
  }

  Widget _buildDownloadPrompt(BuildContext context, Color accent, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Compare more offline translations',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Download WEB, ASV, YLT, BBE, or Webster to see them side by side here with zero internet needed.',
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white70 : Colors.black87,
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: accent),
            onPressed: () async {
              await Get.bottomSheet<void>(
                const VersionManagerSheet(),
                isScrollControlled: true,
              );
              if (!mounted) return;
              setState(_load);
            },
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Manage Translations'),
          ),
        ],
      ),
    );
  }

  void _copyComparison(List<TranslationComparisonEntry> entries) {
    final buffer = StringBuffer()..writeln(_referenceLabel);
    for (final entry in entries) {
      buffer
        ..writeln()
        ..writeln(
            '${entry.version.name} (${entry.version.abbrev.toUpperCase()}):')
        ..writeln(entry.text);
    }
    Clipboard.setData(ClipboardData(text: buffer.toString().trim()));
    Get.snackbar('Copied', 'Translation comparison copied to clipboard');
  }
}
