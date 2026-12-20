import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../models/profile.dart';
import 'storage_paths.dart';

/// "Kim oynuyor?" coklu profil, PIN, favori ve oyun bazli oynama suresi servisi.
class ProfileService extends ChangeNotifier {
  ProfileService(this._paths);

  final StoragePaths _paths;
  final List<UserProfile> _profiles = <UserProfile>[];
  String? _activeProfileId;

  List<UserProfile> get profiles => List<UserProfile>.unmodifiable(_profiles);
  String? get activeProfileId => _activeProfileId;

  UserProfile? get activeProfile {
    if (_activeProfileId == null) return null;
    for (final UserProfile p in _profiles) {
      if (p.id == _activeProfileId) return p;
    }
    return null;
  }

  Future<void> load() async {
    final File file = _paths.profilesFile;
    _profiles.clear();
    if (await file.exists()) {
      try {
        final Map<String, dynamic> raw =
            jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        final List<dynamic> list = (raw['profiles'] as List<dynamic>?) ?? <dynamic>[];
        for (final dynamic item in list) {
          _profiles.add(UserProfile.fromJson(item as Map<String, dynamic>));
        }
        _activeProfileId = raw['lastActiveProfileId'] as String?;
      } catch (_) {
        // Bozuk dosya durumunda varsayilan profil ile guvenli kurtarma
      }
    }
    if (_profiles.isEmpty) {
      await createProfile(displayName: 'Oyuncu 1');
    } else {
      notifyListeners();
    }
  }

  Future<void> _persist() async {
    await _paths.ensureBaseDirectories();
    final Map<String, dynamic> payload = <String, dynamic>{
      'lastActiveProfileId': _activeProfileId,
      'profiles': _profiles.map((UserProfile p) => p.toJson()).toList(),
    };
    await _paths.profilesFile.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload),
      flush: true,
    );
  }

  static String hashPin(String pin) {
    return sha256.convert(utf8.encode('exoncore.pin:$pin')).toString();
  }

  static String _initialsFromName(String name) {
    final List<String> parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'EX';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  Future<UserProfile> createProfile({
    required String displayName,
    String? pin,
    int avatarColorHex = 0xFF3B82F6,
    String? avatarImagePath,
    String preferredControllerMode = 'modern',
  }) async {
    final String clean = displayName.trim();
    if (clean.isEmpty) {
      throw ArgumentError('Profil adi bos olamaz.');
    }
    final UserProfile profile = UserProfile(
      id: 'prof_${DateTime.now().microsecondsSinceEpoch}',
      displayName: clean,
      initials: _initialsFromName(clean),
      createdAt: DateTime.now(),
      avatarColorHex: avatarColorHex,
      avatarImagePath: avatarImagePath,
      pinHash: (pin != null && pin.isNotEmpty) ? hashPin(pin) : null,
      preferredControllerMode: preferredControllerMode,
    );
    _profiles.add(profile);
    _activeProfileId ??= profile.id;
    await _persist();
    notifyListeners();
    return profile;
  }

  Future<void> updateProfile({
    required String profileId,
    String? displayName,
    int? avatarColorHex,
    String? avatarImagePath,
    bool clearAvatarImage = false,
    String? newPin,
    bool clearPin = false,
    String? preferredControllerMode,
  }) async {
    final int idx = _profiles.indexWhere((UserProfile p) => p.id == profileId);
    if (idx < 0) return;
    final UserProfile current = _profiles[idx];
    final String updatedName =
        (displayName != null && displayName.trim().isNotEmpty)
            ? displayName.trim()
            : current.displayName;
    _profiles[idx] = current.copyWith(
      displayName: updatedName,
      initials: _initialsFromName(updatedName),
      avatarColorHex: avatarColorHex,
      avatarImagePath: avatarImagePath,
      clearAvatarImage: clearAvatarImage,
      pinHash: (newPin != null && newPin.isNotEmpty) ? hashPin(newPin) : null,
      clearPin: clearPin,
      preferredControllerMode: preferredControllerMode,
    );
    await _persist();
    notifyListeners();
  }

  Future<bool> deleteProfile(String profileId) async {
    if (_profiles.length <= 1) return false;
    _profiles.removeWhere((UserProfile p) => p.id == profileId);
    if (_activeProfileId == profileId) {
      _activeProfileId = _profiles.first.id;
    }
    await _persist();
    notifyListeners();
    return true;
  }

  bool verifyPin(String profileId, String pin) {
    final UserProfile? profile = _findById(profileId);
    if (profile == null) return false;
    if (!profile.hasPin) return true;
    return profile.pinHash == hashPin(pin);
  }

  Future<bool> selectProfile(String profileId, {String? pin}) async {
    final UserProfile? profile = _findById(profileId);
    if (profile == null) return false;
    if (profile.hasPin && (pin == null || !verifyPin(profileId, pin))) {
      return false;
    }
    _activeProfileId = profileId;
    await _persist();
    notifyListeners();
    return true;
  }

  /// Aktif hesap icin oyun suresi ekler (saniye bazli).
  Future<void> recordPlaySession({
    required String gameId,
    required int elapsedSeconds,
    String? profileId,
  }) async {
    final String? targetId = profileId ?? _activeProfileId;
    if (targetId == null || elapsedSeconds <= 0) return;
    final int idx = _profiles.indexWhere((UserProfile p) => p.id == targetId);
    if (idx < 0) return;

    final UserProfile current = _profiles[idx];
    final Map<String, GamePlayStats> updated =
        Map<String, GamePlayStats>.from(current.gameStats);
    final GamePlayStats prev =
        updated[gameId] ?? const GamePlayStats(playSeconds: 0);
    updated[gameId] = prev.copyWith(
      playSeconds: prev.playSeconds + elapsedSeconds,
      lastPlayedAt: DateTime.now(),
      isInLibrary: true,
    );
    _profiles[idx] = current.copyWith(gameStats: updated);
    await _persist();
    notifyListeners();
  }

  Future<void> toggleFavorite(String gameId) async {
    if (_activeProfileId == null) return;
    final int idx = _profiles.indexWhere((UserProfile p) => p.id == _activeProfileId);
    if (idx < 0) return;
    final UserProfile current = _profiles[idx];
    final Map<String, GamePlayStats> updated =
        Map<String, GamePlayStats>.from(current.gameStats);
    final GamePlayStats prev =
        updated[gameId] ?? const GamePlayStats(playSeconds: 0);
    updated[gameId] = prev.copyWith(
      isFavorite: !prev.isFavorite,
      isInLibrary: true,
    );
    _profiles[idx] = current.copyWith(gameStats: updated);
    await _persist();
    notifyListeners();
  }

  /// Secili oyun icin aktif hesabin oynama suresi (saniye).
  int playSecondsForActiveProfile(String gameId) {
    return activeProfile?.playSecondsForGame(gameId) ?? 0;
  }

  /// Secili oyun icin cihazdaki tum hesaplarin toplam oynama suresi (saniye).
  int totalPlaySecondsAcrossAllProfiles(String gameId) {
    int sum = 0;
    for (final UserProfile p in _profiles) {
      sum += p.playSecondsForGame(gameId);
    }
    return sum;
  }

  UserProfile? _findById(String id) {
    for (final UserProfile p in _profiles) {
      if (p.id == id) return p;
    }
    return null;
  }
}
