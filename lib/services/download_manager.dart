import 'dart:async';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../models/download_task.dart';
import '../models/game.dart';
import '../models/platform_core.dart';
import 'storage_paths.dart';

/// HTTP Range (Resume), MB/sn hiz, ETA, SHA-256 dogrulama ve ZIP cikarma
/// destekli indirme kuyrugu motoru.
class DownloadManager extends ChangeNotifier {
  DownloadManager({
    required StoragePaths paths,
    http.Client? httpClient,
    this.maxConcurrent = 1,
    this.onTaskCompleted,
  })  : _paths = paths,
        _http = httpClient ?? http.Client();

  final StoragePaths _paths;
  final http.Client _http;
  final int maxConcurrent;
  final void Function(
    DownloadTask task,
    String resolvedFilePath,
    ExonPlatform resolvedPlatform,
  )? onTaskCompleted;

  final List<DownloadTask> _queue = <DownloadTask>[];
  final Map<String, _ActiveTransfer> _active = <String, _ActiveTransfer>{};
  final Map<String, List<Completer<String?>>> _waiters =
      <String, List<Completer<String?>>>{};

  List<DownloadTask> get queue => List<DownloadTask>.unmodifiable(_queue);

  DownloadTask? taskById(String id) {
    for (final DownloadTask t in _queue) {
      if (t.id == id) return t;
    }
    return null;
  }

  Future<DownloadTask> enqueueGame(GameEntry game) async {
    if (!game.isDownloadable) {
      throw StateError('Bu oyun icin indirme baglantisi tanimli degil.');
    }
    final DownloadTask? existing = taskById(game.id);
    if (existing != null && existing.status != DownloadStatus.failed) {
      return existing;
    }
    _queue.removeWhere((DownloadTask t) => t.id == game.id);

    final Directory romDir = _paths.romsDirFor(game.platform);
    await romDir.create(recursive: true);
    final String safeName = game.fileName.isNotEmpty
        ? p.basename(game.fileName)
        : '${game.id}.rom';
    final String target = p.join(romDir.path, safeName);

    final DownloadTask task = DownloadTask(
      id: game.id,
      type: DownloadItemType.rom,
      title: game.title,
      platform: game.platform,
      url: game.downloadUrl!,
      targetPath: target,
      expectedSha256: game.expectedSha256,
      extractZip: safeName.toLowerCase().endsWith('.zip') &&
          game.platform != ExonPlatform.arcade,
      totalBytes: game.sizeBytes,
    );
    _queue.add(task);
    notifyListeners();
    _pump();
    return task;
  }

  Future<DownloadTask> enqueueCore({
    required ExonPlatform platform,
    required String downloadUrl,
    String? expectedSha256,
  }) async {
    final String id = 'core_${platform.name}';
    final DownloadTask? existing = taskById(id);
    if (existing != null && existing.status != DownloadStatus.failed) {
      return existing;
    }
    _queue.removeWhere((DownloadTask t) => t.id == id);

    final PlatformSpec spec = PlatformCatalog.byPlatform(platform);
    final File targetFile = _paths.coreLibraryFile(platform);
    await targetFile.parent.create(recursive: true);

    final DownloadTask task = DownloadTask(
      id: id,
      type: DownloadItemType.core,
      title: spec.coreDisplayName,
      platform: platform,
      url: downloadUrl,
      targetPath: targetFile.path,
      expectedSha256: expectedSha256,
      extractZip: downloadUrl.toLowerCase().endsWith('.zip'),
    );
    _queue.insert(0, task);
    notifyListeners();
    _pump();
    return task;
  }

  /// Belirli bir indirme gorevinin tamamlanmasini bekler ve son dosya yolunu dondurur.
  Future<String?> waitForCompletion(String id) {
    final DownloadTask? existing = taskById(id);
    if (existing != null && existing.status == DownloadStatus.completed) {
      return Future<String?>.value(existing.targetPath);
    }
    if (existing != null && existing.status == DownloadStatus.failed) {
      return Future<String?>.value(null);
    }
    final Completer<String?> c = Completer<String?>();
    _waiters.putIfAbsent(id, () => <Completer<String?>>[]).add(c);
    return c.future;
  }

  void _completeWaiters(String id, String? path) {
    final List<Completer<String?>>? list = _waiters.remove(id);
    if (list == null) return;
    for (final Completer<String?> c in list) {
      if (!c.isCompleted) c.complete(path);
    }
  }

  Future<void> pause(String id) async {
    final _ActiveTransfer? tr = _active.remove(id);
    if (tr != null) {
      tr.cancelled = true;
      await tr.subscription?.cancel();
      await tr.sink?.flush();
      await tr.sink?.close();
    }
    _updateTask(
      id,
      (DownloadTask t) => t.copyWith(
        status: DownloadStatus.paused,
        bytesPerSecond: 0,
      ),
    );
    _pump();
  }

  void resume(String id) {
    _updateTask(
      id,
      (DownloadTask t) => t.copyWith(
        status: DownloadStatus.queued,
        clearError: true,
      ),
    );
    _pump();
  }

  Future<void> cancel(String id) async {
    await pause(id);
    final File part = _partFile(id);
    if (await part.exists()) {
      await part.delete();
    }
    _queue.removeWhere((DownloadTask t) => t.id == id);
    _completeWaiters(id, null);
    notifyListeners();
    _pump();
  }

  void _pump() {
    while (_active.length < maxConcurrent) {
      DownloadTask? next;
      for (final DownloadTask t in _queue) {
        if (t.status == DownloadStatus.queued && !_active.containsKey(t.id)) {
          next = t;
          break;
        }
      }
      if (next == null) break;
      unawaited(_runTransfer(next));
    }
  }

  File _partFile(String id) =>
      File(p.join(_paths.tempDownloadsRoot.path, '$id.part'));

  Future<void> _runTransfer(DownloadTask initial) async {
    final _ActiveTransfer transfer = _ActiveTransfer();
    _active[initial.id] = transfer;

    try {
      await _paths.tempDownloadsRoot.create(recursive: true);
      final File part = _partFile(initial.id);
      int existingBytes = await part.exists() ? await part.length() : 0;

      final http.Request req = http.Request('GET', Uri.parse(initial.url));
      req.headers[HttpHeaders.userAgentHeader] =
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) ExonCore/0.1.2';
      if (existingBytes > 0) {
        req.headers[HttpHeaders.rangeHeader] = 'bytes=$existingBytes-';
      }

      _updateTask(
        initial.id,
        (DownloadTask t) => t.copyWith(
          status: DownloadStatus.downloading,
          receivedBytes: existingBytes,
          clearError: true,
        ),
      );

      final http.StreamedResponse resp =
          await _http.send(req).timeout(const Duration(seconds: 30));

      if (resp.statusCode != 200 && resp.statusCode != 206) {
        throw HttpException('Sunucu hatasi: HTTP ${resp.statusCode}');
      }

      final bool isResume = resp.statusCode == 206 && existingBytes > 0;
      if (!isResume) existingBytes = 0;

      final int contentLen = resp.contentLength ?? 0;
      final int totalBytes =
          contentLen > 0 ? existingBytes + contentLen : initial.totalBytes;

      final IOSink sink = part.openWrite(
        mode: isResume ? FileMode.append : FileMode.write,
      );
      transfer.sink = sink;

      int received = existingBytes;
      int windowBytes = 0;
      DateTime lastSample = DateTime.now();

      final Completer<void> done = Completer<void>();
      transfer.subscription = resp.stream.listen(
        (List<int> chunk) {
          if (transfer.cancelled) return;
          sink.add(chunk);
          received += chunk.length;
          windowBytes += chunk.length;

          final DateTime now = DateTime.now();
          final int elapsedMs = now.difference(lastSample).inMilliseconds;
          if (elapsedMs >= 250) {
            final double bps = windowBytes / (elapsedMs / 1000.0);
            windowBytes = 0;
            lastSample = now;
            _updateTask(
              initial.id,
              (DownloadTask t) => t.copyWith(
                totalBytes: totalBytes,
                receivedBytes: received,
                bytesPerSecond: bps,
              ),
            );
          }
        },
        onError: (Object err) {
          if (!done.isCompleted) done.completeError(err);
        },
        onDone: () {
          if (!done.isCompleted) done.complete();
        },
        cancelOnError: true,
      );

      await done.future;
      if (transfer.cancelled) return;

      await sink.flush();
      await sink.close();
      transfer.sink = null;

      _updateTask(
        initial.id,
        (DownloadTask t) => t.copyWith(
          status: DownloadStatus.verifying,
          receivedBytes: received,
          bytesPerSecond: 0,
        ),
      );

      if (initial.expectedSha256 != null && initial.expectedSha256!.isNotEmpty) {
        final Digest digest = await sha256.bind(part.openRead()).first;
        if (digest.toString().toLowerCase() !=
            initial.expectedSha256!.toLowerCase()) {
          await part.delete();
          throw const FormatException('Dosya dogrulamasi (SHA-256) basarisiz.');
        }
      }

      final File target = File(initial.targetPath);
      await target.parent.create(recursive: true);
      String resolvedPath = target.path;
      ExonPlatform resolvedPlatform = initial.platform;

      if (initial.type == DownloadItemType.core && initial.extractZip) {
        _updateTask(
          initial.id,
          (DownloadTask t) => t.copyWith(status: DownloadStatus.extracting),
        );
        resolvedPath = await _extractAndResolve(
          zipFile: part,
          destDir: target.parent,
          expectedTarget: target,
          type: initial.type,
        );
        await part.delete();
      } else if (initial.type == DownloadItemType.rom &&
          target.path.toLowerCase().endsWith('.zip')) {
        // ZIP icerigini denetle: icinde konsol ROM'u (.nes/.sfc/.gba/.md/.a26 vb.)
        // varsa gercek platform klasorune cikar; yoksa (gercek FBNeo/MAME romseti)
        // ZIP'i ACMA ve orijinal kisa romset adiyla /roms/arcade/ icine tasi!
        _updateTask(
          initial.id,
          (DownloadTask t) => t.copyWith(status: DownloadStatus.extracting),
        );
        final _ZipInspectionResult inspected =
            await _inspectAndPlaceRomZip(part, target, initial.platform);
        resolvedPath = inspected.resolvedPath;
        resolvedPlatform = inspected.resolvedPlatform;
      } else {
        if (await target.exists()) await target.delete();
        await part.rename(target.path);
      }

      _updateTask(
        initial.id,
        (DownloadTask t) => t.copyWith(
          status: DownloadStatus.completed,
          totalBytes: totalBytes > 0 ? totalBytes : received,
          receivedBytes: totalBytes > 0 ? totalBytes : received,
          bytesPerSecond: 0,
        ),
      );

      final DownloadTask? finished = taskById(initial.id);
      if (finished != null) {
        onTaskCompleted?.call(finished, resolvedPath, resolvedPlatform);
      }
      _completeWaiters(initial.id, resolvedPath);
    } on SocketException {
      _updateTask(
        initial.id,
        (DownloadTask t) => t.copyWith(
          status: DownloadStatus.waitingNetwork,
          bytesPerSecond: 0,
          errorMessage:
              'Ag baglantisi kesildi. Baglanti geldiginde kaldigi yerden devam edecek.',
        ),
      );
      _completeWaiters(initial.id, null);
    } catch (e) {
      if (!transfer.cancelled) {
        _updateTask(
          initial.id,
          (DownloadTask t) => t.copyWith(
            status: DownloadStatus.failed,
            bytesPerSecond: 0,
            errorMessage: e.toString(),
          ),
        );
        _completeWaiters(initial.id, null);
      }
    } finally {
      _active.remove(initial.id);
      _pump();
    }
  }

  Future<String> _extractAndResolve({
    required File zipFile,
    required Directory destDir,
    required File expectedTarget,
    required DownloadItemType type,
  }) async {
    final InputFileStream inputStream = InputFileStream(zipFile.path);
    final Archive archive = ZipDecoder().decodeBuffer(inputStream);
    String? firstExtracted;

    for (final ArchiveFile file in archive) {
      if (!file.isFile) continue;
      final String baseName = p.basename(file.name);
      if (baseName.isEmpty) continue;

      final String outPath = (type == DownloadItemType.core &&
              (baseName.endsWith('.dll') || baseName.endsWith('.so')))
          ? expectedTarget.path
          : p.join(destDir.path, baseName);

      final File outFile = File(outPath);
      await outFile.parent.create(recursive: true);
      final OutputFileStream outStream = OutputFileStream(outPath);
      file.writeContent(outStream);
      await outStream.close();
      firstExtracted ??= outPath;
    }
    await inputStream.close();
    return firstExtracted ?? expectedTarget.path;
  }

  Future<_ZipInspectionResult> _inspectAndPlaceRomZip(
    File partFile,
    File initialTarget,
    ExonPlatform initialPlatform,
  ) async {
    try {
      final InputFileStream inputStream = InputFileStream(partFile.path);
      final Archive archive = ZipDecoder().decodeBuffer(inputStream);

      ArchiveFile? consoleRomEntry;
      ExonPlatform? detectedConsolePlatform;
      for (final ArchiveFile entry in archive) {
        if (!entry.isFile) continue;
        final String name = p.basename(entry.name);
        final PlatformSpec? spec = PlatformCatalog.detectFromFilename(name);
        if (spec != null && spec.platform != ExonPlatform.arcade) {
          consoleRomEntry = entry;
          detectedConsolePlatform = spec.platform;
          break;
        }
      }

      if (consoleRomEntry != null && detectedConsolePlatform != null) {
        final Directory realDir = _paths.romsDirFor(detectedConsolePlatform);
        await realDir.create(recursive: true);
        final String outPath =
            p.join(realDir.path, p.basename(consoleRomEntry.name));
        final OutputFileStream outStream = OutputFileStream(outPath);
        consoleRomEntry.writeContent(outStream);
        await outStream.close();
        await inputStream.close();
        await partFile.delete();
        return _ZipInspectionResult(
          resolvedPath: outPath,
          resolvedPlatform: detectedConsolePlatform,
        );
      }
      await inputStream.close();
    } catch (_) {
      // ZIP okunamazsa orijinal dosyayi oldugu gibi tasi
    }

    // Gercek Arcade/FBNeo romseti: ZIP acilmadan, orijinal dosya adiyla saklanir.
    final Directory arcadeDir = _paths.romsDirFor(initialPlatform);
    await arcadeDir.create(recursive: true);
    final File dest = File(p.join(arcadeDir.path, p.basename(initialTarget.path)));
    if (await dest.exists()) await dest.delete();
    await partFile.rename(dest.path);
    return _ZipInspectionResult(
      resolvedPath: dest.path,
      resolvedPlatform: initialPlatform,
    );
  }

  void _updateTask(String id, DownloadTask Function(DownloadTask) transform) {
    final int idx = _queue.indexWhere((DownloadTask t) => t.id == id);
    if (idx < 0) return;
    _queue[idx] = transform(_queue[idx]);
    notifyListeners();
  }
}

class _ActiveTransfer {
  bool cancelled = false;
  StreamSubscription<List<int>>? subscription;
  IOSink? sink;
}

class _ZipInspectionResult {
  const _ZipInspectionResult({
    required this.resolvedPath,
    required this.resolvedPlatform,
  });
  final String resolvedPath;
  final ExonPlatform resolvedPlatform;
}
