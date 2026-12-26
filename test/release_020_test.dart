import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:exoncore/models/platform_core.dart';
import 'package:exoncore/services/app_settings_service.dart';
import 'package:exoncore/services/download_manager.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late Directory root;
  late StoragePaths paths;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('exon_020_');
    paths = await StoragePaths.initialize(customRoot: root);
  });
  tearDown(() async {
    await root.delete(recursive: true);
  });
  test(
      'RetroBrews fixes stale Mega Drive file paths without changing custom XML',
      () async {
    final c = StoreCatalogService(
        paths: paths,
        httpClient: MockClient((_) async => http.Response(
            '<gameList><game><path>/oldtowers.bin</path></game><game><path>./leovigildosmurcianconspiracy.bin</path><image>./leovigildosmurcianconspiracy.png</image></game></gameList>',
            200)));
    final url = StoreCatalogService.retroBrewsUrl('md');
    expect(await c.importFromUrl(url, forcedPlatform: ExonPlatform.genesis), 2);
    expect(c.allGames.first.downloadUrl,
        Uri.parse(url).resolve('oldtowers.bin').toString());
    expect(c.allGames.last.coverUrl,
        Uri.parse(url).resolve('leomurconspiracy.png').toString());
    final custom = StoreCatalogService(
        httpClient: MockClient((_) async => http.Response(
            '<gameList><game><path>/oldtowers.bin</path></game></gameList>',
            200)));
    await custom.importFromUrl('https://example.org/games/list.xml',
        forcedPlatform: ExonPlatform.genesis);
    expect(custom.allGames.single.downloadUrl,
        'https://example.org/oldtowers.bin');
  });
  test('RetroBrews resolves game and artwork relative to XML', () async {
    final c = StoreCatalogService(
        paths: paths,
        httpClient: MockClient((_) async => http.Response(
            '<gameList><game><path>./sample.bin</path><image>./cover.png</image><name>Demo</name></game><game><path>./thumb.png</path></game></gameList>',
            200)));
    final url = StoreCatalogService.retroBrewsUrl('gba');
    expect(await c.importFromUrl(url, forcedPlatform: ExonPlatform.gba), 1);
    final entry = c.allGames.single;
    expect(entry.fileName, 'sample.gba');
    expect(entry.coverUrl, Uri.parse(url).resolve('cover.png').toString());
    expect(entry.title, 'Demo');
  });

  test('Platform seçiliyken resimler ve katalog dosyaları oyun sayılmaz',
      () async {
    final client = MockClient((_) async => http.Response(
        jsonEncode({
          'files': [
            for (final name in [
              'screenshot.jpg',
              'test.png',
              'a.xml',
              'meta.sqlite',
              'page.html',
              'a.torrent',
              'logo.gif',
              'only.bin',
              'other.nes'
            ])
              {'name': name}
          ]
        }),
        200));
    final c = StoreCatalogService(paths: paths, httpClient: client);
    expect(
        await c.importFromUrl('https://archive.org/details/test',
            forcedPlatform: ExonPlatform.genesis),
        1);
    expect(c.allGames.single.fileName, 'only.bin');
    final file = File.fromUri(root.uri.resolve('catalog.json'));
    final rows = jsonDecode(await file.readAsString()) as List;
    rows.add({
      ...rows.first as Map,
      'id': 'trash',
      'fileName': 'screenshot.png',
      'title': 'Screenshot'
    });
    await file.writeAsString(jsonEncode(rows));
    final loaded = StoreCatalogService(paths: paths);
    await loaded.loadPersisted();
    expect(loaded.allGames.single.fileName, 'only.bin');
  });
  test('HTML, JSON, doğrudan bağlantı, HTTP 416, sil ve tekrar indir',
      () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final url = 'http://127.0.0.1:${server.port}';
    var ranges = 0;
    var full = 0;
    server.listen((req) async {
      final res = req.response;
      switch (req.uri.path) {
        case '/index':
          res.write(
              '<base href="/roms/"><a href="demo.nes?x=2&amp;y=3">Demo</a><a href="x.png">png</a><a href="manual.pdf">PDF</a>');
          break;
        case '/catalog.json':
          res.write(jsonEncode({
            'games': [
              {
                'title': 'Game',
                'url': './games/demo.sfc',
                'cover': 'img/a.jpg'
              },
              {'url': 'file:///bad.nes'},
              {'url': 'bad.png'},
              {'id': '../bad', 'url': 'other.nes'}
            ]
          }));
          break;
        case '/roms/demo.nes':
          expect(req.uri.queryParameters, {'x': '2', 'y': '3'});
          if (req.headers.value('range') != null) {
            ranges++;
            res.statusCode = 416;
          } else {
            full++;
            res.add([78, 69, 83, 26]);
          }
          break;
        default:
          res.statusCode = 404;
      }
      await res.close();
    });
    final c = StoreCatalogService(paths: paths);
    expect(
        await c.importFromUrl('$url/index', forcedPlatform: ExonPlatform.nes),
        1);
    expect(await c.importFromUrl('$url/catalog.json'), 1);
    expect(c.allGames.last.coverUrl, '$url/img/a.jpg');
    expect(c.allGames.last.downloadUrl, '$url/games/demo.sfc');
    expect(await c.importFromUrl('$url/another.gba?download=1'), 1);
    final game = c.allGames.first;
    final part =
        File.fromUri(paths.tempDownloadsRoot.uri.resolve('${game.id}.part'));
    await part.writeAsBytes([1, 2, 3]);
    final manager = DownloadManager(paths: paths);
    await manager.enqueueGame(game);
    final path = await manager.waitForCompletion(game.id);
    expect(path, isNotNull, reason: manager.queue.first.errorMessage);
    expect(ranges, 1);
    expect(full, 1);
    final installed = game.copyWith(isInstalled: true, localRomPath: path);
    await c.updateGameEntry(installed);
    final save = File.fromUri(paths.savesRoot.uri.resolve('slot_1.state'));
    await save.writeAsString('keep');
    await c.uninstall(installed);
    expect(await File(path!).exists(), isFalse);
    expect(await save.readAsString(), 'keep');
    expect(c.allGames.first.isInstalled, isFalse);
    expect(c.allGames.first.localRomPath, isNull);
    await manager.enqueueGame(c.allGames.first);
    expect(await manager.waitForCompletion(game.id), path);
    expect(full, 2);
  });
  test('Yanlış dosya, doğrulama sayfası ve alternatif kaynak', () async {
    final catalog = StoreCatalogService(paths: paths);
    await catalog.importFromUrl('https://one.example/arcade/demo.zip');
    final client = MockClient((req) async => req.url.host == 'one.example'
        ? http.Response('<!DOCTYPE HTML><title>Just a moment...</title>', 200,
            headers: {'content-type': 'application/octet-stream'})
        : http.Response.bytes(
            ZipEncoder().encode(
                Archive()..addFile(ArchiveFile('demo.bin', 3, [1, 2, 3])))!,
            200));
    final manager = DownloadManager(paths: paths, httpClient: client);
    final old = catalog.allGames.single;
    await manager.enqueueGame(old);
    expect(await manager.waitForCompletion(old.id), isNull);
    expect(manager.queue.single.errorMessage, contains('doğrulama'));
    await catalog.importFromUrl('https://two.example/arcade/demo.zip');
    await manager.enqueueGame(catalog.allGames.single);
    expect(await manager.waitForCompletion(old.id), endsWith('demo.zip'));
  });
  test('Ana sayfa sırası ve sınırı yeniden başlatılınca korunur', () async {
    final a = AppSettingsService(paths);
    await a.update(
        a.settings.copyWith(homeRows: ['portable', 'recent'], homeLimit: 4));
    final b = AppSettingsService(paths);
    await b.load();
    expect(b.settings.homeRows, ['portable', 'recent']);
    expect(b.settings.homeLimit, 4);
  });
}
