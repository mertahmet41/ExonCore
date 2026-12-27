/// Desteklenen konsol/arcade sistemleri.
enum ExonPlatform {
  atari,
  c64,
  nes,
  snes,
  gba,
  genesis,
  ps1,
  psp,
  arcade,
}

enum CoreAdapterKind {
  libretroFfi,
  highPerf3dAdapter,
}

class PlatformSpec {
  const PlatformSpec({
    required this.platform,
    required this.name,
    required this.shortLabel,
    required this.dirName,
    required this.extensions,
    required this.coreId,
    required this.coreDisplayName,
    required this.coreSizeMb,
    required this.adapterKind,
    required this.coreDownloadPath,
  });

  final ExonPlatform platform;
  final String name;
  final String shortLabel;
  final String dirName;
  final List<String> extensions;
  final String coreId;
  final String coreDisplayName;
  final double coreSizeMb;
  final CoreAdapterKind adapterKind;

  /// Windows/Android ABI klasorlerine gore son ek eklenecek temel cekirdek adi.
  final String coreDownloadPath;
}

abstract final class PlatformCatalog {
  static const List<PlatformSpec> all = <PlatformSpec>[
    PlatformSpec(
      platform: ExonPlatform.atari,
      name: 'Atari 2600 / 7800',
      shortLabel: 'ATARI',
      dirName: 'atari',
      extensions: <String>['a26', 'a78'],
      coreId: 'stella_libretro',
      coreDisplayName: 'Atari Sistem Çekirdeği',
      coreSizeMb: 3.8,
      adapterKind: CoreAdapterKind.libretroFfi,
      coreDownloadPath: 'stella_libretro',
    ),
    PlatformSpec(
      platform: ExonPlatform.c64,
      name: 'Commodore 64',
      shortLabel: 'C64',
      dirName: 'c64',
      extensions: <String>['d64', 't64', 'prg', 'crt', 'tap', 'g64'],
      coreId: 'vice_x64_libretro',
      coreDisplayName: 'Commodore 64 Sistem Çekirdeği',
      coreSizeMb: 6.4,
      adapterKind: CoreAdapterKind.libretroFfi,
      coreDownloadPath: 'vice_x64_libretro',
    ),
    PlatformSpec(
      platform: ExonPlatform.nes,
      name: 'NES',
      shortLabel: 'NES',
      dirName: 'nes',
      extensions: <String>['nes'],
      coreId: 'fceumm_libretro',
      coreDisplayName: 'NES Sistem Cekirdegi',
      coreSizeMb: 1.8,
      adapterKind: CoreAdapterKind.libretroFfi,
      coreDownloadPath: 'fceumm_libretro',
    ),
    PlatformSpec(
      platform: ExonPlatform.snes,
      name: 'SNES',
      shortLabel: 'SNES',
      dirName: 'snes',
      extensions: <String>['sfc', 'smc'],
      coreId: 'snes9x_libretro',
      coreDisplayName: 'SNES Sistem Cekirdegi',
      coreSizeMb: 5.2,
      adapterKind: CoreAdapterKind.libretroFfi,
      coreDownloadPath: 'snes9x_libretro',
    ),
    PlatformSpec(
      platform: ExonPlatform.gba,
      name: 'Game Boy / GBA',
      shortLabel: 'GB / GBA',
      dirName: 'gba',
      extensions: <String>['gb', 'gbc', 'gba'],
      coreId: 'mgba_libretro',
      coreDisplayName: 'Game Boy / GBA Sistem Cekirdegi',
      coreSizeMb: 6.1,
      adapterKind: CoreAdapterKind.libretroFfi,
      coreDownloadPath: 'mgba_libretro',
    ),
    PlatformSpec(
      platform: ExonPlatform.genesis,
      name: 'Sega Genesis',
      shortLabel: 'GENESIS',
      dirName: 'genesis',
      extensions: <String>['md', 'gen', 'smd', 'gg', 'sms', 'sg'],
      coreId: 'genesis_plus_gx_libretro',
      coreDisplayName: 'Sega Genesis Sistem Cekirdegi',
      coreSizeMb: 4.9,
      adapterKind: CoreAdapterKind.libretroFfi,
      coreDownloadPath: 'genesis_plus_gx_libretro',
    ),
    PlatformSpec(
      platform: ExonPlatform.ps1,
      name: 'PlayStation',
      shortLabel: 'PS1',
      dirName: 'ps1',
      extensions: <String>['chd', 'cue', 'pbp'],
      coreId: 'pcsx_rearmed_libretro',
      coreDisplayName: 'PlayStation Sistem Cekirdegi',
      coreSizeMb: 4.2,
      adapterKind: CoreAdapterKind.libretroFfi,
      coreDownloadPath: 'pcsx_rearmed_libretro',
    ),
    PlatformSpec(
      platform: ExonPlatform.psp,
      name: 'PSP',
      shortLabel: 'PSP',
      dirName: 'psp',
      extensions: <String>['iso', 'cso'],
      coreId: 'ppsspp_libretro',
      coreDisplayName: 'PSP Yuksek Performans Cekirdegi',
      coreSizeMb: 38.5,
      adapterKind: CoreAdapterKind.highPerf3dAdapter,
      coreDownloadPath: 'ppsspp_libretro',
    ),
    PlatformSpec(
      platform: ExonPlatform.arcade,
      name: 'MAME / Arcade',
      shortLabel: 'ARCADE',
      dirName: 'arcade',
      extensions: <String>['zip', '7z'],
      coreId: 'fbneo_libretro',
      coreDisplayName: 'Arcade Sistem Cekirdegi',
      coreSizeMb: 21.7,
      adapterKind: CoreAdapterKind.libretroFfi,
      coreDownloadPath: 'fbneo_libretro',
    ),
  ];

  static PlatformSpec byPlatform(ExonPlatform platform) {
    return all.firstWhere((PlatformSpec p) => p.platform == platform);
  }

  static PlatformSpec? detectFromFilename(String filename) {
    final int dot = filename.lastIndexOf('.');
    if (dot < 0 || dot == filename.length - 1) return null;
    final String ext = filename.substring(dot + 1).toLowerCase();
    for (final PlatformSpec spec in all) {
      if (spec.extensions.contains(ext)) return spec;
    }
    return null;
  }
}
