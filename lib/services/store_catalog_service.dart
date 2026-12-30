import 'game_visibility.dart';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

import '../models/game.dart';
import '../models/platform_core.dart';
import 'game_title_resolver.dart';
import 'roms_games.dart';
import 'storage_paths.dart';

enum StoreSortBy {
  recent,
  popularity,
  newestYear,
  titleAsc,
}

class StoreQuery {
  const StoreQuery({
    this.searchText = '',
    this.platform,
    this.genre,
    this.year,
    this.onlyDownloadable = false,
    this.sortBy = StoreSortBy.popularity,
  });

  final String searchText;
  final ExonPlatform? platform;
  final String? genre;
  final int? year;
  final bool onlyDownloadable;
  final StoreSortBy sortBy;

  bool get hasActiveFilters =>
      searchText.trim().isNotEmpty ||
      platform != null ||
      (genre != null && genre!.isNotEmpty) ||
      year != null ||
      onlyDownloadable;

  StoreQuery copyWith({
    String? searchText,
    ExonPlatform? platform,
    bool clearPlatform = false,
    String? genre,
    bool clearGenre = false,
    int? year,
    bool clearYear = false,
    bool? onlyDownloadable,
    StoreSortBy? sortBy,
  }) {
    return StoreQuery(
      searchText: searchText ?? this.searchText,
      platform: clearPlatform ? null : (platform ?? this.platform),
      genre: clearGenre ? null : (genre ?? this.genre),
      year: clearYear ? null : (year ?? this.year),
      onlyDownloadable: onlyDownloadable ?? this.onlyDownloadable,
      sortBy: sortBy ?? this.sortBy,
    );
  }
}

class CatalogSource {
  const CatalogSource({
    required this.id,
    required this.name,
    required this.url,
    required this.kind,
    this.gameCount = 0,
    this.lastSyncedAt,
    this.lastError,
    this.platform,
  });

  final String id;
  final String name;
  final String url;

  /// 'archive.org' | 'json' | 'html'
  final String kind;
  final int gameCount;
  final DateTime? lastSyncedAt;
  final String? lastError;
  final ExonPlatform? platform;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'url': url,
        'kind': kind,
        'gameCount': gameCount,
        'lastSyncedAt': lastSyncedAt?.toIso8601String(),
        'lastError': lastError,
        'platform': platform?.name,
      };

  factory CatalogSource.fromJson(Map<String, dynamic> json) {
    return CatalogSource(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Kaynak',
      url: json['url'] as String,
      kind: json['kind'] as String? ?? 'html',
      gameCount: (json['gameCount'] as num?)?.toInt() ?? 0,
      lastSyncedAt: json['lastSyncedAt'] != null
          ? DateTime.tryParse(json['lastSyncedAt'] as String)
          : null,
      lastError: json['lastError'] as String?,
      platform: ExonPlatform.values
          .where((p) => p.name == json['platform'])
          .firstOrNull,
    );
  }
}

class ScanLogEntry {
  const ScanLogEntry({
    required this.timestamp,
    required this.message,
    this.level = 'info',
  });

  final String timestamp;
  final String message;

  /// 'info' | 'ok' | 'warn' | 'err' | 'acc'
  final String level;
}

/// Gercek ROM kaynak tarayici ve kalici Magaza/Kutuphane katalog servisi.
/// Desteklenen kaynaklar:
/// 1) Archive.org koleksiyon/indirme URL'leri (`archive.org/details/...` veya `/download/...`)
/// 2) Uyumlu JSON katalog URL'leri (`{"games": [...]}`)
/// 3) Herhangi bir ROM indirme sitesi / HTML dizin listesi (`<a href="...nes|.sfc|.gba|.zip|...">`)
class StoreCatalogService extends ChangeNotifier {
  static const retroBrews = <String, ExonPlatform>{
    'nes': ExonPlatform.nes,
    'snes': ExonPlatform.snes,
    'gbc': ExonPlatform.gba,
    'gba': ExonPlatform.gba,
    'md': ExonPlatform.genesis,
    'atari2600': ExonPlatform.atari,
    'c64': ExonPlatform.c64
  };
  static const libretro = <String, ExonPlatform>{
    'Nintendo - Nintendo Entertainment System': ExonPlatform.nes,
    'Nintendo - Super Nintendo Entertainment System': ExonPlatform.snes,
    'Nintendo - GameBoy': ExonPlatform.gba,
    'Nintendo - GameBoy Advance': ExonPlatform.gba,
    'Sega - Mega Drive - Genesis': ExonPlatform.genesis,
    'Sony - PlayStation': ExonPlatform.ps1,
    'Sony - PlayStation Portable': ExonPlatform.psp,
    'Atari - 2600': ExonPlatform.atari,
    'Arcade': ExonPlatform.arcade
  };
  static String retroBrewsUrl(String repo) =>
      'https://raw.githubusercontent.com/retrobrews/$repo-games/master/gamelist.xml';
  static String libretroUrl(String folder) =>
      Uri.https('buildbot.libretro.com', '/assets/cores/$folder/').toString();

  StoreCatalogService({
    StoragePaths? paths,
    http.Client? httpClient,
  })  : _paths = paths,
        _http = httpClient ?? http.Client();

  void Function(GameEntry)? onArtworkNeeded;
  void artworkFor(GameEntry game) {
    if (!isVisible(game)) return;
    if (game.media.localHeroPath == null ||
        game.media.localCoverPath == null ||
        !File(game.media.localCoverPath!).existsSync() ||
        !File(game.media.localHeroPath!).existsSync()) {
      onArtworkNeeded?.call(game);
    }
  }

  final StoragePaths? _paths;
  final http.Client _http;
  final List<GameEntry> _games = <GameEntry>[];
  final List<CatalogSource> _sources = <CatalogSource>[];
  final List<ScanLogEntry> _scanLogs = <ScanLogEntry>[];
  StoreQuery _query = const StoreQuery();
  int _activeScans = 0;

  static const Map<String, String> _headers = <String, String>{
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) ExonCore/0.2.19 (ConsoleShell)',
    'Accept': '*/*',
  };

  final _hidden = <String>{};
  bool isVisible(GameEntry game) =>
      !_hidden.contains(game.id) && !GameVisibility.restricted(game);
  List<GameEntry> get visibleGames =>
      _games.where(isVisible).toList(growable: false);

  Future<void> setHidden(String id, bool hide) async {
    if (hide) {
      _hidden.add(id);
    } else {
      _hidden.remove(id);
    }
    notifyListeners();
    await _persist();
  }

  List<GameEntry> get allGames => List<GameEntry>.unmodifiable(_games);
  List<CatalogSource> get sources => List<CatalogSource>.unmodifiable(_sources);
  List<ScanLogEntry> get scanLogs => List<ScanLogEntry>.unmodifiable(_scanLogs);
  StoreQuery get query => _query;
  bool get isScanning => _activeScans > 0;

  File? get _sourcesFile =>
      _paths == null ? null : File(p.join(_paths.rootDir.path, 'sources.json'));
  File? get _catalogFile =>
      _paths == null ? null : File(p.join(_paths.rootDir.path, 'catalog.json'));

  /// No-Intro / GoodTools / Redump etiketlerini temizler.
  static String cleanRomTitle(String rawFilename) {
    String decoded = rawFilename;
    try {
      decoded = Uri.decodeComponent(rawFilename);
    } catch (_) {
      decoded = rawFilename;
    }
    final int slash = decoded.lastIndexOf('/');
    if (slash >= 0) decoded = decoded.substring(slash + 1);
    String base = decoded.replaceFirst(RegExp(r'\.[a-zA-Z0-9]{1,4}$'), '');
    base = base.replaceAll(RegExp(r'\s*\([^)]*\)'), '');
    base = base.replaceAll(RegExp(r'\s*\[[^\]]*\]'), '');
    base = base.replaceAll('_', ' ').replaceAll(RegExp(r'\s{2,}'), ' ');
    final String cleaned = base.trim();
    final ResolvedGameMeta? meta = GameTitleResolver.resolve(decoded);
    if (meta != null) return meta.fullTitle;
    return cleaned;
  }

  /// Dosya uzantisindan veya URL/sayfa baglamindan platformu tespit eder.
  static ExonPlatform? detectPlatformSmart(String filename,
      {String contextUrl = ''}) {
    final String lower = filename.toLowerCase();
    if (lower.endsWith('.bin') &&
        RegExp('genesis|mega.?drive|megadrive', caseSensitive: false)
            .hasMatch(contextUrl)) {
      return ExonPlatform.genesis;
    }
    final PlatformSpec? byExt = PlatformCatalog.detectFromFilename(lower);
    if (byExt != null && byExt.platform != ExonPlatform.arcade) {
      return byExt.platform;
    }

    // .zip / .7z veya genel arsiv ise URL/klasor ipuclarina bak
    final bool isArchiveFile = lower.endsWith('.zip') || lower.endsWith('.7z');
    if (isArchiveFile || byExt != null) {
      final String ctx = '${contextUrl.toLowerCase()} $lower';
      if (ctx.contains('c64') ||
          ctx.contains('commodore 64') ||
          ctx.contains('commodore_64') ||
          ctx.contains('commodore%2064') ||
          ctx.contains('commodore-64')) {
        return ExonPlatform.c64;
      }
      if (ctx.contains('atari') ||
          ctx.contains('2600') ||
          ctx.contains('7800')) {
        return ExonPlatform.atari;
      }
      if (ctx.contains('snes') ||
          ctx.contains('super nintendo') ||
          ctx.contains('super_nintendo') ||
          ctx.contains('super%20nintendo') ||
          ctx.contains('super famicom')) {
        return ExonPlatform.snes;
      }
      if (ctx.contains('gba') ||
          ctx.contains('game boy') ||
          ctx.contains('game_boy') ||
          ctx.contains('game%20boy') ||
          ctx.contains('gameboy')) {
        return ExonPlatform.gba;
      }
      if (ctx.contains('genesis') ||
          ctx.contains('mega drive') ||
          ctx.contains('megadrive') ||
          ctx.contains('mega%20drive') ||
          ctx.contains('sega')) {
        return ExonPlatform.genesis;
      }
      if (ctx.contains('psp') || ctx.contains('playstation portable')) {
        return ExonPlatform.psp;
      }
      if (ctx.contains('ps1') ||
          ctx.contains('psx') ||
          ctx.contains('playstation')) {
        return ExonPlatform.ps1;
      }
      if (ctx.contains('nes') ||
          ctx.contains('famicom') ||
          ctx.contains('nintendo entertainment')) {
        return ExonPlatform.nes;
      }
      // Yalnizca gercek Arcade/MAME/FBNeo baglami veya kisa MAME romset adi
      // (orn. mslug.zip, sf2.zip, dkong.zip) Arcade (FBNeo) olarak atanir.
      // Rastgele uzun isimli .zip dosyalari yanlislikla FBNeo'ya gitmez!
      final String baseFile = p.basename(lower);
      final bool isArcadeContext = ctx.contains('arcade') ||
          ctx.contains('mame') ||
          ctx.contains('fbneo') ||
          ctx.contains('neogeo') ||
          ctx.contains('cps1') ||
          ctx.contains('cps2') ||
          ctx.contains('cps3');
      final bool isShortRomsetName =
          RegExp(r'^[a-z0-9_]{2,12}\.(zip|7z)$').hasMatch(baseFile);
      if (isArchiveFile && (isArcadeContext || isShortRomsetName)) {
        return ExonPlatform.arcade;
      }
    }
    return null;
  }

  /// Yanlis platform sonuclarini (PC, PS2, Windows, Switch vb.) eler.
  static bool isUnsupportedPlatformNoise(String text) {
    final String t = text.toLowerCase();
    return t.contains('for pc') ||
        t.contains('(pc)') ||
        t.contains('pc version') ||
        t.contains('windows') ||
        t.contains('ms-dos') ||
        t.contains('ps2') ||
        t.contains('playstation 2') ||
        t.contains('xbox') ||
        t.contains('nintendo switch') ||
        t.contains('android apk');
  }

  /// HTML entity (&amp;, &quot;, &#39;, &nbsp; vb.) ve etiketleri temizler.
  static String decodeHtmlEntities(String input) {
    return input
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Ayni oyunun tekrarlayan kopyalarini (orn. dino / Cadillacs & Dinosaurs /
  /// Cadillacs & Dinosaurs Mustafa) tekillestirir; yuklu olan kopya onceliklidir.
  static String canonicalTitleKey(String title) {
    final String clean = decodeHtmlEntities(title)
        .toLowerCase()
        .replaceAll('&', 'and')
        .replaceAll('dinossaurs', 'dinosaurs')
        .replaceAll(RegExp(r'\bmustafa\b'), '')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '');
    return clean;
  }

  static bool validName(String name) {
    return name.isNotEmpty &&
        name != '.' &&
        name != '..' &&
        !name.contains(RegExp(r'[\\/:*?"<>|\x00-\x1f]'));
  }

  static bool accepts(String name, ExonPlatform platform) {
    if (!validName(name)) return false;
    final ext = p.extension(name).toLowerCase();
    if (ext == '.zip') return true;
    if (ext == '.bin' && platform == ExonPlatform.genesis) return true;
    if (ext == '.md' &&
        const {'readme.md', 'license.md', 'changelog.md'}
            .contains(name.toLowerCase())) {
      return false;
    }
    return ext.length > 1 &&
        PlatformCatalog.byPlatform(platform)
            .extensions
            .contains(ext.substring(1));
  }

  static Uri? webUrl(Uri base, dynamic raw) {
    if (raw is! String || raw.trim().isEmpty) return null;
    try {
      final url = base.resolve(raw.trim().replaceAll('&amp;', '&'));
      if ((url.scheme == 'http' || url.scheme == 'https') &&
          url.host.isNotEmpty &&
          url.userInfo.isEmpty) {
        return url.removeFragment();
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  static String fileForUrl(Uri uri) {
    for (final key in ['filename', 'file', 'download', 'name', 'attach']) {
      final value = uri.queryParameters[key];
      if (value != null && validName(value) && p.extension(value).isNotEmpty) {
        return value;
      }
    }
    return uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
  }

  static bool isDirectSource(GameEntry game, String value) {
    final uri = webUrl(Uri(), value);
    if (uri == null ||
        uri.scheme != 'https' ||
        !accepts(game.fileName, game.platform)) return false;
    final name = fileForUrl(uri);
    if (accepts(name, game.platform)) return true;
    // Extensionless HTTPS endpoints can be used with independently checked
    // catalog files. Do not treat arbitrary game detail pages as files.
    if (name.isEmpty ||
        p.posix.extension(name).isNotEmpty ||
        uri.host == RomsGames.host ||
        uri.host == 'romsgames.net') {
      return false;
    }
    return RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(game.expectedSha256 ?? '') ||
        const {'.zip', '.nes'}
            .contains(p.extension(game.fileName).toLowerCase());
  }

  void _deduplicateGames() {
    final Map<String, GameEntry> bestByKey = <String, GameEntry>{};
    for (final GameEntry g in _games) {
      if (isUnsupportedPlatformNoise('${g.title} ${g.fileName}')) continue;
      final String key = '${g.platform.name}:${canonicalTitleKey(g.title)}';
      final GameEntry? prev = bestByKey[key];
      if (prev == null) {
        bestByKey[key] = g;
      } else if (!prev.isInstalled && g.isInstalled) {
        bestByKey[key] = g;
      } else if (prev.isInstalled == g.isInstalled &&
          g.localRomPath != null &&
          prev.localRomPath == null) {
        bestByKey[key] = g;
      }
    }
    _games
      ..clear()
      ..addAll(bestByKey.values);
  }

  /// Diskteki kayitli kaynaklari, katalog oyunlarini ve yerel /roms/{platform}/ dosyalarini yukler.
  static bool _isDosItem(String path) =>
      RegExp(r'[-_/]e-?xo-?dos(?:/|$)', caseSensitive: false).hasMatch(path);
  static bool _arcadeItem(Uri? origin, String name) =>
      origin?.host == 'archive.org' &&
      origin!.path.contains('cadillacs-and-dinosaurs-1993-beat-em-up-arcade') &&
      name.toLowerCase() == 'dino.zip';

  Future<void> loadPersisted() async {
    _hidden.clear();
    _sources.clear();
    _games.clear();

    final File? sf = _sourcesFile;
    if (sf != null && await sf.exists()) {
      try {
        final List<dynamic> list =
            jsonDecode(await sf.readAsString()) as List<dynamic>;
        for (final dynamic item in list) {
          _sources.add(CatalogSource.fromJson(item as Map<String, dynamic>));
        }
      } catch (_) {}
    }

    final File? cf = _catalogFile;
    if (cf != null && await cf.exists()) {
      try {
        final List<dynamic> list =
            jsonDecode(await cf.readAsString()) as List<dynamic>;
        for (final dynamic item in list) {
          final Map<String, dynamic> m = item as Map<String, dynamic>;
          if (m['hidden'] == true && m['id'] is String) {
            _hidden.add(m['id'] as String);
          }
          final origin = Uri.tryParse(m['downloadUrl'] as String? ?? '');
          if (origin?.host == 'archive.org' &&
              _isDosItem(origin!.path) &&
              m['localRomPath'] == null) {
            continue;
          }
          final ExonPlatform plat =
              _arcadeItem(origin, m['fileName'] as String? ?? '')
                  ? ExonPlatform.arcade
                  : ExonPlatform.values.firstWhere(
                      (ExonPlatform e) => e.name == m['platform'],
                      orElse: () => ExonPlatform.nes,
                    );
          if (!validName(m['id'] as String? ?? '') ||
              !accepts(m['fileName'] as String? ?? '', plat)) {
            continue;
          }
          final savedPath = m['localRomPath'] as String?;
          final local = savedPath == null
              ? null
              : p.join(_paths!.romsDirFor(plat).path, p.basename(savedPath));
          final String? rawCoverUrl = m['coverUrl'] as String?;
          final bool hadArchiveTemple = rawCoverUrl != null &&
              rawCoverUrl.toLowerCase().contains('archive.org/services/img');
          GameMediaCache loadedMedia = m['media'] is Map<String, dynamic>
              ? GameMediaCache.fromJson(m['media'] as Map<String, dynamic>)
              : const GameMediaCache();
          if (hadArchiveTemple) {
            // Eski surumden kalma Archive.org tapinak ikonu onbellegini temizle
            loadedMedia = GameMediaCache(
              localHeroPath: loadedMedia.localHeroPath,
              localVideoPath: loadedMedia.localVideoPath,
              translatedDescriptionTr: loadedMedia.translatedDescriptionTr,
            );
          }
          final String rawTitle = decodeHtmlEntities(m['title'] as String);
          final String rawFile = m['fileName'] as String? ?? '';
          final ResolvedGameMeta? resolved = GameTitleResolver.resolve(
                  rawFile.isNotEmpty ? rawFile : rawTitle) ??
              GameTitleResolver.resolve(rawTitle);
          final String rawDesc =
              decodeHtmlEntities(m['originalDescription'] as String? ?? '');
          final bool isGenericDesc = rawDesc.isEmpty ||
              rawDesc.startsWith('Yerel /roms/') ||
              rawDesc.startsWith('Archive.org') ||
              rawDesc.length < 24;
          final String rawGenre =
              decodeHtmlEntities(m['genre'] as String? ?? 'Klasik');
          final String rawDev =
              decodeHtmlEntities(m['developer'] as String? ?? 'Bilinmiyor');
          _games.add(
            GameEntry(
              id: m['id'] as String,
              title: resolved?.fullTitle ?? rawTitle,
              platform: plat,
              genre: (rawGenre == 'Klasik' && resolved != null)
                  ? resolved.genre
                  : rawGenre,
              year: ((m['year'] as num?)?.toInt() ?? 1990) == 1990 &&
                      resolved != null
                  ? resolved.year
                  : ((m['year'] as num?)?.toInt() ?? 1990),
              sizeBytes: (m['sizeBytes'] as num?)?.toInt() ?? 0,
              fileName: rawFile,
              originalDescription: (isGenericDesc && resolved != null)
                  ? resolved.descriptionTr
                  : rawDesc,
              developer: (rawDev == 'Bilinmiyor' && resolved != null)
                  ? resolved.developer
                  : rawDev,
              tags: ((m['tags'] as List<dynamic>?) ?? <dynamic>[])
                  .map((dynamic e) => e.toString())
                  .toList(),
              popularity: (m['popularity'] as num?)?.toInt() ?? 70,
              downloadUrl: m['downloadUrl'] as String?,
              mirrorUrls:
                  (m['mirrorUrls'] as List?)?.whereType<String>().toList() ??
                      const [],
              expectedSha256: m['expectedSha256'] as String?,
              coverUrl: hadArchiveTemple ? null : rawCoverUrl,
              heroUrl: m['heroUrl'] as String?,
              previewVideoUrl: m['previewVideoUrl'] as String?,
              localRomPath: local,
              isInstalled: false,
              media: loadedMedia,
            ),
          );
        }
      } catch (_) {}
    }

    await scanLocalRoms();
    _games.removeWhere(
        (g) => !g.isInstalled && !g.isDownloadable && !g.hasBrokenSource);
    _deduplicateGames();
    notifyListeners();
  }

  /// Yerel `/roms/{platform}/` dizinlerindeki kurulu ROM dosyalarini otomatik tarar.
  Future<void> scanLocalRoms() async {
    if (_paths == null) return;
    for (final PlatformSpec spec in PlatformCatalog.all) {
      final Directory dir = _paths.romsDirFor(spec.platform);
      if (!await dir.exists()) continue;
      await for (final FileSystemEntity ent in dir.list()) {
        if (ent is! File) continue;
        final String name = p.basename(ent.path);
        if (!accepts(name, spec.platform)) continue;
        if (name.startsWith('.') ||
            name.endsWith('.installing') ||
            (spec.platform == ExonPlatform.ps1 &&
                name.toLowerCase().endsWith('.bin'))) {
          continue;
        }
        if (name.toLowerCase().endsWith('.zip')) {
          final reason = await _archiveIssue(ent, spec.platform);
          if (reason != null) {
            _games.removeWhere((game) =>
                game.localRomPath == ent.path && game.downloadUrl == null);
            for (int i = 0; i < _games.length; i++) {
              if (_games[i].localRomPath == ent.path) {
                _games[i] = _games[i].copyWith(isInstalled: false);
              }
            }
            _log('$name — $reason', 'err');
            continue;
          }
        }
        final String title = cleanRomTitle(name);
        if (title.isEmpty) continue;
        final int idx = _games.indexWhere(
          (GameEntry g) =>
              g.platform == spec.platform &&
              (g.localRomPath == ent.path ||
                  g.title.toLowerCase() == title.toLowerCase()),
        );
        if (idx >= 0) {
          _games[idx] = _games[idx].copyWith(
            isInstalled: true,
            localRomPath: ent.path,
          );
        } else {
          final int size = await ent.length();
          final ResolvedGameMeta? meta = GameTitleResolver.resolve(name);
          final String fullTitle = meta?.fullTitle ?? title;
          _games.add(
            GameEntry(
              id: '${spec.dirName}_${fullTitle.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}',
              title: fullTitle,
              platform: spec.platform,
              genre: meta?.genre ?? 'Klasik',
              year: meta?.year ?? 1990,
              sizeBytes: size,
              fileName: name,
              originalDescription: meta?.descriptionTr ??
                  'Yerel /roms/${spec.dirName}/ dizininden algılandı.',
              developer: meta?.developer ?? 'Bilinmiyor',
              tags: <String>[spec.shortLabel, 'Yerel'],
              popularity: 85,
              localRomPath: ent.path,
              isInstalled: true,
            ),
          );
        }
      }
    }
  }

  Future<String?> _archiveIssue(File file, ExonPlatform platform) async {
    if (platform != ExonPlatform.arcade) {
      return 'Konsol arşivini açıp oyun dosyasını uygun klasöre taşıyın.';
    }
    try {
      final input = InputFileStream(file.path);
      try {
        final files =
            ZipDecoder().decodeBuffer(input).files.where((f) => f.isFile);
        if (files.isEmpty) return 'Arşiv boş.';
        if (files.any((f) => const {
              '.exe',
              '.msi',
              '.apk',
              '.bat',
              '.cmd',
              '.iso'
            }.contains(p.extension(f.name).toLowerCase()))) {
          return 'Arşiv bir arcade ROM seti içermiyor.';
        }
        return null;
      } finally {
        await input.close();
      }
    } catch (error) {
      return 'ZIP okunamadı: $error';
    }
  }

  Future<void> _pendingWrite = Future.value();

  Future<void> _persist() {
    final write = _pendingWrite.then((_) => _writeCatalog());
    _pendingWrite = write.catchError((Object error) {
      _log('Katalog kaydedilemedi: $error', 'err');
    });
    return write;
  }

  Future<void> _writeCatalog() async {
    if (_paths == null) return;
    await _paths.ensureBaseDirectories();
    final File? sf = _sourcesFile;
    if (sf != null) {
      await sf.writeAsString(
        const JsonEncoder.withIndent('  ')
            .convert(_sources.map((CatalogSource s) => s.toJson()).toList()),
        flush: true,
      );
    }
    final File? cf = _catalogFile;
    if (cf != null) {
      final List<Map<String, dynamic>> encoded = _games.map((GameEntry g) {
        return <String, dynamic>{
          'id': g.id,
          if (_hidden.contains(g.id)) 'hidden': true,
          'title': g.title,
          'platform': g.platform.name,
          'genre': g.genre,
          'year': g.year,
          'sizeBytes': g.sizeBytes,
          'fileName': g.fileName,
          'originalDescription': g.originalDescription,
          'developer': g.developer,
          'tags': g.tags,
          'popularity': g.popularity,
          'downloadUrl': g.downloadUrl,
          if (g.mirrorUrls.isNotEmpty) 'mirrorUrls': g.mirrorUrls,
          'expectedSha256': g.expectedSha256,
          'coverUrl': g.coverUrl,
          'heroUrl': g.heroUrl,
          'previewVideoUrl': g.previewVideoUrl,
          'localRomPath': g.localRomPath,
          'isInstalled': g.isInstalled,
          'media': g.media.toJson(),
        };
      }).toList();
      await cf.writeAsString(jsonEncode(encoded), flush: true);
    }
  }

  void _log(String msg, [String level = 'info']) {
    final DateTime d = DateTime.now();
    final String ts =
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';
    _scanLogs.add(ScanLogEntry(timestamp: ts, message: msg, level: level));
    if (_scanLogs.length > 120) _scanLogs.removeAt(0);
    notifyListeners();
  }

  void seedBuiltInShowcase(List<GameEntry> entries) {
    for (final GameEntry e in entries) {
      if (_games.every((GameEntry g) => g.id != e.id)) {
        _games.add(e);
      }
    }
    notifyListeners();
  }

  void updateQuery(StoreQuery next) {
    _query = next;
    notifyListeners();
  }

  void resetFilters() {
    _query = const StoreQuery();
    notifyListeners();
  }

  Future<void> registerPicked(String path, WebGame game) async {
    final system = game.system.platform!;
    final file = File(path);
    if (_paths == null ||
        p.dirname(path) != _paths.romsDirFor(system).path ||
        !await file.exists()) {
      throw const FormatException('Dosya kaydedilemedi.');
    }
    final name = p.basename(path);
    final key = canonicalTitleKey(cleanRomTitle(name));
    final idx = _games.indexWhere((g) =>
        g.platform == system &&
        !g.isInstalled &&
        (RomsGames.replacement(g)?.page.path == game.page.path ||
            canonicalTitleKey(g.title) == key ||
            canonicalTitleKey(g.title) == canonicalTitleKey(game.title)));
    final prior = idx < 0 ? null : _games[idx];
    final id = prior?.id ??
        _buildGameId(PlatformCatalog.byPlatform(system).dirName, game.title);
    final entry = GameEntry(
        id: prior == null && _games.any((g) => g.id == id)
            ? '${id}_${DateTime.now().millisecondsSinceEpoch}'
            : id,
        title: prior?.title ?? game.title,
        platform: system,
        genre: prior?.genre ?? 'Klasik',
        year: prior?.year ?? _extractYear(game.title) ?? 1990,
        sizeBytes: await file.length(),
        fileName: name,
        originalDescription: prior?.originalDescription ?? game.system.name,
        developer: prior?.developer ?? 'RomsGames',
        tags: [game.system.name, 'RomsGames', game.page.path],
        isInstalled: true,
        localRomPath: path,
        coverUrl: game.cover?.toString(),
        media: prior?.media ?? const GameMediaCache());
    if (idx < 0) {
      _games.add(entry);
    } else {
      _games[idx] = entry;
    }
    await _persist();
    notifyListeners();
    artworkFor(entry);
  }

  Future<void> updateGameMedia(String id, GameMediaCache media) async {
    final index = _games.indexWhere((g) => g.id == id);
    if (index >= 0) await updateGameEntry(_games[index].copyWith(media: media));
  }

  Future<void> updateGameEntry(GameEntry updated) async {
    final int idx = _games.indexWhere((GameEntry g) => g.id == updated.id);
    if (idx >= 0) {
      _games[idx] = updated;
      await _persist();
      notifyListeners();
    }
  }

  List<File> saveSlots(String profileId, GameEntry game) {
    if (_paths == null || !validName(profileId) || !validName(game.id)) {
      return [];
    }
    final dir = _paths.savesDirFor(profileId, game.platform, game.id);
    return [
      for (var slot = 1; slot <= 3; slot++)
        File(p.join(dir.path, 'slot_$slot.state'))
    ].where((f) => f.existsSync()).toList();
  }

  Future<void> uninstall(GameEntry game) async {
    final index = _games.indexWhere((g) =>
        g.id == game.id &&
        g.isInstalled &&
        g.localRomPath == game.localRomPath);
    if (index < 0 || _paths == null || game.localRomPath == null) {
      throw StateError('Oyun kurulu değil.');
    }
    final file = File(game.localRomPath!);
    final dir = _paths.romsDirFor(game.platform);
    if (!p.equals(p.normalize(file.parent.absolute.path), dir.absolute.path) ||
        !accepts(p.basename(file.path), game.platform) ||
        await FileSystemEntity.isLink(file.path) ||
        await FileSystemEntity.isLink(dir.path) ||
        await FileSystemEntity.isLink(_paths.romsRoot.path)) {
      throw StateError(
          'Yalnızca bu uygulamanın oyun klasöründeki dosyalar silinebilir.');
    }
    if (_games
        .any((g) => g.id != game.id && g.localRomPath == game.localRomPath)) {
      throw StateError('Bu dosya başka bir oyun tarafından kullanılıyor.');
    }
    if (await file.exists()) await file.delete();
    final current = _games.indexWhere((g) => g.id == game.id);
    if (current >= 0) {
      if (_games[current].isDownloadable) {
        _games[current] =
            _games[current].copyWith(isInstalled: false, clearLocal: true);
      } else {
        _games.removeAt(current);
      }
    }
    notifyListeners();
    await _persist();
  }

  Future<void> removeSource(String sourceId) async {
    _sources.removeWhere((CatalogSource s) => s.id == sourceId);
    await _persist();
    notifyListeners();
  }

  bool _starterAttempted = false;
  Future<void> ensureStarterCatalog() async {
    if (_starterAttempted ||
        isScanning ||
        _paths == null ||
        _games.any((g) =>
            g.isDownloadable &&
            Uri.tryParse(g.downloadUrl!)?.host != 'archive.org')) {
      return;
    }
    _starterAttempted = true;
    for (final repo in ['nes', 'snes']) {
      try {
        final count = await importFromUrl(retroBrewsUrl(repo),
            forcedPlatform: retroBrews[repo]);
        if (count > 0) return;
      } catch (error) {
        _log('Hazır katalog yüklenemedi: $error', 'err');
      }
    }
    _starterAttempted = false;
  }

  List<GameEntry> filteredGames([StoreQuery? override]) {
    final StoreQuery q = override ?? _query;
    final String needle = q.searchText.trim().toLowerCase();

    final List<GameEntry> out = _games.where((GameEntry g) {
      if (!isVisible(g)) return false;
      if (q.platform != null && g.platform != q.platform) return false;
      if (q.genre != null &&
          q.genre!.isNotEmpty &&
          g.genre.trim().toLowerCase() != q.genre!.trim().toLowerCase()) {
        return false;
      }
      if (q.year != null && g.year != q.year) return false;
      if (q.onlyDownloadable &&
          !g.isDownloadable &&
          RomsGames.replacement(g) == null) {
        return false;
      }

      if (needle.isNotEmpty) {
        final PlatformSpec spec = PlatformCatalog.byPlatform(g.platform);
        final bool matchTitle = g.title.toLowerCase().contains(needle);
        final bool matchPlatform = spec.name.toLowerCase().contains(needle) ||
            spec.shortLabel.toLowerCase().contains(needle);
        final bool matchGenre = g.genre.toLowerCase().contains(needle);
        final bool matchFile = g.fileName.toLowerCase().contains(needle);
        final bool matchTag = g.tags.any(
          (String t) => t.toLowerCase().contains(needle),
        );
        if (!matchTitle &&
            !matchPlatform &&
            !matchGenre &&
            !matchFile &&
            !matchTag) {
          return false;
        }
      }
      return true;
    }).toList();

    switch (q.sortBy) {
      case StoreSortBy.popularity:
        break;
      case StoreSortBy.recent:
        return out.reversed.toList();
      case StoreSortBy.newestYear:
        out.sort((GameEntry a, GameEntry b) => b.year.compareTo(a.year));
      case StoreSortBy.titleAsc:
        out.sort((GameEntry a, GameEntry b) => a.title.compareTo(b.title));
    }
    if (q.sortBy == StoreSortBy.popularity) {
      // Keep playable entries ahead of known broken or unverified imports.
      int rank(GameEntry g) => g.isInstalled
          ? 0
          : g.hasBrokenSource
              ? 3
              : Uri.tryParse(g.downloadUrl ?? '')?.host == 'archive.org'
                  ? 2
                  : 1;
      out.sort((a, b) {
        final bySource = rank(a).compareTo(rank(b));
        return bySource == 0 ? b.popularity.compareTo(a.popularity) : bySource;
      });
    }
    return out;
  }

  Future<GameEntry> replaceGameLink(GameEntry game, String input) async {
    final url = webUrl(Uri(), input);
    if (url == null || !accepts(fileForUrl(url), game.platform)) {
      throw const FormatException(
          'Bu platforma uygun doğrudan bir oyun dosyası bağlantısı girin.');
    }
    final index = _games.indexWhere((g) => g.id == game.id);
    if (index < 0 ||
        _games[index].isInstalled ||
        url.toString() == game.downloadUrl) {
      throw const FormatException('Farklı bir kaynak seçin.');
    }
    final g = _games[index];
    final replacement = GameEntry(
        id: g.id,
        title: g.title,
        platform: g.platform,
        genre: g.genre,
        year: g.year,
        sizeBytes: 0,
        fileName: game.platform == ExonPlatform.arcade &&
                g.fileName.toLowerCase().endsWith('.zip') &&
                fileForUrl(url).toLowerCase().endsWith('.zip')
            ? g.fileName
            : fileForUrl(url),
        originalDescription: g.originalDescription,
        developer: g.developer,
        tags: g.tags,
        popularity: g.popularity,
        coverUrl: g.coverUrl,
        heroUrl: g.heroUrl,
        media: g.media,
        previewVideoUrl: g.previewVideoUrl,
        downloadUrl: url.toString());
    await updateGameEntry(replacement);
    return replacement;
  }

  /// Archive.org, JSON katalog veya herhangi bir HTML ROM dizin sitesini tarar.
  Future<int> importFromUrl(String rawUrl,
      {ExonPlatform? forcedPlatform}) async {
    final Uri? uri = Uri.tryParse(rawUrl.trim());
    if (uri == null ||
        uri.userInfo.isNotEmpty ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      throw const FormatException(
          'Gecerli bir HTTP/HTTPS kaynak URL adresi girin.');
    }

    _activeScans++;
    _log('Bağlanılıyor: ${uri.host}', 'acc');

    try {
      final directName = fileForUrl(uri);
      final directPlatform = forcedPlatform ??
          detectPlatformSmart(directName, contextUrl: uri.toString());
      int addedCount = 0;
      String sourceKind = 'html';
      if (!uri.path.startsWith('/details/') &&
          directPlatform != null &&
          accepts(directName, directPlatform)) {
        sourceKind = 'direct';
        addedCount = _parseCustomJson([
          {'url': uri.toString(), 'fileName': directName}
        ], directPlatform, uri);
      } else {
        if (p.extension(directName).toLowerCase() == '.zip' &&
            !uri.host.endsWith('archive.org')) {
          throw const FormatException('ZIP dosyası için önce platform seçin.');
        }
        final bool isArchiveDetails = (uri.host == 'archive.org' ||
                uri.host.endsWith('.archive.org')) &&
            (uri.path.contains('/details/') || uri.path.contains('/download/'));
        final Uri fetchUri = isArchiveDetails ? _archiveMetadataUri(uri) : uri;

        final http.Response res = await _http
            .get(fetchUri, headers: _headers)
            .timeout(const Duration(seconds: 25));

        if (res.statusCode < 200 || res.statusCode >= 300) {
          _log('HATA: HTTP ${res.statusCode} — Kaynaga erisilemedi.', 'err');
          throw HttpException(
            'Katalog kaynagina erisilemedi (HTTP ${res.statusCode}).',
            uri: fetchUri,
          );
        }

        _log(
            'HTTP ${res.statusCode} OK (${res.bodyBytes.length} bayt) — Icerik ayriliyor...',
            'ok');

        final body = utf8.decode(res.bodyBytes, allowMalformed: true);
        final String bodyTrim = body.trimLeft();
        if (bodyTrim.contains('<title>Just a moment...')) {
          throw const FormatException(
              'Kaynak tarayıcı doğrulaması istiyor. Doğrudan dosya veya katalog bağlantısı ekleyin.');
        }

        if (bodyTrim.contains('<gameList>') && !isArchiveDetails) {
          sourceKind = 'xml';
          addedCount = _parseGameList(bodyTrim, uri, forcedPlatform);
        } else if (isArchiveDetails ||
            bodyTrim.startsWith('{') ||
            bodyTrim.startsWith('[')) {
          final dynamic decoded = jsonDecode(body);
          if (isArchiveDetails && decoded is Map<String, dynamic>) {
            sourceKind = 'archive.org';
            addedCount = _parseArchiveJson(decoded, uri, forcedPlatform);
          } else if (decoded is Map<String, dynamic> &&
              decoded['games'] is List) {
            sourceKind = 'json';
            addedCount = _parseCustomJson(
                decoded['games'] as List<dynamic>, forcedPlatform, uri);
          } else if (decoded is List<dynamic>) {
            sourceKind = 'json';
            addedCount = _parseCustomJson(decoded, forcedPlatform, uri);
          }
        } else {
          sourceKind = 'html';
          addedCount = _parseHtmlDirectory(body, uri, forcedPlatform);
        }
      }
      _deduplicateGames();
      final int existingIdx =
          _sources.indexWhere((CatalogSource s) => s.url == rawUrl.trim());
      final CatalogSource src = CatalogSource(
        id: existingIdx >= 0
            ? _sources[existingIdx].id
            : 'src_${DateTime.now().millisecondsSinceEpoch}',
        name: _friendlySourceName(uri),
        url: rawUrl.trim(),
        kind: sourceKind,
        platform: forcedPlatform,
        gameCount: addedCount == 0 && existingIdx >= 0
            ? _sources[existingIdx].gameCount
            : addedCount,
        lastSyncedAt: DateTime.now(),
      );
      if (existingIdx >= 0) {
        _sources[existingIdx] = src;
      } else {
        _sources.add(src);
      }

      await _persist();
      _log(
        'TAMAMLANDI: $addedCount yeni oyun Magaza ve Arama havuzuna eklendi.',
        'acc',
      );
      return addedCount;
    } finally {
      _activeScans--;
      notifyListeners();
    }
  }

  int _parseArchiveJson(
    Map<String, dynamic> decoded,
    Uri sourceUri,
    ExonPlatform? forcedPlatform,
  ) {
    int added = 0;
    final String identifier = _archiveIdentifier(sourceUri);
    final Map<String, dynamic> meta =
        (decoded['metadata'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final String metaTitle = decodeHtmlEntities(_asText(meta['title']));
    final String metaDesc = decodeHtmlEntities(_asText(meta['description']));
    if (_isDosItem(identifier) ||
        isUnsupportedPlatformNoise('$metaTitle $metaDesc')) {
      return 0;
    }
    final String metaCreator = decodeHtmlEntities(_asText(meta['creator']));
    final int? metaYear = _extractYear(_asText(meta['date'])) ??
        _extractYear(_asText(meta['year']));
    final List<String> metaSubjects =
        _asStringList(meta['subject']).map(decodeHtmlEntities).toList();
    final String metaGenre =
        metaSubjects.isNotEmpty ? metaSubjects.first : 'Klasik';

    final List<dynamic> files =
        (decoded['files'] as List<dynamic>?) ?? <dynamic>[];
    final names = files
        .whereType<Map<String, dynamic>>()
        .map((f) => f['name'])
        .whereType<String>()
        .toList();
    final oneGame = names
            .where((n) =>
                PlatformCatalog.detectFromFilename(n) != null ||
                n.toLowerCase().endsWith('.bin'))
            .length ==
        1;
    final art = oneGame
        ? names
            .where((n) =>
                RegExp(r'(cover|screenshot|flyer).*\.(png|jpg|jpeg)$',
                        caseSensitive: false)
                    .hasMatch(n) &&
                !n.contains('_thumb'))
            .firstOrNull
        : null;
    for (final dynamic f in files) {
      if (f is! Map<String, dynamic>) continue;
      final String name = (f['name'] as String?) ?? '';
      if (name.isEmpty ||
          isUnsupportedPlatformNoise(name) ||
          f['private'] == true ||
          f['private'] == 'true' ||
          f['source'] == 'derivative') {
        continue;
      }
      final ExonPlatform? plat = _arcadeItem(sourceUri, name)
          ? ExonPlatform.arcade
          : forcedPlatform ??
              detectPlatformSmart(name,
                  contextUrl: '${sourceUri.toString()} $metaTitle $metaDesc');
      if (plat == null || !accepts(p.posix.basename(name), plat)) continue;
      final PlatformSpec spec = PlatformCatalog.byPlatform(plat);
      final String title = decodeHtmlEntities(cleanRomTitle(name));
      if (title.isEmpty) continue;

      final String id = _buildGameId(spec.dirName, title);
      final String canonKey = '${plat.name}:${canonicalTitleKey(title)}';
      final index = _games.indexWhere((g) =>
          g.id == id ||
          '${g.platform.name}:${canonicalTitleKey(g.title)}' == canonKey);
      if (index >= 0 &&
          (_games[index].isInstalled ||
              !_games[index].hasBrokenSource ||
              identifier == 'cadillacs-and-dinosaurs-world-930201')) {
        continue;
      }
      final previous = index < 0 ? null : _games.removeAt(index);
      final int size = int.tryParse('${f['size'] ?? 0}') ?? 0;
      final String encodedPath =
          name.split('/').map(Uri.encodeComponent).join('/');
      _games.add(
        GameEntry(
          id: previous?.id ?? id,
          media: previous?.media ?? const GameMediaCache(),
          title: title,
          platform: plat,
          genre: metaGenre,
          year: _extractYear(name) ?? metaYear ?? 1990,
          sizeBytes: size,
          fileName: p.basename(name),
          originalDescription: metaDesc.isNotEmpty
              ? metaDesc
              : '${sourceUri.host} kaynağından eşleştirildi. Hedef: /roms/${spec.dirName}/',
          developer: metaCreator.isNotEmpty ? metaCreator : sourceUri.host,
          downloadUrl: 'https://archive.org/download/$identifier/$encodedPath',
          heroUrl: art == null
              ? null
              : Uri.https('archive.org', '/download/$identifier/$art')
                  .toString(),
          tags: <String>[
            spec.shortLabel,
            'Archive.org',
            ...metaSubjects.take(3)
          ],
          popularity: 72 + (added % 22),
        ),
      );
      added++;
      if (added <= 12) {
        _log('EŞLEŞTİ  $title  [${spec.shortLabel}] -> /roms/${spec.dirName}/',
            'ok');
      }
    }
    return added;
  }

  static String _asText(dynamic v) {
    if (v == null) return '';
    if (v is String) return v.trim();
    if (v is List) return v.map((dynamic e) => e.toString().trim()).join(' ');
    return v.toString().trim();
  }

  static List<String> _asStringList(dynamic v) {
    if (v is String && v.trim().isNotEmpty) return <String>[v.trim()];
    if (v is List) {
      return v
          .map((dynamic e) => e.toString().trim())
          .where((String s) => s.isNotEmpty)
          .toList();
    }
    return const <String>[];
  }

  int _parseGameList(String data, Uri uri, ExonPlatform? platform) {
    final root = XmlDocument.parse(data).rootElement;
    if (root.name.local != 'gameList') {
      throw const FormatException('Geçersiz oyun listesi');
    }
    final entries = <Map<String, dynamic>>[];
    final repo = retroBrews.keys
        .where((key) => retroBrewsUrl(key) == uri.toString())
        .firstOrNull;
    // Known differences between RetroBrews XML and the upstream file trees.
    String resolveEntry(String value) {
      if (repo == null) return value;
      final name = value.replaceFirst(RegExp(r'^\.?/'), '');
      if (repo == 'md') {
        return name.replaceFirst(
            'leovigildosmurcianconspiracy.', 'leomurconspiracy.');
      }
      if (repo == 'gba' && name == 'lemmings.gba') return '';
      if (repo == 'c64' &&
          const {'findthepussy.png', 'happyflappy.png', 'hektic2.png'}
              .contains(name)) {
        return '';
      }
      return name;
    }

    for (final node in root.findElements('game')) {
      String field(String name) =>
          node.getElement(name)?.innerText.trim() ?? '';
      final link = webUrl(uri, resolveEntry(field('path')));
      if (link == null) continue;
      var name = fileForUrl(link);
      if (name.toLowerCase().endsWith('.bin') &&
          uri.host == 'raw.githubusercontent.com' &&
          uri.path.startsWith('/retrobrews/')) {
        if (platform == ExonPlatform.atari) name = p.setExtension(name, '.a26');
        if (platform == ExonPlatform.gba) name = p.setExtension(name, '.gba');
      }
      final art = webUrl(uri, resolveEntry(field('image')))?.toString();
      final date = field('releasedate');
      final title = field('name');
      entries.add({
        'url': link.toString(),
        'fileName': name,
        if (title.isNotEmpty) 'title': title,
        if (date.length >= 4) 'year': int.tryParse(date.substring(0, 4)),
        'genre': field('genre').isEmpty || field('genre').startsWith(title)
            ? 'Homebrew'
            : field('genre'),
        'developer': field('developer'),
        'description': field('desc'),
        'coverUrl': art,
        'heroUrl': art,
        'tags': ['Homebrew', uri.host]
      });
    }
    return _parseCustomJson(entries, platform, uri);
  }

  int _parseCustomJson(
      List<dynamic> list, ExonPlatform? forcedPlatform, Uri base) {
    int added = 0;
    for (final dynamic item in list) {
      if (item is! Map<String, dynamic>) continue;
      final url =
          webUrl(base, item['downloadUrl'] ?? item['url'] ?? item['file']);
      if (url == null) continue;
      final dlUrl = url.toString();
      final fileName = item['fileName'] is String
          ? item['fileName'] as String
          : fileForUrl(url);
      final probe = fileName;
      final declared = ExonPlatform.values
          .where((e) => e.name == item['platform']?.toString().toLowerCase())
          .firstOrNull;
      final plat = forcedPlatform ??
          declared ??
          detectPlatformSmart(probe, contextUrl: dlUrl);
      if (plat == null || !accepts(fileName, plat)) continue;
      final PlatformSpec spec = PlatformCatalog.byPlatform(plat);
      final String title = (item['title'] as String?) ?? cleanRomTitle(probe);
      if (title.isEmpty) continue;
      String id = (item['id'] as String?) ?? _buildGameId(spec.dirName, title);
      if (!validName(id) || id.startsWith('core_')) continue;
      final index = _games.indexWhere((g) =>
          g.id == id ||
          (g.platform == plat &&
              canonicalTitleKey(g.title) == canonicalTitleKey(title)));
      List<String> mirrors = const [];
      if (index >= 0) {
        final prev = _games[index];
        if (prev.isInstalled ||
            prev.platform != plat ||
            prev.downloadUrl == dlUrl ||
            canonicalTitleKey(prev.title) != canonicalTitleKey(title)) {
          continue;
        }
        // Retain the other direct URL only for the same file and edition.
        final sameFile = prev.isDownloadable &&
            prev.fileName == fileName &&
            prev.title.trim().toLowerCase() == title.trim().toLowerCase() &&
            prev.expectedSha256 == item['sha256'] &&
            url.scheme == 'https' &&
            prev.downloadUrl!.startsWith('https://');
        if (!prev.hasBrokenSource &&
            (base.host == 'archive.org' ||
                base.host == 'buildbot.libretro.com' ||
                (base.host == 'raw.githubusercontent.com' &&
                    base.path.startsWith('/retrobrews/')))) {
          if (sameFile) {
            _games[index] = prev.copyWith(
                mirrorUrls: {...prev.mirrorUrls, dlUrl}.take(8).toList());
          }
          continue;
        }
        if (sameFile) {
          mirrors = {prev.downloadUrl!, ...prev.mirrorUrls}
              .where((v) => v != dlUrl)
              .take(8)
              .toList();
        }
        id = prev.id;
        _games.removeAt(index);
      }
      _games.add(
        GameEntry(
          id: id,
          title: title,
          platform: plat,
          genre: (item['genre'] as String?) ?? 'Klasik',
          year: (item['year'] as num?)?.toInt() ?? _extractYear(probe) ?? 1990,
          sizeBytes: (item['sizeBytes'] as num?)?.toInt() ?? 0,
          fileName:
              fileName.isNotEmpty ? p.basename(fileName) : p.basename(dlUrl),
          originalDescription: (item['description'] as String?) ??
              'JSON katalog kaynagindan eklendi.',
          developer: (item['developer'] as String?) ?? 'Bilinmiyor',
          downloadUrl: dlUrl.isNotEmpty ? dlUrl : null,
          mirrorUrls: mirrors,
          expectedSha256: item['sha256'] as String?,
          coverUrl: webUrl(base, item['coverUrl'] ?? item['cover'])?.toString(),
          heroUrl: webUrl(base, item['heroUrl'] ?? item['image'])?.toString(),
          previewVideoUrl: webUrl(base, item['previewVideoUrl'])?.toString(),
          tags: ((item['tags'] as List<dynamic>?) ?? <dynamic>[spec.shortLabel])
              .map((dynamic e) => e.toString())
              .toList(),
          popularity:
              (item['popularity'] as num?)?.toInt() ?? (74 + (added % 20)),
        ),
      );
      added++;
    }
    return added;
  }

  /// Herhangi bir HTML dizin listesi veya ROM indirme sitesi sayfasindaki
  /// tum ROM dosya baglantilarini (`<a href="...">`) ayiklar.
  int _parseHtmlDirectory(
    String html,
    Uri baseUri,
    ExonPlatform? forcedPlatform,
  ) {
    int added = 0;
    final hrefRe = RegExp(
        r'''<a\b[^>]*?\bhref\s*=\s*(?:"([^"]+)"|'([^']+)'|([^\s>]+))''',
        caseSensitive: false);
    final baseMatch = RegExp(r'''<base\b[^>]*?href\s*=\s*["']([^"']+)["']''',
            caseSensitive: false)
        .firstMatch(html);
    final effective = webUrl(baseUri, baseMatch?[1]) ?? baseUri;
    for (final m in hrefRe.allMatches(html)) {
      final href = m[1] ?? m[2] ?? m[3] ?? '';
      if (href.startsWith('#')) continue;
      final resolved = webUrl(effective, href);
      if (resolved == null) continue;
      final name = fileForUrl(resolved);
      final plat = forcedPlatform ??
          detectPlatformSmart(name, contextUrl: resolved.toString());
      if (plat == ExonPlatform.atari &&
          resolved.host == 'buildbot.libretro.com' &&
          name.endsWith('.bin')) {
        added += _parseCustomJson([
          {
            'fileName': p.setExtension(name, '.a26'),
            'url': resolved.toString(),
            'developer': 'Libretro'
          }
        ], plat, baseUri);
        continue;
      }
      if (plat == null || !accepts(name, plat)) continue;
      added += _parseCustomJson([
        {
          'fileName': name,
          'url': resolved.toString(),
          'developer': resolved.host
        }
      ], plat, baseUri);
    }
    if (added == 0) {
      _log(
        'UYARI: Bu sayfada dogrudan indirilebilir ROM baglantisi (.nes/.sfc/.gba/.md/.a26/.chd/.iso/.zip) bulunamadi.',
        'warn',
      );
    }
    return added;
  }

  /// Archive.org uzerinde canli arama yapar ve eslesen koleksiyon/dosyalari kataloga ekler.
  Future<int> searchOnline(String text, {ExonPlatform? platform}) async {
    if (isScanning || text.trim().isEmpty) return 0;
    final sources = _sources
        .where((s) => s.kind == 'html' || s.kind == 'json' || s.kind == 'xml')
        .toList();
    int added = 0;
    for (final source in sources) {
      try {
        added +=
            await importFromUrl(source.url, forcedPlatform: source.platform);
      } catch (error) {
        _log('Kaynak güncellenemedi: ${source.name} — $error', 'err');
      }
    }
    if (_games.any((g) =>
        (g.isInstalled || g.isDownloadable) &&
        (platform == null || g.platform == platform) &&
        g.title.toLowerCase().contains(text.trim().toLowerCase()))) {
      return added;
    }
    return added + await searchArchiveOrgLive(text, platform: platform);
  }

  Future<int> searchArchiveOrgLive(String queryText,
      {ExonPlatform? platform}) async {
    final String q = queryText.trim();
    if (q.isEmpty || isScanning) return 0;
    _activeScans++;
    _log('Archive.org canli arama: "$q"', 'acc');
    try {
      final String platTerm = platform != null
          ? ' AND (${PlatformCatalog.byPlatform(platform).shortLabel} OR ${PlatformCatalog.byPlatform(platform).name})'
          : '';
      final Uri uri =
          Uri.https('archive.org', '/advancedsearch.php', <String, String>{
        'q':
            'title:($q)$platTerm AND mediatype:(software) AND (collection:(internetarcade) OR collection:(consolelivingroom) OR collection:(atari_2600_library) OR format:(ZIP))',
        'fl[]': 'identifier',
        'rows': '6',
        'output': 'json',
      });
      final http.Response res = await _http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 15));
      if (res.statusCode < 200 || res.statusCode >= 300) return 0;
      final Map<String, dynamic> data =
          jsonDecode(res.body) as Map<String, dynamic>;
      final List<dynamic> docs = ((data['response']
              as Map<String, dynamic>?)?['docs'] as List<dynamic>?) ??
          <dynamic>[];
      int totalAdded = 0;
      for (final dynamic d in docs) {
        if (d is! Map<String, dynamic>) continue;
        final String id = (d['identifier'] as String?) ?? '';
        if (id.isEmpty) continue;
        try {
          totalAdded += await importFromUrl(
            'https://archive.org/details/$id',
            forcedPlatform: platform,
          );
        } catch (error) {
          _log('Arşiv okunamadı ($id): $error', 'err');
        }
      }
      return totalAdded;
    } catch (error) {
      _log('Çevrimiçi arama başarısız: $error', 'err');
      return 0;
    } finally {
      _activeScans--;
      notifyListeners();
    }
  }

  static String _buildGameId(String platformDir, String cleanTitle) {
    final String slug = cleanTitle
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return '${platformDir}_${slug.isEmpty ? cleanTitle.hashCode.abs() : slug}';
  }

  static int? _extractYear(String text) {
    final RegExpMatch? m =
        RegExp(r'\b(19[789]\d|20[012]\d)\b').firstMatch(text);
    return m != null ? int.tryParse(m.group(1)!) : null;
  }

  static String _friendlySourceName(Uri uri) {
    if (uri.host == 'raw.githubusercontent.com' &&
        uri.path.startsWith('/retrobrews/')) {
      return 'RetroBrews • ${uri.pathSegments[1].split('-').first.toUpperCase()}';
    }
    final List<String> segs =
        uri.pathSegments.where((String s) => s.isNotEmpty).toList();
    if (segs.isNotEmpty) {
      String last = segs.last;
      try {
        last = Uri.decodeComponent(last);
      } catch (_) {}
      if (last.length > 2) return '${uri.host} / $last';
    }
    return uri.host;
  }

  static String _archiveIdentifier(Uri uri) {
    final List<String> segs = uri.pathSegments;
    for (final String marker in const <String>['details', 'download']) {
      final int idx = segs.indexOf(marker);
      if (idx >= 0 && idx + 1 < segs.length) return segs[idx + 1];
    }
    return segs.isNotEmpty ? segs.last : '';
  }

  static Uri _archiveMetadataUri(Uri uri) {
    final String id = _archiveIdentifier(uri);
    return Uri.parse('https://archive.org/metadata/$id');
  }
}

class HttpException implements Exception {
  const HttpException(this.message, {this.uri});
  final String message;
  final Uri? uri;
  @override
  String toString() => message;
}
