/// "Kim oynuyor?" profil modeli.
/// Her hesap kendi favorilerini, kontrolcu tercihlerini, save state dizinini
/// ve oyun bazli oynama suresini (saniye cinsinden) bagimsiz saklar.
class GamePlayStats {
  const GamePlayStats({
    required this.playSeconds,
    this.lastPlayedAt,
    this.isFavorite = false,
    this.isInLibrary = false,
  });

  final int playSeconds;
  final DateTime? lastPlayedAt;
  final bool isFavorite;
  final bool isInLibrary;

  int get playMinutes => playSeconds ~/ 60;

  GamePlayStats copyWith({
    int? playSeconds,
    DateTime? lastPlayedAt,
    bool? isFavorite,
    bool? isInLibrary,
  }) {
    return GamePlayStats(
      playSeconds: playSeconds ?? this.playSeconds,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      isFavorite: isFavorite ?? this.isFavorite,
      isInLibrary: isInLibrary ?? this.isInLibrary,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'playSeconds': playSeconds,
        'lastPlayedAt': lastPlayedAt?.toIso8601String(),
        'isFavorite': isFavorite,
        'isInLibrary': isInLibrary,
      };

  factory GamePlayStats.fromJson(Map<String, dynamic> json) {
    return GamePlayStats(
      playSeconds: (json['playSeconds'] as num?)?.toInt() ?? 0,
      lastPlayedAt: json['lastPlayedAt'] != null
          ? DateTime.tryParse(json['lastPlayedAt'] as String)
          : null,
      isFavorite: (json['isFavorite'] as bool?) ?? false,
      isInLibrary: (json['isInLibrary'] as bool?) ?? false,
    );
  }
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
    required this.initials,
    required this.createdAt,
    this.avatarColorHex = 0xFF3B82F6,
    this.avatarImagePath,
    this.pinHash,
    this.preferredControllerMode = 'modern',
    this.gameStats = const <String, GamePlayStats>{},
  });

  final String id;
  final String displayName;
  final String initials;
  final DateTime createdAt;
  final int avatarColorHex;
  final String? avatarImagePath;

  /// Opsiyonel 4 haneli PIN icin SHA-256 ozeti (duz metin saklanmaz).
  final String? pinHash;
  final String preferredControllerMode;
  final Map<String, GamePlayStats> gameStats;

  bool get hasPin => pinHash != null && pinHash!.isNotEmpty;

  int totalPlaySeconds() {
    int sum = 0;
    for (final GamePlayStats s in gameStats.values) {
      sum += s.playSeconds;
    }
    return sum;
  }

  int playSecondsForGame(String gameId) => gameStats[gameId]?.playSeconds ?? 0;

  UserProfile copyWith({
    String? displayName,
    String? initials,
    int? avatarColorHex,
    String? avatarImagePath,
    bool clearAvatarImage = false,
    String? pinHash,
    bool clearPin = false,
    String? preferredControllerMode,
    Map<String, GamePlayStats>? gameStats,
  }) {
    return UserProfile(
      id: id,
      displayName: displayName ?? this.displayName,
      initials: initials ?? this.initials,
      createdAt: createdAt,
      avatarColorHex: avatarColorHex ?? this.avatarColorHex,
      avatarImagePath: clearAvatarImage
          ? null
          : (avatarImagePath ?? this.avatarImagePath),
      pinHash: clearPin ? null : (pinHash ?? this.pinHash),
      preferredControllerMode:
          preferredControllerMode ?? this.preferredControllerMode,
      gameStats: gameStats ?? this.gameStats,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'displayName': displayName,
        'initials': initials,
        'createdAt': createdAt.toIso8601String(),
        'avatarColorHex': avatarColorHex,
        'avatarImagePath': avatarImagePath,
        'pinHash': pinHash,
        'preferredControllerMode': preferredControllerMode,
        'gameStats': gameStats.map(
          (String k, GamePlayStats v) => MapEntry<String, dynamic>(k, v.toJson()),
        ),
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> rawStats =
        (json['gameStats'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    return UserProfile(
      id: json['id'] as String,
      displayName: json['displayName'] as String,
      initials: json['initials'] as String? ?? 'EX',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      avatarColorHex: (json['avatarColorHex'] as num?)?.toInt() ?? 0xFF3B82F6,
      avatarImagePath: json['avatarImagePath'] as String?,
      pinHash: json['pinHash'] as String?,
      preferredControllerMode:
          json['preferredControllerMode'] as String? ?? 'modern',
      gameStats: rawStats.map(
        (String k, dynamic v) => MapEntry<String, GamePlayStats>(
          k,
          GamePlayStats.fromJson(v as Map<String, dynamic>),
        ),
      ),
    );
  }
}

/// Sure bicimlendirme yardimcisi ("X sa Y dk" / "Y dk").
String formatPlayDuration(int totalSeconds) {
  if (totalSeconds <= 0) return '0 dk';
  final int minutes = totalSeconds ~/ 60;
  if (minutes < 1) return '< 1 dk';
  if (minutes < 60) return '$minutes dk';
  final int hours = minutes ~/ 60;
  final int rem = minutes % 60;
  return '$hours sa $rem dk';
}
