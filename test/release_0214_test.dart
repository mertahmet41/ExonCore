import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:exoncore/services/download_manager.dart';

import 'package:exoncore/services/roms_games.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:exoncore/services/media_metadata_service.dart';
import 'package:exoncore/services/profile_service.dart';
import 'package:exoncore/ui/store_preview_bar.dart';
import 'package:exoncore/theme/exon_theme.dart';

import 'package:exoncore/models/game.dart';
import 'package:exoncore/models/platform_core.dart';
import 'package:exoncore/ui/roms_download.dart';
import 'package:exoncore/services/roms_index.dart';

const local = GameEntry(
    id: 'home',
    title: 'Local Demo',
    platform: ExonPlatform.nes,
    genre: 'Demo',
    year: 2026,
    sizeBytes: 4096,
    fileName: 'cart.nes',
    originalDescription: '',
    downloadUrl: 'https://example.org/cart.nes');
void main() {
  test('A shared core does not mix cartridge types for a same-title game', () {
    final catalog = StoreCatalogService()..seedBuiltInShowcase([local]);
    for (final slug in ['nintendo', 'nintendo-famicom-disk-system']) {
      final card = (
        title: local.title,
        system: RomsGames.packaged.singleWhere((s) => s.slug == slug),
        page: Uri.https(RomsGames.host, '/$slug-rom-local-demo/'),
        cover: null
      );
      expect(directStoreSources(card, catalog).isNotEmpty, slug == 'nintendo');
    }
  });

  test(
      'Identical files keep HTTPS alternatives after restart and retry HTML without a new tap',
      () async {
    final dir = await Directory.systemTemp.createTemp('exon-mirrors-');
    addTearDown(() => dir.delete(recursive: true));
    final paths = await StoragePaths.initialize(customRoot: dir);
    final hosts = <String>[];
    final client = MockClient((request) async {
      hosts.add(request.url.host);
      return request.url.host == 'first.example'
          ? http.Response('Missing', 404)
          : http.Response('<!DOCTYPE html><html></html>', 200,
              headers: {'content-type': 'application/octet-stream'});
    });
    final catalog = StoreCatalogService(paths: paths, httpClient: client);
    for (final host in ['first.example', 'second.example']) {
      await catalog.importFromUrl('https://$host/one.nes',
          forcedPlatform: ExonPlatform.nes);
    }
    final reopened = StoreCatalogService(paths: paths, httpClient: client);
    await reopened.loadPersisted();
    final game = reopened.allGames.single;
    expect(game.mirrorUrls, ['https://first.example/one.nes']);
    final dm = DownloadManager(paths: paths, httpClient: client);
    await dm.enqueueGame(game);
    expect(await dm.waitForCompletion(game.id), isNull);
    expect(hosts, ['second.example', 'first.example']);
    expect(await File(dm.taskById(game.id)!.targetPath).exists(), isFalse);
  });

  test('Grouped platform filters cover every system and preserve boundaries',
      () {
    final index = RomsIndex((_) async => '');
    int n = 0;
    for (final platform in {...ExonPlatform.values, null}) {
      final group = index.systems.where((s) => s.platform == platform).toList();
      int offset = 0;
      for (final system in group) {
        expect(index.locate(offset, null, group).system.slug, system.slug);
        offset += system.count;
        expect(index.locate(offset - 1, null, group).system.slug, system.slug);
      }
      n += offset;
    }
    expect(n, 58068);
  });
  testWidgets(
      'One storefront combines local and indexed games and filters the same grid',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final paths = (await tester.runAsync(() async => StoragePaths.initialize(
        customRoot: await Directory.systemTemp.createTemp('unified_'))))!;
    final catalog = StoreCatalogService()..seedBuiltInShowcase([local]);
    final requests = <Uri>[];
    await tester.pumpWidget(MaterialApp(
        theme: ExonTheme.build(),
        home: Scaffold(
            body: StoreView(
                webCatalog: true,
                webReader: (uri) async {
                  requests.add(uri);
                  if (uri == RomsGames.root) return '<h1>Offline</h1>';
                  final slug = uri.pathSegments[1];
                  final cards = List.generate(
                          36,
                          (i) =>
                              '<a href="/$slug-rom-$i/"><img alt="$slug $i"></a>')
                      .join();
                  return '<h1>Catalog</h1>$cards';
                },
                catalogService: catalog,
                downloadManager: DownloadManager(paths: paths),
                profileService: ProfileService(paths),
                mediaService: MediaMetadataService(paths: paths),
                languageCode: 'tr',
                onLaunchGame: (_) {},
                onOpenDownloads: () {},
                onOpenSourcesSettings: () {}))));
    await tester.pumpAndSettle();
    expect(find.text('RomsGames'), findsNothing);
    expect(find.text('Tüm kaynaklar'), findsNothing);
    expect(find.textContaining('58069 OYUN'), findsOneWidget);
    expect(find.text('nintendo-ds 0'), findsOneWidget);
    expect(find.text('Local Demo'), findsWidgets);
    expect(requests.where((u) => u != RomsGames.root).length, 1);
    catalog.updateQuery(const StoreQuery(platform: ExonPlatform.nes));
    await tester.pumpAndSettle();
    expect(find.text('nintendo 0'), findsOneWidget);
    expect(find.text('nintendo-ds 0'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => paths.rootDir.delete(recursive: true));
  });
  testWidgets(
      'One click uses a matching direct source without opening a website',
      (tester) async {
    final paths = (await tester.runAsync(() async => StoragePaths.initialize(
        customRoot: await Directory.systemTemp.createTemp('direct_'))))!;
    final catalog = StoreCatalogService()..seedBuiltInShowcase([local]);
    final game = (
      title: 'Local Demo',
      system: RomsGames.packaged.singleWhere((s) => s.slug == 'nintendo'),
      page: Uri.https(RomsGames.host, '/nintendo-rom-local-demo/'),
      cover: null
    );
    final exact = GameEntry(
        id: 'exact',
        title: 'Direct',
        platform: ExonPlatform.nes,
        genre: 'Demo',
        year: 2026,
        sizeBytes: 4096,
        fileName: 'exact.nes',
        originalDescription: '',
        downloadUrl: 'https://example.org/exact.nes',
        tags: [game.page.path]);
    final unavailable = GameEntry(
        id: 'old-link',
        title: 'Direct',
        platform: ExonPlatform.nes,
        genre: 'Demo',
        year: 2026,
        sizeBytes: 4096,
        fileName: 'exact.nes',
        originalDescription: '',
        tags: [game.page.path],
        downloadUrl: 'https://example.org/download?filename=exact.nes');
    catalog.seedBuiltInShowcase([unavailable, exact]);
    int requests = 0, web = 0;
    final dm = DownloadManager(
        paths: paths,
        httpClient: MockClient((req) async {
          requests++;
          if (req.url.toString() == unavailable.downloadUrl) {
            return http.Response('<!DOCTYPE html>', 200,
                headers: {'content-type': 'text/html'});
          }
          expect(req.url.toString(), exact.downloadUrl);
          return http.Response.bytes(
              [78, 69, 83, 26, ...List.filled(4092, 0)], 200);
        }));
    late Future<void> pending;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (ctx) => TextButton(
                    onPressed: () {
                      pending = downloadWebGame(ctx, game, dm, catalog,
                          requestDelivery: () async {
                        web++;
                        return null;
                      });
                    },
                    child: const Text('İndir'))))));
    await tester.runAsync(() async {
      await tester.tap(find.text('İndir'));
      await pending;
      expect(web, 0);
      expect(await dm.waitForCompletion('exact'), isNotNull);
      expect(requests, 2);
      expect(webTask(game, dm, catalog)?.id, exact.id);
    });
    expect(find.text('İndir'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => paths.rootDir.delete(recursive: true));
  });
}
