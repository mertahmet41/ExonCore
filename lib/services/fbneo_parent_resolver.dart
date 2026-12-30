import 'dart:io';

import 'package:path/path.dart' as p;

/// FBNeo (Arcade) klon romset'leri icin parent ve BIOS dosya bagimliliklarini
/// kontrol eder; eksikse acikca listeler veya ekli kaynaklardan otomatik bulur.
class FbneoDependencyCheck {
  const FbneoDependencyCheck({
    required this.missingRequiredFiles,
    this.isClone = false,
    this.parentFileName,
  });

  final List<String> missingRequiredFiles;
  final bool isClone;
  final String? parentFileName;

  bool get isReady => missingRequiredFiles.isEmpty;
}

abstract final class FbneoParentResolver {
  static const Map<String, List<String>> _prefixRequirements =
      <String, List<String>>{
    'captcomm': <String>['captcomm.zip'],
    'dino': <String>['dino.zip'],
    'punisher': <String>['punisher.zip'],
    'wof': <String>['wof.zip'],
    'knights': <String>['knights.zip'],
    'ffight': <String>['ffight.zip'],
    'sf2ce': <String>['sf2ce.zip'],
    'sf2': <String>['sf2.zip'],
    'mslug': <String>['neogeo.zip'],
    'kof': <String>['neogeo.zip'],
    'samsho': <String>['neogeo.zip'],
    'garou': <String>['neogeo.zip'],
    'fatfury': <String>['neogeo.zip'],
    'aof': <String>['neogeo.zip'],
    'lastblad': <String>['neogeo.zip'],
    'pulstar': <String>['neogeo.zip'],
    'blazstar': <String>['neogeo.zip'],
    'sfa': <String>['qsound_hle.zip'],
    'mvsc': <String>['qsound_hle.zip'],
    'xmvsf': <String>['qsound_hle.zip'],
    'avsp': <String>['qsound_hle.zip'],
  };

  // Some old downloads kept an HTML verification page under a ZIP name.
  static Future<bool> _hasZip(Directory dir, String name) async {
    try {
      final file = File(p.join(dir.path, name));
      if (!await file.exists()) return false;
      final head = await file.openRead(0, 4).expand((b) => b).toList();
      return head.length == 4 &&
          head[0] == 0x50 &&
          head[1] == 0x4b &&
          ((head[2] == 3 && head[3] == 4) || (head[2] == 5 && head[3] == 6));
    } on FileSystemException {
      return false;
    }
  }

  /// Verilen arcade `.zip` romset'i icin ayni klasorde veya `/cores/system/`
  /// dizininde olmasi gereken parent/BIOS dosyalarini kontrol eder.
  static Future<FbneoDependencyCheck> inspect({
    required String romPath,
    required Directory systemDir,
  }) async {
    final String base = p.basenameWithoutExtension(romPath).toLowerCase();
    final Directory romDir = File(romPath).parent;
    final List<String> missing = <String>[];
    bool isClone = false;
    String? parentFile;

    for (final MapEntry<String, List<String>> entry
        in _prefixRequirements.entries) {
      final String prefix = entry.key;
      if (base == prefix || base.startsWith(prefix)) {
        for (final String req in entry.value) {
          final String reqBase = p.basenameWithoutExtension(req).toLowerCase();
          if (reqBase == base) continue; // Kendisi zaten parent romset
          if (reqBase == prefix && base != prefix) {
            isClone = true;
            parentFile = req;
          }
          final bool inRomDir = await _hasZip(romDir, req);
          final bool inSysDir = await _hasZip(systemDir, req);
          // qsound_hle.zip yerine qsound.zip varsa da kabul et
          final bool qsoundAlt = req == 'qsound_hle.zip' &&
              (await _hasZip(romDir, 'qsound.zip') ||
                  await _hasZip(systemDir, 'qsound.zip'));
          if (!inRomDir && !inSysDir && !qsoundAlt) {
            missing.add(req);
          }
        }
        break; // Prefer the most specific matching family (sf2ce before sf2).
      }
    }

    return FbneoDependencyCheck(
      missingRequiredFiles: missing.toSet().toList(),
      isClone: isClone,
      parentFileName: parentFile,
    );
  }
}
