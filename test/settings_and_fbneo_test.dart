import 'dart:io';

import 'package:exoncore/i18n/app_strings.dart';
import 'package:exoncore/models/controller_slot.dart';
import 'package:exoncore/models/platform_core.dart';
import 'package:exoncore/models/profile.dart';
import 'package:exoncore/services/app_settings_service.dart';
import 'package:exoncore/services/controller_service.dart';
import 'package:exoncore/services/profile_service.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Hizli baslangic, dil ve ekran ayarlari yeniden baslatmada kalici korunur',
      () async {
    final Directory tmp = await Directory.systemTemp.createTemp('exon_set_');
    addTearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    final StoragePaths paths = await StoragePaths.initialize(customRoot: tmp);
    final AppSettingsService s1 = AppSettingsService(paths);
    await s1.load();
    expect(s1.settings.onboardingCompleted, isFalse);

    await s1.setOnboardingCompleted(true);
    await s1.setLanguage('en');
    await s1.setDisplayMode(GameDisplayMode.borderless);
    await s1.setAspectRatio(GameAspectRatio.wide16x9);
    await s1.setVideoFilter(GameVideoFilter.crtScanlines);

    // Yeniden baslatma simulasyonu
    final AppSettingsService s2 = AppSettingsService(paths);
    await s2.load();
    expect(s2.settings.onboardingCompleted, isTrue);
    expect(s2.settings.languageCode, 'en');
    expect(s2.settings.displayMode, GameDisplayMode.borderless);
    expect(s2.settings.aspectRatio, GameAspectRatio.wide16x9);
    expect(s2.settings.videoFilter, GameVideoFilter.crtScanlines);

    expect(const AppStrings('tr').tabStore, 'Magaza');
    expect(const AppStrings('en').tabStore, 'Store');
  });

  test('Profil adi, avatar rengi ve fotograf yolu kalici guncellenir', () async {
    final Directory tmp = await Directory.systemTemp.createTemp('exon_pf2_');
    addTearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    final StoragePaths paths = await StoragePaths.initialize(customRoot: tmp);
    final ProfileService svc = ProfileService(paths);
    await svc.load();
    final UserProfile first = svc.profiles.first;

    await svc.updateProfile(
      profileId: first.id,
      displayName: 'Ahmet',
      avatarColorHex: 0xFF10B981,
      avatarImagePath: '/tmp/avatar.png',
    );

    final ProfileService reloaded = ProfileService(paths);
    await reloaded.load();
    expect(reloaded.profiles.first.displayName, 'Ahmet');
    expect(reloaded.profiles.first.avatarColorHex, 0xFF10B981);
    expect(reloaded.profiles.first.avatarImagePath, '/tmp/avatar.png');
  });

  test('FBNeo koruma: rastgele uzun ZIP Arcade atanmaz, kisa romset Arcade atanir',
      () {
    expect(
      StoreCatalogService.detectPlatformSmart(
        'random_pc_archive_backup_2024.zip',
        contextUrl: 'https://archive.org/details/some-software',
      ),
      isNull,
    );
    expect(
      StoreCatalogService.detectPlatformSmart(
        'mslug.zip',
        contextUrl: 'https://archive.org/details/fbneo-set',
      ),
      ExonPlatform.arcade,
    );
  });

  test('PC Klavye modu (keyboardPc) kalici kaydedilir ve emulatore cozumlenir',
      () async {
    final Directory tmp = await Directory.systemTemp.createTemp('exon_kb_');
    addTearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    final StoragePaths paths = await StoragePaths.initialize(customRoot: tmp);
    final ControllerService ctrl = ControllerService(paths);
    await ctrl.load();
    await ctrl.setSlotMode('p1', ControllerLayoutMode.keyboardPc);
    await ctrl.assignButton(slotId: 'p1', buttonId: 'a', keyLabel: 'Space');

    final ControllerService reloaded = ControllerService(paths);
    await reloaded.load();
    expect(reloaded.slots.first.mode, ControllerLayoutMode.keyboardPc);
    expect(reloaded.resolveLibretroButton(0, 'W'), 4); // UP
    expect(reloaded.resolveLibretroButton(0, 'Space'), 0); // B / Ziplama
  });
}
