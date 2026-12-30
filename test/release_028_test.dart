import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:exoncore/models/platform_core.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:exoncore/services/download_manager.dart';
import 'package:exoncore/services/roms_games.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:exoncore/ui/roms_download.dart';

void main() {
  test('Each registered system has a core and accepts its own extensions', () {
    final supported = RomsGames.packaged.where((s) => s.platform != null);
    expect(supported.length, 103);
    for (final s in supported) {
      final spec = PlatformCatalog.byPlatform(s.platform!);
      expect(spec.coreDownloadPath, endsWith('_libretro'));
      for (final ext in spec.extensions) {
        expect(StoreCatalogService.accepts('cart.$ext', s.platform!), isTrue,
            reason: s.name);
      }
    }
  });
  for (final pair in {
    'captain-commando-world-911014': 'captcommr1.zip',
    'the-punisher-world-930422': 'punisher.zip'
  }.entries) {
    testWidgets(
        'Single tap installs ${pair.key} fixture, saves HTML without launching',
        (tester) async {
      final game = (
        title: pair.key,
        system: RomsGames.packaged
            .firstWhere((s) => s.slug == 'capcom-play-system'),
        page: Uri.https(RomsGames.host, '/capcom-play-system-rom-${pair.key}/'),
        cover: null
      );
      final root = (await tester
          .runAsync(() => Directory.systemTemp.createTemp('exon28_')))!;
      final paths = (await tester
          .runAsync(() => StoragePaths.initialize(customRoot: root)))!;
      final target =
          File('${paths.romsDirFor(ExonPlatform.arcade).path}/${pair.value}');
      await tester.runAsync(
          () => target.writeAsString('<!DOCTYPE HTML><html>Verify</html>'));
      final catalog = (await tester
          .runAsync(() async => StoreCatalogService(paths: paths)))!;
      final zip = ZipEncoder().encode(
          Archive()..addFile(ArchiveFile('test.bin', 4, [1, 2, 3, 4])))!;
      int taps = 0, launches = 0;
      final manager = DownloadManager(
          paths: paths,
          httpClient: MockClient((request) async {
            taps++;
            return http.Response.bytes(zip, 200);
          }));
      late Future<void> pending;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Builder(
                  builder: (ctx) => TextButton(
                      onPressed: () {
                        pending = downloadWebGame(ctx, game, manager, catalog,
                            requestDelivery: () async => Uri.https(
                                'cdn.downloadroms.io',
                                '/demo',
                                {'attach': 'test.zip'}),
                            onPlay: (g) {
                              launches++;
                              expect(g.localRomPath, endsWith(pair.value));
                            });
                      },
                      child: const Text('Play'))))));
      await tester.runAsync(() async {
        await tester.tap(find.text('Play'));
        await pending.timeout(const Duration(seconds: 20));
        expect(launches, 0, reason: manager.queue.firstOrNull?.errorMessage);
        expect(webAction(game, manager, catalog), 'Oyna');
        await tester.tap(find.text('Play'));
        await pending;
        expect(launches, 1);
        expect(taps, 1);
        expect(await target.readAsBytes(), zip);
        expect(
            target.parent
                .listSync()
                .where((e) => e.path.endsWith('.invalid'))
                .length,
            1);
        await root.delete(recursive: true);
      });
      await tester.pumpAndSettle();
    });
  }
}
