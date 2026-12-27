import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:exoncore/services/download_manager.dart';
import 'package:exoncore/services/roms_games.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:exoncore/ui/roms_download.dart';

void main() {
  test(
      'Archive storage survives restart and never invokes the emulator or overrides installed games',
      () async {
    final tmp = await Directory.systemTemp.createTemp('archives29_');
    addTearDown(() => tmp.delete(recursive: true));
    final paths = await StoragePaths.initialize(customRoot: tmp);
    final catalog = StoreCatalogService(paths: paths);
    final systems = RomsGames.packaged.where((s) => s.platform == null);
    expect(systems.length, 37);
    final zip = ZipEncoder().encode(
        Archive()..addFile(ArchiveFile('readme.txt', 4, [1, 2, 3, 4])))!;
    var starts = 0;
    final dm = DownloadManager(
        paths: paths,
        httpClient: MockClient((r) async => http.Response.bytes(zip, 200)),
        onTaskCompleted: (_, __, ___) => starts++);
    final other = DownloadManager(paths: paths);
    for (final s in systems) {
      final game = (
        system: s,
        title: s.name,
        page: Uri.https(RomsGames.host, '/${s.slug}-rom-archive/'),
        cover: null
      );
      expect(webAction(game, dm, catalog), 'Arşive indir');
      final t = await dm.enqueueWeb(
          game,
          Uri.https('cdn.downloadroms.io', '/test', {'attach': 'bundle.zip'}),
          catalog);
      final saved = await dm.waitForCompletion(t.id);
      expect(saved, isNotNull, reason: dm.taskById(t.id)?.errorMessage);
      expect(other.savedArchive(game)?.path, saved);
      expect(webAction(game, other, catalog), 'Arşivde');
    }
    expect(starts, 0);
    expect(catalog.allGames, isEmpty);
    final files = await other.archives();
    expect(files.length, 37);
    await other.removeArchive(files.first);
    expect((await other.archives()).length, 36);
    await expectLater(other.removeArchive(File('${tmp.path}/unrelated')),
        throwsFormatException);
  });
}
