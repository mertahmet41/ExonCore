import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:file_selector/file_selector.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../models/download_task.dart';
import '../models/game.dart';
import '../models/platform_core.dart';
import 'storage_paths.dart';
import 'roms_games.dart';
import 'store_catalog_service.dart' show StoreCatalogService;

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

  final _webJobs = <String, ({WebGame game, StoreCatalogService catalog})>{};
  static String webId(WebGame game) =>
      'rg_${sha256.convert(utf8.encode(game.page.path)).toString().substring(0, 24)}';

  Directory _archiveDir(WebGame game) => Directory(
      p.join(_paths.rootDir.path, 'downloads', game.system.slug, webId(game)));

  File? savedArchive(WebGame game) {
    if (!RegExp(r'^[a-z0-9-]+$').hasMatch(game.system.slug)) {
      return null;
    }
    final dir = _archiveDir(game);
    if (!dir.existsSync()) return null;
    return dir
        .listSync(followLinks: false)
        .whereType<File>()
        .where((f) => RomsGames.archiveFormats
            .contains(p.extension(f.path).toLowerCase().replaceFirst('.', '')))
        .firstOrNull;
  }

  Directory get _downloads =>
      Directory(p.join(_paths.rootDir.path, 'downloads'));
  Future<List<File>> archives() async {
    if (!await _downloads.exists()) return [];
    final files = <File>[];
    await for (final entity
        in _downloads.list(recursive: true, followLinks: false)) {
      if (entity is File && _isArchive(entity)) files.add(entity);
    }
    files.sort((a, b) => p.basename(a.path).compareTo(p.basename(b.path)));
    return files;
  }

  bool _isArchive(File file) {
    final parts = p.split(p.relative(file.path, from: _downloads.path));
    return parts.length == 3 &&
        RegExp(r'^[a-z0-9-]+$').hasMatch(parts.first) &&
        RegExp(r'^rg_[0-9a-f]{24}$').hasMatch(parts[1]) &&
        RomsGames.archiveFormats.contains(
            p.extension(file.path).toLowerCase().replaceFirst('.', ''));
  }

  bool canInstallArchive(WebGame game, File file) {
    final platform = game.system.platform;
    return platform != null &&
        StoreCatalogService.accepts(p.basename(file.path), platform);
  }

  Future<void> installArchive(WebGame game, StoreCatalogService catalog) async {
    final file = savedArchive(game);
    if (file == null || !canInstallArchive(game, file)) {
      throw const FormatException('Arşiv için uygun çekirdek bulunamadı.');
    }
    final path = await importPicked(XFile(file.path), game.system.platform!);
    await catalog.registerPicked(path, game);
  }

  Future<void> removeArchive(File file) async {
    if (!_isArchive(file) ||
        !p.isWithin(await _downloads.resolveSymbolicLinks(),
            await file.resolveSymbolicLinks())) {
      throw const FormatException('Geçersiz arşiv yolu.');
    }
    await file.delete();
    await cancel(p.basename(file.parent.path));
  }

  Future<void> _saveArchive(File part, File target) async {
    final head = await part.openRead(0, 8).expand((b) => b).toList();
    if (head.length < 8 ||
        head[0] == 77 && head[1] == 90 ||
        listEquals(head.take(4).toList(), [127, 69, 76, 70])) {
      throw const FormatException('Geçersiz oyun arşivi.');
    }
    final ext = p.extension(target.path).toLowerCase();
    if (ext == '.7z' &&
            !listEquals(head.take(6).toList(), [55, 122, 188, 175, 39, 28]) ||
        ext == '.rar' &&
            !listEquals(head.take(4).toList(), [82, 97, 114, 33])) {
      throw const FormatException('Arşiv biçimi doğrulanamadı.');
    }
    if (ext == '.zip') {
      final input = InputFileStream(part.path);
      try {
        final files = ZipDecoder()
            .decodeBuffer(input)
            .files
            .where((f) => f.isFile && f.size > 0);
        if (files.isEmpty ||
            files.any((f) => const {
                  '.exe',
                  '.dll',
                  '.msi',
                  '.apk',
                  '.bat',
                  '.cmd',
                  '.scr',
                  '.lnk',
                  '.ps1',
                  '.vbs',
                  '.html',
                  '.htm'
                }.contains(p.extension(f.name).toLowerCase()))) {
          throw const FormatException('Arşiv uygun bir oyun paketi değil.');
        }
      } finally {
        await input.close();
      }
    }
    if (await target.exists()) {
      throw const FormatException('Dosya zaten arşivde.');
    }
    await part.rename(target.path);
  }

  // FBNeo identifies a specific edition by its short ZIP name.
  static String? arcadeSetFor(WebGame game) => const {
        '/capcom-play-system-rom-captain-commando-world-911014/':
            'captcommr1.zip',
        '/capcom-play-system-rom-captain-commando-world-911202/':
            'captcomm.zip',
        '/capcom-play-system-rom-captain-commando-us-910928/': 'captcommu.zip',
        '/capcom-play-system-rom-the-punisher-world-930422/': 'punisher.zip',
        '/mame-037b11-rom-the-punisher/': 'punisher.zip',
      }[game.page.path];

  Future<DownloadTask> enqueueWeb(
      WebGame game, Uri url, StoreCatalogService catalog) async {
    final system = game.system.platform;
    if (!RomsGames.delivery(url) ||
        !RegExp(r'^[a-z0-9-]+$').hasMatch(game.system.slug) ||
        game.page.host != RomsGames.host) {
      throw const FormatException(
          'Uygun bir oyun dosyası bağlantısı alınamadı.');
    }
    final id = webId(game);
    final old = taskById(id);
    if (old != null &&
        old.status != DownloadStatus.completed &&
        old.status != DownloadStatus.failed) {
      return old;
    }
    final attachment = url.queryParameters['attach']?.trim();
    final supplied = attachment == null || attachment.isEmpty
        ? (url.pathSegments.lastOrNull ?? '')
        : attachment;
    if (supplied.contains('/') ||
        supplied.contains('\\') ||
        supplied.contains(RegExp(r'[\x00-\x1f]'))) {
      throw const FormatException('Geçersiz dosya adı.');
    }
    final safeName = supplied.replaceAll(RegExp(r'[:*?"<>|]'), '_');
    // When the site omits the filename it uses file.bin. CPS archives must
    // still pass ZIP inspection before they can be registered.
    final name =
        system == ExonPlatform.arcade && safeName.toLowerCase() == 'file.bin'
            ? 'file.zip'
            : safeName;
    final platform = system != null && StoreCatalogService.accepts(name, system)
        ? system
        : null;
    if (!StoreCatalogService.validName(name) ||
        (platform == null &&
            !RomsGames.archiveFormats.contains(
                p.extension(name).toLowerCase().replaceFirst('.', '')))) {
      throw FormatException(
          'Bu sistemde desteklenmeyen dosya biçimi: ${p.extension(name)}');
    }
    _queue.removeWhere((t) => t.id == id);
    _webJobs[id] = (game: game, catalog: catalog);
    final romset =
        platform == ExonPlatform.arcade && name.toLowerCase().endsWith('.zip')
            ? arcadeSetFor(game)
            : null;
    final task = DownloadTask(
        id: id,
        type:
            platform == null ? DownloadItemType.archive : DownloadItemType.rom,
        title: game.title,
        platform: platform,
        url: url.toString(),
        targetPath: platform == null
            ? p.join(_archiveDir(game).path, name)
            : p.join(_paths.romsDirFor(platform).path, romset ?? name));
    _queue.add(task);
    notifyListeners();
    _pump();
    return task;
  }

  static String arcadeFileName(String name) =>
      const {
        'the punisher (world 930422).zip': 'punisher.zip',
        'captain commando (world 911014).zip': 'captcommr1.zip',
        'captain commando (world 911202).zip': 'captcomm.zip',
        'cadillacs and dinosaurs (world 930201).zip': 'dino.zip',
        'knights of the round (world 911127).zip': 'knights.zip',
        'warriors of fate (world 921002).zip': 'wof.zip',
        'the king of dragons (us 910910).zip': 'kodu.zip',
        'dynasty wars (us set 1).zip': 'dynwar.zip',
      }[name.toLowerCase()] ??
      name;

  Future<DownloadTask> enqueueGame(GameEntry game) async {
    if (!game.isDownloadable) {
      throw StateError('Bu oyun icin indirme baglantisi tanimli degil.');
    }
    if (!StoreCatalogService.validName(game.id) ||
        !StoreCatalogService.accepts(game.fileName, game.platform)) {
      throw const FormatException('Geçersiz oyun dosyası.');
    }
    final DownloadTask? existing = taskById(game.id);
    if (existing?.status == DownloadStatus.waitingNetwork ||
        existing?.status == DownloadStatus.paused) {
      resume(game.id);
      return taskById(game.id)!;
    }
    if (existing != null &&
        existing.status != DownloadStatus.failed &&
        (existing.status != DownloadStatus.completed ||
            File(existing.targetPath).existsSync())) {
      return existing;
    }
    _queue.removeWhere((DownloadTask t) => t.id == game.id);

    final Directory romDir = _paths.romsDirFor(game.platform);

    final String safeName =
        game.fileName.isNotEmpty ? p.basename(game.fileName) : '${game.id}.rom';
    final arcadeName = game.platform == ExonPlatform.arcade
        ? arcadeFileName(safeName)
        : safeName;
    final String target = p.join(romDir.path, arcadeName);

    final DownloadTask task = DownloadTask(
      id: game.id,
      type: DownloadItemType.rom,
      title: game.title,
      platform: game.platform,
      url: game.downloadUrl!,
      mirrors: game.mirrorUrls
          .where((value) {
            return value != game.downloadUrl &&
                StoreCatalogService.isDirectSource(game, value);
          })
          .toSet()
          .take(8)
          .toList(),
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
    if (existing?.status == DownloadStatus.paused ||
        existing?.status == DownloadStatus.waitingNetwork) {
      resume(id);
      return taskById(id)!;
    }
    if (existing != null &&
        existing.status != DownloadStatus.failed &&
        (existing.status != DownloadStatus.completed ||
            File(existing.targetPath).existsSync())) {
      return existing;
    }
    _queue.removeWhere((DownloadTask t) => t.id == id);

    final PlatformSpec spec = PlatformCatalog.byPlatform(platform);
    final File targetFile = _paths.coreLibraryFile(platform);
    // Several systems share MAME or Dolphin. Never write the same core twice.
    final running = _queue
        .where((t) =>
            t.type == DownloadItemType.core &&
            t.targetPath == targetFile.path &&
            t.status != DownloadStatus.completed &&
            t.status != DownloadStatus.failed)
        .firstOrNull;
    if (running != null) {
      if (running.status == DownloadStatus.paused ||
          running.status == DownloadStatus.waitingNetwork) {
        resume(running.id);
      }
      return running;
    }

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
    if (existing == null ||
        existing.status == DownloadStatus.failed ||
        existing.status == DownloadStatus.waitingNetwork) {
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
    final status = taskById(id)?.status;
    if (status != DownloadStatus.downloading &&
        status != DownloadStatus.queued) {
      return;
    }
    final tr = _active[id];
    if (tr != null) {
      tr.cancelled = true;
      await tr.subscription?.cancel();
      if (!tr.done.isCompleted) tr.done.complete();
      await tr.closed.future;
    }
    _updateTask(
      id,
      (DownloadTask t) => t.copyWith(
        status: DownloadStatus.paused,
        bytesPerSecond: 0,
      ),
    );
    _completeWaiters(id, null);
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
    final status = taskById(id)?.status;
    if (status == DownloadStatus.verifying ||
        status == DownloadStatus.extracting) {
      return;
    }
    await pause(id);
    final File part = _partFile(id);
    if (await part.exists()) {
      await part.delete();
    }
    final source = File('${part.path}.source');
    if (await source.exists()) await source.delete();
    _webJobs.remove(id);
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

  Future<bool> _isWebPage(File file) async {
    final input = await file.open();
    try {
      final head =
          String.fromCharCodes(await input.read(512)).trimLeft().toLowerCase();
      return head.startsWith('<!doctype html') ||
          head.startsWith('<html') ||
          head.startsWith('<?xml') ||
          head.contains('<title>just a moment') ||
          head.startsWith('{"error"');
    } finally {
      await input.close();
    }
  }

  Future<http.StreamedResponse> _openDownload(
      DownloadTask task, int offset, _ActiveTransfer transfer) async {
    final url = Uri.parse(task.url);
    for (int attempt = 0;; attempt++) {
      if (attempt > 0) {
        await Future<void>.delayed(Duration(milliseconds: 400 * attempt));
      }
      if (transfer.cancelled) {
        throw const HttpException('İndirme iptal edildi.');
      }
      final request = http.Request('GET', url);
      request.headers[HttpHeaders.acceptEncodingHeader] = 'identity';
      request.headers[HttpHeaders.userAgentHeader] =
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) ExonCore/0.2.19';
      if (_webJobs.containsKey(task.id) && RomsGames.delivery(url)) {
        request.headers[HttpHeaders.refererHeader] =
            _webJobs[task.id]!.game.page.toString();
      }
      if (offset > 0) {
        request.headers[HttpHeaders.rangeHeader] = 'bytes=$offset-';
      }
      try {
        final response =
            await _http.send(request).timeout(const Duration(seconds: 30));
        if (attempt >= 2 ||
            !const {408, 500, 502, 503, 504}.contains(response.statusCode)) {
          return response;
        }
        await response.stream.listen((_) {}).cancel();
      } on http.ClientException {
        if (attempt >= 2) rethrow;
      } on TimeoutException {
        if (attempt >= 2) rethrow;
      } on SocketException {
        if (attempt >= 2) rethrow;
      }
    }
  }

  Future<void> _runTransfer(DownloadTask initial) async {
    final _ActiveTransfer transfer = _ActiveTransfer();
    _active[initial.id] = transfer;

    try {
      await _paths.tempDownloadsRoot.create(recursive: true);
      final File part = _partFile(initial.id);
      int existingBytes = await part.exists() ? await part.length() : 0;

      final sourceFile = File('${part.path}.source');
      final fingerprint = sha256.convert(utf8.encode(initial.url)).toString();
      if (existingBytes > 0 &&
          (await _isWebPage(part) ||
              (await sourceFile.exists() &&
                  await sourceFile.readAsString() != fingerprint))) {
        await part.delete();
        existingBytes = 0;
      }
      await sourceFile.writeAsString(fingerprint);
      if (transfer.cancelled) return;
      _updateTask(
        initial.id,
        (DownloadTask t) => t.copyWith(
          status: DownloadStatus.downloading,
          receivedBytes: existingBytes,
          clearError: true,
        ),
      );

      final resp = await _openDownload(initial, existingBytes, transfer);

      if (transfer.cancelled) {
        await resp.stream.listen((_) {}).cancel();
        return;
      }
      if (resp.statusCode == HttpStatus.requestedRangeNotSatisfiable &&
          existingBytes > 0) {
        await resp.stream.listen((_) {}).cancel();
        await part.delete();
        _updateTask(initial.id,
            (t) => t.copyWith(status: DownloadStatus.queued, receivedBytes: 0));
        return;
      }
      if (resp.statusCode != 200 && resp.statusCode != 206) {
        await resp.stream.listen((_) {}).cancel();
        if ([401, 403, 429].contains(resp.statusCode)) {
          throw HttpException(
              'Kaynak erişimi reddetti (HTTP ${resp.statusCode}). Başka bir doğrudan bağlantı ekleyin.');
        }
        throw HttpException('Sunucu hatası: HTTP ${resp.statusCode}');
      }

      if (resp.headers['content-type']?.toLowerCase().startsWith('text/html') ??
          false) {
        await resp.stream.listen((_) {}).cancel();
        throw const FormatException(
            'Kaynak oyun yerine web sayfası döndürdü. Kaynaklar bölümüne doğrudan dosya bağlantısını ekleyin.');
      }
      final bool isResume = resp.statusCode == 206 && existingBytes > 0;
      if (resp.statusCode == 206) {
        final range = RegExp(r'^bytes (\d+)-(\d+)/(\d+)$')
            .firstMatch(resp.headers['content-range'] ?? '');
        if (range == null ||
            int.parse(range[1]!) != existingBytes ||
            int.parse(range[2]!) + 1 != int.parse(range[3]!)) {
          await resp.stream.listen((_) {}).cancel();
          if (await part.exists()) await part.delete();
          if (existingBytes > 0) {
            _updateTask(
                initial.id,
                (t) => t.copyWith(
                    status: DownloadStatus.queued, receivedBytes: 0));
            return;
          }
          throw const FormatException(
              'Sunucu eksik veya hatalı bir dosya aralığı döndürdü.');
        }
      }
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

      final done = transfer.done;
      transfer.subscription =
          resp.stream.timeout(const Duration(seconds: 45)).listen(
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

      if (received == 0 ||
          (resp.contentLength != null &&
              received - existingBytes != resp.contentLength)) {
        throw const HttpException('İndirme eksik kaldı.');
      }
      await sink.flush();
      await sink.close();
      transfer.sink = null;
      if (transfer.cancelled) return;

      _updateTask(
        initial.id,
        (DownloadTask t) => t.copyWith(
          status: DownloadStatus.verifying,
          receivedBytes: received,
          bytesPerSecond: 0,
        ),
      );

      if (await _isWebPage(part)) {
        await part.delete();
        throw const FormatException(
            'Oyun yerine doğrulama sayfası geldi. Farklı bir doğrudan dosya bağlantısı kullanın.');
      }
      if (initial.type == DownloadItemType.rom &&
          initial.targetPath.toLowerCase().endsWith('.nes')) {
        final head =
            await part.openRead(0, 4).expand((chunk) => chunk).toList();
        if (!listEquals(head, [78, 69, 83, 26]) &&
            !listEquals(head, [85, 78, 73, 70])) {
          await part.delete();
          throw const FormatException('Geçerli bir NES dosyası değil.');
        }
      }
      if (initial.expectedSha256 != null &&
          initial.expectedSha256!.isNotEmpty) {
        final Digest digest = await sha256.bind(part.openRead()).first;
        if (digest.toString().toLowerCase() !=
            initial.expectedSha256!.toLowerCase()) {
          await part.delete();
          throw const FormatException('Dosya dogrulamasi (SHA-256) basarisiz.');
        }
      }

      // Some site downloads are ZIPs labelled file.bin, even for non-arcade systems.
      final web = _webJobs[initial.id];
      if (web != null &&
          web.game.system.platform != null &&
          p.basename(initial.targetPath).toLowerCase() == 'file.bin' &&
          listEquals(await part.openRead(0, 4).expand((b) => b).toList(),
              [80, 75, 3, 4])) {
        final system = web.game.system.platform!;
        initial = initial.copyWith(
            type: DownloadItemType.rom,
            platform: system,
            targetPath:
                p.join(_paths.romsDirFor(system).path, '${initial.id}.zip'));
      }
      final File target = File(initial.targetPath);
      await target.parent.create(recursive: true);
      String resolvedPath = target.path;
      ExonPlatform? resolvedPlatform = initial.platform;

      if (initial.type == DownloadItemType.archive) {
        await _saveArchive(part, target);
        _webJobs.remove(initial.id);
      } else if (web != null) {
        _updateTask(
            initial.id, (t) => t.copyWith(status: DownloadStatus.extracting));
        resolvedPath = await importPicked(XFile(part.path), initial.platform!,
            providedName: p.basename(initial.targetPath));
        await web.catalog.registerPicked(resolvedPath, web.game);
        if (await part.exists()) await part.delete();
        _webJobs.remove(initial.id);
      } else if (initial.type == DownloadItemType.core && initial.extractZip) {
        _updateTask(
          initial.id,
          (DownloadTask t) => t.copyWith(status: DownloadStatus.extracting),
        );
        resolvedPath = await _extractAndResolve(
          zipFile: part,
          expectedTarget: target,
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
            await _inspectAndPlaceRomZip(part, target, initial.platform!);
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
          type: initial.type,
          platform: resolvedPlatform,
          targetPath: resolvedPath,
          totalBytes: totalBytes > 0 ? totalBytes : received,
          receivedBytes: totalBytes > 0 ? totalBytes : received,
          bytesPerSecond: 0,
        ),
      );

      try {
        if (await sourceFile.exists()) await sourceFile.delete();
      } on FileSystemException catch (error) {
        debugPrint('İndirme bilgisi temizlenemedi: $error');
      }
      final DownloadTask? finished = taskById(initial.id);
      if (finished != null && resolvedPlatform != null) {
        onTaskCompleted?.call(finished, resolvedPath, resolvedPlatform);
      }
      _completeWaiters(initial.id, resolvedPath);
    } on SocketException {
      if (transfer.cancelled) return;
      _updateTask(
        initial.id,
        (DownloadTask t) => t.copyWith(
          status: DownloadStatus.waitingNetwork,
          bytesPerSecond: 0,
          errorMessage:
              'Ağ bağlantısı kesildi. Bağlantı geri geldiğinde Devam Et düğmesine basın.',
        ),
      );
      _completeWaiters(initial.id, null);
    } catch (e) {
      final task = taskById(initial.id);
      if (task?.status == DownloadStatus.extracting || e is FormatException) {
        final part = _partFile(initial.id);
        if (await part.exists()) await part.delete();
      }
      if (!transfer.cancelled) {
        if (initial.mirrors.isNotEmpty &&
            (task?.status == DownloadStatus.downloading ||
                task?.status == DownloadStatus.verifying) &&
            (e is HttpException ||
                e is FormatException ||
                e is http.ClientException ||
                e is TimeoutException)) {
          // URL fingerprints prevent a partial response from crossing mirrors.
          _updateTask(
              initial.id,
              (t) => t.copyWith(
                  url: initial.mirrors.first,
                  mirrors: initial.mirrors.skip(1).toList(),
                  status: DownloadStatus.queued,
                  receivedBytes: 0,
                  totalBytes: 0,
                  bytesPerSecond: 0,
                  clearError: true));
          return;
        }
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
      try {
        await transfer.subscription?.cancel();
        await transfer.sink?.close();
      } finally {
        _active.remove(initial.id);
        transfer.closed.complete();
      }
      if (!transfer.cancelled) _pump();
    }
  }

  Future<String> _extractAndResolve({
    required File zipFile,
    required File expectedTarget,
  }) async {
    final input = InputFileStream(zipFile.path);
    try {
      final archive = ZipDecoder().decodeBuffer(input);
      final extension = p.extension(expectedTarget.path).toLowerCase();
      final libraries = archive.files.where((f) =>
          f.isFile &&
          p.extension(f.name).toLowerCase() == extension &&
          p
                  .basenameWithoutExtension(f.name)
                  .replaceFirst(RegExp(r'_android$'), '') ==
              p.basenameWithoutExtension(expectedTarget.path));
      if (libraries.length != 1 || libraries.single.size == 0) {
        throw const FormatException(
            'Çekirdek arşivinde uygun kitaplık bulunamadı.');
      }
      final staging = File('${expectedTarget.path}.installing');
      try {
        final output = OutputFileStream(staging.path);
        try {
          libraries.single.writeContent(output);
        } finally {
          await output.close();
        }
        await staging.rename(expectedTarget.path);
      } finally {
        if (await staging.exists()) await staging.delete();
      }
      return expectedTarget.path;
    } finally {
      await input.close();
    }
  }

  /// Inspect the selected file in isolation. Never overwrite an installed game.
  Future<String> importPicked(XFile picked, ExonPlatform platform,
      {String? providedName}) async {
    final name = providedName ?? picked.name;
    if (!StoreCatalogService.accepts(name, platform) ||
        const {'.cue', '.gdi'}.contains(p.extension(name).toLowerCase())) {
      throw const FormatException(
          'Bu sistem için uygun bir oyun dosyası seçin. CUE ve BIN dosyalarını birlikte ZIP olarak ekleyin.');
    }
    final dir = await _paths.tempDownloadsRoot.createTemp('import_');
    try {
      final scratch = await StoragePaths.initialize(customRoot: dir);
      final staged = File(p.join(dir.path, 'picked.part'));
      if (providedName != null) {
        await File(picked.path).rename(staged.path);
      } else {
        await picked.openRead().cast<List<int>>().pipe(staged.openWrite());
      }
      if (await staged.length() == 0 || await _isWebPage(staged)) {
        throw const FormatException('Geçerli bir oyun dosyası seçin.');
      }
      if (providedName != null) {
        final signature =
            await staged.openRead(0, 4).expand((bytes) => bytes).toList();
        if (signature.length < 4 ||
            listEquals(signature, [77, 90, 144, 0]) ||
            listEquals(signature, [127, 69, 76, 70]) ||
            listEquals(signature, [82, 97, 114, 33])) {
          throw const FormatException(
              'Geçersiz veya desteklenmeyen oyun dosyası.');
        }
      }
      final destDir = _paths.romsDirFor(platform);
      await destDir.create(recursive: true);
      String installed = name;
      final files = <File>[];
      if (name.toLowerCase().endsWith('.zip')) {
        final temp = DownloadManager(paths: scratch);
        late final _ZipInspectionResult result;
        try {
          result = await temp._inspectAndPlaceRomZip(staged,
              File(p.join(scratch.romsDirFor(platform).path, name)), platform);
        } finally {
          temp._http.close();
          temp.dispose();
        }
        if (result.resolvedPlatform != platform) {
          throw const FormatException(
              'ZIP içindeki oyun bu platformla eşleşmiyor.');
        }
        installed = p.basename(result.resolvedPath);
        await for (final f in scratch.romsDirFor(platform).list()) {
          if (f is File) files.add(f);
        }
      } else {
        files.add(await staged
            .rename(p.join(scratch.romsDirFor(platform).path, name)));
      }
      for (final f in files) {
        final base = p.basename(f.path);
        final existing = File(p.join(destDir.path, base));
        if (await existing.exists() &&
            !(providedName != null &&
                files.length == 1 &&
                base.toLowerCase().endsWith('.zip') &&
                await _isWebPage(existing))) {
          throw FormatException('Dosya zaten mevcut: $base');
        }
        if (base.toLowerCase().endsWith('.nes')) {
          final head = await f.openRead(0, 4).expand((bytes) => bytes).toList();
          if (!listEquals(head, [78, 69, 83, 26]) &&
              !listEquals(head, [85, 78, 73, 70])) {
            throw const FormatException('NES dosyası tanınmadı.');
          }
        }
      }
      for (final f in files) {
        final dest = File(p.join(destDir.path, p.basename(f.path)));
        File? backup;
        if (await dest.exists()) {
          if (providedName == null ||
              files.length != 1 ||
              !dest.path.toLowerCase().endsWith('.zip') ||
              !await _isWebPage(dest)) {
            throw FormatException(
                'Dosya zaten mevcut: ${p.basename(dest.path)}');
          }
          backup = await dest.rename(
              '${dest.path}.${DateTime.now().microsecondsSinceEpoch}.invalid');
        }
        try {
          await f.rename(dest.path);
        } catch (_) {
          if (backup != null && !await dest.exists()) {
            await backup.rename(dest.path);
          }
          rethrow;
        }
      }
      return p.join(destDir.path, installed);
    } finally {
      if (await dir.exists()) await dir.delete(recursive: true);
    }
  }

  Future<void> _extractDiscTracks(
      Archive archive, ArchiveFile cue, Directory directory) async {
    final text = String.fromCharCodes(cue.content as List<int>);
    final files = RegExp(r'^\s*FILE\s+(?:"([^"]+)"|(\S+))',
            caseSensitive: false, multiLine: true)
        .allMatches(text)
        .map((match) => match[1] ?? match[2]!)
        .toSet();
    final gdi = cue.name.toLowerCase().endsWith('.gdi');
    if (gdi) {
      final lines = const LineSplitter()
          .convert(text)
          .where((l) => l.trim().isNotEmpty)
          .toList();
      if (lines.isEmpty ||
          int.tryParse(lines.first.trim()) != lines.length - 1) {
        throw const FormatException('GDI parça sayısı geçersiz.');
      }
      for (final line in lines.skip(1)) {
        final match =
            RegExp(r'^\s*\d+\s+\d+\s+\d+\s+\d+\s+(?:"([^"]+)"|(\S+))\s+\d+\s*$')
                .firstMatch(line);
        if (match == null) {
          throw const FormatException('GDI parçası okunamadı.');
        }
        files.add(match[1] ?? match[2]!);
      }
    }
    final tracks = <String, ArchiveFile>{};
    for (final name in files) {
      if (p.windows.basename(name) != name ||
          !StoreCatalogService.validName(name) ||
          !(name.toLowerCase().endsWith('.bin') ||
              (gdi && name.toLowerCase().endsWith('.raw')))) {
        throw FormatException('Desteklenmeyen disk parçası: $name');
      }
      final path = p.posix.join(p.posix.dirname(cue.name), name);
      final matches = archive.files.where((entry) =>
          entry.isFile &&
          p.posix.normalize(entry.name).toLowerCase() ==
              p.posix.normalize(path).toLowerCase());
      if (matches.length != 1) {
        throw FormatException('Disk parçası eksik: $name');
      }
      tracks[name] = matches.single;
    }
    for (final track in tracks.entries) {
      final dest = File(p.join(directory.path, track.key));
      final temp = File('${dest.path}.installing');
      try {
        final output = OutputFileStream(temp.path);
        try {
          track.value.writeContent(output);
        } finally {
          await output.close();
        }
        await temp.rename(dest.path);
      } finally {
        if (await temp.exists()) await temp.delete();
      }
    }
  }

  // FBNeo d_cps1.cpp: World 911202 is the parent and 911014 is r1.
  // Old exports can use the same filename. Match both program CRCs and
  // preserve the parent name when the archive contains both editions.
  static String arcadeArchiveName(String name, Set<int> checksums) {
    final suggested = arcadeFileName(name);
    if (!const {'captcomm.zip', 'captcommr1.zip'}
        .contains(suggested.toLowerCase())) {
      return suggested;
    }
    if (checksums.containsAll(const [0x42c814c5, 0x0fd34195])) {
      return 'captcomm.zip';
    }
    if (checksums.containsAll(const [0x19c58ece, 0xa91949b7])) {
      return 'captcommr1.zip';
    }
    return suggested;
  }

  Future<_ZipInspectionResult> _inspectAndPlaceRomZip(
    File partFile,
    File initialTarget,
    ExonPlatform initialPlatform,
  ) async {
    String? extracted;
    ExonPlatform? platform;
    var storedName = p.basename(initialTarget.path);
    final inputStream = InputFileStream(partFile.path);
    try {
      final Archive archive = ZipDecoder().decodeBuffer(inputStream);
      if (initialPlatform == ExonPlatform.arcade) {
        storedName = arcadeArchiveName(
            storedName,
            archive.files
                .where((e) => e.isFile)
                .map((e) => e.crc32)
                .whereType<int>()
                .toSet());
      }

      if (archive.files.any((entry) =>
          entry.isFile &&
          const {'.exe', '.msi', '.apk', '.bat', '.cmd'}
              .contains(p.extension(entry.name).toLowerCase()))) {
        throw const FormatException(
            'Arşiv, desteklenmeyen bir kurulum programı içeriyor.');
      }
      ArchiveFile? consoleRomEntry;
      ExonPlatform? detectedConsolePlatform;
      final candidates = archive.files
          .where((e) =>
              e.isFile &&
              e.size > 0 &&
              !e.name.startsWith('__MACOSX/') &&
              !p.basename(e.name).startsWith('.'))
          .toList();
      // Prefer a matching console image, especially a CUE before its track files.
      final preferred = candidates.where((e) =>
          PlatformCatalog.byPlatform(initialPlatform).extensions.contains(
              p.extension(e.name).toLowerCase().replaceFirst('.', '')));
      final descriptors = preferred.where((e) =>
          const {'.gdi', '.cue'}.contains(p.extension(e.name).toLowerCase()));
      for (final ArchiveFile entry in [
        ...descriptors,
        ...preferred,
        ...candidates
      ]) {
        final String name = p.basename(entry.name);
        if (!StoreCatalogService.validName(name)) continue;
        if (name.toLowerCase().endsWith('.bin') &&
            const {ExonPlatform.atari, ExonPlatform.gba, ExonPlatform.genesis}
                .contains(initialPlatform)) {
          consoleRomEntry = entry;
          detectedConsolePlatform = initialPlatform;
          break;
        }
        if (initialPlatform == ExonPlatform.arcade &&
            !const {
              '.nes',
              '.sfc',
              '.smc',
              '.gba',
              '.gb',
              '.gbc',
              '.md',
              '.a26',
              '.a78',
              '.nds'
            }.contains(p.extension(name).toLowerCase())) {
          continue;
        }
        final PlatformSpec? spec = initialPlatform != ExonPlatform.arcade &&
                !name.toLowerCase().endsWith('.zip') &&
                StoreCatalogService.accepts(name, initialPlatform)
            ? PlatformCatalog.byPlatform(initialPlatform)
            : PlatformCatalog.detectFromFilename(name);
        if (spec != null &&
            spec.platform != ExonPlatform.arcade &&
            StoreCatalogService.accepts(name, spec.platform)) {
          if (spec.platform == ExonPlatform.psp &&
              initialPlatform != ExonPlatform.psp) {
            throw const FormatException(
                'Bu disk görüntüsü için PSP kaynağı seçilmelidir.');
          }
          consoleRomEntry = entry;
          detectedConsolePlatform = spec.platform;
          break;
        }
      }

      if (consoleRomEntry != null && detectedConsolePlatform != null) {
        final Directory realDir = _paths.romsDirFor(detectedConsolePlatform);
        await realDir.create(recursive: true);
        var outputName = p.basename(consoleRomEntry.name);
        if (outputName.toLowerCase().endsWith('.bin')) {
          if (detectedConsolePlatform == ExonPlatform.atari) {
            outputName = p.setExtension(outputName, '.a26');
          }
          if (detectedConsolePlatform == ExonPlatform.gba) {
            outputName = p.setExtension(outputName, '.gba');
          }
        }
        final String outPath = p.join(realDir.path, outputName);
        if (const {'.cue', '.gdi'}
            .contains(p.extension(outPath).toLowerCase())) {
          await _extractDiscTracks(archive, consoleRomEntry, realDir);
        }
        final staging = File('$outPath.installing');
        try {
          final output = OutputFileStream(staging.path);
          try {
            consoleRomEntry.writeContent(output);
          } finally {
            await output.close();
          }
          await staging.rename(outPath);
        } finally {
          if (await staging.exists()) await staging.delete();
        }
        extracted = outPath;
        platform = detectedConsolePlatform;
      } else if (!archive.files.any((e) =>
              e.isFile &&
              e.size > 0 &&
              !const {'.png', '.jpg', '.gif', '.txt', '.html', '.xml', '.pdf'}
                  .contains(p.extension(e.name).toLowerCase())) ||
          initialPlatform != ExonPlatform.arcade) {
        throw const FormatException('Arşivde desteklenen bir oyun bulunamadı.');
      }
    } finally {
      await inputStream.close();
    }

    if (extracted != null && platform != null) {
      await partFile.delete();
      return _ZipInspectionResult(
          resolvedPath: extracted, resolvedPlatform: platform);
    }

    // Gercek Arcade/FBNeo romseti: ZIP acilmadan, orijinal dosya adiyla saklanir.
    final Directory arcadeDir = _paths.romsDirFor(initialPlatform);
    await arcadeDir.create(recursive: true);
    final dest = File(p.join(arcadeDir.path, storedName));
    File? backup;
    if (await dest.exists()) {
      if (!await _isWebPage(dest)) {
        throw FormatException('Dosya zaten mevcut: $storedName');
      }
      backup = await dest.rename(
          '${dest.path}.${DateTime.now().microsecondsSinceEpoch}.invalid');
    }
    try {
      await partFile.rename(dest.path);
    } catch (_) {
      if (backup != null && !await dest.exists())
        await backup.rename(dest.path);
      rethrow;
    }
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
  final Completer<void> done = Completer<void>();
  final Completer<void> closed = Completer<void>();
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
