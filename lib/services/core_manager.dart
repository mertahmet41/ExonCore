import 'dart:io';

import '../models/download_task.dart';
import '../models/platform_core.dart';
import 'download_manager.dart';
import 'storage_paths.dart';

/// Ihtiyac Aninda Cekirdek (On-Demand Core) yoneticisi.
/// Oyun ilk kez acilirken ilgili libretro cekirdegi diskte yoksa
/// buildbot/mirror uzerinden otomatik indirip hazir hale getirir.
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

  String coreDownloadUrlForHost(ExonPlatform platform) {
    final PlatformSpec spec = PlatformCatalog.byPlatform(platform);
    if (Platform.isWindows) {
      return '$coreMirrorBaseUrl/windows/x86_64/latest/${spec.coreDownloadPath}.dll.zip';
    }
    return '$coreMirrorBaseUrl/android/latest/arm64-v8a/${spec.coreDownloadPath}_android.so.zip';
  }

  /// Cekirdek hazirsa hemen yolunu dondurur; degilse indirme kuyruguna ekler.
  Future<File?> ensureCoreReady(ExonPlatform platform) async {
    final File libFile = _paths.coreLibraryFile(platform);
    if (await libFile.exists()) {
      return libFile;
    }
    final DownloadTask task = await _downloads.enqueueCore(
      platform: platform,
      downloadUrl: coreDownloadUrlForHost(platform),
    );
    if (task.status == DownloadStatus.completed && await libFile.exists()) {
      return libFile;
    }
    return null;
  }
}
