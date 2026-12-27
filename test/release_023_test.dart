import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:exoncore/models/platform_core.dart';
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
    root = await Directory.systemTemp.createTemp('exon_023_');
    paths = await StoragePaths.initialize(customRoot: root);
  });
  tearDown(() async {
    await root.delete(recursive: true);
  });

  test(
      'Kayıtlı arşivdeki geçersiz kaynak yerine yeni bağlantı, indirme ve kalıcı kurulum',
      () async {
    final client = MockClient((r) async {
      if (r.url.host == 'archive.org') {
        return http.Response(
            jsonEncode({
              'metadata': {'title': 'Arcade'},
              'files': [
                {'name': 'captcomm.zip', 'size': '7529'}
              ]
            }),
            200);
      }
      if (r.url.host == 'raw.githubusercontent.com') {
        return http.Response(
            '<gameList><game><path>./test.nes</path></game></gameList>', 200);
      }
      return http.Response.bytes(
          ZipEncoder().encode(
              Archive()..addFile(ArchiveFile('arc.bin', 3, [1, 2, 3])))!,
          200);
    });
    final catalog = StoreCatalogService(paths: paths, httpClient: client);
    await catalog.importFromUrl(
        'https://archive.org/details/cadillacs-and-dinosaurs-world-930201',
        forcedPlatform: ExonPlatform.arcade);
    await catalog.loadPersisted();
    final g = catalog.allGames.single;
    expect(g.isDownloadable, false);
    expect(g.officialStoreUrl, contains('1556718'));
    await catalog.ensureStarterCatalog();
    expect(catalog.filteredGames().first.fileName, 'test.nes');
    final replacement =
        await catalog.replaceGameLink(g, 'https://example.org/captcomm.zip');
    expect(replacement.id, g.id);
    final d = DownloadManager(paths: paths, httpClient: client);
    await d.enqueueGame(replacement);
    final installed = await d.waitForCompletion(g.id);
    expect(installed, endsWith('captcomm.zip'));
    await catalog.updateGameEntry(
        replacement.copyWith(isInstalled: true, localRomPath: installed));
    await catalog.loadPersisted();
    expect(catalog.allGames.firstWhere((item) => item.id == g.id).isInstalled,
        true);
  });
  test('Geçici HTTP hatası otomatik düzelir, Atari BIN ZIP içinden kurulur',
      () async {
    int count = 0;
    final d = DownloadManager(
        paths: paths,
        httpClient: MockClient((r) async {
          if (++count == 1) return http.Response('unavailable', 503);
          return http.Response.bytes(
              ZipEncoder().encode(
                  Archive()..addFile(ArchiveFile('test.bin', 3, [1, 2, 3])))!,
              200);
        }));
    final catalog = StoreCatalogService(paths: paths);
    await catalog.importFromUrl('https://example.org/test.zip',
        forcedPlatform: ExonPlatform.atari);
    final game = catalog.allGames.single;
    await d.enqueueGame(game);
    final result = await d.waitForCompletion(game.id);
    expect(result, endsWith('test.a26'));
    expect(count, 2);
    expect(await File(result!).readAsBytes(), [1, 2, 3]);
  });
}
