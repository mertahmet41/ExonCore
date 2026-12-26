import 'dart:io';

import 'package:exoncore/i18n/app_strings.dart';
import 'package:exoncore/models/game.dart';
import 'package:exoncore/models/platform_core.dart';
import 'package:exoncore/services/game_macro_service.dart';
import 'package:exoncore/services/game_title_resolver.dart';
import 'package:exoncore/services/profile_service.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:exoncore/ui/profile_select_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('GameTitleResolver maps short romset names to full official game titles',
      () {
    expect(
      StoreCatalogService.cleanRomTitle('sf2ce.zip'),
      equals("Street Fighter II': Champion Edition"),
    );
    expect(
      StoreCatalogService.cleanRomTitle('dino.zip'),
      equals('Cadillacs and Dinosaurs'),
    );
    expect(
      StoreCatalogService.cleanRomTitle('captcommu.zip'),
      equals('Captain Commando'),
    );
    final ResolvedGameMeta? ms = GameTitleResolver.resolve('mslug.zip');
    expect(ms, isNotNull);
    expect(ms!.fullTitle, contains('Metal Slug'));
    expect(ms.year, equals(1996));
    expect(ms.developer, contains('SNK'));
  });

  testWidgets(
      'Android TV D-Pad: Oyuncu 1 autofocuses and activates with DPAD_CENTER (Select)',
      (WidgetTester tester) async {
    late Directory tmp;
    late ProfileService profiles;
    await tester.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('exon_tv_dpad_');
      final StoragePaths paths = await StoragePaths.initialize(customRoot: tmp);
      profiles = ProfileService(paths);
      await profiles.load();
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });
    });

    bool chosen = false;
    await tester.pumpWidget(
      MaterialApp(
        shortcuts: <ShortcutActivator, Intent>{
          ...WidgetsApp.defaultShortcuts,
          const SingleActivator(LogicalKeyboardKey.select):
              const ActivateIntent(),
          const SingleActivator(LogicalKeyboardKey.enter):
              const ActivateIntent(),
          const SingleActivator(LogicalKeyboardKey.gameButtonA):
              const ActivateIntent(),
        },
        home: ProfileSelectScreen(
          profileService: profiles,
          strings: const AppStrings('tr'),
          onProfileChosen: () => chosen = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Hic fare tiklamasi olmadan yalnizca TV kumandasi OK (DPAD_CENTER / select) tusu ile secim
    await tester.runAsync(() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
    });
    // Allow real profile I/O and Flutter's test microtasks to progress together.
    for (var i = 0; !chosen && i < 100; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(chosen, isTrue);
    expect(profiles.activeProfile, isNotNull);
  });

  test(
      'GameMacroService adapts per game, executes frame-timed Aduket with direction mirroring, and persists custom macros',
      () async {
    final Directory tmp =
        await Directory.systemTemp.createTemp('exon_macros_test_');
    addTearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });
    final StoragePaths paths = await StoragePaths.initialize(customRoot: tmp);
    final GameMacroService svc = GameMacroService(paths);

    const GameEntry sf2 = GameEntry(
      id: 'arcade_sf2ce',
      title: "Street Fighter II': Champion Edition",
      platform: ExonPlatform.arcade,
      genre: 'Dövüş',
      year: 1992,
      sizeBytes: 1024,
      fileName: 'sf2ce.zip',
      originalDescription: 'Street Fighter II',
    );
    const GameEntry dino = GameEntry(
      id: 'arcade_dino',
      title: 'Cadillacs and Dinosaurs',
      platform: ExonPlatform.arcade,
      genre: "Beat 'em up",
      year: 1993,
      sizeBytes: 1024,
      fileName: 'dino.zip',
      originalDescription: 'Cadillacs and Dinosaurs',
    );

    final List<GameMacro> sfMacros = svc.macrosForGame(sf2);
    final List<GameMacro> dinoMacros = svc.macrosForGame(dino);

    expect(sfMacros.any((GameMacro m) => m.name.contains('Aduket')), isTrue);
    expect(sfMacros.any((GameMacro m) => m.name.contains('Shoryuken')), isTrue);
    expect(
      dinoMacros.any((GameMacro m) => m.name.contains('Desperation')),
      isTrue,
    );

    // Gercek zamanli (frame-timed) Aduket yurutme testi (sola bakan karakter -> RIGHT yerine LEFT basmali)
    final List<String> events = <String>[];
    final GameMacro aduket =
        sfMacros.firstWhere((GameMacro m) => m.name.contains('Aduket'));
    await svc.executeMacro(
      macro: aduket,
      facingRight: false,
      frameDuration: const Duration(milliseconds: 1),
      setButton: (int port, int btn, bool pressed) {
        events.add('$port:$btn:${pressed ? 1 : 0}');
      },
    );

    // Down (5) basildi, Left (6) aynalanarak basildi, Punch Y (1) basildi ve hepsi birakildi
    expect(events, contains('0:${RetroPad.down}:1'));
    expect(events, contains('0:${RetroPad.left}:1'));
    expect(events, contains('0:${RetroPad.y}:1'));
    expect(events, contains('0:${RetroPad.y}:0'));
    expect(events.where((String e) => e == '0:${RetroPad.right}:1'), isEmpty);

    // Ozel makro olusturma ve kalicilik testi
    final List<MacroStep> customSteps =
        GameMacroService.parseNotation('D, DR, R+Y');
    expect(customSteps.length, equals(3));
    await svc.addCustomMacro(
      profileId: 'p1',
      gameId: sf2.id,
      name: 'Özel Süper',
      comboText: 'D, DR, R+Y',
      steps: customSteps,
    );

    final GameMacroService svcReloaded = GameMacroService(paths);
    await svcReloaded.loadForProfile('p1');
    expect(
      svcReloaded
          .macrosForGame(sf2)
          .any((GameMacro m) => m.name == 'Özel Süper' && m.isCustom),
      isTrue,
    );
  });
}
