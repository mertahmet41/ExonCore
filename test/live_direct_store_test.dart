import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/io_client.dart';
import 'package:exoncore/models/game.dart';
import 'package:exoncore/models/platform_core.dart';
import 'package:exoncore/services/download_manager.dart';
import 'package:exoncore/services/libretro_ffi_service.dart';
import 'package:exoncore/services/roms_games.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:exoncore/ui/roms_download.dart';

class _LiveNetwork extends HttpOverrides {}

// Opt-in. Use only the published upstream build, never a generated cartridge.
void main() {
  testWidgets('2048 upstream release: one tap, download, install, then play',
      (tester) async {
    final paths = (await tester.runAsync(() async => StoragePaths.initialize(
        customRoot: await Directory.systemTemp.createTemp('exon-live-'))))!;
    final client = IOClient(_LiveNetwork().createHttpClient(null));
    final ffi = LibretroFfiService();
    addTearDown(() async {
      ffi.stopSession();
      client.close();
      await paths.rootDir.delete(recursive: true);
    });
    const game = GameEntry(
        id: 'g42_2048',
        title: '2048',
        platform: ExonPlatform.nes,
        genre: 'Puzzle',
        year: 0,
        sizeBytes: 0,
        fileName: '2048_v01.nes',
        expectedSha256:
            'ceccf5cddee3627c09472f861b1ca2eb3088a833b98849a563c12cf380daf911',
        originalDescription: '',
        downloadUrl:
            'https://github.com/G42makes/nes_2048/releases/download/0.1/2048_v01.nes');
    final catalog = (await tester
        .runAsync(() async => StoreCatalogService(paths: paths)))!
      ..seedBuiltInShowcase([game]);
    late Future<void> installed;
    final manager = DownloadManager(
        paths: paths,
        httpClient: client,
        onTaskCompleted: (task, path, platform) {
          installed = catalog.updateGameEntry(game.copyWith(
              isInstalled: true, localRomPath: path, platform: platform));
        });
    final card = (
      title: game.title,
      system: RomsGames.packaged.singleWhere((s) => s.slug == 'nintendo'),
      page: Uri.https(RomsGames.host, '/nintendo-rom-2048/'),
      cover: null
    );
    late Future<void> pending;
    GameEntry? playable;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () {
                      pending = downloadWebGame(context, card, manager, catalog,
                          requestDelivery: () async =>
                              throw StateError('Unexpected site navigation'),
                          onPlay: (g) => playable = g);
                    },
                    child: const Text('İndir'))))));
    await tester.runAsync(() async {
      await tester.tap(find.byType(TextButton));
      await pending;
      final path = await manager.waitForCompletion(game.id);
      expect(path, isNotNull, reason: manager.taskById(game.id)?.errorMessage);
      await installed.timeout(const Duration(seconds: 15));
      expect(playable, isNull);
      expect(webAction(card, manager, catalog), 'Oyna');
      await tester.tap(find.byType(TextButton));
      await pending;
      expect(playable?.localRomPath, path);
      final bytes = await File(path!).readAsBytes();
      debugPrint(
          'Live NES: ${bytes.length} bytes, SHA256 ${sha256.convert(bytes)}');
      final bridge = Platform.environment['EXON_TEST_BRIDGE']!;
      expect(ffi.attachBridge(customLibraryPath: bridge), isTrue,
          reason: ffi.lastError);
      ffi.setDirectories(
          systemDir: paths.rootDir.path, saveDir: paths.savesRoot.path);
      expect(ffi.loadCore(Platform.environment['EXON_TEST_CORE']!), 0,
          reason: ffi.lastError);
      expect(ffi.loadGame(path), 0, reason: ffi.lastError);
      final hashes = <String>{};
      for (int i = 0; i < 360; i++) {
        ffi.setButton(port: 0, buttonId: 3, pressed: i == 120 || i == 240);
        ffi.runFrame();
        if (i % 30 == 29) {
          hashes.add(
              sha256.convert(ffi.readVideoFrameRgba()!.rgbaBytes).toString());
        }
      }
      final frame = ffi.readVideoFrameRgba()!;
      debugPrint(
          '360 frames ${frame.width}x${frame.height}, ${hashes.length} different sampled frame hashes');
      expect(hashes.length, greaterThan(1));
    });
    await tester.pumpWidget(const SizedBox.shrink());
  },
      skip: Platform.environment['EXON_TEST_BRIDGE'] == null ||
          Platform.environment['EXON_TEST_CORE'] == null);
}
