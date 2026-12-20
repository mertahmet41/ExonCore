import 'dart:convert';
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
  final Set<String> _attempted = <String>{};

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
    if (_inFlight.contains(game.id) || _attempted.contains(game.id)) {
      return null;
    }
    _inFlight.add(game.id);
    try {
      final GameMediaCache cache = await hydrateGameMedia(
        game,
        languageCode: languageCode,
        allowVideoDownload: allowVideoDownload,
      );
      _attempted.add(game.id);
      return cache;
    } finally {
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

    String? localCover = await coverFile.exists() ? coverFile.path : null;
    String? localHero = await heroFile.exists() ? heroFile.path : null;
    String? localVideo = await videoFile.exists() ? videoFile.path : null;

    if (localCover == null) {
      for (final String url in _candidateBoxartUrls(game)) {
        localCover = await _downloadIfReachable(url, coverFile);
        if (localCover != null) break;
      }
    }
    if (localHero == null) {
      for (final String url in _candidateHeroUrls(game)) {
        localHero = await _downloadIfReachable(url, heroFile);
        if (localHero != null) break;
      }
    }
    if (allowVideoDownload && localVideo == null && game.previewVideoUrl != null) {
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
      localCoverPath: localCover,
      localHeroPath: localHero,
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
            jsonDecode(await trCacheFile.readAsString()) as Map<String, dynamic>;
        if (cached['source'] == originalText &&
            cached['descriptionTr'] is String &&
            (cached['descriptionTr'] as String).isNotEmpty) {
          return cached['descriptionTr'] as String;
        }
      } catch (_) {}
    }

    if (_translator == null || originalText.trim().isEmpty) return null;
    final String? translated = await _translator.translateToTurkish(originalText);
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

  Future<String?> _downloadIfReachable(String url, File target) async {
    try {
      final http.Response res = await _http.get(
        Uri.parse(url),
        headers: const <String, String>{
          'User-Agent': 'ExonCore/0.1.3 (MediaCache)',
        },
      ).timeout(const Duration(seconds: 8));
      if (res.statusCode >= 200 &&
          res.statusCode < 300 &&
          res.bodyBytes.length > 256) {
        await target.writeAsBytes(res.bodyBytes, flush: true);
        return target.path;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
