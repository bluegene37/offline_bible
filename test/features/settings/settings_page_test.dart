import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:offline_bible/core/constants/app_constants.dart';
import 'package:offline_bible/core/controllers/app_controller.dart';
import 'package:offline_bible/core/services/storage_service.dart';
import 'package:offline_bible/features/settings/pages/settings_page.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

// Gene - Dec, 8, 2026: widget tests for the Settings About Developer link
class _FakeUrlLauncherPlatform extends UrlLauncherPlatform {
  bool launchResult = true;
  final List<String> launchedUrls = <String>[];
  final List<LaunchOptions> launchedOptions = <LaunchOptions>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launchedUrls.add(url);
    launchedOptions.add(options);
    return launchResult;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SettingsPage Developer link', () {
    late Directory tempDir;
    late Box<dynamic> settingsBox;
    late Box<dynamic> historyBox;
    late UrlLauncherPlatform originalUrlLauncher;
    late _FakeUrlLauncherPlatform fakeLauncher;

    setUp(() async {
      Get.reset();
      originalUrlLauncher = UrlLauncherPlatform.instance;
      fakeLauncher = _FakeUrlLauncherPlatform();
      UrlLauncherPlatform.instance = fakeLauncher;

      tempDir = await Directory.systemTemp.createTemp('settings_page_test_');
      Hive.init(tempDir.path);
      settingsBox = await Hive.openBox(AppConstants.settingsBox);
      historyBox = await Hive.openBox(AppConstants.historyBox);
      StorageService.initForTesting(
        settingsBox: settingsBox,
        historyBox: historyBox,
      );
      Get.put(AppController());
    });

    tearDown(() async {
      UrlLauncherPlatform.instance = originalUrlLauncher;
      Get.reset();
      await settingsBox.close();
      await historyBox.close();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<void> scrollToDeveloperTile(WidgetTester tester) async {
      final listScrollable = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      final target = find.text('Developer');
      for (var i = 0; i < 40 && target.evaluate().isEmpty; i++) {
        final next = (listScrollable.position.pixels + 200).clamp(
          0.0,
          listScrollable.position.maxScrollExtent,
        );
        listScrollable.position.jumpTo(next);
        await tester.pumpAndSettle();
        if (next >= listScrollable.position.maxScrollExtent) break;
      }
      // Ensure the full ListTile sits inside the viewport so tap hits it.
      if (target.evaluate().isNotEmpty) {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
      }
    }

    testWidgets(
      'Developer tile shows genexis.dev and opens https://genexis.dev externally',
      (tester) async {
        await tester.pumpWidget(
          const GetMaterialApp(home: SettingsPage()),
        );
        await tester.pumpAndSettle();

        await scrollToDeveloperTile(tester);

        expect(find.text('Developer'), findsOneWidget);
        expect(find.text(AppConstants.developerWebsiteLabel), findsOneWidget);

        await tester.tap(find.text('Developer'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          fakeLauncher.launchedUrls,
          [AppConstants.developerWebsiteUrl],
        );
        expect(
          fakeLauncher.launchedOptions.single.mode,
          PreferredLaunchMode.externalApplication,
        );
      },
    );

    testWidgets(
      'Developer tile shows snackbar when link cannot be opened',
      (tester) async {
        fakeLauncher.launchResult = false;

        await tester.pumpWidget(
          const GetMaterialApp(home: SettingsPage()),
        );
        await tester.pumpAndSettle();

        await scrollToDeveloperTile(tester);

        await tester.tap(find.text('Developer'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(tester.takeException(), isNull);
        expect(find.text('Unable to open link'), findsOneWidget);
        expect(find.text(AppConstants.developerWebsiteUrl), findsOneWidget);

        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
      },
    );

    // Gene - Dec, 20, 2026: verify Bible Trivia row routes to triviaPageIndex
    testWidgets(
      'Bible Trivia tile navigates to trivia page',
      (tester) async {
        await tester.pumpWidget(
          const GetMaterialApp(home: SettingsPage()),
        );
        await tester.pumpAndSettle();

        final tile = find.text('Bible Trivia');
        await tester.ensureVisible(tile);
        await tester.pumpAndSettle();

        expect(tile, findsOneWidget);
        await tester.tap(tile);
        await tester.pumpAndSettle();

        final appController = Get.find<AppController>();
        expect(appController.globalIndex.value, AppConstants.triviaPageIndex);
        expect(appController.barTitle.value, 'Bible Trivia');
      },
    );
  });
}
