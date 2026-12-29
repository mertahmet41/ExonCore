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
/// - Windows: exoncore-windows-setup.exe indir -> SHA-256 dogrula -> guncelle ve yeniden baslat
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
      final String clean = v
          .trim()
          .replaceFirst(RegExp(r'^[vV]'), '')
          .split('+')
          .first
          .split('-')
          .first;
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

      final bool newer =
          tag.isNotEmpty && compareSemVer(tag, currentVersion) > 0;
      return UpdateCheckResult(
        hasUpdate: newer && assetUrl != null && checksumsUrl != null,
        error: newer && (assetUrl == null || checksumsUrl == null)
            ? 'Bu cihazın güncelleme dosyaları henüz hazır değil.'
            : null,
        latestTag: tag,
        releaseNotes: notes,
        assetDownloadUrl: assetUrl,
        checksumsUrl: checksumsUrl,
      );
    } catch (e) {
      return UpdateCheckResult(hasUpdate: false, error: e.toString());
    }
  }

  bool _busy = false;

  Future<File> downloadAndInstall(
    UpdateCheckResult result, {
    void Function(double progress, String statusText)? onProgress,
  }) async {
    if (_busy) throw StateError('Bir güncelleme zaten çalışıyor.');
    _busy = true;
    try {
      final file = await downloadVerified(result, onProgress: onProgress);
      if (Platform.isWindows) {
        onProgress?.call(1, 'Kurulum için ExonCore kapanıyor…');
        await Process.start(
            file.path, ['/VERYSILENT', '/NORESTART', '/EXONUPDATE=1'],
            mode: ProcessStartMode.detached);
        exit(0);
      }
      if (Platform.isLinux) {
        final package = file.path.endsWith('.deb');
        final target = package ? file.path : file.parent.path;
        try {
          final result = await Process.run('xdg-open', [target])
              .timeout(const Duration(seconds: 15));
          if (result.exitCode != 0) throw const FileSystemException();
          onProgress?.call(
              1,
              package
                  ? 'Paket yöneticisinde güncellemeyi onaylayın.'
                  : 'Yeni arşivi ayrı bir klasöre çıkartın: ${file.path}');
        } catch (_) {
          onProgress?.call(
              1, 'Doğrulanan paketi dosya yöneticisinden açın: ${file.path}');
        }
      }
      if (Platform.isAndroid) {
        onProgress?.call(
            1, 'Gerekirse ExonCore için yükleme izni verip bu ekrana dönün.');
        await _androidInstallerChannel
            .invokeMethod<bool>('installApk', {'apkPath': file.path});
        onProgress?.call(
            1, 'Android yükleyicisi açıldı. Güncellemeyi onaylayın.');
      }
      return file;
    } finally {
      _busy = false;
    }
  }

  Future<File> downloadVerified(
    UpdateCheckResult result, {
    void Function(double progress, String statusText)? onProgress,
  }) async {
    if (result.assetDownloadUrl == null || result.checksumsUrl == null) {
      throw const FormatException(
          'Güncelleme paketi veya doğrulama listesi eksik.');
    }
    final name = targetConfig.releaseAssetName;
    final dir = Directory(p.join(_paths.tempDownloadsRoot.path, 'updates'));
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, name));
    final part = File('${file.path}.part');
    onProgress?.call(0, 'Güncelleme bilgisi doğrulanıyor…');
    final sums = await _http
        .get(Uri.parse(result.checksumsUrl!))
        .timeout(const Duration(seconds: 25));
    if (sums.statusCode != 200) {
      throw HttpException(
          'SHA-256 listesi alınamadı (HTTP ${sums.statusCode}).');
    }
    final expected = checksumFor(sums.body, name);
    Future<bool> valid(File f) async =>
        await f.exists() &&
        (await sha256.bind(f.openRead()).first).toString() == expected;
    if (await valid(file)) return file;
    try {
      final req = http.Request('GET', Uri.parse(result.assetDownloadUrl!));
      req.headers[HttpHeaders.userAgentHeader] = 'ExonCore-Updater';
      final resp = await _http.send(req).timeout(const Duration(seconds: 30));
      if (resp.statusCode != 200) {
        await resp.stream.listen((_) {}).cancel();
        throw HttpException('Paket indirilemedi (HTTP ${resp.statusCode}).');
      }
      final total = resp.contentLength ?? 0;
      var received = 0;
      final sink = part.openWrite();
      await resp.stream.timeout(const Duration(seconds: 45)).map((chunk) {
        received += chunk.length;
        final progress = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
        onProgress?.call(progress,
            'İndiriliyor: ${(received / 1048576).toStringAsFixed(1)} MB');
        return chunk;
      }).pipe(sink);
      onProgress?.call(1, 'Paket bütünlüğü doğrulanıyor…');
      if (received == 0 ||
          (total > 0 && total != received) ||
          !await valid(part)) {
        throw const FormatException(
            'Güncelleme dosyası eksik veya SHA-256 değeri yanlış. Tekrar deneyin.');
      }
      return await part.rename(file.path);
    } finally {
      if (await part.exists()) await part.delete();
    }
  }

  static String checksumFor(String body, String name) {
    for (final line in body.split('\n')) {
      final parts = line.trim().split(RegExp(r'\s+'));
      if (parts.length == 2 &&
          parts[1].replaceFirst(RegExp(r'^\*'), '') == name &&
          RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(parts.first)) {
        return parts.first.toLowerCase();
      }
    }
    throw FormatException('$name için SHA-256 doğrulama bilgisi bulunamadı.');
  }
}
