import 'package:exoncore/services/download_manager.dart';
import 'package:exoncore/ui/roms_download.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:exoncore/services/media_metadata_service.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:exoncore/models/game.dart';
import 'package:exoncore/models/platform_core.dart';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:exoncore/services/controller_service.dart';
import 'package:exoncore/services/roms_games.dart';
import 'package:exoncore/services/storage_paths.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late StoragePaths paths;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('exon024_');
    paths = await StoragePaths.initialize(customRoot: dir);
  });
  tearDown(() async {
    await dir.delete(recursive: true);
  });

  test('Named remotes are detected and manual assignment wins', () async {
    final c = ControllerService(paths);
    await c.load();
    c.input.updateDevices([
      for (final name in ['TV Box', 'Akıllı Kumanda', 'Wireless Controller'])
        (id: name, name: name, remote: false)
    ]);
    expect(c.selectedDevice('r1'), 'TV Box');
    expect(c.selectedDevice('r2'), 'Akıllı Kumanda');
    await c.selectDevice('p2', 'TV Box');
    expect(c.selectedDevice('r1'), 'Akıllı Kumanda');
    expect(c.selectedDevice('r2'), isNull);
    expect(c.deviceSlot('TV Box'), 1);
  });
  test('FBNeo world revisions follow the program metadata', () {
    const parent = {0x42c814c5, 0x0fd34195};
    const revision = {0x19c58ece, 0xa91949b7};
    expect(DownloadManager.arcadeArchiveName('captcomm.zip', revision),
        'captcommr1.zip');
    expect(DownloadManager.arcadeArchiveName('captcommr1.zip', parent),
        'captcomm.zip');
    expect(
        DownloadManager.arcadeArchiveName(
            'captcommr1.zip', {...revision, ...parent}),
        'captcomm.zip');
    expect(
        DownloadManager.arcadeArchiveName(
            'The Punisher (World 930422).zip', {}),
        'punisher.zip');
    expect(
        DownloadManager.arcadeFileName('Captain Commando (World 911014).zip'),
        'captcommr1.zip');
  });

  test('Only known broken World releases use replacement pages', () {
    for (final e in [
      ('captcomm.zip', 7529, 'captain-commando-world-911014'),
      ('punisher.zip', 5107, 'the-punisher-world-930422')
    ]) {
      final game = GameEntry(
          id: e.$1,
          title: e.$1,
          platform: ExonPlatform.arcade,
          genre: 'Arcade',
          year: 1991,
          sizeBytes: e.$2,
          fileName: e.$1,
          originalDescription: '',
          downloadUrl:
              'https://archive.org/download/cadillacs-and-dinosaurs-world-930201/${e.$1}');
      expect(RomsGames.replacement(game)?.page.path,
          '/capcom-play-system-rom-${e.$3}/');
      expect(RomsGames.replacement(game.copyWith(isInstalled: true)), isNull);
      final web = RomsGames.replacement(game)!;
      final catalog = StoreCatalogService()..seedBuiltInShowcase([game]);
      expect(directStoreSources(web, catalog), isEmpty);
      final direct = GameEntry(
          id: 'authorized',
          title: 'Arcade',
          platform: ExonPlatform.arcade,
          genre: 'Arcade',
          year: 1991,
          sizeBytes: 0,
          fileName: e.$1 == 'captcomm.zip' ? 'captcommr1.zip' : e.$1,
          originalDescription: '',
          downloadUrl: 'https://example.org/library/1234');
      catalog.seedBuiltInShowcase([direct]);
      expect(directStoreSources(web, catalog).single.id, direct.id);
      final installed = StoreCatalogService()
        ..seedBuiltInShowcase([direct.copyWith(isInstalled: true)]);
      expect(installedWebGame(web, installed)?.id, direct.id);
    }
  });

  test('Missing artwork uses the correct release with a shared platform index',
      () async {
    var requests = 0;
    final media = MediaMetadataService(
        paths: paths,
        httpClient: MockClient((request) async {
          requests++;
          return http.Response(
              '{"tree":[{"path":"Named_Boxarts/The Punisher (Japan 930422).png"},{"path":"Named_Boxarts/The Punisher (World 930422).png"},{"path":"Named_Snaps/Captain Commando (World 911014).png"}]}',
              200);
        }));
    expect(RomsGames.packaged.map((s) => s.slug),
        containsAll(MediaMetadataService.storeArtRepos.keys));
    final urls = await Future.wait([
      for (final title in [
        'The Punisher (World 930422)',
        'Captain Commando',
        'The Punisher II'
      ])
        media.storeArt('capcom-play-system', title)
    ]);
    expect(requests, 1);
    expect(Uri.decodeFull(urls[0]!),
        endsWith('Named_Boxarts/The Punisher (World 930422).png'));
    expect(Uri.decodeFull(urls[1]!),
        endsWith('Named_Snaps/Captain Commando (World 911014).png'));
    expect(urls[2], isNull);
  });
}
