import 'dart:io';

import 'package:exoncore/models/controller_slot.dart';
import 'package:exoncore/models/game.dart';
import 'package:exoncore/models/platform_core.dart';
import 'package:exoncore/services/controller_service.dart';
import 'package:exoncore/services/media_metadata_service.dart';
import 'package:exoncore/services/profile_service.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('E2E: gercek Archive.org arama, libretro kapak onbellekleme ve kalici kontrolcu akisi',
      () async {
    final Directory tmp = await Directory.systemTemp.createTemp('exon_e2e_');
    addTearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    // 1) Depolama yetkisi & profil
    final StoragePaths paths = await StoragePaths.initialize(customRoot: tmp);
    expect(await paths.verifyWritePermission(), isTrue);

    final ProfileService profiles = ProfileService(paths);
    await profiles.load();
    expect(profiles.activeProfile, isNotNull);

    // 2) Kontrolcu Atari Kolu modu + kalicilik
    final ControllerService controllers = ControllerService(paths);
    await controllers.load();
    await controllers.setSlotMode('p1', ControllerLayoutMode.classicArcade);
    await controllers.assignButton(slotId: 'p1', buttonId: 'b1', keyLabel: 'F');
    expect(controllers.resolveLibretroButton(0, 'F'), 0);

    // 3) Gercek libretro-thumbnails kapak indirme ve yerel onbellek dogrulamasi
    final MediaMetadataService media = MediaMetadataService(paths: paths);
    const GameEntry mario = GameEntry(
      id: 'nes_super_mario_bros',
      title: 'Super Mario Bros.',
      platform: ExonPlatform.nes,
      genre: 'Platform',
      year: 1985,
      sizeBytes: 40976,
      fileName: 'Super Mario Bros. (World).nes',
      originalDescription: 'Classic platformer.',
    );
    final GameMediaCache cache = await media.hydrateGameMedia(
      mario,
      languageCode: 'tr',
      allowVideoDownload: false,
    );
    expect(cache.localCoverPath, isNotNull);
    expect(await File(cache.localCoverPath!).exists(), isTrue);
    expect(await File(cache.localCoverPath!).length(), greaterThan(1000));

    // 4) Gercek Archive.org canli arama testi
    final StoreCatalogService catalog = StoreCatalogService(paths: paths);
    final int added = await catalog.searchArchiveOrgLive('tetris');
    expect(added, greaterThan(0));
    expect(catalog.allGames.isNotEmpty, isTrue);
    expect(catalog.allGames.first.downloadUrl, isNotNull);
  }, timeout: const Timeout(Duration(seconds: 60)));
}
