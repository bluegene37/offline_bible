import 'package:flutter/material.dart';
import 'package:get/get.dart';
// Gene - Dec, 26, 2026: allow sharing a study note directly from NotesList
import 'package:share_plus/share_plus.dart';
import '../../../core/controllers/app_controller.dart';
import '../../../core/utils/text_utils.dart';
import '../../../core/utils/date_utils.dart' as du;
import '../../../core/utils/ui_utils.dart';
import '../../../core/widgets/outline_search_bar.dart';
import '../controllers/notes_controller.dart';
import 'note_editor_sheet.dart';

class NotesList extends StatelessWidget {
  const NotesList({super.key});

  @override
  Widget build(BuildContext context) {
    final appController = Get.find<AppController>();
    final notesController = Get.find<NotesController>();

    return Column(
      children: [
        _buildSearchBar(appController, notesController, context),
        // Gene - Dec, 26, 2026: show tag filter row when notes carry tags
        GetBuilder<NotesController>(
          builder: (controller) {
            final tags = controller.allNoteTags;
            if (tags.isEmpty) return const SizedBox.shrink();
            final activeTag = controller.selectedNoteTag.value;
            final accent = appController.activeThemeColor;
            return SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final tag in tags)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(tag),
                        selected: activeTag == tag,
                        selectedColor: accent.withValues(alpha: 0.2),
                        onSelected: (_) => controller.setNoteTagFilter(tag),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        Expanded(
          child: GetBuilder<NotesController>(
            builder: (controller) {
              if (controller.filteredNotes.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.edit_note,
                          size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 16),
                      Text(
                        'No notes found',
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Add notes to verses or try a different search.',
                        style: TextStyle(color: Colors.grey.shade500),
                      )
                    ],
                  ),
                );
              }

              return ListView.builder(
                physics: const BouncingScrollPhysics(),
                itemCount: controller.filteredNotes.length,
                itemBuilder: (context, index) {
                  final note = controller.filteredNotes[index];
                  final noteId = note['id'] as String;

                  return _buildNoteCard(
                      note, noteId, appController, notesController);
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSearchBar(AppController appController,
      NotesController notesController, BuildContext context) {
    return GetBuilder<AppController>(
      builder: (controller) {
        return OutlineSearchBar(
          clearButtonColor: _getSearchBarColor(controller),
          cursorColor: _getSearchBarColor(controller),
          searchButtonIconColor: _getSearchBarColor(controller),
          borderColor: _getSearchBarColor(controller),
          margin: const EdgeInsets.all(8.0),
          textEditingController: notesController.searchController,
          hintText: 'Search notes...',
          onSearchButtonPressed: (query) => notesController.filterNotes(query),
          onClearButtonPressed: (query) =>
              _clearSearch(notesController, context),
        );
      },
    );
  }

  Widget _buildNoteCard(Map<String, dynamic> note, String noteId,
      AppController appController, NotesController notesController) {
    final verseKeys = NotesController.verseKeysOfNote(note);
    final verseText = TextUtils.formatVerseKeysCompact(verseKeys);
    final tags = NotesController.tagsOfNote(note);

    return GetBuilder<AppController>(
      builder: (controller) {
        final isDarkMode = controller.themeMode.value;
        // In dark mode, ensure text is white/light. In light mode, use black or user choice.
        // For UI lists, standardizing on Black/White is usually better than the reader setting.
        final textColor = isDarkMode ? Colors.white : Colors.black87;
        final cardColor = isDarkMode ? Colors.grey[800] : null;
        final accent = controller.activeThemeColor;

        return Card(
          color: cardColor,
          child: ListTile(
            title: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$verseText - '
                        '${NotesController.versionOfNote(note, appController.bibleVersion.value)}',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 13,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const TextSpan(text: '\n\n'),
                  TextSpan(
                    text: "  ${note['notes']}",
                    style: TextStyle(
                      color: textColor,
                    ),
                  ),
                  const TextSpan(text: '\n\n'),
                  TextSpan(
                    text: du.DateUtils.formatForDisplay(
                        note['stamp']?.toString()),
                    style: TextStyle(
                      color: textColor,
                      fontSize: 13,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
            subtitle: tags.isEmpty
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: tags
                          .map((t) => Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '#$t',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: accent,
                                  ),
                                ),
                              ))
                          .toList(growable: false),
                    ),
                  ),
            trailing:
                _buildPopupMenu(noteId, note, notesController, isDarkMode),
          ),
        );
      },
    );
  }

  // Gene - Dec, 26, 2026: add Go to verse and Share actions to note menu
  // Widget _buildPopupMenu(String noteId, Map<String, dynamic> note,
  //     NotesController notesController, bool isDarkMode) {
  //   return PopupMenuButton<String>(
  //     icon:
  //         Icon(Icons.more_vert, color: isDarkMode ? Colors.white : Colors.grey),
  //     itemBuilder: (context) => [
  //       const PopupMenuItem(value: 'edit', child: Text('Edit')),
  //       const PopupMenuItem(value: 'delete', child: Text('Delete')),
  //     ],
  //     onSelected: (value) =>
  //         _handleMenuAction(value, noteId, note, notesController),
  //   );
  // }
  Widget _buildPopupMenu(String noteId, Map<String, dynamic> note,
      NotesController notesController, bool isDarkMode) {
    return Builder(
      builder: (buttonContext) => PopupMenuButton<String>(
        tooltip: 'Note options',
        icon: Icon(Icons.more_vert,
            color: isDarkMode ? Colors.white : Colors.grey.shade700),
        itemBuilder: (context) => const [
          PopupMenuItem(value: 'goto', child: Text('Go to verse')),
          PopupMenuItem(value: 'edit', child: Text('Edit')),
          PopupMenuItem(value: 'share', child: Text('Share')),
          PopupMenuItem(value: 'delete', child: Text('Delete')),
        ],
        onSelected: (value) {
          final box = buttonContext.findRenderObject() as RenderBox?;
          final origin = box != null && box.hasSize
              ? box.localToGlobal(Offset.zero) & box.size
              : null;
          _handleMenuAction(
            value,
            noteId,
            note,
            notesController,
            sharePositionOrigin: origin,
          );
        },
      ),
    );
  }

  Color _getSearchBarColor(AppController controller) {
    return controller.activeThemeColor;
  }

  void _clearSearch(NotesController notesController, BuildContext context) {
    notesController.searchController.clear();
    notesController.filterNotes('');
    FocusScope.of(context).unfocus();
  }

  void _handleMenuAction(
    String action,
    String noteId,
    Map<String, dynamic> note,
    NotesController notesController, {
    Rect? sharePositionOrigin,
  }) {
    switch (action) {
      case 'goto':
        final keys = NotesController.verseKeysOfNote(note);
        if (keys.isNotEmpty) {
          final parts = keys.first.split(':');
          if (parts.length >= 3) {
            final book = parts.sublist(0, parts.length - 2).join(':');
            final chapter = int.tryParse(parts[parts.length - 2]) ?? 1;
            final verse = int.tryParse(parts.last) ?? 1;
            Get.find<AppController>().navigateToVerse(book, chapter, verse);
          }
        }
        break;
      case 'edit':
        _showEditDialog(noteId, note, notesController);
        break;
      case 'share':
        final ref = TextUtils.formatVerseKeysCompact(
          NotesController.verseKeysOfNote(note),
        );
        final body = note['notes']?.toString() ?? '';
        SharePlus.instance.share(
          ShareParams(
            text: '$ref\n\n$body',
            sharePositionOrigin: sharePositionOrigin,
          ),
        );
        break;
      case 'delete':
        UiUtils.showConfirmationDialog(
          title: 'Delete Note?',
          content: 'This action cannot be undone.',
          onConfirm: () => notesController.deleteNote(noteId),
        );
        break;
    }
  }

  void _showEditDialog(String noteId, Map<String, dynamic> note,
      NotesController notesController) {
    Get.bottomSheet(
      NoteEditorSheet(
        verseKeys: NotesController.verseKeysOfNote(note),
        existingNoteId: noteId,
        initialText: note['notes']?.toString(),
        initialTags: NotesController.tagsOfNote(note),
      ),
      isScrollControlled: true,
    );
  }
}
