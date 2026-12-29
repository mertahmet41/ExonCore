import 'dart:io';

import '../models/platform_core.dart';
import 'download_manager.dart';
import 'storage_paths.dart';

/// Ihtiyac Aninda Cekirdek (On-Demand Core) yoneticisi.
/// Oyun ilk kez acilirken ilgili libretro cekirdegi diskte yoksa
/// buildbot uzerinden otomatik indirir, cikarir ve hazir olana kadar bekler.
class CoreManager {
  CoreManager({
    required StoragePaths paths,
    required DownloadManager downloadManager,
    this.coreMirrorBaseUrl = 'https://buildbot.libretro.com/nightly',
  })  : _paths = paths,
        _downloads = downloadManager;

  final StoragePaths _paths;
  final DownloadManager _downloads;
  final String coreMirrorBaseUrl;

  Future<bool> isCoreInstalled(ExonPlatform platform) async {
    return _paths.coreLibraryFile(platform).exists();
  }

  Future<void> removeCore(ExonPlatform platform) async {
    final File f = _paths.coreLibraryFile(platform);
    if (await f.exists()) {
      await f.delete();
    }
  }

  String coreDownloadUrlForHost(ExonPlatform platform) {
    final PlatformSpec spec = PlatformCatalog.byPlatform(platform);
    if (Platform.isLinux) {
      return '$coreMirrorBaseUrl/linux/x86_64/latest/${spec.coreDownloadPath}.so.zip';
    }
    if (Platform.isWindows) {
      return '$coreMirrorBaseUrl/windows/x86_64/latest/${spec.coreDownloadPath}.dll.zip';
    }
    return '$coreMirrorBaseUrl/android/latest/arm64-v8a/${spec.coreDownloadPath}_android.so.zip';
  }

  /// Cekirdek hazirsa hemen yolunu dondurur; degilse indirip hazir olana kadar bekler.
  Future<File?> ensureCoreReady(ExonPlatform platform) async {
    final File libFile = _paths.coreLibraryFile(platform);
    if (await libFile.exists()) {
      return libFile;
    }
    final task = await _downloads.enqueueCore(
      platform: platform,
      downloadUrl: coreDownloadUrlForHost(platform),
    );
    final String? resolved = await _downloads.waitForCompletion(task.id);
    if (resolved != null && await File(resolved).exists()) {
      return File(resolved);
    }
    if (await libFile.exists()) {
      return libFile;
    }
    return null;
  }
}
