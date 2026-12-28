import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../models/game.dart';
import '../models/platform_core.dart';
import 'storage_paths.dart';

abstract interface class TranslationProvider {
  Future<String?> translateToTurkish(String sourceText);
}

class HttpTranslationProvider implements TranslationProvider {
  HttpTranslationProvider({
    required this.endpointUrl,
    this.apiKey,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  final String endpointUrl;
  final String? apiKey;
  final http.Client _http;

  @override
  Future<String?> translateToTurkish(String sourceText) async {
    if (sourceText.trim().isEmpty) return null;
    try {
      final http.Response res = await _http
          .post(
            Uri.parse(endpointUrl),
            headers: <String, String>{'Content-Type': 'application/json'},
            body: jsonEncode(<String, dynamic>{
              'q': sourceText,
              'source': 'auto',
              'target': 'tr',
              'format': 'text',
              if (apiKey != null && apiKey!.isNotEmpty) 'api_key': apiKey,
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final Map<String, dynamic> data =
          jsonDecode(res.body) as Map<String, dynamic>;
      final String? translated = data['translatedText'] as String?;
      return (translated != null && translated.trim().isNotEmpty)
          ? translated.trim()
          : null;
    } catch (_) {
      return null;
    }
  }
}

/// Gercek kapak, hero, ekran goruntusu ve Turkce metadata onbellek boru hatti.
/// `/media/{platform}/{game_id}/` altinda:
/// - `cover.png` (oyunun kendi coverUrl'i veya resmi libretro-thumbnails Named_Boxarts)
/// - `hero.png`  (oyunun kendi heroUrl'i veya resmi libretro-thumbnails Named_Snaps)
/// - `preview.mp4` (tanimliysa video onizleme)
/// - `meta.json` & `meta_tr.json` (orijinal ve Turkce ceviri onbellegi)
class MediaMetadataService {
  MediaMetadataService({
    required StoragePaths paths,
    TranslationProvider? translator,
    http.Client? httpClient,
  })  : _paths = paths,
        _translator = translator,
        _http = httpClient ?? http.Client();

  final StoragePaths _paths;
  final TranslationProvider? _translator;
  final http.Client _http;
  final Set<String> _inFlight = <String>{};
  final _attempted = <String, DateTime>{};
  final _indices = <String, Future<List<String>>>{};
  final _waiting = Queue<Completer<void>>();
  int _running = 0;
  final Map<String, List<String>> _repoTreeIndex = <String, List<String>>{};

  static String _normMatchKey(String s) {
    return s
        .toLowerCase()
        .replaceAll(RegExp(r'\.[a-z0-9]{2,4}$'), '')
        .replaceAll(RegExp(r'\s*\([^)]*\)'), '')
        .replaceAll(RegExp(r'\s*\[[^\]]*\]'), '')
        .replaceAll(RegExp(r', the$'), '')
        .replaceFirst(RegExp(r'^the '), '')
        .replaceFirst(RegExp(r'[_ ]+[jue][_ ]+t[-+_ ].*$'), '')
        .replaceAll('&', 'and')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '');
  }

  /// Resmi libretro-thumbnails GitHub reposunun gercek dosya indeksini indirip
  /// `/media/_index/{repo}.json` altinda onbellekler; boylece `(World 920513)`
  /// gibi bolge/surum ekleri olan gercek kapak/ekran goruntuleri %100 eslesir.
  Future<List<String>> _loadRepoIndex(String repo) => _indices.putIfAbsent(
      repo,
      () => _fetchIndex(repo).whenComplete(() {
            _indices.remove(repo);
          }));
  Future<List<String>> _fetchIndex(String repo) async {
    if (_repoTreeIndex.containsKey(repo)) return _repoTreeIndex[repo]!;
    final Directory idxDir = Directory(p.join(_paths.mediaRoot.path, '_index'));
    final File idxFile = File(p.join(idxDir.path, '$repo.json'));
    if (await idxFile.exists()) {
      try {
        final List<dynamic> decoded =
            jsonDecode(await idxFile.readAsString()) as List<dynamic>;
        final List<String> list =
            decoded.map((dynamic e) => e.toString()).toList();
        _repoTreeIndex[repo] = list;
        return list;
      } catch (_) {}
    }

    try {
      final http.Response res = await _http.get(
        Uri.parse(
          'https://api.github.com/repos/libretro-thumbnails/$repo/git/trees/master?recursive=1',
        ),
        headers: const <String, String>{
          'User-Agent': 'ExonCore/0.2.12 (MediaIndex)',
          'Accept': 'application/vnd.github+json',
        },
      ).timeout(const Duration(seconds: 12));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final Map<String, dynamic> body =
            jsonDecode(res.body) as Map<String, dynamic>;
        final List<dynamic> tree =
            (body['tree'] as List<dynamic>?) ?? <dynamic>[];
        final List<String> pngPaths = <String>[];
        for (final dynamic item in tree) {
          final String pathStr =
              (item as Map<String, dynamic>)['path'] as String? ?? '';
          if ((pathStr.startsWith('Named_Boxarts/') ||
                  pathStr.startsWith('Named_Snaps/')) &&
              pathStr.endsWith('.png')) {
            pngPaths.add(pathStr);
          }
        }
        _repoTreeIndex[repo] = pngPaths;
        await idxDir.create(recursive: true);
        await idxFile.writeAsString(jsonEncode(pngPaths), flush: true);
        return pngPaths;
      }
    } catch (_) {}
    return const <String>[];
  }

  static const storeArtRepos = <String, String>{
    'amiga-500': 'Commodore_-_Amiga',
    'amstrad-cpc': 'Amstrad_-_CPC',
    'amstrad-gx4000': 'Amstrad_-_GX4000',
    'atari-2600': 'Atari_-_2600',
    'atari-5200-supersystem': 'Atari_-_5200',
    'atari-7800-prosystem': 'Atari_-_7800',
    'atari-800': 'Atari_-_8-bit_Family',
    'atari-jaguar': 'Atari_-_Jaguar',
    'atari-lynx': 'Atari_-_Lynx',
    'atari-st': 'Atari_-_ST',
    'capcom-play-system': 'FBNeo_-_Arcade_Games',
    'capcom-play-system-2': 'FBNeo_-_Arcade_Games',
    'capcom-play-system-3': 'FBNeo_-_Arcade_Games',
    'casio-loopy': 'Casio_-_Loopy',
    'casio-pv1000': 'Casio_-_PV-1000',
    'colecovision': 'Coleco_-_ColecoVision',
    'commodore-64': 'Commodore_-_64',
    'commodore-pet': 'Commodore_-_PET',
    'commodore-plus4-c16': 'Commodore_-_Plus-4',
    'commodore-vic20': 'Commodore_-_VIC-20',
    'dreamcast': 'Sega_-_Dreamcast',
    'emerson-arcadia-2001': 'Emerson_-_Arcadia_2001',
    'entex-adventure-vision': 'Entex_-_Adventure_Vision',
    'epoch-super-cassette-vision': 'Epoch_-_Super_Cassette_Vision',
    'fairchild-channel-f': 'Fairchild_-_Channel_F',
    'funtech-super-acan': 'Funtech_-_Super_Acan',
    'game-gear': 'Sega_-_Game_Gear',
    'gameboy': 'Nintendo_-_Game_Boy',
    'gameboy-advance': 'Nintendo_-_Game_Boy_Advance',
    'gameboy-color': 'Nintendo_-_Game_Boy_Color',
    'gamecube': 'Nintendo_-_GameCube',
    'gamepark-gp32': 'GamePark_-_GP32',
    'gce-vectrex': 'GCE_-_Vectrex',
    'hartung-game-master': 'Hartung_-_Game_Master',
    'intellivision': 'Mattel_-_Intellivision',
    'magnavox-odyssey-2': 'Magnavox_-_Odyssey2',
    'mame-037b11': 'FBNeo_-_Arcade_Games',
    'microsoft-xbox': 'Microsoft_-_Xbox',
    'msx-2': 'Microsoft_-_MSX2',
    'msx-computer': 'Microsoft_-_MSX',
    'neo-geo-pocket': 'SNK_-_Neo_Geo_Pocket',
    'neo-geo-pocket-color': 'SNK_-_Neo_Geo_Pocket_Color',
    'nintendo': 'Nintendo_-_Nintendo_Entertainment_System',
    'nintendo-3ds': 'Nintendo_-_Nintendo_3DS',
    'nintendo-64': 'Nintendo_-_Nintendo_64',
    'nintendo-ds': 'Nintendo_-_Nintendo_DS',
    'nintendo-famicom-disk-system': 'Nintendo_-_Family_Computer_Disk_System',
    'nintendo-pokemon-mini': 'Nintendo_-_Pokemon_Mini',
    'nintendo-virtual-boy': 'Nintendo_-_Virtual_Boy',
    'nintendo-wii': 'Nintendo_-_Wii',
    'philips-videopac': 'Philips_-_Videopac',
    'playstation': 'Sony_-_PlayStation',
    'playstation-2': 'Sony_-_PlayStation_2',
    'playstation-portable': 'Sony_-_PlayStation_Portable',
    'rca-studio-ii': 'RCA_-_Studio_II',
    'sega-32x': 'Sega_-_32X',
    'sega-genesis': 'Sega_-_Mega_Drive_-_Genesis',
    'sega-master-system': 'Sega_-_Master_System_-_Mark_III',
    'sega-pico': 'Sega_-_PICO',
    'sega-saturn': 'Sega_-_Saturn',
    'sega-sg1000': 'Sega_-_SG-1000',
    'sharp-x68000': 'Sharp_-_X68000',
    'sinclair-zx81': 'Sinclair_-_ZX_81',
    'snk-neo-geo': 'SNK_-_Neo_Geo',
    'sufami-turbo': 'Nintendo_-_Sufami_Turbo',
    'super-grafx': 'NEC_-_PC_Engine_SuperGrafx',
    'super-nintendo': 'Nintendo_-_Super_Nintendo_Entertainment_System',
    'thomson-mo5': 'Thomson_-_MOTO',
    'tiger-game-com': 'Tiger_-_Game.com',
    'turbografx-16': 'NEC_-_PC_Engine_-_TurboGrafx_16',
    'vtech-creativision': 'VTech_-_CreatiVision',
    'vtech-v-smile': 'VTech_-_V.Smile',
    'watara-supervision': 'Watara_-_Supervision',
    'wonderswan': 'Bandai_-_WonderSwan',
    'zx-spectrum': 'Sinclair_-_ZX_Spectrum',
  };

  // Build one lookup per visible platform, sharing on-disk indices with the library.
  final _storeIndexes = <String, Future<Map<String, String>>>{};
  final _retryArtAfter = <String, DateTime>{};

  Future<Map<String, String>> _storeIndex(String repo) async {
    final paths = await _loadRepoIndex(repo);
    if (paths.isEmpty) {
      _retryArtAfter[repo] = DateTime.now().add(const Duration(minutes: 5));
      _storeIndexes.remove(repo);
      return {};
    }
    final result = <String, String>{};
    for (final path in paths) {
      if (!path.startsWith('Named_Boxarts/') &&
          !path.startsWith('Named_Snaps/')) {
        continue;
      }
      if (!path.endsWith('.png')) continue;
      final name = path.substring(path.indexOf('/') + 1, path.length - 4);
      final key = _normMatchKey(name);
      if (key.isEmpty) continue;
      for (final k in ['=${name.toLowerCase()}', key]) {
        final prev = result[k];
        if (prev == null ||
            (prev.startsWith('Named_Snaps/') &&
                path.startsWith('Named_Boxarts/'))) {
          result[k] = path;
        }
      }
    }
    return result;
  }

  Future<String?> storeArt(String slug, String title) async {
    final repo = storeArtRepos[slug];
    if (repo == null ||
        (_retryArtAfter[repo]?.isAfter(DateTime.now()) ?? false)) {
      return null;
    }
    final index = _storeIndexes.remove(repo) ?? _storeIndex(repo);
    _storeIndexes[repo] = index;
    if (_storeIndexes.length > 5) {
      final oldest = _storeIndexes.keys.first;
      _storeIndexes.remove(oldest);
      _repoTreeIndex.remove(oldest);
    }
    final entries = await index;
    final path = entries['=${title.trim().toLowerCase()}'] ??
        entries[_normMatchKey(title)];
    if (path == null) return null;
    return Uri.https('raw.githubusercontent.com',
            '/libretro-thumbnails/$repo/master/$path')
        .toString();
  }

  Future<String?> _findIndexedRawUrl(
    ExonPlatform platform,
    String title,
    String folderPrefix,
  ) async {
    final String? repo = _libretroThumbRepos[platform];
    if (repo == null) return null;
    final List<String> paths = await _loadRepoIndex(repo);
    if (paths.isEmpty) return null;
    final key = _normMatchKey(title);
    final target = key == 'gangdishaoniantraysiach' ? 'traysia' : key;
    if (target.length < 2) return null;

    String? bestExact;
    String? bestContains;
    for (final String pathStr in paths) {
      if (!pathStr.startsWith(folderPrefix)) continue;
      final String fileName = pathStr.substring(folderPrefix.length);
      final String norm = _normMatchKey(fileName);
      if (norm == target) {
        bestExact = pathStr;
        if (fileName.contains('(World') || fileName.contains('(USA')) {
          break;
        }
      } else if (bestContains == null &&
          target.length >= 5 &&
          norm.length >= 5 &&
          (norm.startsWith(target) || target.startsWith(norm))) {
        bestContains = pathStr;
      }
    }
    final String? chosen = bestExact ?? bestContains;
    if (chosen == null) return null;
    final String fileName = chosen.substring(folderPrefix.length);
    return 'https://raw.githubusercontent.com/libretro-thumbnails/$repo/master/$folderPrefix${Uri.encodeComponent(fileName)}';
  }

  static const Map<ExonPlatform, String> _libretroThumbRepos =
      <ExonPlatform, String>{
    ExonPlatform.atari: 'Atari_-_2600',
    ExonPlatform.c64: 'Commodore_-_64',
    ExonPlatform.nes: 'Nintendo_-_Nintendo_Entertainment_System',
    ExonPlatform.snes: 'Nintendo_-_Super_Nintendo_Entertainment_System',
    ExonPlatform.gba: 'Nintendo_-_Game_Boy_Advance',
    ExonPlatform.genesis: 'Sega_-_Mega_Drive_-_Genesis',
    ExonPlatform.ps1: 'Sony_-_PlayStation',
    ExonPlatform.psp: 'Sony_-_PlayStation_Portable',
    ExonPlatform.arcade: 'FBNeo_-_Arcade_Games',
  };

  /// Libretro-thumbnails dosya adlandirma kurali (&*/:`<>?\|" -> _).
  static String _sanitizeThumbnailName(String name) {
    return name.replaceAll(RegExp(r'[&*/:`<>?\\|"]'), '_').trim();
  }

  static List<String> _candidateBoxartUrls(GameEntry game) {
    final List<String> urls = <String>[];
    // Archive.org tapinak/sutun varsayilan ikonu ASLA kapak olarak kullanilmaz
    if (game.coverUrl != null &&
        game.coverUrl!.isNotEmpty &&
        !game.coverUrl!.contains('archive.org/services/img')) {
      urls.add(game.coverUrl!);
    }
    final String? repo = _libretroThumbRepos[game.platform];
    if (repo != null) {
      final String baseFile = game.fileName.replaceFirst(
        RegExp(r'\.[a-zA-Z0-9]{1,4}$'),
        '',
      );
      final List<String> candidates = <String>[
        _sanitizeThumbnailName(baseFile),
        '${_sanitizeThumbnailName(game.title)} (USA)',
        '${_sanitizeThumbnailName(game.title)} (World)',
        '${_sanitizeThumbnailName(game.title)} (USA, Europe)',
        '${_sanitizeThumbnailName(game.title)} (Europe)',
        _sanitizeThumbnailName(game.title),
      ];
      for (final String c in candidates.toSet()) {
        if (c.isEmpty) continue;
        urls.add(
          'https://raw.githubusercontent.com/libretro-thumbnails/$repo/master/Named_Boxarts/${Uri.encodeComponent('$c.png')}',
        );
      }
    }
    return urls;
  }

  static List<String> _candidateHeroUrls(GameEntry game) {
    final List<String> urls = <String>[];
    if (game.heroUrl != null && game.heroUrl!.isNotEmpty) {
      urls.add(game.heroUrl!);
    }
    final String? repo = _libretroThumbRepos[game.platform];
    if (repo != null) {
      final String baseFile = game.fileName.replaceFirst(
        RegExp(r'\.[a-zA-Z0-9]{1,4}$'),
        '',
      );
      final List<String> candidates = <String>[
        _sanitizeThumbnailName(baseFile),
        '${_sanitizeThumbnailName(game.title)} (USA)',
        '${_sanitizeThumbnailName(game.title)} (World)',
        _sanitizeThumbnailName(game.title),
      ];
      for (final String c in candidates.toSet()) {
        if (c.isEmpty) continue;
        urls.add(
          'https://raw.githubusercontent.com/libretro-thumbnails/$repo/master/Named_Snaps/${Uri.encodeComponent('$c.png')}',
        );
      }
    }
    return urls;
  }

  /// Arka planda ayni oyun icin cift istek atmadan medya + metadata yukler.
  Future<GameMediaCache?> hydrateIfNeeded(
    GameEntry game, {
    required String languageCode,
    bool allowVideoDownload = true,
  }) async {
    if (_inFlight.contains(game.id) ||
        (_attempted[game.id]?.isAfter(DateTime.now()) ?? false)) {
      return null;
    }
    _inFlight.add(game.id);
    if (_running >= 4) {
      final wait = Completer<void>();
      _waiting.add(wait);
      await wait.future;
    } else {
      _running++;
    }
    try {
      final GameMediaCache cache = await hydrateGameMedia(
        game,
        languageCode: languageCode,
        allowVideoDownload: allowVideoDownload,
      );
      _attempted[game.id] = DateTime.now().add(Duration(
          minutes: cache.localCoverPath == null || cache.localHeroPath == null
              ? 5
              : 1440));
      return cache;
    } catch (error) {
      debugPrint('Medya yüklenemedi: ${game.id}: $error');
      _attempted[game.id] = DateTime.now().add(const Duration(minutes: 2));
      return null;
    } finally {
      if (_waiting.isNotEmpty) {
        _waiting.removeFirst().complete();
      } else {
        _running--;
      }
      _inFlight.remove(game.id);
    }
  }

  Future<GameMediaCache> hydrateGameMedia(
    GameEntry game, {
    required String languageCode,
    bool allowVideoDownload = true,
  }) async {
    final Directory dir = _paths.mediaDirFor(game.platform, game.id);
    await dir.create(recursive: true);

    final File metaFile = File(p.join(dir.path, 'meta.json'));
    final File trCacheFile = File(p.join(dir.path, 'meta_tr.json'));
    final File coverFile = File(p.join(dir.path, 'cover.png'));
    final File heroFile = File(p.join(dir.path, 'hero.png'));
    final File videoFile = File(p.join(dir.path, 'preview.mp4'));

    if (!await metaFile.exists()) {
      await metaFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(<String, dynamic>{
          'id': game.id,
          'title': game.title,
          'genre': game.genre,
          'year': game.year,
          'developer': game.developer,
          'description': game.originalDescription,
        }),
        flush: true,
      );
    }

    String? localCover = await _cachedImage(coverFile);
    String? localHero = await _cachedImage(heroFile);
    String? localVideo = await videoFile.exists() ? videoFile.path : null;

    if (localCover == null &&
        game.coverUrl != null &&
        !game.coverUrl!.contains('archive.org/services/img')) {
      localCover = await _downloadIfReachable(game.coverUrl!, coverFile);
    }
    if (localCover != null &&
        game.coverUrl != null &&
        game.coverUrl == game.heroUrl) {
      localHero = localCover;
    }
    if (localHero == null && game.heroUrl != null) {
      localHero = await _downloadIfReachable(game.heroUrl!, heroFile);
    }
    if (localCover == null) {
      final String? indexedCover = await _findIndexedRawUrl(
        game.platform,
        game.title,
        'Named_Boxarts/',
      );
      if (indexedCover != null) {
        localCover = await _downloadIfReachable(indexedCover, coverFile);
      }
    }
    // Archive software items often include an actual cover screenshot.
    final origin = Uri.tryParse(game.downloadUrl ?? '');
    if (localCover == null &&
        origin?.host == 'archive.org' &&
        origin!.pathSegments.length == 3 &&
        origin.pathSegments.first == 'download' &&
        p.basenameWithoutExtension(origin.pathSegments.last).toLowerCase() ==
            p.basenameWithoutExtension(origin.pathSegments[1]).toLowerCase()) {
      localCover = await _downloadIfReachable(
          origin.resolve('00_coverscreenshot.png').toString(), coverFile);
    }
    if (localCover == null) {
      for (final String url in _candidateBoxartUrls(game)) {
        if (url == game.coverUrl) continue;
        localCover = await _downloadIfReachable(url, coverFile);
        if (localCover != null) break;
      }
    }
    if (localHero == null) {
      final String? indexedHero = await _findIndexedRawUrl(
        game.platform,
        game.title,
        'Named_Snaps/',
      );
      if (indexedHero != null) {
        localHero = await _downloadIfReachable(indexedHero, heroFile);
      }
    }
    if (localHero == null) {
      for (final String url in _candidateHeroUrls(game)) {
        if (url == game.heroUrl) continue;
        localHero = await _downloadIfReachable(url, heroFile);
        if (localHero != null) break;
      }
    }
    if (allowVideoDownload &&
        localVideo == null &&
        game.previewVideoUrl != null) {
      localVideo = await _downloadIfReachable(game.previewVideoUrl!, videoFile);
    }

    String? trDesc;
    if (languageCode == 'tr') {
      trDesc = await _loadOrTranslateTurkish(
        trCacheFile: trCacheFile,
        originalText: game.originalDescription,
      );
    }

    return GameMediaCache(
      localCoverPath: localCover ?? localHero,
      localHeroPath: localHero ?? localCover,
      localVideoPath: localVideo,
      translatedDescriptionTr: trDesc,
      developer: game.developer,
      lastSyncedAt: DateTime.now(),
    );
  }

  Future<String?> _loadOrTranslateTurkish({
    required File trCacheFile,
    required String originalText,
  }) async {
    if (await trCacheFile.exists()) {
      try {
        final Map<String, dynamic> cached =
            jsonDecode(await trCacheFile.readAsString())
                as Map<String, dynamic>;
        if (cached['source'] == originalText &&
            cached['descriptionTr'] is String &&
            (cached['descriptionTr'] as String).isNotEmpty) {
          return cached['descriptionTr'] as String;
        }
      } catch (_) {}
    }

    if (_translator == null || originalText.trim().isEmpty) return null;
    final String? translated =
        await _translator.translateToTurkish(originalText);
    if (translated != null && translated.isNotEmpty) {
      await trCacheFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(<String, dynamic>{
          'source': originalText,
          'descriptionTr': translated,
          'cachedAt': DateTime.now().toIso8601String(),
        }),
        flush: true,
      );
      return translated;
    }
    return null;
  }

  static bool _image(List<int> b) =>
      b.length >= 12 &&
      (listEquals(b.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]) ||
          (b[0] == 255 && b[1] == 216 && b[2] == 255) ||
          String.fromCharCodes(b.take(3)) == 'GIF' ||
          String.fromCharCodes(b.sublist(8, 12)) == 'WEBP');
  Future<String?> _cachedImage(File file) async {
    if (!await file.exists()) return null;
    final handle = await file.open();
    try {
      return _image(await handle.read(12)) ? file.path : null;
    } finally {
      await handle.close();
    }
  }

  Future<String?> _downloadIfReachable(String url, File target) async {
    try {
      final http.Response res = await _http.get(
        Uri.parse(url),
        headers: const <String, String>{
          'User-Agent': 'ExonCore/0.2.12 (MediaCache)',
        },
      ).timeout(const Duration(seconds: 8));
      if (res.statusCode >= 200 &&
          res.statusCode < 300 &&
          (target.path.endsWith('.mp4')
              ? res.bodyBytes.length > 256
              : _image(res.bodyBytes))) {
        await target.writeAsBytes(res.bodyBytes, flush: true);
        return target.path;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
