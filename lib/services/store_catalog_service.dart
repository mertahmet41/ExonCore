import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/game.dart';
import '../models/platform_core.dart';

enum StoreSortBy {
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
    required this.isArchiveOrg,
    this.gameCount = 0,
    this.lastSyncedAt,
    this.lastError,
  });

  final String id;
  final String name;
  final String url;
  final bool isArchiveOrg;
  final int gameCount;
  final DateTime? lastSyncedAt;
  final String? lastError;
}

/// Magaza anlik arama, filtreleme, No-Intro ad temizleme ve
/// Archive.org / JSON katalog URL tarayici servisi.
class StoreCatalogService extends ChangeNotifier {
  StoreCatalogService({http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final http.Client _http;
  final List<GameEntry> _games = <GameEntry>[];
  final List<CatalogSource> _sources = <CatalogSource>[];
  StoreQuery _query = const StoreQuery();

  List<GameEntry> get allGames => List<GameEntry>.unmodifiable(_games);
  List<CatalogSource> get sources => List<CatalogSource>.unmodifiable(_sources);
  StoreQuery get query => _query;

  /// No-Intro / GoodTools / Redump etiketlerini temizler.
  /// Orn: "Pixel Knight Saga (USA) (Rev 1) [!].nes" -> "Pixel Knight Saga"
  static String cleanRomTitle(String rawFilename) {
    String base = rawFilename.replaceFirst(RegExp(r'\.[a-zA-Z0-9]{1,4}$'), '');
    base = base.replaceAll(RegExp(r'\s*\([^)]*\)'), '');
    base = base.replaceAll(RegExp(r'\s*\[[^\]]*\]'), '');
    base = base.replaceAll('_', ' ').replaceAll(RegExp(r'\s{2,}'), ' ');
    return base.trim();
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

  void updateGameEntry(GameEntry updated) {
    final int idx = _games.indexWhere((GameEntry g) => g.id == updated.id);
    if (idx >= 0) {
      _games[idx] = updated;
      notifyListeners();
    }
  }

  /// Anlik arama (isim, platform adi/kisaltmasi, tur, etiket) + filtre + siralama.
  List<GameEntry> filteredGames([StoreQuery? override]) {
    final StoreQuery q = override ?? _query;
    final String needle = q.searchText.trim().toLowerCase();

    final List<GameEntry> out = _games.where((GameEntry g) {
      if (q.platform != null && g.platform != q.platform) return false;
      if (q.genre != null &&
          q.genre!.isNotEmpty &&
          g.genre.toLowerCase() != q.genre!.toLowerCase()) {
        return false;
      }
      if (q.year != null && g.year != q.year) return false;
      if (q.onlyDownloadable && !g.isDownloadable) return false;

      if (needle.isNotEmpty) {
        final PlatformSpec spec = PlatformCatalog.byPlatform(g.platform);
        final bool matchTitle = g.title.toLowerCase().contains(needle);
        final bool matchPlatform = spec.name.toLowerCase().contains(needle) ||
            spec.shortLabel.toLowerCase().contains(needle);
        final bool matchGenre = g.genre.toLowerCase().contains(needle);
        final bool matchTag = g.tags.any(
          (String t) => t.toLowerCase().contains(needle),
        );
        if (!matchTitle && !matchPlatform && !matchGenre && !matchTag) {
          return false;
        }
      }
      return true;
    }).toList();

    switch (q.sortBy) {
      case StoreSortBy.popularity:
        out.sort((GameEntry a, GameEntry b) => b.popularity.compareTo(a.popularity));
      case StoreSortBy.newestYear:
        out.sort((GameEntry a, GameEntry b) => b.year.compareTo(a.year));
      case StoreSortBy.titleAsc:
        out.sort((GameEntry a, GameEntry b) => a.title.compareTo(b.title));
    }
    return out;
  }

  /// Archive.org koleksiyon URL'sini veya uyumlu JSON katalog URL'sini tarar.
  Future<int> importFromUrl(String rawUrl) async {
    final Uri? uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw const FormatException('Gecerli bir HTTP/HTTPS katalog URL adresi girin.');
    }

    final bool isArchive = uri.host.contains('archive.org');
    final Uri fetchUri = isArchive ? _archiveMetadataUri(uri) : uri;

    final http.Response res =
        await _http.get(fetchUri).timeout(const Duration(seconds: 20));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException(
        'Katalog kaynagina erisilemedi (HTTP ${res.statusCode}).',
        uri: fetchUri,
      );
    }

    final dynamic decoded = jsonDecode(res.body);
    int addedCount = 0;

    if (isArchive && decoded is Map<String, dynamic>) {
      final String identifier = _archiveIdentifier(uri);
      final List<dynamic> files = (decoded['files'] as List<dynamic>?) ?? <dynamic>[];
      for (final dynamic f in files) {
        if (f is! Map<String, dynamic>) continue;
        final String name = (f['name'] as String?) ?? '';
        final PlatformSpec? spec = PlatformCatalog.detectFromFilename(name);
        if (spec == null) continue;
        final String title = cleanRomTitle(name);
        if (title.isEmpty) continue;
        final String id = '${spec.dirName}_${title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}';
        if (_games.any((GameEntry g) => g.id == id)) continue;

        final int size = int.tryParse('${f['size'] ?? 0}') ?? 0;
        _games.add(
          GameEntry(
            id: id,
            title: title,
            platform: spec.platform,
            genre: 'Klasik',
            year: 1990,
            sizeBytes: size,
            fileName: name,
            originalDescription: 'Archive.org koleksiyonundan otomatik eslestirildi.',
            downloadUrl: 'https://archive.org/download/$identifier/${Uri.encodeComponent(name)}',
            tags: <String>[spec.shortLabel, 'Archive.org'],
          ),
        );
        addedCount++;
      }
    } else if (decoded is Map<String, dynamic> && decoded['games'] is List) {
      for (final dynamic item in decoded['games'] as List<dynamic>) {
        if (item is! Map<String, dynamic>) continue;
        final String fileName = (item['fileName'] as String?) ?? '';
        final PlatformSpec? spec = PlatformCatalog.detectFromFilename(fileName);
        if (spec == null) continue;
        final String id = (item['id'] as String?) ??
            '${spec.dirName}_${cleanRomTitle(fileName).toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}';
        if (_games.any((GameEntry g) => g.id == id)) continue;

        _games.add(
          GameEntry(
            id: id,
            title: (item['title'] as String?) ?? cleanRomTitle(fileName),
            platform: spec.platform,
            genre: (item['genre'] as String?) ?? 'Klasik',
            year: (item['year'] as num?)?.toInt() ?? 1990,
            sizeBytes: (item['sizeBytes'] as num?)?.toInt() ?? 0,
            fileName: fileName,
            originalDescription: (item['description'] as String?) ?? '',
            developer: (item['developer'] as String?) ?? 'Bilinmiyor',
            downloadUrl: item['downloadUrl'] as String?,
            expectedSha256: item['sha256'] as String?,
            coverUrl: item['coverUrl'] as String?,
            heroUrl: item['heroUrl'] as String?,
            previewVideoUrl: item['previewVideoUrl'] as String?,
            tags: ((item['tags'] as List<dynamic>?) ?? <dynamic>[])
                .map((dynamic e) => e.toString())
                .toList(),
          ),
        );
        addedCount++;
      }
    }

    _sources.add(
      CatalogSource(
        id: 'src_${DateTime.now().millisecondsSinceEpoch}',
        name: uri.host,
        url: rawUrl.trim(),
        isArchiveOrg: isArchive,
        gameCount: addedCount,
        lastSyncedAt: DateTime.now(),
      ),
    );
    notifyListeners();
    return addedCount;
  }

  static String _archiveIdentifier(Uri uri) {
    final List<String> segs = uri.pathSegments;
    final int idx = segs.indexOf('details');
    if (idx >= 0 && idx + 1 < segs.length) return segs[idx + 1];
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
