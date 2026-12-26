import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/controllers/app_controller.dart';
import '../../../core/services/backup_service.dart';
import '../../notes/controllers/notes_controller.dart';

class BackupRestoreSheet extends StatefulWidget {
  const BackupRestoreSheet({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const BackupRestoreSheet(),
    );
  }

  @override
  State<BackupRestoreSheet> createState() => _BackupRestoreSheetState();
}

class _BackupRestoreSheetState extends State<BackupRestoreSheet> {
  final TextEditingController _importController = TextEditingController();
  BackupPreview? _preview;
  String? _errorMessage;
  bool _isBusy = false;

  @override
  void dispose() {
    _importController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appController = Get.find<AppController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = appController.activeThemeColor;
    final stats = BackupService.currentStats();

    return Material(
      color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.88,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : Colors.black12,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Backup & Restore',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Export or restore your notes, highlights, bookmarks, reading plans, and reading progress as plain offline JSON.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color:
                          isDark ? Colors.grey.shade400 : Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: isDark ? 0.14 : 0.08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        _statChip('Notes', stats.notesCount, accent),
                        _statChip('Highlights', stats.highlightsCount, accent),
                        _statChip('Bookmarks', stats.bookmarksCount, accent),
                        _statChip(
                            'Chapters Read', stats.chaptersReadCount, accent),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor:
                                appController.textColorDynamic.value,
                          ),
                          onPressed: _isBusy ? null : _copyBackup,
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          label: const Text('Copy Backup JSON'),
                        ),
                      ),
                      Builder(
                        builder: (buttonContext) => ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: OutlinedButton.icon(
                            onPressed: _isBusy
                                ? null
                                : () => _shareBackupFile(buttonContext),
                            icon: const Icon(Icons.ios_share_rounded, size: 18),
                            label: const Text('Share JSON File'),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 28),
                  Text(
                    'Restore from JSON',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _importController,
                    maxLines: 5,
                    minLines: 3,
                    decoration: InputDecoration(
                      hintText: 'Paste exported Offline Bible JSON here...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onChanged: (_) {
                      if (_preview != null || _errorMessage != null) {
                        setState(() {
                          _preview = null;
                          _errorMessage = null;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _pasteFromClipboard,
                        icon: const Icon(Icons.paste_rounded, size: 18),
                        label: const Text('Paste'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _validatePreview,
                        icon: const Icon(Icons.fact_check_outlined, size: 18),
                        label: const Text('Inspect Backup'),
                      ),
                    ],
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _errorMessage!,
                      style: TextStyle(
                        color:
                            isDark ? Colors.red.shade300 : Colors.red.shade800,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (_preview != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Backup verified:',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${_preview!.notesCount} notes, '
                            '${_preview!.highlightsCount} highlights, '
                            '${_preview!.bookmarksCount} bookmarks, '
                            '${_preview!.chaptersReadCount} chapters read.',
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(minHeight: 48),
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: accent,
                                    foregroundColor:
                                        appController.textColorDynamic.value,
                                  ),
                                  onPressed: _isBusy
                                      ? null
                                      : () => _applyRestore(
                                          BackupRestoreMode.merge),
                                  child: const Text('Merge with Existing'),
                                ),
                              ),
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(minHeight: 48),
                                child: OutlinedButton(
                                  onPressed: _isBusy
                                      ? null
                                      : () => _applyRestore(
                                          BackupRestoreMode.replace),
                                  child: const Text('Replace All Data'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _statChip(String label, int count, Color accent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$count',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: accent,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 12),
        ),
      ],
    );
  }

  Future<void> _copyBackup() async {
    final json = BackupService.exportToJsonString();
    await Clipboard.setData(ClipboardData(text: json));
    Get.snackbar('Backup Copied', 'Study backup JSON copied to clipboard');
  }

  Future<void> _shareBackupFile(BuildContext buttonContext) async {
    setState(() => _isBusy = true);
    final json = BackupService.exportToJsonString();
    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    try {
      final bytes = Uint8List.fromList(utf8.encode(json));
      final stamp = DateTime.now().toIso8601String().split('T').first;
      final file = XFile.fromData(
        bytes,
        mimeType: 'application/json',
        name: 'offline_bible_backup_$stamp.json',
      );
      await SharePlus.instance.share(
        ShareParams(
          files: [file],
          subject: 'Offline Bible Backup',
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      await SharePlus.instance.share(
        ShareParams(
          text: json,
          subject: 'Offline Bible Backup',
          sharePositionOrigin: origin,
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text ?? '';
    if (text.trim().isEmpty) {
      setState(() => _errorMessage = 'Clipboard is empty.');
      return;
    }
    _importController.text = text;
    _validatePreview();
  }

  void _validatePreview() {
    try {
      final preview = BackupService.parseAndPreview(_importController.text);
      setState(() {
        _preview = preview;
        _errorMessage = null;
      });
    } on FormatException catch (e) {
      setState(() {
        _preview = null;
        _errorMessage = e.message;
      });
    }
  }

  Future<void> _applyRestore(BackupRestoreMode mode) async {
    setState(() => _isBusy = true);
    try {
      await BackupService.restoreFromJson(
        _importController.text,
        mode: mode,
      );
      if (Get.isRegistered<AppController>()) {
        Get.find<AppController>().reloadSettingsFromStorage();
      }
      if (Get.isRegistered<NotesController>()) {
        final notes = Get.find<NotesController>();
        notes.loadNotes();
        notes.loadHighlights();
        notes.loadBookmarks();
      }
      if (mounted) {
        Navigator.pop(context);
      }
      Get.snackbar(
        'Restore Complete',
        mode == BackupRestoreMode.merge
            ? 'Backup merged into your library.'
            : 'Library replaced from backup.',
      );
    } on FormatException catch (e) {
      setState(() => _errorMessage = e.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }
}
