import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/platform_core.dart';

/// ExonCore yerel dizin yapisi yoneticisi.
/// /roms/{platform}/, /media/{platform}/{game_id}/, /cores/, /saves/{profile_id}/, /profiles/
class StoragePaths {
  StoragePaths._(this.rootDir);

  final Directory rootDir;

  static Future<StoragePaths> initialize({Directory? customRoot}) async {
    final Directory base = customRoot ?? await _defaultRoot();
    final StoragePaths paths = StoragePaths._(base);
    await paths.ensureBaseDirectories();
    return paths;
  }

  static Future<Directory> _defaultRoot() async {
    final Directory appSupport = await getApplicationSupportDirectory();
    return Directory(p.join(appSupport.path, 'ExonCore'));
  }

  Directory get romsRoot => Directory(p.join(rootDir.path, 'roms'));
  Directory get coresRoot => Directory(p.join(rootDir.path, 'cores'));
  Directory get mediaRoot => Directory(p.join(rootDir.path, 'media'));
  Directory get savesRoot => Directory(p.join(rootDir.path, 'saves'));
  Directory get profilesRoot => Directory(p.join(rootDir.path, 'profiles'));
  Directory get tempDownloadsRoot => Directory(p.join(rootDir.path, 'tmp_dl'));

  File get profilesFile => File(p.join(profilesRoot.path, 'profiles.json'));
  File get settingsFile => File(p.join(rootDir.path, 'settings.json'));

  Directory romsDirFor(ExonPlatform platform) {
    final PlatformSpec spec = PlatformCatalog.byPlatform(platform);
    return Directory(p.join(romsRoot.path, spec.dirName));
  }

  Directory mediaDirFor(ExonPlatform platform, String gameId) {
    final PlatformSpec spec = PlatformCatalog.byPlatform(platform);
    return Directory(p.join(mediaRoot.path, spec.dirName, gameId));
  }

  Directory savesDirFor(String profileId, ExonPlatform platform, String gameId) {
    final PlatformSpec spec = PlatformCatalog.byPlatform(platform);
    return Directory(p.join(savesRoot.path, profileId, spec.dirName, gameId));
  }

  File coreLibraryFile(ExonPlatform platform) {
    final PlatformSpec spec = PlatformCatalog.byPlatform(platform);
    final String ext = Platform.isWindows ? '.dll' : '.so';
    return File(p.join(coresRoot.path, '${spec.coreDownloadPath}$ext'));
  }

  Future<void> ensureBaseDirectories() async {
    final List<Directory> dirs = <Directory>[
      rootDir,
      romsRoot,
      coresRoot,
      mediaRoot,
      savesRoot,
      profilesRoot,
      tempDownloadsRoot,
      for (final PlatformSpec spec in PlatformCatalog.all)
        Directory(p.join(romsRoot.path, spec.dirName)),
    ];
    for (final Directory d in dirs) {
      if (!await d.exists()) {
        await d.create(recursive: true);
      }
    }
  }

  /// Kurulum sihirbazi icin gercek okuma/yazma dizin yetki kontrolu.
  Future<bool> verifyWritePermission() async {
    try {
      await ensureBaseDirectories();
      final File probe = File(p.join(rootDir.path, '.exon_write_probe'));
      await probe.writeAsString('ok', flush: true);
      final String content = await probe.readAsString();
      if (await probe.exists()) {
        await probe.delete();
      }
      return content == 'ok';
    } on FileSystemException {
      return false;
    }
  }
}
