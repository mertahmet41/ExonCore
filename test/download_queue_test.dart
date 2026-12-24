import 'dart:io';

import 'package:archive/archive.dart';
import 'package:exoncore/models/game.dart';
import 'package:exoncore/models/platform_core.dart';
import 'package:exoncore/services/download_manager.dart';
import 'package:exoncore/services/fbneo_parent_resolver.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Arcade kütüphanesi geçersiz ve yanlış dizindeki ZIP dosyalarını ayırır',
      () async {
    final root = await Directory.systemTemp.createTemp('exon_roms_');
    addTearDown(() => root.delete(recursive: true));
    final paths = await StoragePaths.initialize(customRoot: root);
    final arcade = paths.romsDirFor(ExonPlatform.arcade);
    final snes = paths.romsDirFor(ExonPlatform.snes);
    final zip = ZipEncoder()
        .encode(Archive()..addFile(ArchiveFile('test.bin', 3, [1, 2, 3])))!;
    final rom = File.fromUri(arcade.uri.resolve('sf2ce.zip'));
    await rom.writeAsBytes(zip);
    await File.fromUri(snes.uri.resolve('sf2ce.zip')).writeAsBytes(zip);
    await File.fromUri(arcade.uri.resolve('captcomm.zip'))
        .writeAsString('<html>error</html>');
    final check =
        await FbneoParentResolver.inspect(romPath: rom.path, systemDir: root);
    expect(check.isReady, isTrue);
    final catalog = StoreCatalogService(paths: paths);
    await catalog.loadPersisted();
    expect(catalog.allGames.single.localRomPath, rom.path);
  });

  test('ZIP indirme, eşzamanlı istek ve silinen oyunu yeniden kurma', () async {
    final root = await Directory.systemTemp.createTemp('exon_download_');
    final paths = await StoragePaths.initialize(customRoot: root);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() async {
      await server.close(force: true);
      await root.delete(recursive: true);
    });
    final archive = Archive()
      ..addFile(ArchiveFile('games/test.nes', 4, [78, 69, 83, 26]));
    var bytes = ZipEncoder().encode(archive)!;
    int requests = 0;
    server.listen((request) async {
      requests++;
      request.response.add(bytes);
      await request.response.close();
    });
    final game = GameEntry(
        id: 'test',
        title: 'Test',
        platform: ExonPlatform.nes,
        fileName: 'test.zip',
        genre: '',
        year: 0,
        originalDescription: '',
        sizeBytes: bytes.length,
        downloadUrl: 'http://127.0.0.1:${server.port}/test.zip');
    final manager = DownloadManager(paths: paths);
    await Future.wait([manager.enqueueGame(game), manager.enqueueGame(game)]);
    expect(manager.queue, hasLength(1));
    final path = await manager.waitForCompletion(game.id);
    expect(path, endsWith('test.nes'),
        reason: manager.queue.single.errorMessage);
    expect(await manager.waitForCompletion(game.id), path);
    expect(await File(path!).readAsBytes(), [78, 69, 83, 26]);
    await File(path).delete();
    await manager.enqueueGame(game);
    expect(await manager.waitForCompletion(game.id), path);
    expect(requests, 2);
    const cue = 'FILE "Disk 1.bin" BINARY';
    final disc = Archive()
      ..addFile(ArchiveFile('disc/test.cue', cue.length, cue.codeUnits))
      ..addFile(ArchiveFile('disc/Disk 1.bin', 3, [1, 2, 3]));
    bytes = ZipEncoder().encode(disc)!;
    final discGame = GameEntry(
        id: 'disc',
        title: 'Disc',
        platform: ExonPlatform.ps1,
        fileName: 'disc.zip',
        genre: '',
        year: 0,
        originalDescription: '',
        sizeBytes: bytes.length,
        downloadUrl: 'http://127.0.0.1:${server.port}/disc.zip');
    await manager.enqueueGame(discGame);
    final cuePath = await manager.waitForCompletion('disc');
    expect(cuePath, endsWith('test.cue'),
        reason: manager.queue.last.errorMessage);
    final track = File.fromUri(File(cuePath!).parent.uri.resolve('Disk 1.bin'));
    expect(await track.readAsBytes(), [1, 2, 3]);
  });
}
