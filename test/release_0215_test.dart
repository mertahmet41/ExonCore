import 'package:exoncore/services/roms_feed.dart';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:exoncore/models/game.dart';
import 'package:exoncore/models/platform_core.dart';
import 'package:exoncore/services/arcade_content.dart';
import 'package:exoncore/services/game_visibility.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:exoncore/services/roms_index.dart';
import 'package:exoncore/services/roms_games.dart';

GameEntry entry(String title,
        {String file = 'demo.zip',
        String description = '',
        List<String> tags = const []}) =>
    GameEntry(
        id: title,
        title: title,
        platform: ExonPlatform.arcade,
        genre: 'Action',
        year: 1992,
        sizeBytes: 2048,
        fileName: file,
        originalDescription: description,
        tags: tags,
        downloadUrl: 'https://example.org/$file');
void main() {
  test('Commodore 64 title variants stay out of search and the library', () {
    final c = StoreCatalogService();
    for (final title in [
      'Sex Games',
      'Sex_games',
      'Sex_Games.Landisoft.+2d-REM',
      'SexGames (Europe)',
      'SEX_GAMES [cr]',
      'Super Sex Games 2',
      'SexGames64',
      'Hollywood Poker Pro'
    ]) {
      final g = entry(title).copyWith(platform: ExonPlatform.c64);
      c.seedBuiltInShowcase([g]);
    }
    expect(c.visibleGames, isEmpty);
    expect(c.filteredGames(const StoreQuery(searchText: 'sex')), isEmpty);
    expect(GameVisibility.restrictedTitle('Sussex Rally', ExonPlatform.c64),
        false);
    expect(GameVisibility.restrictedTitle('Summer Games', ExonPlatform.c64),
        false);
  });

  test(
      'C64 live naming patterns are filtered before search results are displayed',
      () async {
    final feed = RomsFeed(
        read: (_) async => '<h1>Catalog</h1>'
            '<a href="/commodore-64-rom-sex-games/"><img alt="Sex_games"></a>'
            '<a href="/commodore-64-rom-sex-games-landisoft/"><img alt="Sex_Games.Landisoft.+2d-REM"></a>'
            '<a href="/commodore-64-rom-summer-games/"><img alt="Summer Games"></a>');
    addTearDown(feed.dispose);
    feed.configure(const StoreQuery(searchText: 'games'));
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(feed.items.single.title, 'Summer Games');
  });

  test('Unlabelled names, short arcade identifiers and localized descriptions',
      () {
    expect(restrictedArcadeSets.length, 304);
    for (final game in [
      entry('Gals Panic (World)'),
      entry('Demo', file: 'galpanic.zip'),
      entry('Demo', tags: ['Adult']),
      entry('Demo', description: 'CİNSEL İÇERİK'),
      entry('Demo', description: 'Müstehcen içerik'),
      entry('Demo (18+)'),
      entry('Demo XXX')
    ]) {
      expect(GameVisibility.restricted(game), true, reason: game.title);
    }
    expect(GameVisibility.restrictedTitle('X-Man (USA)', ExonPlatform.atari),
        true);
    expect(
        GameVisibility.restrictedTitle('X-Man (USA)', ExonPlatform.nes), false);
    for (final t in [
      'Sussex Racer',
      'Captain Commando',
      'The Punisher',
      'Cadillacs and Dinosaurs',
      'Final Fight',
      'New Super Mario Bros.',
      'Varth'
    ]) {
      expect(GameVisibility.restricted(entry(t, tags: ['Action', 'Mature'])),
          false,
          reason: t);
    }
  });
  test(
      'No artwork, search hits or library counts for hidden games, storage preserved',
      () async {
    final dir = await Directory.systemTemp.createTemp('exon215');
    addTearDown(() => dir.delete(recursive: true));
    final paths = await StoragePaths.initialize(customRoot: dir);
    final service = StoreCatalogService(paths: paths);
    final demo = entry('Regular');
    final flagged = entry('Blocked', file: 'galpanic.zip');
    service.seedBuiltInShowcase([demo, flagged]);
    service.onArtworkNeeded = (_) => fail('Requested hidden cover');
    service.artworkFor(flagged);
    expect(service.visibleGames.single.id, demo.id);
    expect(service.filteredGames(const StoreQuery(searchText: 'Blocked')),
        isEmpty);
    await service.setHidden(demo.id, true);
    expect(service.visibleGames, isEmpty);
    final reopened = StoreCatalogService(paths: paths);
    await reopened.loadPersisted();
    expect(reopened.allGames.length, 2);
    expect(reopened.visibleGames, isEmpty);
    await reopened.setHidden(demo.id, false);
    expect(reopened.visibleGames.single.id, demo.id);
  });
  test('Online index closes gaps and preserves later pages', () async {
    const system = WebSystem('mame-037b11', 'Arcade', 37);
    final index = RomsIndex((_) async =>
        '<h1>Arcade</h1><a href="/mame-037b11-rom-galpanic/"><img alt="Gals Panic"></a><a href="/mame-037b11-rom-dino/"><img alt="Cadillacs and Dinosaurs"></a>')
      ..systems = [system];
    final data = await index.page(index.locate(0));
    expect(data.single.title, 'Cadillacs and Dinosaurs');
    expect(index.length, 36);
    expect(index.locate(35).page, 2);
    expect(index.locate(35).offset, 0);
  });
}
