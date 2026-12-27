import 'package:exoncore/models/platform_core.dart';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:exoncore/models/controller_slot.dart';
import 'package:exoncore/services/controller_service.dart';
import 'package:exoncore/services/roms_games.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:exoncore/services/download_manager.dart';
import 'package:exoncore/services/store_catalog_service.dart';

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
  test('P2 gamepad, keyboard, remote and unplug route to independent ports',
      () async {
    final c = ControllerService(paths);
    await c.load();
    const pad = (id: 'pad', name: 'Wireless Controller', remote: false);
    const tv = (id: 'tv', name: 'Remote', remote: true);
    c.input.updateDevices([pad, tv]);
    await c.selectDevice('p2', 'pad');
    await c.selectDevice('r1', 'tv');
    final trace = <String>[];
    c.input.events.listen((e) {
      final r = c.route(e);
      if (r != null) trace.add('${r.port}:${r.button}:${e.down}');
    });
    c.input.button('pad', 0, true);
    c.input.button('tv', 5, true);
    c.input.updateDevices([tv]);
    expect(trace, ['1:0:true', '0:5:true', '1:0:false']);
    expect(c.connected(c.slots[1]), false);
    final saved = ControllerService(paths);
    await saved.load();
    expect(saved.selectedDevice('p2'), 'pad');
    saved.input.updateDevices([tv, pad]);
    expect(saved.connected(saved.slots[1]), true);
    await saved.selectDevice('p2', 'tv');
    expect(saved.selectedDevice('r1'), isNull);
    expect(saved.route((device: 'tv', button: 0, down: true))?.port, 1);
    await saved.setSlotMode('p2', ControllerLayoutMode.keyboardPc);
    expect(saved.selectedDevice('p2'), isNull);
    expect(saved.keyboardPort(), 1);
    c.dispose();
    saved.dispose();
  });
  test('RomsGames index, pagination and local installation persist', () async {
    const systems = RomsGames.packaged;
    expect(systems.length, 105);
    expect(systems.firstWhere((s) => s.slug == 'nintendo-ds').platform,
        ExonPlatform.nds);
    final page = RomsGames.games(
        '<h1>SNES</h1><a href="/super-nintendo-rom-demo/"><img alt="Demo" src="//cache.downloadroms.io/demo.png"></a><a href="/roms/super-nintendo/?page=2">2</a>',
        systems,
        1);
    expect(page.more, isTrue);
    final game = page.games.single;
    expect(game.cover?.scheme, 'https');
    final archive = Archive()
      ..addFile(ArchiveFile('demo.sfc', 4, [1, 2, 3, 4]));
    final file = File.fromUri(dir.uri.resolve('demo.zip'));
    await file.writeAsBytes(ZipEncoder().encode(archive)!);
    final d = DownloadManager(paths: paths);
    final target =
        await d.importPicked(XFile(file.path), game.system.platform!);
    final c = StoreCatalogService(paths: paths);
    await c.registerPicked(target, game);
    await c.loadPersisted();
    expect(c.allGames.single.isInstalled, true);
    expect(c.allGames.single.coverUrl, game.cover.toString());
    await expectLater(d.importPicked(XFile(file.path), game.system.platform!),
        throwsFormatException);
    expect(await File(target).readAsBytes(), [1, 2, 3, 4]);
  });
}
