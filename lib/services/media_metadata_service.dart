import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../models/game.dart';
import 'storage_paths.dart';

/// Ceviri saglayici soyutlamasi (ornek: LibreTranslate / ozel proxy / yerel sozluk).
/// Basarisiz olursa null dondurur ve boru hatti sessizce orijinal metne duser.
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

/// Medya & Metadata Boru Hatti (`/media/{platform}/{game_id}/`).
/// 1) Kapak (cover.jpg) + Genis Hero Banner (hero.jpg)
/// 2) Oyun bilgisi (meta.json) + Turkce ceviri onbellegi (meta_tr.json)
/// 3) Oyun ici video onizlemesi (preview.mp4) — yoksa akici hero gorseline duser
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

  Future<GameMediaCache> hydrateGameMedia(
    GameEntry game, {
    required String languageCode,
    bool allowVideoDownload = true,
  }) async {
    final Directory dir = _paths.mediaDirFor(game.platform, game.id);
    await dir.create(recursive: true);

    final File metaFile = File(p.join(dir.path, 'meta.json'));
    final File trCacheFile = File(p.join(dir.path, 'meta_tr.json'));
    final File coverFile = File(p.join(dir.path, 'cover.jpg'));
    final File heroFile = File(p.join(dir.path, 'hero.jpg'));
    final File videoFile = File(p.join(dir.path, 'preview.mp4'));

    // Orijinal metadata her zaman ayri dosyada korunur (ceviri ile karismaz).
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

    if (localCover == null && game.coverUrl != null) {
      localCover = await _downloadIfReachable(game.coverUrl!, coverFile);
    }
    if (localHero == null && game.heroUrl != null) {
      localHero = await _downloadIfReachable(game.heroUrl!, heroFile);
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
      } catch (_) {
        // Bozuk onbellek varsa yeniden dene
      }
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
      final http.Response res =
          await _http.get(Uri.parse(url)).timeout(const Duration(seconds: 12));
      if (res.statusCode >= 200 && res.statusCode < 300 && res.bodyBytes.isNotEmpty) {
        await target.writeAsBytes(res.bodyBytes, flush: true);
        return target.path;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
