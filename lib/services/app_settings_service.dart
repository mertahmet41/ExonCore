import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'storage_paths.dart';

enum GameDisplayMode {
  fullscreen,
  borderless,
  windowed,
}

enum GameAspectRatio {
  original4x3,
  wide16x9,
  fillScreen,
}

enum GameVideoFilter {
  sharpPixel,
  smoothBilinear,
  crtScanlines,
}

class AppSettings {
  const AppSettings({
    this.languageCode = 'tr',
    this.onboardingCompleted = false,
    this.displayMode = GameDisplayMode.fullscreen,
    this.aspectRatio = GameAspectRatio.original4x3,
    this.videoFilter = GameVideoFilter.sharpPixel,
    this.windowResolution = '1280x720',
    this.autoSaveOnExit = true,
    this.autoCoreDownload = true,
    this.uiProfile = '',
    this.uiScale = '',
    this.notificationsEnabled = true,
  });

  final String languageCode;
  final bool onboardingCompleted;
  final GameDisplayMode displayMode;
  final GameAspectRatio aspectRatio;
  final GameVideoFilter videoFilter;
  final String windowResolution;
  final bool autoSaveOnExit;
  final bool autoCoreDownload;
  final String uiProfile;
  final String uiScale;
  final bool notificationsEnabled;

  AppSettings copyWith({
    String? languageCode,
    bool? onboardingCompleted,
    GameDisplayMode? displayMode,
    GameAspectRatio? aspectRatio,
    GameVideoFilter? videoFilter,
    String? windowResolution,
    bool? autoSaveOnExit,
    bool? autoCoreDownload,
    String? uiProfile,
    String? uiScale,
    bool? notificationsEnabled,
  }) {
    return AppSettings(
      languageCode: languageCode ?? this.languageCode,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      displayMode: displayMode ?? this.displayMode,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      videoFilter: videoFilter ?? this.videoFilter,
      windowResolution: windowResolution ?? this.windowResolution,
      autoSaveOnExit: autoSaveOnExit ?? this.autoSaveOnExit,
      autoCoreDownload: autoCoreDownload ?? this.autoCoreDownload,
      uiProfile: uiProfile ?? this.uiProfile,
      uiScale: uiScale ?? this.uiScale,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'languageCode': languageCode,
        'onboardingCompleted': onboardingCompleted,
        'displayMode': displayMode.name,
        'aspectRatio': aspectRatio.name,
        'videoFilter': videoFilter.name,
        'windowResolution': windowResolution,
        'autoSaveOnExit': autoSaveOnExit,
        'autoCoreDownload': autoCoreDownload,
        'uiProfile': uiProfile,
        'uiScale': uiScale,
        'notificationsEnabled': notificationsEnabled,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      languageCode: (json['languageCode'] as String?) ?? 'tr',
      onboardingCompleted: (json['onboardingCompleted'] as bool?) ?? false,
      displayMode: GameDisplayMode.values.firstWhere(
        (GameDisplayMode e) => e.name == json['displayMode'],
        orElse: () => GameDisplayMode.fullscreen,
      ),
      aspectRatio: GameAspectRatio.values.firstWhere(
        (GameAspectRatio e) => e.name == json['aspectRatio'],
        orElse: () => GameAspectRatio.original4x3,
      ),
      videoFilter: GameVideoFilter.values.firstWhere(
        (GameVideoFilter e) => e.name == json['videoFilter'],
        orElse: () => GameVideoFilter.sharpPixel,
      ),
      windowResolution: (json['windowResolution'] as String?) ?? '1280x720',
      autoSaveOnExit: (json['autoSaveOnExit'] as bool?) ?? true,
      autoCoreDownload: (json['autoCoreDownload'] as bool?) ?? true,
      uiProfile: (json['uiProfile'] as String?) ?? '',
      uiScale: (json['uiScale'] as String?) ?? '',
      notificationsEnabled: (json['notificationsEnabled'] as bool?) ?? true,
    );
  }
}

/// Tum uygulama ayarlarini ve Hizli Baslangic (onboardingCompleted) kaliciligini
/// `settings.json` uzerinde saklayan merkezi servis.
class AppSettingsService extends ChangeNotifier {
  AppSettingsService(this._paths);

  final StoragePaths _paths;
  AppSettings _settings = const AppSettings();

  AppSettings get settings => _settings;

  Future<void> load() async {
    final File file = _paths.settingsFile;
    if (await file.exists()) {
      try {
        final Map<String, dynamic> raw =
            jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        _settings = AppSettings.fromJson(raw);
      } catch (_) {
        _settings = const AppSettings();
      }
    }
    notifyListeners();
  }

  Future<void> update(AppSettings next) async {
    _settings = next;
    await _paths.ensureBaseDirectories();
    await _paths.settingsFile.writeAsString(
      const JsonEncoder.withIndent('  ').convert(_settings.toJson()),
      flush: true,
    );
    notifyListeners();
  }

  Future<void> setOnboardingCompleted(bool value) =>
      update(_settings.copyWith(onboardingCompleted: value));

  Future<void> setLanguage(String code) =>
      update(_settings.copyWith(languageCode: code));

  Future<void> setDisplayMode(GameDisplayMode mode) =>
      update(_settings.copyWith(displayMode: mode));

  Future<void> setAspectRatio(GameAspectRatio ratio) =>
      update(_settings.copyWith(aspectRatio: ratio));

  Future<void> setVideoFilter(GameVideoFilter filter) =>
      update(_settings.copyWith(videoFilter: filter));

  Future<void> setWindowResolution(String res) =>
      update(_settings.copyWith(windowResolution: res));
}
