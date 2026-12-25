import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/controllers/app_controller.dart';
import '../services/bible_service.dart';
import '../models/book_model.dart';
import '../controllers/bible_controller.dart';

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

  @override
  void initState() {
    super.initState();
    currentBook = appController.bookSelected.value;
    _chaptersFuture = BibleService().getChapters(currentBook);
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
          height: MediaQuery.of(context).size.height * 0.6,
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
                    // Text(
                    //   'Select Chapter',
                    //   style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    //         fontWeight: FontWeight.bold,
                    //       ),
                    // ),
                    // const Spacer(),
                    // IconButton(
                    //   icon: const Icon(Icons.close),
                    //   onPressed: () => Navigator.pop(context),
                    // ),
                    Expanded(
                      child: Text(
                        'Select Chapter',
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
              const Divider(),
              Expanded(
                child: _buildChaptersGrid(),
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
                  chapterNumber == appController.selectedChapter.value;

              return Semantics(
                button: true,
                selected: isCurrentSelection,
                label: 'Chapter $chapterNumber',
                child: InkWell(
                  onTap: () {
                    appController.updateBookSelection(
                        currentBook, chapterNumber);
                    bibleController.loadChapter(currentBook, chapterNumber);
                    Navigator.pop(context);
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
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Text(
                          '$chapterNumber',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            // Gene - Dec, 25, 2026: use colorScheme.onPrimary instead of white so Dark Mode selected tiles stay readable
                            // color: isCurrentSelection
                            //     ? Colors.white
                            //     : Theme.of(context).primaryColor,
                            color: isCurrentSelection
                                ? colorScheme.onPrimary
                                : Theme.of(context).primaryColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        });
  }
}
