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
  final void Function(DownloadTask task)? onTaskCompleted;

  final List<DownloadTask> _queue = <DownloadTask>[];
  final Map<String, _ActiveTransfer> _active = <String, _ActiveTransfer>{};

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
    if (existing != null) return existing;

    final Directory romDir = _paths.romsDirFor(game.platform);
    await romDir.create(recursive: true);
    final String target = p.join(romDir.path, game.fileName);

    final DownloadTask task = DownloadTask(
      id: game.id,
      type: DownloadItemType.rom,
      title: game.title,
      platform: game.platform,
      url: game.downloadUrl!,
      targetPath: target,
      expectedSha256: game.expectedSha256,
      extractZip: game.fileName.toLowerCase().endsWith('.zip') &&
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
    if (existing != null) return existing;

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

  Future<void> pause(String id) async {
    final _ActiveTransfer? tr = _active.remove(id);
    if (tr != null) {
      tr.cancelled = true;
      await tr.subscription?.cancel();
      await tr.sink?.flush();
      await tr.sink?.close();
    }
    _updateTask(id, (DownloadTask t) => t.copyWith(
      status: DownloadStatus.paused,
      bytesPerSecond: 0,
    ));
    _pump();
  }

  void resume(String id) {
    _updateTask(id, (DownloadTask t) => t.copyWith(
      status: DownloadStatus.queued,
      clearError: true,
    ));
    _pump();
  }

  Future<void> cancel(String id) async {
    await pause(id);
    final File part = _partFile(id);
    if (await part.exists()) {
      await part.delete();
    }
    _queue.removeWhere((DownloadTask t) => t.id == id);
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

  File _partFile(String id) => File(p.join(_paths.tempDownloadsRoot.path, '$id.part'));

  Future<void> _runTransfer(DownloadTask initial) async {
    final _ActiveTransfer transfer = _ActiveTransfer();
    _active[initial.id] = transfer;

    try {
      await _paths.tempDownloadsRoot.create(recursive: true);
      final File part = _partFile(initial.id);
      int existingBytes = await part.exists() ? await part.length() : 0;

      final http.Request req = http.Request('GET', Uri.parse(initial.url));
      if (existingBytes > 0) {
        req.headers[HttpHeaders.rangeHeader] = 'bytes=$existingBytes-';
      }

      _updateTask(initial.id, (DownloadTask t) => t.copyWith(
        status: DownloadStatus.downloading,
        receivedBytes: existingBytes,
        clearError: true,
      ));

      final http.StreamedResponse resp =
          await _http.send(req).timeout(const Duration(seconds: 25));

      if (resp.statusCode != 200 && resp.statusCode != 206) {
        throw HttpException('Sunucu hatasi: HTTP ${resp.statusCode}');
      }

      // Sunucu Range desteklemiyorsa (200 donduyse) sifirdan yaz
      final bool isResume = resp.statusCode == 206 && existingBytes > 0;
      if (!isResume) existingBytes = 0;

      final int contentLen = resp.contentLength ?? 0;
      final int totalBytes = contentLen > 0 ? existingBytes + contentLen : initial.totalBytes;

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
            _updateTask(initial.id, (DownloadTask t) => t.copyWith(
              totalBytes: totalBytes,
              receivedBytes: received,
              bytesPerSecond: bps,
            ));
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

      // Boyut ve opsiyonel SHA-256 dogrulamasi
      _updateTask(initial.id, (DownloadTask t) => t.copyWith(
        status: DownloadStatus.verifying,
        receivedBytes: received,
        bytesPerSecond: 0,
      ));

      if (initial.expectedSha256 != null && initial.expectedSha256!.isNotEmpty) {
        final Digest digest = await sha256.bind(part.openRead()).first;
        if (digest.toString().toLowerCase() !=
            initial.expectedSha256!.toLowerCase()) {
          await part.delete();
          throw const FormatException('Dosya dogrulamasi (SHA-256) basarisiz oldu.');
        }
      }

      // Hedef dizine yerlestirme / ZIP cikarma
      final File target = File(initial.targetPath);
      await target.parent.create(recursive: true);

      if (initial.extractZip) {
        _updateTask(initial.id, (DownloadTask t) => t.copyWith(
          status: DownloadStatus.extracting,
        ));
        await extractFileToDisk(part.path, target.parent.path);
        await part.delete();
      } else {
        if (await target.exists()) await target.delete();
        await part.rename(target.path);
      }

      _updateTask(initial.id, (DownloadTask t) => t.copyWith(
        status: DownloadStatus.completed,
        totalBytes: totalBytes > 0 ? totalBytes : received,
        receivedBytes: totalBytes > 0 ? totalBytes : received,
        bytesPerSecond: 0,
      ));

      final DownloadTask? finished = taskById(initial.id);
      if (finished != null) {
        onTaskCompleted?.call(finished);
      }
    } on SocketException {
      // Baglanti koptu: .part dosyasi korunur, ag gelince HTTP Range ile devam eder
      _updateTask(initial.id, (DownloadTask t) => t.copyWith(
        status: DownloadStatus.waitingNetwork,
        bytesPerSecond: 0,
        errorMessage: 'Ag baglantisi kesildi. Baglanti geldiginde kaldigi yerden devam edecek.',
      ));
    } catch (e) {
      if (!transfer.cancelled) {
        _updateTask(initial.id, (DownloadTask t) => t.copyWith(
          status: DownloadStatus.failed,
          bytesPerSecond: 0,
          errorMessage: e.toString(),
        ));
      }
    } finally {
      _active.remove(initial.id);
      _pump();
    }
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
