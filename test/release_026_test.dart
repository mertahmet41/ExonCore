import 'dart:io';
import 'package:archive/archive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:exoncore/services/download_manager.dart';
import 'package:exoncore/services/roms_games.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:exoncore/input/sdl_pads.dart';
import 'package:exoncore/services/roms_index.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('FBNeo receives the short name for the World set', () async {
    final root = await Directory.systemTemp.createTemp('exon025_');
    addTearDown(() => root.delete(recursive: true));
    final paths = await StoragePaths.initialize(customRoot: root);
    final game = RomsGames.games(
            '<h1>Arcade</h1><a href="/capcom-play-system-rom-captain-commando-world-911014/"><img alt="Test"></a>',
            RomsGames.packaged,
            1)
        .games
        .single;
    final c = StoreCatalogService(paths: paths);
    final uri = Uri.parse('https://cdn.downloadroms.io/sample?attach=demo.zip');
    final d = DownloadManager(
        paths: paths,
        httpClient: MockClient((r) async {
          expect(r.url, uri);
          final archive = Archive()
            ..addFile(ArchiveFile('test.rom', 4, [1, 2, 3, 4]));
          return http.Response.bytes(ZipEncoder().encode(archive)!, 200);
        }));
    final task = await d.enqueueWeb(game, uri, c);
    final path = await d.waitForCompletion(task.id);
    expect(path, isNotNull, reason: d.queue.single.errorMessage);
    expect(path, endsWith('captcommr1.zip'));
    expect(await File(path!).exists(), true);
  });

  test('Legacy Atari URLs keep their working path under Atari 2600', () {
    final games = RomsGames.games(
            '<h1>Atari</h1><a href="/atari-2006-rom-test/"><img alt="Test"></a>',
            RomsGames.packaged,
            1)
        .games;
    expect(games.single.system.slug, 'atari-2600');
    expect(games.single.page.path, '/atari-2006-rom-test/');
  });
  test('Sega cartridge extensions use Genesis Plus GX', () {
    for (final entry in {
      'game-gear': 'gg',
      'sega-master-system': 'sms',
      'sega-sg1000': 'sg'
    }.entries) {
      final system = RomsGames.packaged.singleWhere((s) => s.slug == entry.key);
      expect(
          StoreCatalogService.accepts('cart.${entry.value}', system.platform!),
          isTrue);
    }
  });
  test('Unmapped digital pad uses a hat without phantom axes', () {
    final map = SdlPads.fallback(16, 0, 1)!;
    expect(map, contains('dpup:h0.1'));
    expect(map, isNot(contains('leftx')));
    expect(SdlPads.fallback(0, 0, 0), isNull);
  });
  test('Whole directory supports boundary jumps and shares page requests',
      () async {
    int calls = 0;
    final index = RomsIndex((uri) async {
      calls++;
      expect(uri.queryParameters['page'], '173');
      return '<h1>Games</h1><a href="https://www.romsgames.net/nintendo-ds-rom-test/"><img alt="Test"></a>';
    });
    expect(index.length, 58068);
    expect(index.locate(6195).system.slug, 'playstation-portable');
    final pos = index.locate(6194);
    expect(pos.offset, 2);
    expect(index.locate(index.length - 1).system, index.systems.last);
    expect(index.page(pos), same(index.page(pos)));
    expect((await index.page(pos)).single.title, 'Test');
    expect(calls, 1);
  });
}
