import 'dart:io';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:exoncore/config/build_target.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:exoncore/services/download_manager.dart';
import 'package:exoncore/services/roms_games.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:exoncore/services/update_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late StoragePaths paths;
  setUp(() async {
    final tmp = await Directory.systemTemp.createTemp('exon33');
    addTearDown(() => tmp.delete(recursive: true));
    paths = await StoragePaths.initialize(customRoot: tmp);
  });
  for (final target in ExonBuildTarget.values) {
    test('Verify $target, reuse for permission retry, reject invalid checksum',
        () async {
      final cfg = BuildTargetConfig.resolve(override: target);
      const bytes = [1, 2, 3, 4];
      final name = cfg.releaseAssetName;
      final checksum = sha256.convert(bytes);
      String manifest = '$checksum  $name';
      var packages = 0;
      final service = UpdateService(
          repoOwner: 'owner',
          repoName: 'repo',
          currentVersion: '0.2.12',
          targetConfig: cfg,
          paths: paths,
          httpClient: MockClient((request) async {
            if (request.url.path == '/manifest') {
              return http.Response(manifest, 200);
            }
            packages++;
            return http.Response.bytes(bytes, 200);
          }));
      const result = UpdateCheckResult(
          hasUpdate: true,
          assetDownloadUrl: 'https://example.org/pkg',
          checksumsUrl: 'https://example.org/manifest');
      final file = await service.downloadVerified(result);
      expect(file.path, endsWith(name));
      expect(await file.readAsBytes(), bytes);
      await service.downloadVerified(result);
      expect(packages, 1);
      manifest = '$checksum  other-$name';
      await expectLater(
          service.downloadVerified(result), throwsFormatException);
      manifest = '${sha256.convert([7])}  $name';
      await expectLater(
          service.downloadVerified(result), throwsFormatException);
      expect(await file.readAsBytes(), bytes);
      expect(File('${file.path}.part').existsSync(), false);
    });
  }
  test('RomsGames default file.bin ZIP is installed as the matching console',
      () async {
    final game = (
      system: RomsGames.packaged.singleWhere((s) => s.slug == 'nintendo'),
      title: 'Homebrew',
      page: Uri.https(RomsGames.host, '/nintendo-rom-homebrew/'),
      cover: null
    );
    final bytes = [78, 69, 83, 26, ...List.filled(16400, 0)];
    final zip = ZipEncoder().encode(
        Archive()..addFile(ArchiveFile('demo.nes', bytes.length, bytes)))!;
    final catalog = StoreCatalogService(paths: paths);
    final dm = DownloadManager(
        paths: paths,
        httpClient: MockClient((req) async {
          expect(req.headers['referer'], game.page.toString());
          return http.Response.bytes(zip, 200);
        }));
    final t = await dm.enqueueWeb(
        game,
        Uri.https('cdn.downloadroms.io', '/download', {'attach': 'file.bin'}),
        catalog);
    final installed = await dm.waitForCompletion(t.id);
    expect(installed, endsWith('demo.nes'),
        reason: dm.taskById(t.id)?.errorMessage);
    expect(catalog.allGames.single.isInstalled, true);
  });
}
