import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/controllers/app_controller.dart';
import '../../../core/utils/text_utils.dart';
import '../../bible/controllers/bible_controller.dart';
import '../controllers/notes_controller.dart';

class NoteEditorSheet extends StatefulWidget {
  final List<String> verseKeys;
  final String? existingNoteId;
  final String? initialText;

  const NoteEditorSheet({
    super.key,
    required this.verseKeys,
    this.existingNoteId,
    this.initialText,
  });

  @override
  State<NoteEditorSheet> createState() => _NoteEditorSheetState();
}

class _NoteEditorSheetState extends State<NoteEditorSheet> {
  late TextEditingController _textController;
  final AppController _appController = Get.find<AppController>();

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  // Previous implementation preserved per project policy:
  // @override
  // Widget build(BuildContext context) {
  //   return ConstrainedBox(
  //     constraints: BoxConstraints(
  //       maxHeight: MediaQuery.of(context).size.height * 0.85,
  //     ),
  //     child: Container(
  //       padding: EdgeInsets.only(
  //         bottom: MediaQuery.of(context).viewInsets.bottom,
  //         left: 20,
  //         right: 20,
  //         top: 20,
  //       ),
  //       decoration: BoxDecoration(
  //         color: Theme.of(context).scaffoldBackgroundColor,
  //         borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
  //         boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
  //       ),
  //       child: Column(
  //         mainAxisSize: MainAxisSize.max,
  //         crossAxisAlignment: CrossAxisAlignment.start,
  //         children: [
  //           _buildHeader(),
  //           const SizedBox(height: 20),
  //           _buildVerseReference(),
  //           const SizedBox(height: 20),
  //           Expanded(child: _buildEditor()),
  //           const SizedBox(height: 10),
  //           _buildActions(),
  //           const SizedBox(height: 20),
  //         ],
  //       ),
  //     ),
  //   );
  // }

  // Gene - Oct, 09, 2026: Positioned Save Note button at bottom with SafeArea, increased sheet height to 90%, and removed redundant viewInsets.bottom padding (which ModalBottomSheet already handles) so multiline text editor has ample room to expand.
  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.max,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 16),
                _buildVerseReference(),
                const SizedBox(height: 16),
                Expanded(child: _buildEditor()),
                const SizedBox(height: 16),
                _buildActions(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            widget.existingNoteId != null ? 'Edit Note' : 'New Note',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Raleway',
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: _appController.activeThemeColor,
            ),
          ),
        ),
        // Gene - Dec, 25, 2026: add Close tooltip on note editor close button
        // IconButton(
        //   onPressed: () => Get.back(),
        //   icon: const Icon(Icons.close),
        // ),
        IconButton(
          onPressed: () => Get.back(),
          tooltip: 'Close',
          icon: const Icon(Icons.close),
        ),
      ],
    );
  }

  Widget _buildVerseReference() {
    // Compact reference like "Genesis 1:1-3"
    String reference = TextUtils.formatVerseKeysCompact(widget.verseKeys);
    if (reference.isEmpty) reference = widget.verseKeys.join(', ');

    return Container(
      padding: const EdgeInsets.all(12),
      width: double.infinity,
      decoration: BoxDecoration(
        color: (_appController.activeThemeShade).withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: _appController.activeThemeShade,
        ),
      ),
      child: Text(
        reference,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).textTheme.bodyLarge?.color,
        ),
      ),
    );
  }

  // Previous implementation preserved per project policy:
  // Widget _buildEditor() {
  //   return TextField(
  //     controller: _textController,
  //     maxLines: null,
  //     expands: true,
  //     textAlignVertical: TextAlignVertical.top,
  //     autofocus: true,
  //     style: const TextStyle(fontSize: 16, height: 1.5),
  //     decoration: const InputDecoration(
  //       hintText: 'Write your thoughts here...',
  //       border: InputBorder.none,
  //       contentPadding: EdgeInsets.all(0),
  //     ),
  //   );
  // }

  // Gene - Oct, 09, 2026: Added explicit TextInputType.multiline and TextInputAction.newline so the enter key creates new lines and multiline notes expand smoothly.
  Widget _buildEditor() {
    return TextField(
      controller: _textController,
      maxLines: null,
      expands: true,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      textAlignVertical: TextAlignVertical.top,
      autofocus: true,
      style: const TextStyle(fontSize: 16, height: 1.5),
      decoration: const InputDecoration(
        hintText: 'Write your thoughts here...',
        border: InputBorder.none,
        contentPadding: EdgeInsets.all(0),
      ),
    );
  }

  Widget _buildActions() {
    // Gene - Dec, 25, 2026: use minHeight buttons for Dynamic Type and darker red for WCAG AA contrast in light mode
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final deleteColor = isDark ? Colors.red.shade300 : Colors.red.shade700;
    return Row(
      children: [
        if (widget.existingNoteId != null) ...[
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: deleteColor),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _deleteNote,
                child: Text(
                  'Delete',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: deleteColor,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _appController.activeThemeColor,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              onPressed: _saveNote,
              child: Text(
                'Save Note',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: _appController.textColorDynamic.value,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _deleteNote() {
    if (widget.existingNoteId != null) {
      Get.find<NotesController>().deleteNote(widget.existingNoteId!);
      // Force BibleController to refresh/update UI if needed,
      // though GetBuilder in VerseTile might need a trigger.
      // Usually AppController or BibleController update() will handle it.
      // Since verse tile listens to AppController, we should trigger an update there or just close.
      Get.find<AppController>().update();
      Get.back();
    }
  }

  void _saveNote() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    if (widget.existingNoteId != null) {
      // Update existing
      Get.find<NotesController>().updateNote(widget.existingNoteId!, text);
    } else {
      // Create new
      Get.find<BibleController>().saveNotes(widget.verseKeys, text);
    }
    Get.back(); // Close sheet
  }
}
