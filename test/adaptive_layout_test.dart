import 'dart:io';
import 'package:exoncore/ui/in_game_overlay.dart';
import 'package:exoncore/config/build_target.dart';
import 'package:exoncore/i18n/app_strings.dart';
import 'package:exoncore/services/app_settings_service.dart';
import 'package:exoncore/services/update_service.dart';
import 'package:exoncore/ui/library_view.dart';
import 'package:exoncore/ui/platforms_settings_view.dart';

import 'package:exoncore/models/game.dart';
import 'package:exoncore/models/platform_core.dart';
import 'package:exoncore/services/controller_service.dart';
import 'package:exoncore/services/core_manager.dart';
import 'package:exoncore/services/download_manager.dart';
import 'package:exoncore/services/media_metadata_service.dart';
import 'package:exoncore/services/profile_service.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:exoncore/theme/exon_theme.dart';
import 'package:exoncore/ui/controllers_view.dart';
import 'package:exoncore/ui/games_home_view.dart';
import 'package:exoncore/ui/store_preview_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Arayüz profili, ölçek ve bildirim ayarları kalıcı', () {
    final original = AppSettings.fromJson({});
    expect(original.uiProfile, isEmpty);
    expect(original.uiScale, isEmpty);
    final saved = original.copyWith(
        uiProfile: 'mobile', uiScale: 'desktop', notificationsEnabled: false);
    final restored = AppSettings.fromJson(saved.toJson());
    expect(restored.uiProfile, 'mobile');
    expect(restored.uiScale, 'desktop');
    expect(restored.notificationsEnabled, isFalse);
  });
  testWidgets('Sanal kol çapraz hareket, eşzamanlı A ve bırakma',
      (tester) async {
    final pressed = <int>{};
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MobileVirtualControls(
      onButtonChange: (id, down) {
        if (down) {
          pressed.add(id);
        } else {
          pressed.remove(id);
        }
      },
      onOpenMenu: () {},
    ))));
    final center = tester.getCenter(find.bySemanticsLabel('Yön çubuğu'));
    final stick = await tester.startGesture(center, pointer: 1);
    await stick.moveBy(const Offset(36, -36));
    expect(pressed, {4, 7});
    final action =
        await tester.startGesture(tester.getCenter(find.text('A')), pointer: 2);
    expect(pressed, {4, 7, 8});
    await stick.cancel();
    expect(pressed, {8});
    await action.up();
    expect(pressed, isEmpty);
  });

  for (final size in [
    const Size(360, 720),
    const Size(800, 330),
    const Size(1280, 616),
    const Size(1920, 976)
  ]) {
    testWidgets('Altı ana menü ve ayarlar $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      final paths = (await tester.runAsync(() async {
        final root = await Directory.systemTemp.createTemp('exon_ui_');
        return StoragePaths.initialize(customRoot: root);
      }))!;
      final controllers = ControllerService(paths);
      await tester.runAsync(controllers.load);
      final catalog = StoreCatalogService();
      final downloads = DownloadManager(paths: paths);
      final profiles = ProfileService(paths);
      final cores = CoreManager(paths: paths, downloadManager: downloads);
      catalog.seedBuiltInShowcase(const [
        GameEntry(
            id: 'game',
            title: 'Test',
            platform: ExonPlatform.nes,
            genre: 'Platform',
            year: 1990,
            sizeBytes: 123,
            fileName: 'test.nes',
            originalDescription: 'Test',
            media: GameMediaCache(localCoverPath: 'test.png'))
      ]);
      final target = BuildTargetConfig.resolve(
          override: size.width < 900
              ? ExonBuildTarget.mobile
              : size.width == 1280
                  ? ExonBuildTarget.tv
                  : ExonBuildTarget.windows);
      final screens = [
        LibraryView(
            catalogService: catalog,
            profileService: profiles,
            downloadManager: downloads,
            coreManager: cores,
            languageCode: 'tr',
            onLaunchGame: (_) {},
            onOpenDownloads: () {}),
        PlatformsView(
            coreManager: cores,
            catalogService: catalog,
            onSelectPlatform: (_) {}),
        for (final section in SettingsSection.values)
          SettingsView(
              key: ValueKey(section),
              targetConfig: target,
              paths: paths,
              settingsService: AppSettingsService(paths),
              strings: const AppStrings('tr'),
              catalogService: catalog,
              coreManager: cores,
              initialSection: section,
              updateService: UpdateService(
                  repoOwner: 'test',
                  repoName: 'test',
                  currentVersion: '1.0.0',
                  targetConfig: target,
                  paths: paths),
              onRelaunchOnboarding: () {},
              onGoToStore: () {},
              onGoToControllers: () {}),
        GamesHomeView(
            catalogService: catalog,
            profileService: profiles,
            downloadManager: downloads,
            coreManager: cores,
            languageCode: 'tr',
            onLaunchGame: (_) {},
            onOpenDownloads: () {},
            onOpenSourcesSettings: () {},
            onOpenInLibrary: (_) {}),
        StoreView(
            catalogService: catalog,
            profileService: profiles,
            downloadManager: downloads,
            mediaService: MediaMetadataService(paths: paths),
            languageCode: 'tr',
            onLaunchGame: (_) {},
            onOpenDownloads: () {},
            onOpenSourcesSettings: () {}),
        ControllersView(controllerService: controllers),
      ];
      for (final screen in screens) {
        await tester.pumpWidget(MaterialApp(
            theme: ExonTheme.build(), home: Scaffold(body: screen)));
        await tester.pumpAndSettle();
        if (screen is StoreView && size.width == 1920) {
          expect(find.text('TÜR'), findsOneWidget);
          await tester.tap(find.text('Platform'));
          await tester.pumpAndSettle();
          expect(catalog.query.genre, 'Platform');
          expect(catalog.filteredGames().single.id, 'game');
          await tester.tap(find.text('Sadece İndirilebilir'));
          await tester.pumpAndSettle();
          expect(find.text('Sonuç bulunamadı'), findsOneWidget);
          await tester.tap(find.text('Filtreleri Sıfırla'));
          await tester.pumpAndSettle();
          expect(catalog.query.hasActiveFilters, isFalse);
        }
      }
      await tester.runAsync(() => paths.rootDir.delete(recursive: true));
    });
  }
}
