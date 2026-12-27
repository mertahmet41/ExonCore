import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:archive/archive.dart';
import 'package:exoncore/services/download_manager.dart';
import 'package:exoncore/services/roms_feed.dart';
import 'package:exoncore/services/roms_games.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:exoncore/services/media_metadata_service.dart';
import 'package:exoncore/services/profile_service.dart';
import 'package:exoncore/ui/store_preview_bar.dart';
import 'package:exoncore/theme/exon_theme.dart';

const html =
    '<h1>SNES</h1><a href="/super-nintendo-rom-test/"><img alt="Test Cart"></a>';
void main() {
  test('All 105 source systems are reachable with lazy loading', () async {
    final feed = RomsFeed(read: (uri) async {
      final slug = uri.pathSegments[1];
      return '<h1>Catalog</h1><a href="/$slug-rom-demo/"><img alt="$slug"></a>';
    });
    addTearDown(feed.dispose);
    feed.configure(const StoreQuery());
    await Future<void>.delayed(const Duration(milliseconds: 35));
    for (int n = 0; n < 105 && feed.more; n++) {
      await feed.next();
    }
    expect(feed.items.map((item) => item.system.slug).toSet().length, 105);
    expect(feed.more, false);
  });
  test('Successive pages, unique games and a fresh search', () async {
    final system =
        RomsGames.packaged.firstWhere((s) => s.slug == 'super-nintendo');
    final feed = RomsFeed(
        read: (uri) async => uri.queryParameters['page'] == '2'
            ? '$html<a href="/super-nintendo-rom-2/"><img alt="Second"></a>'
            : '$html<a href="/roms/super-nintendo/?page=2">Next</a>');
    addTearDown(feed.dispose);
    feed.configure(const StoreQuery(), system: system);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(feed.items.single.title, 'Test Cart');
    expect(feed.more, true);
    await feed.next();
    expect(feed.items.length, 2);
    expect(feed.more, false);
    feed.configure(const StoreQuery(searchText: 'Test Cart'));
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(feed.items.single.title, 'Test Cart');
  });
  test('RomsGames delivery validates the host and installs ZIP automatically',
      () async {
    final root = await Directory.systemTemp.createTemp('exon025_');
    addTearDown(() => root.delete(recursive: true));
    final paths = await StoragePaths.initialize(customRoot: root);
    final game = RomsGames.games(html, RomsGames.packaged, 1).games.single;
    final c = StoreCatalogService(paths: paths);
    final uri = Uri.parse('https://cdn.downloadroms.io/sample?attach=demo.zip');
    final d = DownloadManager(
        paths: paths,
        httpClient: MockClient((r) async {
          expect(r.url, uri);
          final archive = Archive()
            ..addFile(ArchiveFile('demo.sfc', 4, [1, 2, 3, 4]));
          return http.Response.bytes(ZipEncoder().encode(archive)!, 200);
        }));
    expect(
        RomsGames.delivery(Uri.parse('https://evil.example/demo.zip')), false);
    expect(RomsGames.delivery(game.page), false);
    await expectLater(
        d.enqueueWeb(
            game, uri.replace(queryParameters: {'attach': '../test.zip'}), c),
        throwsFormatException);
    final task = await d.enqueueWeb(game, uri, c);
    final path = await d.waitForCompletion(task.id);
    expect(path, isNotNull, reason: d.queue.single.errorMessage);
    expect(await File(path!).readAsBytes(), [1, 2, 3, 4]);
    expect(c.allGames.single.isInstalled, true);
    expect(c.allGames.single.downloadUrl, isNull);
    await c.loadPersisted();
    expect(c.allGames.single.isInstalled, true);
    expect(await File.fromUri(root.uri.resolve('catalog.json')).readAsString(),
        isNot(contains(uri.toString())));
  });
  testWidgets('RomsGames results in main store without opening another route',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final paths = (await tester.runAsync(() async => StoragePaths.initialize(
        customRoot: await Directory.systemTemp.createTemp('store025_'))))!;
    final c = StoreCatalogService()
      ..updateQuery(const StoreQuery(searchText: 'test'));
    await tester.pumpWidget(MaterialApp(
        theme: ExonTheme.build(),
        home: Scaffold(
            body: StoreView(
                webCatalog: true,
                webReader: (_) async => html,
                catalogService: c,
                downloadManager: DownloadManager(paths: paths),
                profileService: ProfileService(paths),
                mediaService: MediaMetadataService(paths: paths),
                languageCode: 'tr',
                onLaunchGame: (_) {},
                onOpenDownloads: () {},
                onOpenSourcesSettings: () {}))));
    await tester.pump(const Duration(milliseconds: 501));
    await tester.pumpAndSettle();
    expect(find.text('Test Cart'), findsOneWidget);
    expect(find.text('İndir ve oyna'), findsOneWidget);
    await tester.runAsync(() => paths.rootDir.delete(recursive: true));
  });
}
