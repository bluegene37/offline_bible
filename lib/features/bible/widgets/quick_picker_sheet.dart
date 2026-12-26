import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/controllers/app_controller.dart';
// Gene - Dec, 26, 2026: import reading progress for recent passages and canonical book list
import '../../../core/services/reading_progress_service.dart';
import '../services/bible_service.dart';
import '../models/book_model.dart';
import '../controllers/bible_controller.dart';

enum _PickerTab { book, chapter, verse }

class QuickPickerSheet extends StatefulWidget {
  const QuickPickerSheet({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const QuickPickerSheet(),
    );
  }

  @override
  State<QuickPickerSheet> createState() => _QuickPickerSheetState();
}

class _QuickPickerSheetState extends State<QuickPickerSheet> {
  final AppController appController = Get.find<AppController>();
  late String currentBook;
  // Gene - Dec, 25, 2026: cache chapter list future in initState so rebuilds do not refetch
  late Future<List<Book>> _chaptersFuture;
  // Gene - Dec, 26, 2026: add Book/Chapter/Verse tabs, verse preview future, book filter, and recent chapter strip
  late int _selectedChapter;
  _PickerTab _activeTab = _PickerTab.chapter;
  String _bookQuery = '';
  late Future<List<Book>> _versesFuture;
  List<String> _recentPassages = const <String>[];

  @override
  void initState() {
    super.initState();
    currentBook = appController.bookSelected.value;
    _selectedChapter = appController.selectedChapter.value;
    _chaptersFuture = BibleService().getChapters(currentBook);
    _versesFuture = BibleService().getVerses(currentBook, _selectedChapter);
    _recentPassages = ReadingProgressService.getRecentPassages();
  }

  void _selectBook(String book) {
    setState(() {
      currentBook = book;
      _selectedChapter = 1;
      _chaptersFuture = BibleService().getChapters(currentBook);
      _versesFuture = BibleService().getVerses(currentBook, 1);
      _activeTab = _PickerTab.chapter;
    });
  }

  void _selectChapterForVerses(int chapter) {
    setState(() {
      _selectedChapter = chapter;
      _versesFuture = BibleService().getVerses(currentBook, chapter);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;

    return Material(
      color: bgColor,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        top: false,
        child: SizedBox(
          // Gene - Dec, 26, 2026: expand picker height slightly for Book/Chapter/Verse switcher and recent chips
          // height: MediaQuery.of(context).size.height * 0.6,
          height: MediaQuery.of(context).size.height * 0.72,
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
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    // Gene - Dec, 25, 2026: wrap title in Expanded and add Close tooltip
                    Expanded(
                      child: Text(
                        '$currentBook $_selectedChapter',
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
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
              if (_recentPassages.isNotEmpty) ...[
                SizedBox(
                  height: 48,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: _recentPassages.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final entry = _recentPassages[index];
                      final sep = entry.lastIndexOf(':');
                      if (sep <= 0) return const SizedBox.shrink();
                      final b = entry.substring(0, sep);
                      final c = int.tryParse(entry.substring(sep + 1)) ?? 1;
                      return ActionChip(
                        label: Text('$b $c'),
                        onPressed: () {
                          final bibleCtrl = Get.find<BibleController>();
                          appController.updateBookSelection(b, c);
                          bibleCtrl.loadChapter(b, c);
                          Navigator.pop(context);
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 6),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<_PickerTab>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: _PickerTab.book,
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Book'),
                        ),
                      ),
                      ButtonSegment(
                        value: _PickerTab.chapter,
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Chapter'),
                        ),
                      ),
                      ButtonSegment(
                        value: _PickerTab.verse,
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Verse'),
                        ),
                      ),
                    ],
                    selected: {_activeTab},
                    onSelectionChanged: (sel) {
                      setState(() => _activeTab = sel.first);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Divider(height: 1),
              Expanded(
                child: switch (_activeTab) {
                  _PickerTab.book => _buildBooksList(isDark),
                  _PickerTab.chapter => _buildChaptersGrid(),
                  _PickerTab.verse => _buildVersesGrid(),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChaptersGrid() {
    final bibleController = Get.find<BibleController>();

    return FutureBuilder<List<Book>>(
        // Gene - Dec, 25, 2026: use cached future and handle load errors instead of spinning forever
        // future: BibleService().getChapters(currentBook),
        future: _chaptersFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Could not load chapters.'),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          _chaptersFuture =
                              BibleService().getChapters(currentBook);
                        });
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final chapters = snapshot.data!;
          final colorScheme = Theme.of(context).colorScheme;

          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 5,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
            ),
            itemCount: chapters.length,
            itemBuilder: (context, index) {
              final chapterNumber = index + 1;
              final isCurrentSelection =
                  currentBook == appController.bookSelected.value &&
                      chapterNumber == appController.selectedChapter.value;
              final isRead = ReadingProgressService.isChapterRead(
                currentBook,
                chapterNumber,
              );

              return Semantics(
                button: true,
                selected: isCurrentSelection,
                label: isRead
                    ? 'Chapter $chapterNumber, read'
                    : 'Chapter $chapterNumber',
                child: InkWell(
                  onTap: () {
                    _selectChapterForVerses(chapterNumber);
                    appController.updateBookSelection(
                        currentBook, chapterNumber);
                    bibleController.loadChapter(currentBook, chapterNumber);
                    Navigator.pop(context);
                  },
                  onLongPress: () {
                    _selectChapterForVerses(chapterNumber);
                    setState(() => _activeTab = _PickerTab.verse);
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isCurrentSelection
                          ? Theme.of(context).primaryColor
                          : Theme.of(context)
                              .primaryColor
                              .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Text(
                              '$chapterNumber',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: isCurrentSelection
                                    ? colorScheme.onPrimary
                                    : Theme.of(context).primaryColor,
                              ),
                            ),
                          ),
                        ),
                        if (isRead)
                          Positioned(
                            top: 4,
                            right: 4,
                            child: Icon(
                              Icons.check_circle,
                              size: 12,
                              color: isCurrentSelection
                                  ? colorScheme.onPrimary
                                  : Theme.of(context).primaryColor,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        });
  }

  Widget _buildBooksList(bool isDark) {
    final allBooks = ReadingProgressService.canonicalBooks;
    final filtered = _bookQuery.trim().isEmpty
        ? allBooks
        : allBooks
            .where((b) => b.toLowerCase().contains(_bookQuery.toLowerCase()))
            .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Filter books...',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              filled: true,
              fillColor: isDark ? Colors.white10 : Colors.grey.shade100,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (value) => setState(() => _bookQuery = value),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final book = filtered[index];
              final isSelected = book == currentBook;
              final chapters =
                  ReadingProgressService.canonicalBookChapters[book] ?? 1;
              final readCount = ReadingProgressService.readCountForBook(book);
              return ListTile(
                dense: true,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                selected: isSelected,
                title: Text(
                  book,
                  style: TextStyle(
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  ),
                ),
                subtitle: Text(
                  readCount > 0
                      ? '$readCount / $chapters chapters read'
                      : '$chapters ${chapters == 1 ? 'chapter' : 'chapters'}',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: isSelected
                    ? Icon(Icons.check, color: Theme.of(context).primaryColor)
                    : const Icon(Icons.chevron_right, size: 18),
                onTap: () => _selectBook(book),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildVersesGrid() {
    final colorScheme = Theme.of(context).colorScheme;
    return FutureBuilder<List<Book>>(
      future: _versesFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load verses.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final verses = snapshot.data!;
        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 5,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
          ),
          itemCount: verses.length,
          itemBuilder: (context, index) {
            final v = verses[index];
            return Semantics(
              button: true,
              label: 'Verse ${v.verse}',
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  Navigator.pop(context);
                  appController.navigateToVerse(
                    currentBook,
                    _selectedChapter,
                    v.verse,
                    recordReturnPoint: false,
                  );
                },
                child: Container(
                  decoration: BoxDecoration(
                    color:
                        Theme.of(context).primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Text(
                        '${v.verse}',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
