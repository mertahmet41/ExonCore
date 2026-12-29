import 'package:exoncore/main.dart' show kAppVersion, kGithubOwner, kGithubRepo;
import 'package:exoncore/models/game.dart';
import 'package:exoncore/models/platform_core.dart';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:exoncore/ui/boot_splash_screen.dart';
import 'package:exoncore/ui/profile_select_screen.dart';
import 'package:flutter/material.dart';

import 'package:exoncore/config/build_target.dart';
import 'package:exoncore/services/app_settings_service.dart';
import 'package:exoncore/services/controller_service.dart';
import 'package:exoncore/services/core_manager.dart';
import 'package:exoncore/services/download_manager.dart';
import 'package:exoncore/services/game_macro_service.dart';
import 'package:exoncore/services/libretro_ffi_service.dart';
import 'package:exoncore/services/media_metadata_service.dart';
import 'package:exoncore/services/onboarding_machine.dart';
import 'package:exoncore/services/profile_service.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:exoncore/services/update_service.dart';
import 'package:exoncore/ui/app_shell.dart';

class _LayoutMacros extends GameMacroService {
  _LayoutMacros(super.paths);
  @override
  Future<void> loadForProfile(String profileId) async {}
}

void main() {
  for (final pair in [
    (ExonBuildTarget.mobile, 320, 568),
    (ExonBuildTarget.mobile, 360, 720),
    (ExonBuildTarget.mobile, 390, 844),
    (ExonBuildTarget.mobile, 667, 375),
    (ExonBuildTarget.tv, 1920, 1080),
    (ExonBuildTarget.mobile, 800, 330),
    (ExonBuildTarget.tv, 960, 540),
    (ExonBuildTarget.tv, 1280, 720),
    (ExonBuildTarget.linux, 1366, 768),
    (ExonBuildTarget.windows, 1920, 976)
  ]) {
    testWidgets('Shell $pair', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(pair.$2.toDouble(), pair.$3.toDouble());
      addTearDown(tester.view.reset);
      final dir = (await tester
          .runAsync(() => Directory.systemTemp.createTemp('shell30')))!;
      final paths = (await tester
          .runAsync(() => StoragePaths.initialize(customRoot: dir)))!;
      final targetConfig = BuildTargetConfig.resolve(override: pair.$1);
      final AppSettingsService settingsService = AppSettingsService(paths);
      final ProfileService profileService = ProfileService(paths);
      final ControllerService controllerService = ControllerService(paths);
      final GameMacroService macroService = _LayoutMacros(paths);

      final OnboardingMachine onboardingMachine = OnboardingMachine(
        verifyStoragePermission: paths.verifyWritePermission,
      );

      final StoreCatalogService catalogService =
          StoreCatalogService(paths: paths);

      final mediaService = MediaMetadataService(paths: paths);
      final downloadManager = DownloadManager(paths: paths);
      final coreManager =
          CoreManager(paths: paths, downloadManager: downloadManager);
      await tester.runAsync(() async {
        await settingsService.setOnboardingCompleted(true);
        await profileService.load();
        await controllerService.load();
      });
      if ([320, 390, 667, 1920].contains(pair.$2)) {
        catalogService.seedBuiltInShowcase(const [
          GameEntry(
              id: 'game',
              title: 'Test',
              platform: ExonPlatform.nes,
              genre: 'Platform',
              year: 1990,
              sizeBytes: 123,
              fileName: 'test.nes',
              originalDescription: 'Test',
              downloadUrl: 'https://example.org/test.nes')
        ]);
      }
      final LibretroFfiService ffiService = LibretroFfiService();
      final UpdateService updateService = UpdateService(
        repoOwner: kGithubOwner,
        repoName: kGithubRepo,
        currentVersion: kAppVersion,
        targetConfig: targetConfig,
        paths: paths,
      );

      await tester.pumpWidget(
        ExonAppShell(
          targetConfig: targetConfig,
          paths: paths,
          settingsService: settingsService,
          profileService: profileService,
          controllerService: controllerService,
          onboardingMachine: onboardingMachine,
          catalogService: catalogService,
          mediaService: mediaService,
          downloadManager: downloadManager,
          coreManager: coreManager,
          ffiService: ffiService,
          macroService: macroService,
          updateService: updateService,
        ),
      );
      tester
          .widget<BootSplashScreen>(find.byType(BootSplashScreen))
          .onFinished();
      await tester.pump();
      tester
          .widget<ProfileSelectScreen>(find.byType(ProfileSelectScreen))
          .onProfileChosen();

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      for (final label in [
        'Oyunlar',
        'Mağaza',
        'Kütüphane',
        'Platformlar',
        'Kontrolcüler',
        'Ayarlar'
      ]) {
        final btn = find.text(label).first;
        expect(btn, findsOneWidget);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.ensureVisible(btn);
        await tester.pump(const Duration(milliseconds: 300));
        expect(btn.hitTestable(), findsOneWidget);
        await tester.tap(btn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
      await tester.runAsync(() => dir.delete(recursive: true));
    });
  }
}
