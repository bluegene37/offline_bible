import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:offline_bible/core/constants/app_constants.dart';
import 'package:offline_bible/core/controllers/app_controller.dart';
import 'package:offline_bible/core/services/storage_service.dart';
import 'package:offline_bible/core/theme/app_colors.dart';
import 'package:offline_bible/features/search/pages/search_page.dart';
import 'package:offline_bible/features/settings/pages/settings_page.dart';

// Gene - Nov, 27, 2026: Regression tests for default theme key and narrow-screen iOS Dynamic Type layouts
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('iOS readiness checks', () {
    test('defaultColorTheme exists in AppColors.themeColors', () {
      expect(
        AppColors.themeColors.containsKey(AppConstants.defaultColorTheme),
        isTrue,
      );
    });
  });

  group('Narrow-screen and large Dynamic Type layout tests', () {
    late Directory tempDir;
    late Box<dynamic> settingsBox;
    late Box<dynamic> historyBox;

    setUp(() async {
      Get.reset();
      tempDir = await Directory.systemTemp.createTemp('ios_readiness_test_');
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
      Get.reset();
      await settingsBox.close();
      await historyBox.close();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    testWidgets(
      'SearchPage renders without overflow at 320px width and 1.6x text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          GetMaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 568),
                textScaler: TextScaler.linear(1.6),
              ),
              child: const SearchPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Old Testament'), findsOneWidget);
        expect(find.text('New Testament'), findsOneWidget);
      },
    );

    testWidgets(
      'SettingsPage renders without overflow at 320px width and 1.6x text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          GetMaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 568),
                textScaler: TextScaler.linear(1.6),
              ),
              child: const SettingsPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        // Gene - Dec, 2, 2026: Scroll outer ListView position directly so nested FontPreview SingleChildScrollView never intercepts drags on shorter Verse of the Day dates
        // await tester.scrollUntilVisible(
        //   find.text('Theme'),
        //   200,
        //   scrollable: find.byType(Scrollable).first,
        // );
        // await tester.pumpAndSettle();
        // expect(tester.takeException(), isNull);
        // expect(find.text('Theme'), findsOneWidget);
        // expect(find.text('Auto'), findsOneWidget);
        // expect(find.text('Light'), findsOneWidget);
        // expect(find.text('Dark'), findsOneWidget);
        //
        // await tester.scrollUntilVisible(
        //   find.text('App Version'),
        //   200,
        //   scrollable: find.byType(Scrollable).first,
        // );
        // await tester.pumpAndSettle();
        // expect(tester.takeException(), isNull);
        // expect(find.text('App Version'), findsOneWidget);
        final listScrollable = tester.state<ScrollableState>(
          find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        Future<void> scrollListTo(Finder target) async {
          for (var i = 0; i < 40 && target.evaluate().isEmpty; i++) {
            final next = (listScrollable.position.pixels + 200).clamp(
              0.0,
              listScrollable.position.maxScrollExtent,
            );
            listScrollable.position.jumpTo(next);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            if (next >= listScrollable.position.maxScrollExtent) break;
          }
        }

        await scrollListTo(find.text('Theme'));
        expect(tester.takeException(), isNull);
        expect(find.text('Theme'), findsOneWidget);
        expect(find.text('Auto'), findsOneWidget);
        expect(find.text('Light'), findsOneWidget);
        expect(find.text('Dark'), findsOneWidget);

        // Gene - Dec, 8, 2026: verify Developer website link fits at narrow widths and large text scales
        await scrollListTo(find.text('Developer'));
        expect(tester.takeException(), isNull);
        expect(find.text('Developer'), findsOneWidget);
        expect(find.text(AppConstants.developerWebsiteLabel), findsOneWidget);

        await scrollListTo(find.text('App Version'));
        expect(tester.takeException(), isNull);
        expect(find.text('App Version'), findsOneWidget);
      },
    );
  });
}
