import 'package:exoncore/models/controller_slot.dart';
import 'package:exoncore/ui/app_shell.dart';
import 'dart:io';
import 'package:exoncore/ui/in_game_overlay.dart';
import 'package:exoncore/ui/download_drawer.dart';
import 'package:exoncore/ui/widgets/exon_art.dart';
import 'package:exoncore/models/download_task.dart';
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

class _FailedDownloads extends DownloadManager {
  _FailedDownloads(StoragePaths paths) : super(paths: paths);
  @override
  List<DownloadTask> get queue => const [
        DownloadTask(
            id: 'game',
            type: DownloadItemType.rom,
            title: 'A very long game title for the download queue',
            platform: ExonPlatform.nes,
            url: '',
            targetPath: '',
            status: DownloadStatus.failed,
            errorMessage: 'Kaynak bir web sayfası gönderdi.')
      ];
}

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
        DownloadDrawerSheet(
            downloadManager: _FailedDownloads(paths), catalog: catalog),
        LibraryView(
            initialSelectedGameId: 'game',
            catalogService: catalog,
            profileService: profiles,
            downloadManager: downloads,
            coreManager: cores,
            languageCode: 'tr',
            onLaunchGame: (_) {},
            onOpenDownloads: () {}),
        PlatformsView(
            downloads: downloads,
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
      await tester.pumpWidget(MaterialApp(
          theme: ExonTheme.build(),
          home: Scaffold(
              body: CorePreparationView(
                  spec: PlatformCatalog.byPlatform(ExonPlatform.nes),
                  downloads: downloads))));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('1. Bileşen indiriliyor'), findsOneWidget);
      expect(tester.takeException(), isNull);
      for (final screen in screens) {
        await tester.pumpWidget(MaterialApp(
            theme: ExonTheme.build(), home: Scaffold(body: screen)));
        await tester.pumpAndSettle();
        if (screen is ControllersView) {
          expect(find.byKey(const ValueKey('device-picker')), findsOneWidget);
          await tester.runAsync(() =>
              controllers.setSlotMode('p1', ControllerLayoutMode.keyboardPc));
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('device-picker')), findsNothing);
          await tester.runAsync(() => controllers.setSlotMode(
              'p1', ControllerLayoutMode.modernGamepad));
          await tester.pumpAndSettle();
        }
        if (screen is PlatformsView) {
          await tester.tap(find.text('RomsGames'));
          await tester.pumpAndSettle();
          expect(find.text('105 platform'), findsOneWidget);
          await tester.pageBack();
          await tester.pumpAndSettle();
        }
        if (screen is ControllersView && size.width == 1920) {
          controllers.input.updateDevices(const [
            (id: 'ds', name: 'Wireless Controller', remote: false),
            (id: 'tv', name: 'TV', remote: true)
          ]);
          await tester.tap(find.text('Oyuncu 2').first);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Cihaz seç').last);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Oyun kolu • Wireless Controller').last);
          await tester.pumpAndSettle();
          expect(controllers.selectedDevice('p2'), 'ds');
          expect(controllers.route((device: 'ds', button: 0, down: true))?.port,
              1);
          await tester.tap(find.text('Sırayla Tümünü Ata'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 550));
          expect(find.text('Tuş Bekleniyor...'), findsOneWidget);
          await tester.tap(find.text('Canlı Giriş Testi'));
          await tester.pumpAndSettle();
          expect(find.text('Tuş Bekleniyor...'), findsNothing);
        }
        if (screen is StoreView) {
          final button = find.byTooltip('Hazır kataloglar');
          await tester.tap(button.evaluate().isEmpty
              ? find.text('Hazır kataloglar')
              : button);
          await tester.pumpAndSettle();
          expect(find.byType(AlertDialog), findsOneWidget);
          await tester.tap(find.text('Kapat'));
          await tester.pumpAndSettle();
        }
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
      final broken = StoreCatalogService()
        ..seedBuiltInShowcase(const [
          GameEntry(
              id: 'arcade_captcomm',
              title: 'Captain Commando',
              platform: ExonPlatform.arcade,
              genre: 'Arcade',
              year: 1991,
              sizeBytes: 7529,
              fileName: 'captcomm-unknown.zip',
              originalDescription: 'Test',
              downloadUrl:
                  'https://archive.org/download/cadillacs-and-dinosaurs-world-930201/captcomm-unknown.zip')
        ]);
      await tester.pumpWidget(MaterialApp(
          theme: ExonTheme.build(),
          home: Scaffold(
              body: StoreView(
                  catalogService: broken,
                  profileService: profiles,
                  downloadManager: downloads,
                  mediaService: MediaMetadataService(paths: paths),
                  languageCode: 'tr',
                  onLaunchGame: (_) {},
                  onOpenDownloads: () {},
                  onOpenSourcesSettings: () {}))));
      await tester.pumpAndSettle();
      final replace = find.text('Kaynağı değiştir').first;
      await tester.ensureVisible(replace);
      await tester.pumpAndSettle();
      await tester.tap(replace);
      await tester.pumpAndSettle();
      expect(find.text('Bağlantıdan indir'), findsOneWidget);
      expect(find.text('Steam bağlantısını kopyala'), findsOneWidget);
      await tester.tap(find.text('Kapat'));
      await tester.pumpAndSettle();
      if (size.width == 1920) {
        catalog.seedBuiltInShowcase(const [
          GameEntry(
              id: 'copy',
              title: 'Test',
              platform: ExonPlatform.arcade,
              genre: 'Test',
              year: 1991,
              sizeBytes: 0,
              fileName: 'copy.zip',
              originalDescription: '',
              isInstalled: true)
        ]);
        await tester.pumpWidget(MaterialApp(
            theme: ExonTheme.build(),
            home: Scaffold(body: screens.whereType<GamesHomeView>().single)));
        await tester.pumpAndSettle();
        expect(find.byType(ExonGameCover), findsOneWidget);
        expect(tester.widget<ExonGameCover>(find.byType(ExonGameCover)).game.id,
            'copy');
        expect(find.text('Yüklü Oyunlar'), findsOneWidget);
      }
      await tester.runAsync(() => paths.rootDir.delete(recursive: true));
    });
  }
}
