import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../config/build_target.dart';
import 'storage_paths.dart';

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.hasUpdate,
    this.latestTag,
    this.releaseNotes,
    this.assetDownloadUrl,
    this.checksumsUrl,
    this.error,
  });

  final bool hasUpdate;
  final String? latestTag;
  final String? releaseNotes;
  final String? assetDownloadUrl;
  final String? checksumsUrl;
  final String? error;
}

/// GitHub Releases tabanli uygulama ici guncelleme servisi.
/// - Windows: exoncore-windows.zip indir -> SHA-256 dogrula -> guncelle ve yeniden baslat
/// - Android (mobile / tv): ilgili APK indir -> SHA-256 dogrula -> sistem yukleyicisini ac
class UpdateService {
  UpdateService({
    required this.repoOwner,
    required this.repoName,
    required this.currentVersion,
    required this.targetConfig,
    required StoragePaths paths,
    http.Client? httpClient,
  })  : _paths = paths,
        _http = httpClient ?? http.Client();

  static const MethodChannel _androidInstallerChannel =
      MethodChannel('exoncore/updater');

  final String repoOwner;
  final String repoName;
  final String currentVersion;
  final BuildTargetConfig targetConfig;
  final StoragePaths _paths;
  final http.Client _http;

  /// Semantik surum karsilastirmasi (v1.2.3 veya 1.2.3).
  /// latest > current ise pozitif doner.
  static int compareSemVer(String latest, String current) {
    List<int> parse(String v) {
      final String clean = v.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first.split('-').first;
      final List<String> parts = clean.split('.');
      return List<int>.generate(
        3,
        (int i) => i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0,
      );
    }

    final List<int> a = parse(latest);
    final List<int> b = parse(current);
    for (int i = 0; i < 3; i++) {
      if (a[i] != b[i]) return a[i].compareTo(b[i]);
    }
    return 0;
  }

  Future<UpdateCheckResult> checkForUpdates() async {
    final Uri uri = Uri.parse(
      'https://api.github.com/repos/$repoOwner/$repoName/releases/latest',
    );
    try {
      final http.Response res = await _http.get(
        uri,
        headers: const <String, String>{
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'ExonCore-Updater',
        },
      ).timeout(const Duration(seconds: 12));

      if (res.statusCode < 200 || res.statusCode >= 300) {
        return UpdateCheckResult(
          hasUpdate: false,
          error: 'GitHub API yaniti: HTTP ${res.statusCode}',
        );
      }

      final Map<String, dynamic> data =
          jsonDecode(res.body) as Map<String, dynamic>;
      final String tag = (data['tag_name'] as String?) ?? '';
      final String notes = (data['body'] as String?) ?? '';
      final List<dynamic> assets =
          (data['assets'] as List<dynamic>?) ?? <dynamic>[];

      String? assetUrl;
      String? checksumsUrl;
      for (final dynamic a in assets) {
        if (a is! Map<String, dynamic>) continue;
        final String name = (a['name'] as String?) ?? '';
        final String dl = (a['browser_download_url'] as String?) ?? '';
        if (name == targetConfig.releaseAssetName) {
          assetUrl = dl;
        } else if (name == 'SHA256SUMS.txt') {
          checksumsUrl = dl;
        }
      }

      final bool newer = tag.isNotEmpty && compareSemVer(tag, currentVersion) > 0;
      return UpdateCheckResult(
        hasUpdate: newer && assetUrl != null,
        latestTag: tag,
        releaseNotes: notes,
        assetDownloadUrl: assetUrl,
        checksumsUrl: checksumsUrl,
      );
    } catch (e) {
      return UpdateCheckResult(hasUpdate: false, error: e.toString());
    }
  }

  /// Paketi streamed olarak indirir (canli ilerleme bildirir), SHA256SUMS.txt
  /// varsa dogrular ve hedef platformun kurulum akisini baslatir.
  Future<File> downloadAndInstall(
    UpdateCheckResult result, {
    void Function(double progress, String statusText)? onProgress,
  }) async {
    if (result.assetDownloadUrl == null) {
      throw StateError('Guncelleme paketi URL adresi bulunamadi.');
    }
    final Directory dir =
        Directory(p.join(_paths.tempDownloadsRoot.path, 'updates'));
    await dir.create(recursive: true);
    final File outFile = File(p.join(dir.path, targetConfig.releaseAssetName));

    onProgress?.call(0.0, 'Guncelleme paketi indiriliyor...');
    final http.Request req =
        http.Request('GET', Uri.parse(result.assetDownloadUrl!));
    req.headers[HttpHeaders.userAgentHeader] = 'ExonCore-Updater';
    final http.StreamedResponse resp =
        await _http.send(req).timeout(const Duration(seconds: 30));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw HttpException('Paket indirilemedi: HTTP ${resp.statusCode}');
    }

    final int total = resp.contentLength ?? 0;
    int received = 0;
    final IOSink sink = outFile.openWrite();
    await for (final List<int> chunk in resp.stream) {
      sink.add(chunk);
      received += chunk.length;
      if (total > 0) {
        final double pct = (received / total).clamp(0.0, 1.0);
        final String mbDone = (received / (1024 * 1024)).toStringAsFixed(1);
        final String mbTot = (total / (1024 * 1024)).toStringAsFixed(1);
        onProgress?.call(
          pct,
          'Indiriliyor: $mbDone / $mbTot MB (%${(pct * 100).round()})',
        );
      }
    }
    await sink.flush();
    await sink.close();

    if (result.checksumsUrl != null) {
      onProgress?.call(1.0, 'SHA-256 butunlugu dogrulaniyor...');
      await _verifyChecksum(outFile, result.checksumsUrl!);
    }

    onProgress?.call(1.0, 'Kurulum baslatiliyor...');
    if (Platform.isWindows) {
      await _triggerWindowsSelfUpdate(outFile);
    } else if (Platform.isAndroid) {
      await _androidInstallerChannel.invokeMethod<void>(
        'installApk',
        <String, dynamic>{'apkPath': outFile.path},
      );
    }
    return outFile;
  }

  Future<void> _verifyChecksum(File file, String checksumsUrl) async {
    final http.Response res = await _http.get(Uri.parse(checksumsUrl));
    if (res.statusCode < 200 || res.statusCode >= 300) return;
    final String fileName = p.basename(file.path);
    String? expected;
    for (final String line in res.body.split('\n')) {
      final List<String> parts = line.trim().split(RegExp(r'\s+'));
      if (parts.length >= 2 && parts[1].endsWith(fileName)) {
        expected = parts[0].toLowerCase();
        break;
      }
    }
    if (expected == null) return;
    final Digest actual = await sha256.bind(file.openRead()).first;
    if (actual.toString().toLowerCase() != expected) {
      await file.delete();
      throw const FormatException('Guncelleme paketi SHA-256 dogrulamasi basarisiz.');
    }
  }

  Future<void> _triggerWindowsSelfUpdate(File installerFile) async {
    await Process.start(
      installerFile.path,
      <String>['/VERYSILENT', '/NORESTART'],
      mode: ProcessStartMode.detached,
    );
  }
}
