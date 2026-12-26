import 'package:flutter/material.dart';
// Gene - Dec, 26, 2026: support keyboard navigation on desktop, web, and iPad keyboards
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/controllers/app_controller.dart';
import '../../../core/constants/app_constants.dart';
import '../../bible/controllers/bible_controller.dart';
import '../../navigation/widgets/bottom_navigation.dart';
import '../../bible/pages/bible_page.dart';
import '../../bible/pages/books_page.dart';
import '../../bible/pages/chapter_page.dart';
import '../../search/pages/search_page.dart';
import '../../notes/pages/notes_page.dart';
import '../../settings/pages/settings_page.dart';
import '../../plans/pages/reading_plans_page.dart';
// Gene - Dec, 20, 2026: import trivia page for Library navigation
import '../../trivia/pages/trivia_page.dart';
import '../../bible/widgets/floating_navigation.dart';
import '../../bible/widgets/quick_picker_sheet.dart';
import '../../bible/widgets/quick_display_sheet.dart';
import '../../settings/widgets/version_manager_sheet.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final AppController appController = Get.find<AppController>();

    return Obx(() {
      final int currentIndex = appController.globalIndex.value;

      // Gene - Dec, 26, 2026: wire desktop/tablet keyboard shortcuts without intercepting text inputs
      // return Scaffold(
      //   appBar: _buildAppBar(appController, context, currentIndex),
      //   body: SafeArea(child: _getCurrentPage(currentIndex)),
      //   floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      //   floatingActionButton: _shouldShowFloatingButton(appController)
      //       ? const FloatingNavigation()
      //       : null,
      //   bottomNavigationBar: BottomNavigation(
      //     onTabSelected: (index) => appController.navigateToPage(index),
      //   ),
      // );
      return CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.arrowRight): () {
            if (_isEditingText() ||
                appController.globalIndex.value !=
                    AppConstants.biblePageIndex) {
              return;
            }
            if (Get.isRegistered<BibleController>()) {
              Get.find<BibleController>().navigateToNextChapter();
            }
          },
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () {
            if (_isEditingText() ||
                appController.globalIndex.value !=
                    AppConstants.biblePageIndex) {
              return;
            }
            if (Get.isRegistered<BibleController>()) {
              Get.find<BibleController>().navigateToPreviousChapter();
            }
          },
          const SingleActivator(LogicalKeyboardKey.escape): () {
            if (appController.textUnderline.isNotEmpty) {
              appController.clearTextSelection();
            }
          },
          const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () {
            appController.navigateToPage(AppConstants.searchPageIndex);
          },
          const SingleActivator(LogicalKeyboardKey.keyK, control: true): () {
            appController.navigateToPage(AppConstants.searchPageIndex);
          },
        },
        child: Scaffold(
          appBar: _buildAppBar(appController, context, currentIndex),
          body: SafeArea(child: _getCurrentPage(currentIndex)),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerFloat,
          floatingActionButton: _shouldShowFloatingButton(appController)
              ? const FloatingNavigation()
              : null,
          bottomNavigationBar: BottomNavigation(
            onTabSelected: (index) => appController.navigateToPage(index),
          ),
        ),
      );
    });
  }

  static bool _isEditingText() {
    final primaryFocus = FocusManager.instance.primaryFocus;
    final ctx = primaryFocus?.context;
    if (ctx == null) return false;
    return ctx.widget is EditableText ||
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  PreferredSizeWidget _buildAppBar(
      AppController controller, BuildContext context, int currentIndex) {
    if (currentIndex == AppConstants.biblePageIndex) {
      // Gene - Dec, 25, 2026: make reader AppBar pills flexible with 48dp touch height, short BBE label, and icon tooltips
      // return AppBar(
      //   centerTitle: true,
      //   title: Row(
      //     mainAxisSize: MainAxisSize.min,
      //     children: [
      //       InkWell(
      //         onTap: () {
      //           QuickPickerSheet.show(context);
      //         },
      //         borderRadius: BorderRadius.circular(20),
      //         child: Container(
      //           padding:
      //               const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      //           decoration: BoxDecoration(
      //             color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
      //             borderRadius: BorderRadius.circular(20),
      //           ),
      //           child: Row(
      //             mainAxisSize: MainAxisSize.min,
      //             children: [
      //               Obx(() => Text(
      //                     '${controller.bookSelected.value} ${controller.selectedChapter.value}',
      //                     style: const TextStyle(
      //                         fontSize: 16, fontWeight: FontWeight.w600),
      //                   )),
      //               const SizedBox(width: 4),
      //               const Icon(Icons.keyboard_arrow_down, size: 18),
      //             ],
      //           ),
      //         ),
      //       ),
      //       const SizedBox(width: 8),
      //       InkWell(
      //         onTap: () {
      //           Get.bottomSheet(
      //             const VersionManagerSheet(),
      //             isScrollControlled: true,
      //           );
      //         },
      //         borderRadius: BorderRadius.circular(20),
      //         child: Container(
      //           padding:
      //               const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      //           decoration: BoxDecoration(
      //             color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
      //             borderRadius: BorderRadius.circular(20),
      //           ),
      //           child: Row(
      //             mainAxisSize: MainAxisSize.min,
      //             children: [
      //               Obx(() => Text(
      //                     controller.bibleVersion.value.toUpperCase(),
      //                     style: const TextStyle(
      //                         fontSize: 14, fontWeight: FontWeight.w600),
      //                   )),
      //               const SizedBox(width: 4),
      //               const Icon(Icons.keyboard_arrow_down, size: 18),
      //             ],
      //           ),
      //         ),
      //       ),
      //     ],
      //   ),
      //   actions: [
      //     IconButton(
      //       icon: const Icon(Icons.text_format),
      //       onPressed: () {
      //         QuickDisplaySheet.show(context);
      //       },
      //     ),
      //     IconButton(
      //       icon: const Icon(Icons.search),
      //       onPressed: () {
      //         controller.navigateToPage(AppConstants.searchPageIndex);
      //       },
      //     ),
      //   ],
      // );
      return AppBar(
        centerTitle: true,
        titleSpacing: 8,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Semantics(
                button: true,
                label: 'Select chapter',
                child: InkWell(
                  onTap: () {
                    QuickPickerSheet.show(context);
                  },
                  borderRadius: BorderRadius.circular(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Center(
                      widthFactor: 1,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .primaryColor
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Obx(() => Text(
                                    '${controller.bookSelected.value} ${controller.selectedChapter.value}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600),
                                  )),
                            ),
                            const SizedBox(width: 2),
                            const Icon(Icons.keyboard_arrow_down, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Semantics(
              button: true,
              label: 'Select Bible version',
              child: InkWell(
                onTap: () {
                  Get.bottomSheet(
                    const VersionManagerSheet(),
                    isScrollControlled: true,
                  );
                },
                borderRadius: BorderRadius.circular(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Center(
                    widthFactor: 1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .primaryColor
                            .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Obx(() => Text(
                                _shortVersionBadge(
                                    controller.bibleVersion.value),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600),
                              )),
                          const SizedBox(width: 2),
                          const Icon(Icons.keyboard_arrow_down, size: 18),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.text_format),
            tooltip: 'Display settings',
            onPressed: () {
              QuickDisplaySheet.show(context);
            },
          ),
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Search Bible',
            onPressed: () {
              controller.navigateToPage(AppConstants.searchPageIndex);
            },
          ),
        ],
      );
    }

    // Gene - Dec, 20, 2026: show a back button to Settings when viewing Bible Trivia
    // return AppBar(
    //   centerTitle: true,
    //   elevation: 0,
    //   title: Obx(() => Text(
    //         currentIndex == AppConstants.chaptersPageIndex
    //             ? controller.bookSelected.value
    //             : controller.barTitle.value,
    //         style: const TextStyle(
    //           fontSize: 20,
    //           fontWeight: FontWeight.w600,
    //           letterSpacing: -0.5,
    //         ),
    //       )),
    // );
    return AppBar(
      centerTitle: true,
      elevation: 0,
      leading: currentIndex == AppConstants.triviaPageIndex
          ? IconButton(
              icon: const Icon(Icons.arrow_back),
              tooltip: 'Back to Settings',
              onPressed: () =>
                  controller.navigateToPage(AppConstants.settingsPageIndex),
            )
          : null,
      title: Obx(() => Text(
            currentIndex == AppConstants.chaptersPageIndex
                ? controller.bookSelected.value
                : controller.barTitle.value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.5,
            ),
          )),
    );
  }

  Widget _getCurrentPage(int index) {
    final AppController appController = Get.find<AppController>();
    switch (index) {
      case AppConstants.booksPageIndex:
        return const BooksPage();
      case AppConstants.chaptersPageIndex:
        return const ChapterPage();
      case AppConstants.biblePageIndex:
        return BiblePage(
          bookTitle: appController.bookSelected.value,
          chapter: appController.selectedChapter.value,
        );
      case AppConstants.plansPageIndex:
        return const ReadingPlansPage();
      case AppConstants.searchPageIndex:
        return const SearchPage();
      case AppConstants.notesPageIndex:
        return const NotesPage();
      case AppConstants.settingsPageIndex:
        return const SettingsPage();
      // Gene - Dec, 20, 2026: render TriviaPage for the trivia route index
      case AppConstants.triviaPageIndex:
        return const TriviaPage();
      default:
        return BiblePage(
          bookTitle: appController.bookSelected.value,
          chapter: appController.selectedChapter.value,
        );
    }
  }

  bool _shouldShowFloatingButton(AppController controller) {
    return controller.globalIndex.value == AppConstants.biblePageIndex &&
        !controller.hideFloatingBtn.value &&
        controller.textUnderline.isEmpty;
  }

  // Gene - Dec, 25, 2026: shorten long version slugs like basicenglish so the reader AppBar badge fits on narrow phones
  static String _shortVersionBadge(String abbrev) {
    final normalized = abbrev.trim().toLowerCase();
    if (normalized == 'basicenglish') return 'BBE';
    return normalized.toUpperCase();
  }
}
