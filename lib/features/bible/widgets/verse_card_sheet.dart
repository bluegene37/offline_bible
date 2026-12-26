import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/controllers/app_controller.dart';

class _CardThemePreset {
  final String name;
  final List<Color> gradient;
  final Color textColor;
  final Color accentColor;

  const _CardThemePreset({
    required this.name,
    required this.gradient,
    required this.textColor,
    required this.accentColor,
  });
}

enum _CardAspect {
  square('Square', 1.0),
  portrait('Portrait', 4 / 5),
  wide('Wide', 16 / 9);

  final String label;
  final double ratio;
  const _CardAspect(this.label, this.ratio);
}

// Offline verse image card builder using RepaintBoundary PNG capture.
class VerseCardSheet extends StatefulWidget {
  final String verseText;
  final String reference;
  final String versionLabel;

  const VerseCardSheet({
    super.key,
    required this.verseText,
    required this.reference,
    required this.versionLabel,
  });

  static void show(
    BuildContext context, {
    required String verseText,
    required String reference,
    required String versionLabel,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => VerseCardSheet(
        verseText: verseText,
        reference: reference,
        versionLabel: versionLabel,
      ),
    );
  }

  @override
  State<VerseCardSheet> createState() => _VerseCardSheetState();
}

class _VerseCardSheetState extends State<VerseCardSheet> {
  static const List<_CardThemePreset> _presets = <_CardThemePreset>[
    _CardThemePreset(
      name: 'Parchment',
      gradient: [Color(0xFFF7F1E3), Color(0xFFEDE0C8)],
      textColor: Color(0xFF2B2118),
      accentColor: Color(0xFF7B4B2A),
    ),
    _CardThemePreset(
      name: 'Midnight',
      gradient: [Color(0xFF141E30), Color(0xFF243B55)],
      textColor: Color(0xFFF9F6EE),
      accentColor: Color(0xFFE7C675),
    ),
    _CardThemePreset(
      name: 'Forest',
      gradient: [Color(0xFF133A2E), Color(0xFF1E5644)],
      textColor: Color(0xFFF5F8F6),
      accentColor: Color(0xFFA7E8C3),
    ),
    _CardThemePreset(
      name: 'Sapphire',
      gradient: [Color(0xFF0B2545), Color(0xFF134074)],
      textColor: Color(0xFFF5F9FF),
      accentColor: Color(0xFF93C5FD),
    ),
    _CardThemePreset(
      name: 'Terracotta',
      gradient: [Color(0xFF5D2A2C), Color(0xFF8A3B30)],
      textColor: Color(0xFFFFF8F5),
      accentColor: Color(0xFFFBD38D),
    ),
    _CardThemePreset(
      name: 'Ink',
      gradient: [Color(0xFF121212), Color(0xFF262626)],
      textColor: Color(0xFFF4F4F4),
      accentColor: Color(0xFFD4D4D8),
    ),
  ];

  final GlobalKey _cardKey = GlobalKey();
  int _selectedPreset = 0;
  _CardAspect _aspect = _CardAspect.square;
  bool _showVersion = true;
  bool _isExporting = false;

  @override
  Widget build(BuildContext context) {
    final appController = Get.find<AppController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final preset = _presets[_selectedPreset];
    final fontFamily = appController.globalFont.value;
    final accent = appController.activeThemeColor;

    return Material(
      color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
                        'Share Verse Card',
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
                const SizedBox(height: 12),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: RepaintBoundary(
                      key: _cardKey,
                      child: AspectRatio(
                        aspectRatio: _aspect.ratio,
                        child: Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            gradient: LinearGradient(
                              colors: preset.gradient,
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            border: Border.all(
                              color: preset.accentColor.withValues(alpha: 0.35),
                              width: 1.2,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.format_quote_rounded,
                                color: preset.accentColor,
                                size: 30,
                              ),
                              const SizedBox(height: 10),
                              Flexible(
                                child: SingleChildScrollView(
                                  child: Text(
                                    widget.verseText,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: fontFamily,
                                      fontSize: _fontSizeForLength(
                                          widget.verseText.length),
                                      height: 1.45,
                                      color: preset.textColor,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Container(
                                width: 36,
                                height: 2,
                                color:
                                    preset.accentColor.withValues(alpha: 0.7),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _showVersion
                                    ? '${widget.reference} (${widget.versionLabel.toUpperCase()})'
                                    : widget.reference,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: fontFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.4,
                                  color: preset.accentColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Style',
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _presets.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final p = _presets[index];
                      final selected = index == _selectedPreset;
                      return Semantics(
                        button: true,
                        selected: selected,
                        label: '${p.name} card theme',
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedPreset = index);
                          },
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(colors: p.gradient),
                              border: Border.all(
                                color: selected
                                    ? accent
                                    : (isDark
                                        ? Colors.white24
                                        : Colors.black26),
                                width: selected ? 3 : 1,
                              ),
                            ),
                            child: selected
                                ? Icon(Icons.check_rounded,
                                    color: p.accentColor, size: 20)
                                : null,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
                SegmentedButton<_CardAspect>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    padding: WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 6),
                    ),
                  ),
                  segments: _CardAspect.values
                      .map((a) => ButtonSegment(
                            value: a,
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(a.label),
                            ),
                          ))
                      .toList(growable: false),
                  selected: {_aspect},
                  onSelectionChanged: (sel) =>
                      setState(() => _aspect = sel.first),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show translation label'),
                  value: _showVersion,
                  activeThumbColor: accent,
                  onChanged: (v) => setState(() => _showVersion = v),
                ),
                const SizedBox(height: 8),
                Builder(
                  builder: (buttonContext) => ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: appController.textColorDynamic.value,
                      ),
                      onPressed: _isExporting
                          ? null
                          : () => _shareImageCard(buttonContext),
                      icon: _isExporting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.share_rounded),
                      label:
                          Text(_isExporting ? 'Rendering...' : 'Share Image'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  double _fontSizeForLength(int len) {
    if (len < 90) return 19;
    if (len < 180) return 16.5;
    if (len < 300) return 14.5;
    return 13;
  }

  Future<void> _shareImageCard(BuildContext buttonContext) async {
    setState(() => _isExporting = true);
    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    final caption = '"${widget.verseText}" - ${widget.reference}';

    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('Card preview is not ready.');
      }
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) {
        throw StateError('Could not encode card image.');
      }
      final bytes = byteData.buffer.asUint8List();
      final file = XFile.fromData(
        bytes,
        mimeType: 'image/png',
        name: 'offline_bible_verse.png',
      );
      await SharePlus.instance.share(
        ShareParams(
          files: [file],
          text: caption,
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      // Fall back to sharing plain text if image share is unsupported.
      await SharePlus.instance.share(
        ShareParams(
          text: caption,
          sharePositionOrigin: origin,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }
}
