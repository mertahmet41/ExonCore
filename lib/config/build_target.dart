import 'dart:io';

import 'package:flutter/services.dart' show appFlavor;

import '../theme/exon_theme.dart';

/// Derleme hedefi / flavor sabiti.
/// Kullaniciya asla "Telefon mu, TV mi, PC mi?" diye sorulmaz; her paket kendi
/// hedefi icin sabit derlenir (`--dart-define=EXON_TARGET=mobile|tv|windows`).
enum ExonBuildTarget {
  mobile,
  tv,
  windows,
}

class BuildTargetConfig {
  const BuildTargetConfig({
    required this.target,
    required this.scaleMode,
    required this.enableTouchVirtualControls,
    required this.dpadPrimaryNavigation,
    required this.releaseAssetName,
    required this.displayLabel,
  });

  final ExonBuildTarget target;
  final UiScaleMode scaleMode;
  final bool enableTouchVirtualControls;
  final bool dpadPrimaryNavigation;
  final String releaseAssetName;
  final String displayLabel;

  static const String _definedTarget =
      String.fromEnvironment('EXON_TARGET', defaultValue: '');

  static BuildTargetConfig resolve({ExonBuildTarget? override}) {
    final ExonBuildTarget resolved = override ?? _resolveFromEnvironment();
    switch (resolved) {
      case ExonBuildTarget.mobile:
        return const BuildTargetConfig(
          target: ExonBuildTarget.mobile,
          scaleMode: UiScaleMode.desktop,
          enableTouchVirtualControls: true,
          dpadPrimaryNavigation: false,
          releaseAssetName: 'exoncore-mobile.apk',
          displayLabel: 'Android Mobil',
        );
      case ExonBuildTarget.tv:
        return const BuildTargetConfig(
          target: ExonBuildTarget.tv,
          scaleMode: UiScaleMode.tvTenFoot,
          enableTouchVirtualControls: false,
          dpadPrimaryNavigation: true,
          releaseAssetName: 'exoncore-tv.apk',
          displayLabel: 'Android TV / TV Box',
        );
      case ExonBuildTarget.windows:
        return const BuildTargetConfig(
          target: ExonBuildTarget.windows,
          scaleMode: UiScaleMode.desktop,
          enableTouchVirtualControls: false,
          dpadPrimaryNavigation: true,
          releaseAssetName: 'exoncore-windows-setup.exe',
          displayLabel: 'Windows PC',
        );
    }
  }

  static ExonBuildTarget _resolveFromEnvironment() {
    switch ((_definedTarget.isEmpty ? appFlavor ?? '' : _definedTarget)
        .toLowerCase()) {
      case 'mobile':
        return ExonBuildTarget.mobile;
      case 'tv':
        return ExonBuildTarget.tv;
      case 'windows':
        return ExonBuildTarget.windows;
      default:
        if (Platform.isWindows) return ExonBuildTarget.windows;
        return ExonBuildTarget.mobile;
    }
  }
}
