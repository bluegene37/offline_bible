import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:get/get.dart';
import '../../../core/controllers/app_controller.dart';
import '../../../core/constants/app_constants.dart';
// Gene - Dec, 26, 2026: show per-book chapter reading progress indicators on BooksPage
import '../../../core/services/reading_progress_service.dart';
import '../../home/widgets/continue_reading_card.dart';
import '../models/book_model.dart';
import '../services/bible_service.dart';

class BooksPage extends StatefulWidget {
  const BooksPage({super.key});

  @override
  State<BooksPage> createState() => _BooksPageState();
}

class _BooksPageState extends State<BooksPage> {
  final AppController appController = Get.find<AppController>();

  List<BookTitle> _oldTestamentBooks = [];
  List<BookTitle> _newTestamentBooks = [];

  String _searchQuery = '';
  // Gene - Dec, 25, 2026: track book list load error so failure shows retry instead of spinning forever
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadBooks();
  }

  // Gene - Dec, 25, 2026: guard setState with mounted and catch load failures in _loadBooks
  // void _loadBooks() async {
  //   final allBooks = await BibleService().getBookTitles('all');
  //   setState(() {
  //     _oldTestamentBooks = allBooks.where((b) => b.testament == 'old').toList();
  //     _newTestamentBooks = allBooks.where((b) => b.testament == 'new').toList();
  //   });
  // }
  Future<void> _loadBooks() async {
    if (_loadError != null && mounted) {
      setState(() => _loadError = null);
    }
    try {
      final allBooks = await BibleService().getBookTitles('all');
      if (!mounted) return;
      setState(() {
        _oldTestamentBooks =
            allBooks.where((b) => b.testament == 'old').toList();
        _newTestamentBooks =
            allBooks.where((b) => b.testament == 'new').toList();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Could not load Bible books.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: _loadError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_loadError!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _loadBooks,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : _oldTestamentBooks.isEmpty && _newTestamentBooks.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    const ContinueReadingCard(),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: 'Search books...',
                          prefixIcon: const Icon(Icons.search),
                          filled: true,
                          fillColor:
                              isDark ? Colors.grey[800] : Colors.grey[200],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: EdgeInsets.zero,
                        ),
                        onChanged: (value) =>
                            setState(() => _searchQuery = value.toLowerCase()),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Old Testament',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).primaryColor,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              'New Testament',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).primaryColor,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Divider(height: 1),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildBookColumn(_oldTestamentBooks, true),
                          ),
                          const VerticalDivider(width: 1),
                          Expanded(
                            child: _buildBookColumn(_newTestamentBooks, false),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildBookColumn(List<BookTitle> books, bool isOT) {
    List<BookTitle> displayBooks = books;

    if (_searchQuery.isNotEmpty) {
      displayBooks = displayBooks
          .where((b) => b.key.toLowerCase().contains(_searchQuery))
          .toList();
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
      itemCount: displayBooks.length,
      itemBuilder: (context, index) {
        final book = displayBooks[index];

        return Obx(() {
          appController.readingProgressTick.value;
          final isSelected = appController.bookSelected.value == book.key;
          final readChapters =
              ReadingProgressService.readCountForBook(book.key);
          final totalChapters =
              ReadingProgressService.canonicalBookChapters[book.key] ?? 1;
          final readRatio = (readChapters / totalChapters).clamp(0.0, 1.0);
          // The book name follows the reading font size; the chapter/verse
          // count deliberately does not, so the counts stay a quiet caption
          // however large the titles get.
          final nameSize = appController.fontSize.value;

          return InkWell(
            onTap: () => _selectBook(book.key),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              margin: const EdgeInsets.only(bottom: 2.0),
              padding:
                  const EdgeInsets.symmetric(horizontal: 12.0, vertical: 14.0),
              decoration: BoxDecoration(
                color: isSelected
                    ? Theme.of(context).primaryColor.withValues(alpha: 0.1)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          book.key,
                          // Wraps rather than ellipsises: at larger sizes a
                          // name like "2 Thessalonians" cannot fit one line in
                          // a two-column layout, and a truncated book name is
                          // worse than a two-line one.
                          softWrap: true,
                          style: TextStyle(
                            fontWeight:
                                isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected
                                ? Theme.of(context).primaryColor
                                : null,
                            fontSize: nameSize,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatBookSummary(book.val),
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.3,
                            color: isSelected
                                ? Theme.of(context)
                                    .primaryColor
                                    .withValues(alpha: 0.75)
                                : Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.color
                                    ?.withValues(alpha: 0.75),
                          ),
                        ),
                        if (readChapters > 0) ...[
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: LinearProgressIndicator(
                              value: readRatio,
                              minHeight: 3,
                              backgroundColor: Theme.of(context)
                                  .primaryColor
                                  .withValues(alpha: 0.14),
                              color: Theme.of(context).primaryColor,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (isSelected)
                    Icon(Icons.check,
                        size: 16, color: Theme.of(context).primaryColor),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  /// The bundled data spells the counts out already ("50 Chapters, 1,533
  /// Verses") but is inconsistent about thousands separators — some entries
  /// read "1288 Verses". Normalise so the column reads evenly.
  static String _formatBookSummary(String raw) {
    final normalized = raw.replaceAllMapped(RegExp(r'\d[\d,]*'), (match) {
      final digits = match[0]!.replaceAll(',', '');
      final number = int.tryParse(digits);
      if (number == null) return match[0]!;
      return NumberFormat.decimalPattern().format(number);
    });
    // One entry ships as "13  Chapters" with a doubled space.
    return normalized.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  void _selectBook(String bookKey) {
    appController.updateBookSelection(bookKey, 1);
    appController.navigateToPage(AppConstants.chaptersPageIndex);
  }
}
