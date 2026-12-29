import 'platform_core.dart';

/// Oyun medya ve ceviri onbellek durumu (`/media/{platform}/{game_id}/`).
class GameMediaCache {
  const GameMediaCache({
    this.localCoverPath,
    this.localHeroPath,
    this.localVideoPath,
    this.translatedDescriptionTr,
    this.translatedGenreTr,
    this.developer,
    this.lastSyncedAt,
  });

  final String? localCoverPath;
  final String? localHeroPath;
  final String? localVideoPath;
  final String? translatedDescriptionTr;
  final String? translatedGenreTr;
  final String? developer;
  final DateTime? lastSyncedAt;

  GameMediaCache copyWith({
    String? localCoverPath,
    String? localHeroPath,
    String? localVideoPath,
    String? translatedDescriptionTr,
    String? translatedGenreTr,
    String? developer,
    DateTime? lastSyncedAt,
  }) {
    return GameMediaCache(
      localCoverPath: localCoverPath ?? this.localCoverPath,
      localHeroPath: localHeroPath ?? this.localHeroPath,
      localVideoPath: localVideoPath ?? this.localVideoPath,
      translatedDescriptionTr:
          translatedDescriptionTr ?? this.translatedDescriptionTr,
      translatedGenreTr: translatedGenreTr ?? this.translatedGenreTr,
      developer: developer ?? this.developer,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'localCoverPath': localCoverPath,
        'localHeroPath': localHeroPath,
        'localVideoPath': localVideoPath,
        'translatedDescriptionTr': translatedDescriptionTr,
        'translatedGenreTr': translatedGenreTr,
        'developer': developer,
        'lastSyncedAt': lastSyncedAt?.toIso8601String(),
      };

  factory GameMediaCache.fromJson(Map<String, dynamic> json) {
    return GameMediaCache(
      localCoverPath: json['localCoverPath'] as String?,
      localHeroPath: json['localHeroPath'] as String?,
      localVideoPath: json['localVideoPath'] as String?,
      translatedDescriptionTr: json['translatedDescriptionTr'] as String?,
      translatedGenreTr: json['translatedGenreTr'] as String?,
      developer: json['developer'] as String?,
      lastSyncedAt: json['lastSyncedAt'] != null
          ? DateTime.tryParse(json['lastSyncedAt'] as String)
          : null,
    );
  }
}

class GameEntry {
  const GameEntry({
    required this.id,
    required this.title,
    required this.platform,
    required this.genre,
    required this.year,
    required this.sizeBytes,
    required this.fileName,
    required this.originalDescription,
    this.developer = 'Bilinmiyor',
    this.tags = const <String>[],
    this.popularity = 50,
    this.downloadUrl,
    this.mirrorUrls = const [],
    this.expectedSha256,
    this.coverUrl,
    this.heroUrl,
    this.previewVideoUrl,
    this.localRomPath,
    this.isInstalled = false,
    this.media = const GameMediaCache(),
  });

  final String id;
  final String title;
  final ExonPlatform platform;
  final String genre;
  final int year;
  final int sizeBytes;
  final String fileName;
  final String originalDescription;
  final String developer;
  final List<String> tags;
  final int popularity;
  final String? downloadUrl;
  final List<String> mirrorUrls;
  final String? expectedSha256;
  final String? coverUrl;
  final String? heroUrl;
  final String? previewVideoUrl;
  final String? localRomPath;
  final bool isInstalled;
  final GameMediaCache media;

  // This collection contains archived browser challenge pages with ZIP names.
  // Match its exact file sizes so replacement uploads and other sets still work.
  bool get hasBrokenSource {
    final url = Uri.tryParse(downloadUrl ?? '');
    return url?.host == 'archive.org' &&
        url!.path
            .startsWith('/download/cadillacs-and-dinosaurs-world-930201/') &&
        const {6159, 6922, 8548, 7794, 5107, 8757, 7529, 6586, 7808, 6214, 6862}
            .contains(sizeBytes);
  }

  bool get isDownloadable =>
      downloadUrl != null && downloadUrl!.isNotEmpty && !hasBrokenSource;
  String? get officialStoreUrl => platform != ExonPlatform.arcade
      ? null
      : switch (title.toLowerCase()) {
          'captain commando' => 'https://store.steampowered.com/app/1556718/',
          'the punisher' => 'https://store.steampowered.com/app/2634890/',
          _ => null
        };

  /// Dil Turkce ise ceviriyi, yoksa sessizce orijinal metni dondurur.
  String descriptionForLocale(String langCode) {
    if (langCode == 'tr' &&
        media.translatedDescriptionTr != null &&
        media.translatedDescriptionTr!.trim().isNotEmpty) {
      return media.translatedDescriptionTr!;
    }
    return originalDescription;
  }

  GameEntry copyWith({
    ExonPlatform? platform,
    String? localRomPath,
    bool? isInstalled,
    bool clearLocal = false,
    List<String>? mirrorUrls,
    GameMediaCache? media,
  }) {
    return GameEntry(
      id: id,
      title: title,
      platform: platform ?? this.platform,
      genre: genre,
      year: year,
      sizeBytes: sizeBytes,
      fileName: fileName,
      originalDescription: originalDescription,
      developer: developer,
      tags: tags,
      popularity: popularity,
      downloadUrl: downloadUrl,
      mirrorUrls: mirrorUrls ?? this.mirrorUrls,
      expectedSha256: expectedSha256,
      coverUrl: coverUrl,
      heroUrl: heroUrl,
      previewVideoUrl: previewVideoUrl,
      localRomPath: clearLocal ? null : localRomPath ?? this.localRomPath,
      isInstalled: isInstalled ?? this.isInstalled,
      media: media ?? this.media,
    );
  }
}
