import 'package:flutter/material.dart';

import 'config/build_target.dart';
import 'models/game.dart';
import 'models/platform_core.dart';
import 'services/core_manager.dart';
import 'services/download_manager.dart';
import 'services/libretro_ffi_service.dart';
import 'services/onboarding_machine.dart';
import 'services/profile_service.dart';
import 'services/storage_paths.dart';
import 'services/store_catalog_service.dart';
import 'services/update_service.dart';
import 'ui/app_shell.dart';

const String kAppVersion = '0.1.1';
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

  final StoreCatalogService catalogService = StoreCatalogService();
  catalogService.seedBuiltInShowcase(_defaultShowcaseGames());

  final DownloadManager downloadManager = DownloadManager(
    paths: paths,
    onTaskCompleted: (task) {
      for (final GameEntry g in catalogService.allGames) {
        if (g.id == task.id) {
          catalogService.updateGameEntry(
            g.copyWith(isInstalled: true, localRomPath: task.targetPath),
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

List<GameEntry> _defaultShowcaseGames() {
  return const <GameEntry>[
    GameEntry(
      id: 'pixel_knight_nes',
      title: 'Pixel Knight Saga',
      platform: ExonPlatform.nes,
      genre: 'Platform',
      year: 1987,
      sizeBytes: 393216,
      fileName: 'Pixel Knight Saga (USA).nes',
      originalDescription:
          'Sekiz dunyaya yayilan klasik bir yan kaydirmali aksiyon-platform macerasi.',
      developer: 'Exon Homebrew',
      tags: <String>['NES', 'Platform', 'Klasik'],
      popularity: 93,
      downloadUrl: 'https://catalog.exoncore.dev/roms/nes/pixel_knight.nes',
    ),
    GameEntry(
      id: 'chrono_drift_snes',
      title: 'Chrono Drift',
      platform: ExonPlatform.snes,
      genre: 'RPG',
      year: 1995,
      sizeBytes: 4194304,
      fileName: 'Chrono Drift (USA).sfc',
      originalDescription:
          'Zaman cizgileri arasinda yolculuk eden bir ekibin destansi rol yapma hikayesi.',
      developer: 'Exon Homebrew',
      tags: <String>['SNES', 'RPG'],
      popularity: 96,
      downloadUrl: 'https://catalog.exoncore.dev/roms/snes/chrono_drift.sfc',
    ),
    GameEntry(
      id: 'metal_protocol_ps1',
      title: 'Metal Protocol',
      platform: ExonPlatform.ps1,
      genre: 'Gizlilik',
      year: 1998,
      sizeBytes: 723517440,
      fileName: 'Metal Protocol (USA).chd',
      originalDescription:
          'Kuzey kutbundaki usse sizan ajan icin gerilim dolu bir gizlilik operasyonu.',
      developer: 'Exon Homebrew',
      tags: <String>['PS1', 'Gizlilik', 'Aksiyon'],
      popularity: 95,
      downloadUrl: 'https://catalog.exoncore.dev/roms/ps1/metal_protocol.chd',
    ),
  ];
}
