import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/controllers/app_controller.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/color_picker.dart';

class QuickDisplaySheet extends StatelessWidget {
  const QuickDisplaySheet({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const QuickDisplaySheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppController appController = Get.find<AppController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;

    return Material(
      color: bgColor,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        top: false,
        child: Padding(
          // Gene - Dec, 26, 2026: use 16px horizontal padding so SegmentedButton fits on 320px screens at 1.5x scale
          // padding:
          //     const EdgeInsets.only(bottom: 24, left: 24, right: 24, top: 12),
          padding:
              const EdgeInsets.only(bottom: 24, left: 16, right: 16, top: 12),
          // Scrollable because the sheet is now tall enough to overrun a short
          // screen once the system text scale is turned up.
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Text(
                      'Display',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const Spacer(),
                    // Gene - Dec, 25, 2026: add Close tooltip on display sheet close button
                    // IconButton(
                    //   icon: const Icon(Icons.close),
                    //   onPressed: () => Navigator.pop(context),
                    // ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Theme Toggle
                // Gene - Dec, 26, 2026: tighten SegmentedButton horizontal padding so Light/Dark/System fits at 320px @ 1.5x
                SizedBox(
                  width: double.infinity,
                  child: Obx(() => SegmentedButton<String>(
                        showSelectedIcon: false,
                        style: const ButtonStyle(
                          padding: WidgetStatePropertyAll(
                            EdgeInsets.symmetric(horizontal: 6),
                          ),
                        ),
                        segments: const [
                          ButtonSegment(
                              value: 'light',
                              icon: Icon(Icons.light_mode, size: 18),
                              label: FittedBox(
                                  fit: BoxFit.scaleDown, child: Text('Light'))),
                          ButtonSegment(
                              value: 'dark',
                              icon: Icon(Icons.dark_mode, size: 18),
                              label: FittedBox(
                                  fit: BoxFit.scaleDown, child: Text('Dark'))),
                          ButtonSegment(
                              value: 'system',
                              icon: Icon(Icons.settings_system_daydream,
                                  size: 18),
                              label: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('System'))),
                        ],
                        selected: {appController.themePref.value},
                        onSelectionChanged: (Set<String> newSelection) {
                          appController.setThemePref(
                              newSelection.first, context);
                        },
                      )),
                ),
                const SizedBox(height: 16),

                // Gene - Dec, 26, 2026: add reader surface preset (Default, Sepia, OLED Black) and Verses/Paragraph layout toggle
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Reading Surface',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: Obx(() => SegmentedButton<String>(
                        showSelectedIcon: false,
                        style: const ButtonStyle(
                          padding: WidgetStatePropertyAll(
                            EdgeInsets.symmetric(horizontal: 6),
                          ),
                        ),
                        segments: const [
                          ButtonSegment(
                            value: 'default',
                            label: FittedBox(
                                fit: BoxFit.scaleDown, child: Text('Default')),
                          ),
                          ButtonSegment(
                            value: 'sepia',
                            label: FittedBox(
                                fit: BoxFit.scaleDown, child: Text('Sepia')),
                          ),
                          ButtonSegment(
                            value: 'oled',
                            label: FittedBox(
                                fit: BoxFit.scaleDown, child: Text('OLED')),
                          ),
                        ],
                        selected: {appController.readerSurface.value},
                        onSelectionChanged: (selection) =>
                            appController.setReaderSurface(selection.first),
                      )),
                ),
                const SizedBox(height: 16),

                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Reading Layout',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: Obx(() => SegmentedButton<bool>(
                        showSelectedIcon: false,
                        style: const ButtonStyle(
                          padding: WidgetStatePropertyAll(
                            EdgeInsets.symmetric(horizontal: 6),
                          ),
                        ),
                        segments: const [
                          ButtonSegment(
                            value: false,
                            icon: Icon(Icons.format_list_numbered_rounded,
                                size: 18),
                            label: FittedBox(
                                fit: BoxFit.scaleDown, child: Text('Verses')),
                          ),
                          ButtonSegment(
                            value: true,
                            icon: Icon(Icons.notes_rounded, size: 18),
                            label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Paragraph')),
                          ),
                        ],
                        selected: {appController.paragraphMode.value},
                        onSelectionChanged: (selection) =>
                            appController.toggleParagraphMode(selection.first),
                      )),
                ),
                const SizedBox(height: 20),

                // Font Size
                Row(
                  children: [
                    const Icon(Icons.text_decrease, size: 20),
                    Expanded(
                      // Gene - Dec, 25, 2026: add Semantics labels to Font Size and Line Spacing sliders
                      child: Semantics(
                        label: 'Font size',
                        child: Obx(() => Slider(
                              value: appController.fontSize.value,
                              min: AppConstants.minFontSize,
                              max: AppConstants.maxFontSize,
                              divisions: ((AppConstants.maxFontSize -
                                          AppConstants.minFontSize) /
                                      2)
                                  .round(),
                              label: '${appController.fontSize.value.round()}',
                              onChanged: (value) =>
                                  appController.updateFontSize(value),
                            )),
                      ),
                    ),
                    const Icon(Icons.text_increase, size: 28),
                  ],
                ),

                // Line Spacing
                Row(
                  children: [
                    const Icon(Icons.format_line_spacing, size: 20),
                    Expanded(
                      child: Semantics(
                        label: 'Line spacing',
                        child: Obx(() => Slider(
                              value: appController.lineHeight.value,
                              min: AppConstants.minLineHeight,
                              max: AppConstants.maxLineHeight,
                              divisions: 10,
                              label: appController.lineHeight.value
                                  .toStringAsFixed(1),
                              onChanged: (value) =>
                                  appController.updateLineHeight(value),
                            )),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Theme Colors — the same picker Settings uses, so a colour chosen
                // here and one chosen there are visibly the same control.
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Theme Colors',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(height: 10),
                const ColorPicker(),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
