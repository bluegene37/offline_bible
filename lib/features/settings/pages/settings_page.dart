import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
// Gene - Dec, 8, 2026: launch external developer website link from Settings
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/controllers/app_controller.dart';
import '../../bible/services/bible_service.dart';
// Gene - Dec, 3, 2026: Share 365-day Verse of the Day list with native widgets
import '../../bible/services/verse_of_the_day_service.dart';
import '../../bible/services/version_service.dart';
// Gene - Dec, 26, 2026: link Verse Card studio, Audio Settings sheet, and Backup & Restore sheet from Settings
import '../../bible/widgets/audio_settings_sheet.dart';
import '../../bible/widgets/verse_card_sheet.dart';
import '../widgets/backup_restore_sheet.dart';
import '../widgets/font_picker.dart';
import '../../../core/widgets/color_picker.dart';
import '../widgets/font_preview.dart';
import '../widgets/version_manager_sheet.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GetBuilder<AppController>(
        builder: (controller) {
          final isDark = Theme.of(context).brightness == Brightness.dark;

          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              _buildVerseOfTheDayCard(controller, isDark),
              _buildSectionHeader(context, 'Library', controller),
              _buildLibrarySection(context, controller),
              _buildSectionHeader(context, 'Bible', controller),
              _buildVersionSection(controller),
              _buildSectionHeader(context, 'Reading', controller),
              _buildReadingSection(controller),
              _buildSectionHeader(context, 'Appearance', controller),
              _buildAppearanceSection(controller, context),
              _buildSectionHeader(context, 'General', controller),
              _buildGeneralSection(context, controller),
              _buildSectionHeader(context, 'About', controller),
              // Gene - Dec, 8, 2026: pass controller so About links use the active accent color
              // _buildAppInfoSection(),
              _buildAppInfoSection(controller),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(
      BuildContext context, String title, AppController controller) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 24, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          color: controller.activeThemeColor,
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
    );
  }

  // Gene - Dec, 3, 2026: Moved daily verse references into VerseOfTheDayService (365 verses)
  // /// A fixed rotation of well-known references. Only the reference is fixed —
  // /// the wording is read from whichever translation is active, so the card no
  // /// longer shows KJV text under a WEB or ASV header.
  // static const List<Map<String, Object>> _votdReferences = [
  //   {'book': 'John', 'chapter': 3, 'verse': 16},
  //   {'book': 'Philippians', 'chapter': 4, 'verse': 13},
  //   {'book': 'Psalms', 'chapter': 23, 'verse': 1},
  //   {'book': 'Proverbs', 'chapter': 3, 'verse': 5},
  //   {'book': 'Romans', 'chapter': 8, 'verse': 28},
  //   {'book': 'Jeremiah', 'chapter': 29, 'verse': 11},
  //   {'book': 'Isaiah', 'chapter': 41, 'verse': 10},
  //   {'book': 'Matthew', 'chapter': 11, 'verse': 28},
  //   {'book': '2 Timothy', 'chapter': 1, 'verse': 7},
  //   {'book': 'Joshua', 'chapter': 1, 'verse': 9},
  // ];
  //
  // Widget _buildVerseOfTheDayCard(AppController appController, bool isDark) {
  //   final now = DateTime.now();
  //   final dayStamp = int.parse('${now.year}'
  //       '${now.month.toString().padLeft(2, '0')}'
  //       '${now.day.toString().padLeft(2, '0')}');
  //   final reference = _votdReferences[dayStamp % _votdReferences.length];
  //   final book = reference['book'] as String;
  //   final chapter = reference['chapter'] as int;
  //   final verseNumber = reference['verse'] as int;
  //   final label = '$book $chapter:$verseNumber';
  Widget _buildVerseOfTheDayCard(AppController appController, bool isDark) {
    final reference = VerseOfTheDayService.referenceForDate(DateTime.now());
    final book = reference.book;
    final chapter = reference.chapter;
    final verseNumber = reference.verse;
    final label = reference.label;

    return Obx(() {
      final isDarkMode = appController.themeMode.value;
      final accentColor = appController.activeThemeColor;

      // Depend on the active version so switching translations re-reads the
      // text rather than leaving the previous translation's wording on screen.
      appController.bibleVersion.value;
      final verse = BibleService.verseOrNull(book, chapter, verseNumber);
      final verseText = verse?.text;

      return Card(
        margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 0,
        color: isDark ? Colors.grey.shade900 : Colors.white,
        child: Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              colors: isDarkMode
                  ? [Colors.grey.shade800, Colors.grey.shade900]
                  : [
                      accentColor.withValues(alpha: 0.1),
                      accentColor.withValues(alpha: 0.03),
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Gene - Nov, 27, 2026: Wrap Verse of the Day header text in Expanded to avoid horizontal overflow at large text scales
              // Row(
              //   children: [
              //     Icon(Icons.wb_sunny_rounded, size: 20, color: accentColor),
              //     const SizedBox(width: 8),
              //     Text(
              //       'VERSE OF THE DAY',
              //       style: TextStyle(
              //         fontSize: 12,
              //         fontWeight: FontWeight.bold,
              //         letterSpacing: 1.2,
              //         color: accentColor,
              //       ),
              //     ),
              //   ],
              // ),
              Row(
                children: [
                  Icon(Icons.wb_sunny_rounded, size: 20, color: accentColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'VERSE OF THE DAY',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: accentColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                verseText == null ? label : '"$verseText"',
                style: TextStyle(
                  fontFamily: appController.globalFont.value,
                  fontSize: 16,
                  fontStyle: FontStyle.italic,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Gene - Nov, 27, 2026: Use Wrap for Verse of the Day actions so narrow screens and large Dynamic Type never overflow
              // Row(
              //   mainAxisAlignment: MainAxisAlignment.end,
              //   children: [
              //     IconButton(
              //       icon: const Icon(Icons.copy_rounded, size: 20),
              //       tooltip: 'Copy verse',
              //       onPressed: verseText == null
              //           ? null
              //           : () {
              //               Clipboard.setData(
              //                   ClipboardData(text: '"$verseText" - $label'));
              //               Get.snackbar('Copied', 'Verse of the Day copied');
              //             },
              //     ),
              //     IconButton(
              //       icon: const Icon(Icons.share_rounded, size: 20),
              //       tooltip: 'Share verse',
              //       onPressed: verseText == null
              //           ? null
              //           : () => SharePlus.instance
              //               .share(ShareParams(text: '"$verseText" - $label')),
              //     ),
              //     TextButton.icon(
              //       onPressed: () => appController.navigateToVerse(
              //           book, chapter, verseNumber),
              //       icon: const Icon(Icons.read_more_rounded, size: 18),
              //       label: const Text('Read chapter'),
              //     ),
              //   ],
              // ),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.copy_rounded, size: 20),
                      tooltip: 'Copy verse',
                      onPressed: verseText == null
                          ? null
                          : () {
                              Clipboard.setData(
                                  ClipboardData(text: '"$verseText" - $label'));
                              Get.snackbar('Copied', 'Verse of the Day copied');
                            },
                    ),
                    // Gene - Dec, 2, 2026: Provide sharePositionOrigin from Share button RenderBox for iPadOS popover anchoring
                    // IconButton(
                    //   icon: const Icon(Icons.share_rounded, size: 20),
                    //   tooltip: 'Share verse',
                    //   onPressed: verseText == null
                    //       ? null
                    //       : () => SharePlus.instance.share(
                    //           ShareParams(text: '"$verseText" - $label')),
                    // ),
                    Builder(
                      builder: (buttonContext) => IconButton(
                        icon: const Icon(Icons.share_rounded, size: 20),
                        tooltip: 'Share verse',
                        onPressed: verseText == null
                            ? null
                            : () {
                                final box = buttonContext.findRenderObject()
                                    as RenderBox?;
                                final origin = box != null && box.hasSize
                                    ? box.localToGlobal(Offset.zero) & box.size
                                    : null;
                                SharePlus.instance.share(
                                  ShareParams(
                                    text: '"$verseText" - $label',
                                    sharePositionOrigin: origin,
                                  ),
                                );
                              },
                      ),
                    ),
                    // Gene - Dec, 26, 2026: open Verse Card Studio directly from Verse of the Day
                    Builder(
                      builder: (cardContext) => IconButton(
                        icon: const Icon(Icons.image_outlined, size: 20),
                        tooltip: 'Create verse card',
                        onPressed: verseText == null
                            ? null
                            : () => VerseCardSheet.show(
                                  cardContext,
                                  verseText: verseText,
                                  reference: label,
                                  versionLabel:
                                      appController.bibleVersion.value ==
                                              'basicenglish'
                                          ? 'BBE'
                                          : appController.bibleVersion.value,
                                ),
                      ),
                    ),
                    // Gene - Dec, 26, 2026: use accentColor and w600 on Read chapter button so it passes WCAG AA on the tinted card in Linux/Windows CI
                    // TextButton.icon(
                    //   onPressed: () => appController.navigateToVerse(
                    //       book, chapter, verseNumber),
                    //   icon: const Icon(Icons.read_more_rounded, size: 18),
                    //   label: const FittedBox(
                    //     fit: BoxFit.scaleDown,
                    //     child: Text('Read chapter'),
                    //   ),
                    // ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: accentColor,
                        textStyle: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      onPressed: () => appController.navigateToVerse(
                          book, chapter, verseNumber),
                      icon: const Icon(Icons.read_more_rounded, size: 18),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Read chapter'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  // Gene - Dec, 26, 2026: add Backup & Restore entry to Library section
  // Widget _buildLibrarySection(AppController controller) {
  Widget _buildLibrarySection(BuildContext context, AppController controller) {
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.collections_bookmark_outlined),
          title: const Text('Saved Items'),
          subtitle: const Text('Notes, highlights and bookmarks'),
          onTap: () => controller.navigateToPage(AppConstants.notesPageIndex),
        ),
        ListTile(
          leading: const Icon(Icons.calendar_month_outlined),
          title: const Text('Reading Plans'),
          subtitle: const Text('Plans, streaks and chapter progress'),
          onTap: () => controller.navigateToPage(AppConstants.plansPageIndex),
        ),
        // Gene - Dec, 20, 2026: add Bible Trivia entry under Library
        ListTile(
          leading: const Icon(Icons.lightbulb_outline_rounded),
          title: const Text('Bible Trivia'),
          subtitle: const Text('Longest verse, records and Bible facts'),
          onTap: () => controller.navigateToPage(AppConstants.triviaPageIndex),
        ),
        ListTile(
          leading: const Icon(Icons.backup_outlined),
          title: const Text('Backup & Restore'),
          subtitle:
              const Text('Export or import notes, highlights and progress'),
          onTap: () => BackupRestoreSheet.show(context),
        ),
      ],
    );
  }

  // Gene - Nov, 27, 2026: Display active Bible version as subtitle instead of trailing text so ListTile does not overflow on narrow screens/large Dynamic Type
  // Widget _buildVersionSection(AppController controller) {
  //   final activeVersion =
  //       VersionService.byAbbrev(controller.bibleVersion.value);
  //   return ListTile(
  //     leading: const Icon(Icons.menu_book_rounded),
  //     title: const Text('Bible Version'),
  //     trailing: Text(activeVersion.name),
  //     onTap: () {
  //       Get.bottomSheet(
  //         const VersionManagerSheet(),
  //         isScrollControlled: true,
  //       );
  //     },
  //   );
  // }
  Widget _buildVersionSection(AppController controller) {
    final activeVersion =
        VersionService.byAbbrev(controller.bibleVersion.value);
    return ListTile(
      leading: const Icon(Icons.menu_book_rounded),
      title: const Text('Bible Version'),
      subtitle: Text(activeVersion.name),
      trailing: const Icon(Icons.chevron_right),
      onTap: () {
        Get.bottomSheet(
          const VersionManagerSheet(),
          isScrollControlled: true,
        );
      },
    );
  }

  Widget _buildReadingSection(AppController controller) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          // Gene - Nov, 27, 2026: Use Expanded on Font label instead of Spacer so narrow widths and large text scales do not overflow
          // child: Row(
          //   children: [
          //     const Text('Font'),
          //     const Spacer(),
          //     SizedBox(
          //       width: 160,
          //       child: FontPicker(),
          //     ),
          //   ],
          // ),
          child: Row(
            children: [
              const Expanded(child: Text('Font')),
              const SizedBox(width: 12),
              SizedBox(
                width: 160,
                child: FontPicker(),
              ),
            ],
          ),
        ),
        // Preview sits above the sliders: below them it scrolled out of view
        // exactly when you were dragging to see its effect. Its box is a fixed
        // height so growing the text cannot push the slider out from under
        // your finger either — it scrolls inside instead.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Text Preview:'),
              const SizedBox(height: 10),
              SizedBox(
                height: 130,
                width: double.infinity,
                child: SingleChildScrollView(child: FontPreview()),
              ),
            ],
          ),
        ),
        ListTile(
          title: Text('Font Size: ${controller.fontSize.value.round()}'),
          subtitle: Slider(
            min: AppConstants.minFontSize,
            max: AppConstants.maxFontSize,
            divisions:
                (AppConstants.maxFontSize - AppConstants.minFontSize).round(),
            value: controller.fontSize.value,
            activeColor: controller.activeThemeColor,
            onChanged: (value) => controller.updateFontSize(value),
          ),
        ),
        ListTile(
          title: Text(
              'Line Spacing: ${controller.lineHeight.value.toStringAsFixed(1)}'),
          subtitle: Slider(
            min: AppConstants.minLineHeight,
            max: AppConstants.maxLineHeight,
            divisions: 8,
            value: controller.lineHeight.value,
            activeColor: controller.activeThemeColor,
            onChanged: (value) => controller.updateLineHeight(value),
          ),
        ),
        // Gene - Dec, 26, 2026: expose Paragraph Mode toggle in Reading settings
        Obx(() => SwitchListTile(
              title: const Text('Paragraph Mode'),
              subtitle: const Text('Read chapters as flowing prose paragraphs'),
              value: controller.paragraphMode.value,
              activeThumbColor: controller.activeThemeColor,
              onChanged: controller.toggleParagraphMode,
            )),
      ],
    );
  }

  // Gene - Nov, 27, 2026: Stack Theme label above SegmentedButton to prevent horizontal overflow on narrow screens and large iOS Dynamic Type
  // Widget _buildAppearanceSection(
  //     AppController controller, BuildContext context) {
  //   return Column(
  //     children: [
  //       Padding(
  //         padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
  //         child: Row(
  //           children: [
  //             const Text('Theme'),
  //             const Spacer(),
  //             GetBuilder<AppController>(
  //               builder: (controller) => SegmentedButton<String>(
  //                 segments: const [
  //                   ButtonSegment(
  //                     value: 'system',
  //                     label: Text('Auto'),
  //                     icon: Icon(Icons.brightness_auto, size: 18),
  //                   ),
  //                   ButtonSegment(
  //                     value: 'light',
  //                     label: Text('Light'),
  //                     icon: Icon(Icons.light_mode, size: 18),
  //                   ),
  //                   ButtonSegment(
  //                     value: 'dark',
  //                     label: Text('Dark'),
  //                     icon: Icon(Icons.dark_mode, size: 18),
  //                   ),
  //                 ],
  //                 selected: {controller.themePref.value},
  //                 showSelectedIcon: false,
  //                 onSelectionChanged: (selection) =>
  //                     controller.setThemePref(selection.first, context),
  //               ),
  //             ),
  //           ],
  //         ),
  //       ),
  //       Padding(
  //         padding: const EdgeInsets.all(16.0),
  //         child: Column(
  //           crossAxisAlignment: CrossAxisAlignment.start,
  //           children: [
  //             const Text('Theme Colors'),
  //             const SizedBox(height: 10),
  //             ColorPicker(),
  //           ],
  //         ),
  //       ),
  //     ],
  //   );
  // }
  Widget _buildAppearanceSection(
      AppController controller, BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Theme'),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: GetBuilder<AppController>(
                  builder: (controller) => SegmentedButton<String>(
                    // Gene - Nov, 27, 2026: Scale down segment labels and tighten horizontal padding so SegmentedButton fits at 320px with large text scales
                    style: const ButtonStyle(
                      padding: WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 6),
                      ),
                    ),
                    segments: const [
                      ButtonSegment(
                        value: 'system',
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Auto'),
                        ),
                        icon: Icon(Icons.brightness_auto, size: 18),
                      ),
                      ButtonSegment(
                        value: 'light',
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Light'),
                        ),
                        icon: Icon(Icons.light_mode, size: 18),
                      ),
                      ButtonSegment(
                        value: 'dark',
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Dark'),
                        ),
                        icon: Icon(Icons.dark_mode, size: 18),
                      ),
                    ],
                    selected: {controller.themePref.value},
                    showSelectedIcon: false,
                    onSelectionChanged: (selection) =>
                        controller.setThemePref(selection.first, context),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Theme Colors'),
              const SizedBox(height: 10),
              ColorPicker(),
            ],
          ),
        ),
        // Gene - Dec, 26, 2026: expose Reading Surface presets (Default, Sepia, OLED) in Appearance settings
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Reading Surface'),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: Obx(() => SegmentedButton<String>(
                      style: const ButtonStyle(
                        padding: WidgetStatePropertyAll(
                          EdgeInsets.symmetric(horizontal: 6),
                        ),
                      ),
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: 'default',
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Default'),
                          ),
                        ),
                        ButtonSegment(
                          value: 'sepia',
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Sepia'),
                          ),
                        ),
                        ButtonSegment(
                          value: 'oled',
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('OLED'),
                          ),
                        ),
                      ],
                      selected: {controller.readerSurface.value},
                      onSelectionChanged: (sel) =>
                          controller.setReaderSurface(sel.first),
                    )),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Gene - Dec, 26, 2026: add Audio & Sleep Timer settings row under General
  // Widget _buildGeneralSection(AppController controller) {
  Widget _buildGeneralSection(BuildContext context, AppController controller) {
    return GetBuilder<AppController>(
      builder: (controller) {
        final isKjv =
            controller.bibleVersion.value == AppConstants.defaultBibleVersion;
        return Column(
          children: [
            ListTile(
              leading: const Icon(Icons.graphic_eq_rounded),
              title: const Text('Audio & Sleep Timer'),
              subtitle:
                  const Text('Speed, pitch, voice, and chapter auto-play'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => AudioSettingsSheet.show(context),
            ),
            SwitchListTile(
              title: const Text('Words of Christ in red'),
              subtitle: Text(isKjv
                  ? 'Colours the words of Jesus while reading'
                  : 'Available in the King James Version only'),
              value: controller.redLetterEnabled.value && isKjv,
              activeThumbColor: controller.activeThemeColor,
              onChanged: isKjv ? controller.toggleRedLetter : null,
            ),
            SwitchListTile(
              title: const Text('Keep Screen On'),
              value: controller.keepScreenOn.value,
              activeThumbColor: controller.activeThemeColor,
              onChanged: (value) => controller.toggleKeepScreenOn(value),
            ),
          ],
        );
      },
    );
  }

  // Gene - Dec, 8, 2026: show clickable Developer link to genexis.dev in About
  // Widget _buildAppInfoSection() {
  //   return ListTile(
  //     title: const Text('App Version'),
  //     trailing: FutureBuilder<String>(
  //       future: _getVersionInfo(),
  //       builder: (context, snapshot) {
  //         return Text(snapshot.data ?? 'Loading...');
  //       },
  //     ),
  //   );
  // }
  Widget _buildAppInfoSection(AppController controller) {
    final accentColor = controller.activeThemeColor;
    return Column(
      children: [
        Semantics(
          link: true,
          hint: 'Opens ${AppConstants.developerWebsiteLabel} in browser',
          child: ListTile(
            title: const Text('Developer'),
            subtitle: Text(
              AppConstants.developerWebsiteLabel,
              style: TextStyle(
                color: accentColor,
                decoration: TextDecoration.underline,
                decorationColor: accentColor,
              ),
            ),
            trailing: Icon(
              Icons.open_in_new_rounded,
              size: 20,
              color: accentColor,
            ),
            onTap: _openDeveloperWebsite,
          ),
        ),
        ListTile(
          title: const Text('App Version'),
          trailing: FutureBuilder<String>(
            future: _getVersionInfo(),
            builder: (context, snapshot) {
              return Text(snapshot.data ?? 'Loading...');
            },
          ),
        ),
      ],
    );
  }

  Future<void> _openDeveloperWebsite() async {
    final uri = Uri.parse(AppConstants.developerWebsiteUrl);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        Get.snackbar(
          'Unable to open link',
          AppConstants.developerWebsiteUrl,
        );
      }
    } catch (_) {
      Get.snackbar(
        'Unable to open link',
        AppConstants.developerWebsiteUrl,
      );
    }
  }

  Future<String> _getVersionInfo() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      return '${packageInfo.version}+${packageInfo.buildNumber}';
    } catch (e) {
      return '1.0.0+1';
    }
  }
}
