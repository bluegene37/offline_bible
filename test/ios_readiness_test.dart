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

        await tester.scrollUntilVisible(
          find.text('Theme'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Theme'), findsOneWidget);
        expect(find.text('Auto'), findsOneWidget);
        expect(find.text('Light'), findsOneWidget);
        expect(find.text('Dark'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('App Version'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('App Version'), findsOneWidget);
      },
    );
  });
}
