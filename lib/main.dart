import 'package:flutter/material.dart';

import 'config/build_target.dart';
import 'models/download_task.dart';
import 'models/game.dart';
import 'models/platform_core.dart';
import 'services/app_settings_service.dart';
import 'services/controller_service.dart';
import 'services/core_manager.dart';
import 'services/download_manager.dart';
import 'services/game_macro_service.dart';
import 'services/libretro_ffi_service.dart';
import 'services/media_metadata_service.dart';
import 'services/onboarding_machine.dart';
import 'services/profile_service.dart';
import 'services/storage_paths.dart';
import 'services/store_catalog_service.dart';
import 'services/update_service.dart';
import 'ui/app_shell.dart';

const String kAppVersion = '0.2.15';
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
  final AppSettingsService settingsService = AppSettingsService(paths);
  final ProfileService profileService = ProfileService(paths);
  final ControllerService controllerService = ControllerService(paths)
    ..startInput();
  final GameMacroService macroService = GameMacroService(paths);

  final OnboardingMachine onboardingMachine = OnboardingMachine(
    verifyStoragePermission: paths.verifyWritePermission,
  );

  final StoreCatalogService catalogService = StoreCatalogService(paths: paths);
  final MediaMetadataService mediaService = MediaMetadataService(paths: paths);

  catalogService.onArtworkNeeded = (game) async {
    final media = await mediaService.hydrateIfNeeded(game,
        languageCode: settingsService.settings.languageCode,
        allowVideoDownload: false);
    if (media != null &&
        (media.localCoverPath != null ||
            media.localHeroPath != null ||
            media.translatedDescriptionTr != null)) {
      await catalogService.updateGameMedia(game.id, media);
    }
  };
  final DownloadManager downloadManager = DownloadManager(
    paths: paths,
    onTaskCompleted: (
      DownloadTask task,
      String resolvedFilePath,
      ExonPlatform resolvedPlatform,
    ) {
      if (task.type != DownloadItemType.rom) return;
      for (final GameEntry g in catalogService.allGames) {
        if (g.id == task.id) {
          final GameEntry installed = g.copyWith(
            platform: resolvedPlatform,
            isInstalled: true,
            localRomPath: resolvedFilePath,
          );
          catalogService.updateGameEntry(installed);
          mediaService
              .hydrateIfNeeded(
            installed,
            languageCode: settingsService.settings.languageCode,
          )
              .then((GameMediaCache? cache) {
            if (cache != null) {
              catalogService.updateGameMedia(installed.id, cache);
            }
          });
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
}
