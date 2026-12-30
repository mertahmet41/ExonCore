import 'dart:io';

import 'package:exoncore/i18n/app_strings.dart';
import 'package:exoncore/models/platform_core.dart';
import 'package:exoncore/services/fbneo_parent_resolver.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:exoncore/ui/widgets/exon_art.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  testWidgets('ExonBadge renders compact inline pill, never full-width bar',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            child: Wrap(
              spacing: 8,
              children: <Widget>[
                ExonBadge(label: 'ARCADE'),
                ExonBadge(label: "Beat 'em up • 1990", soft: true),
                ExonStatusPill(label: 'Çekirdek Hazır', tone: PillTone.ok),
              ],
            ),
          ),
        ),
      ),
    );

    final Size arcadeSize = tester.getSize(find.byType(ExonBadge).first);
    final Size genreSize = tester.getSize(find.byType(ExonBadge).last);
    final Offset arcadePos = tester.getTopLeft(find.byType(ExonBadge).first);
    final Offset genrePos = tester.getTopLeft(find.byType(ExonBadge).last);

    expect(arcadeSize.width, lessThan(180));
    expect(genreSize.width, lessThan(260));
    expect(arcadePos.dy, equals(genrePos.dy));
  });

  test('Turkish diacritics and HTML entity decoding work cleanly', () {
    const AppStrings tr = AppStrings('tr');
    expect(tr.tabStore, equals('Mağaza'));
    expect(tr.tabLibrary, equals('Kütüphane'));
    expect(tr.tabControllers, equals('Kontrolcüler'));
    expect(tr.online, equals('Çevrimiçi'));

    expect(
      StoreCatalogService.decodeHtmlEntities(
          'Cadillacs &amp; Dinosaurs &#39;93'),
      equals("Cadillacs & Dinosaurs '93"),
    );
  });

  test('Unsupported platform noise filter and deduplication canonical key', () {
    expect(
      StoreCatalogService.isUnsupportedPlatformNoise(
        'Cadillacs and Dinosaurs for PC Windows',
      ),
      isTrue,
    );
    expect(
      StoreCatalogService.isUnsupportedPlatformNoise(
        'Street Fighter Alpha Anthology PS2',
      ),
      isTrue,
    );
    expect(
      StoreCatalogService.isUnsupportedPlatformNoise('Cadillacs & Dinosaurs'),
      isFalse,
    );

    expect(
      StoreCatalogService.canonicalTitleKey(
          'Cadillacs &amp; Dinosaurs Mustafa'),
      equals(
        StoreCatalogService.canonicalTitleKey('Cadillacs and Dinosaurs'),
      ),
    );
  });

  test('Commodore 64 platform spec and smart detection are wired', () {
    final PlatformSpec c64 = PlatformCatalog.byPlatform(ExonPlatform.c64);
    expect(c64.coreId, equals('vice_x64_libretro'));
    expect(c64.dirName, equals('c64'));
    expect(c64.extensions, contains('d64'));
    expect(c64.extensions, contains('prg'));
    expect(c64.extensions, contains('crt'));

    expect(
      StoreCatalogService.detectPlatformSmart('Boulder_Dash.d64'),
      equals(ExonPlatform.c64),
    );
    expect(
      StoreCatalogService.detectPlatformSmart(
        'Turrican.zip',
        contextUrl: 'https://archive.org/details/commodore_64_library',
      ),
      equals(ExonPlatform.c64),
    );
  });

  test(
      'FbneoParentResolver detects missing parent/BIOS zips and passes when present',
      () async {
    final Directory tmp =
        await Directory.systemTemp.createTemp('exon_fbneo_test_');
    final Directory romsDir = Directory(p.join(tmp.path, 'roms', 'arcade'))
      ..createSync(recursive: true);
    final Directory sysDir = Directory(p.join(tmp.path, 'cores', 'system'))
      ..createSync(recursive: true);

    try {
      final File cloneRom = File(p.join(romsDir.path, 'captcommu.zip'))
        ..writeAsBytesSync(<int>[0x50, 0x4B, 0x05, 0x06]);
      final FbneoDependencyCheck missing = await FbneoParentResolver.inspect(
        romPath: cloneRom.path,
        systemDir: sysDir,
      );
      expect(missing.isReady, isFalse);
      expect(missing.missingRequiredFiles, contains('captcomm.zip'));

      await File(p.join(romsDir.path, 'captcomm.zip'))
          .writeAsString('<!DOCTYPE html>');
      expect(
          (await FbneoParentResolver.inspect(
                  romPath: cloneRom.path, systemDir: sysDir))
              .isReady,
          isFalse);

      // Parent zip eklendiginde dogrulama gecmeli
      File(p.join(romsDir.path, 'captcomm.zip'))
          .writeAsBytesSync(<int>[0x50, 0x4B, 0x05, 0x06]);
      final FbneoDependencyCheck ok = await FbneoParentResolver.inspect(
        romPath: cloneRom.path,
        systemDir: sysDir,
      );
      expect(ok.isReady, isTrue);

      // Neo Geo oyunu icin neogeo.zip BIOS kontrolu
      final File neogeoRom = File(p.join(romsDir.path, 'mslug.zip'))
        ..writeAsBytesSync(<int>[0x50, 0x4B, 0x05, 0x06]);
      final FbneoDependencyCheck neoMissing = await FbneoParentResolver.inspect(
        romPath: neogeoRom.path,
        systemDir: sysDir,
      );
      expect(neoMissing.isReady, isFalse);
      expect(neoMissing.missingRequiredFiles, contains('neogeo.zip'));

      File(p.join(sysDir.path, 'neogeo.zip'))
          .writeAsBytesSync(<int>[0x50, 0x4B, 0x05, 0x06]);
      final FbneoDependencyCheck neoOk = await FbneoParentResolver.inspect(
        romPath: neogeoRom.path,
        systemDir: sysDir,
      );
      expect(neoOk.isReady, isTrue);
    } finally {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    }
  });
}
