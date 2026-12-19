import 'package:flutter/material.dart';

import 'config/build_target.dart';
import 'models/download_task.dart';
import 'models/game.dart';
import 'services/core_manager.dart';
import 'services/download_manager.dart';
import 'services/libretro_ffi_service.dart';
import 'services/onboarding_machine.dart';
import 'services/profile_service.dart';
import 'services/storage_paths.dart';
import 'services/store_catalog_service.dart';
import 'services/update_service.dart';
import 'ui/app_shell.dart';

const String kAppVersion = '0.1.2';
const String kGithubOwner = String.fromEnvironment(
  'EXON_GH_OWNER',
  defaultValue: 'mertahmet41',
);
const String kGithubRepo = String.fromEnvironment(
  'EXON_GH_REPO',
  defaultValue: 'ExonCore',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final BuildTargetConfig targetConfig = BuildTargetConfig.resolve();
  final StoragePaths paths = await StoragePaths.initialize();
  final ProfileService profileService = ProfileService(paths);
  await profileService.load();

  final OnboardingMachine onboardingMachine = OnboardingMachine(
    verifyStoragePermission: paths.verifyWritePermission,
  );

  // Sahte/bos ornek oyun eklenmez; yalnizca kullanicinin ekledigi kaynaklar ve
  // diskteki gercek /roms/{platform}/ oyunlari yuklenir.
  final StoreCatalogService catalogService = StoreCatalogService(paths: paths);
  await catalogService.loadPersisted();

  final DownloadManager downloadManager = DownloadManager(
    paths: paths,
    onTaskCompleted: (DownloadTask task, String resolvedFilePath) {
      if (task.type != DownloadItemType.rom) return;
      for (final GameEntry g in catalogService.allGames) {
        if (g.id == task.id) {
          catalogService.updateGameEntry(
            g.copyWith(isInstalled: true, localRomPath: resolvedFilePath),
          );
          break;
        }
      }
    },
  );

  final CoreManager coreManager = CoreManager(
    paths: paths,
    downloadManager: downloadManager,
  );
  final LibretroFfiService ffiService = LibretroFfiService();
  final UpdateService updateService = UpdateService(
    repoOwner: kGithubOwner,
    repoName: kGithubRepo,
    currentVersion: kAppVersion,
    targetConfig: targetConfig,
    paths: paths,
  );

  runApp(
    ExonAppShell(
      targetConfig: targetConfig,
      paths: paths,
      profileService: profileService,
      onboardingMachine: onboardingMachine,
      catalogService: catalogService,
      downloadManager: downloadManager,
      coreManager: coreManager,
      ffiService: ffiService,
      updateService: updateService,
    ),
  );
}
