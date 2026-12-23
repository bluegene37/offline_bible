// Gene - Dec, 8, 2026: disable native home screen widget sync until ready
// import 'dart:convert';
// import 'dart:io';
//
// import 'package:flutter/foundation.dart' show kIsWeb;
// import 'package:flutter/services.dart';
//
// import '../../features/bible/services/bible_service.dart';
// Gene - Dec, 23, 2026: re-enable home screen widget sync and tap channel
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import '../../features/bible/services/bible_service.dart';
import '../../features/bible/services/verse_of_the_day_service.dart';
import '../controllers/app_controller.dart';

// Gene - Dec, 3, 2026: Native widget sync and deep-link channel for Android and iOS
class HomeWidgetService {
  // Gene - Dec, 8, 2026: keep home screen widget disabled until finished
  // static const bool isEnabled = false;
  // Gene - Dec, 23, 2026: turn home screen widget bridge back on
  static const bool isEnabled = true;
  static const MethodChannel _channel =
      MethodChannel('dev.genexis.offlinebible/widget');

  static bool get _isSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static VerseReference? parseRouteArguments(dynamic args) {
    if (args is! Map) return null;
    final rawBook = args['book'];
    if (rawBook is! String) return null;
    final book = rawBook.trim();
    if (book.isEmpty) return null;

    final chapter = _parsePositiveInt(args['chapter']);
    final verse = _parsePositiveInt(args['verse']);
    if (chapter == null || verse == null) return null;

    return VerseReference(book, chapter, verse);
  }

  static int? _parsePositiveInt(dynamic value) {
    if (value is int) return value > 0 ? value : null;
    if (value is String) {
      final parsed = int.tryParse(value.trim());
      return (parsed != null && parsed > 0) ? parsed : null;
    }
    return null;
  }

  // Gene - Dec, 8, 2026: turn widget bridge calls into no-ops while widget is hidden
  // static void registerTapHandler(void Function(VerseReference ref) onTap) {}
  // static Future<VerseReference?> consumeInitialLaunchVerse() async => null;
  // static Future<void> sync(AppController controller) async {}
  // Gene - Dec, 23, 2026: restore widget tap listener, launch lookup, and sync
  static void registerTapHandler(void Function(VerseReference ref) onTap) {
    if (!_isSupported) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'onWidgetTap') return;
      final ref = parseRouteArguments(call.arguments);
      if (ref != null) {
        onTap(ref);
      }
    });
  }

  static Future<VerseReference?> consumeInitialLaunchVerse() async {
    if (!_isSupported) return null;
    try {
      final result =
          await _channel.invokeMethod<dynamic>('getInitialWidgetRoute');
      return parseRouteArguments(result);
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> sync(AppController controller) async {
    if (!_isSupported || !BibleService.isInitialized) return;

    final payload = VerseOfTheDayService.buildWidgetPayload(
      now: DateTime.now(),
      translation: controller.bibleVersion.value,
      themePref: controller.themePref.value,
      isDark: controller.themeMode.value,
      colorThemeName: controller.colorThemeName.value,
      lightAccent: controller.lightAccentColor,
      darkAccent: controller.darkAccentColor,
      lightTint: controller.lightShadeColor,
      darkTint: controller.darkShadeColor,
      fontFamily: controller.globalFont.value,
      lookupText: (ref) =>
          BibleService.verseOrNull(ref.book, ref.chapter, ref.verse)?.text,
    );

    try {
      await _channel.invokeMethod<bool>(
        'syncWidgetData',
        {'payload': jsonEncode(payload)},
      );
    } on MissingPluginException {
      // Widget channel is not registered in headless tests.
    } catch (_) {
      // Non-fatal: app stays functional if widget reload fails.
    }
  }
}
