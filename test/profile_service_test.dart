import 'dart:io';

import 'package:exoncore/models/profile.dart';
import 'package:exoncore/services/profile_service.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('coklu profil PIN ve hesap/toplam oynama suresi ayri tutulur', () async {
    final Directory tmp = await Directory.systemTemp.createTemp('exon_prof_');
    addTearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    final StoragePaths paths = await StoragePaths.initialize(customRoot: tmp);
    final ProfileService service = ProfileService(paths);
    await service.load();

    final UserProfile p1 = service.profiles.first;
    final UserProfile p2 = await service.createProfile(
      displayName: 'Misafir',
      pin: '1234',
    );

    expect(await service.selectProfile(p2.id, pin: '0000'), isFalse);
    expect(await service.selectProfile(p2.id, pin: '1234'), isTrue);

    await service.recordPlaySession(
      gameId: 'chrono_drift',
      elapsedSeconds: 3600,
      profileId: p1.id,
    );
    await service.recordPlaySession(
      gameId: 'chrono_drift',
      elapsedSeconds: 1800,
      profileId: p2.id,
    );

    expect(service.playSecondsForActiveProfile('chrono_drift'), 1800);
    expect(service.totalPlaySecondsAcrossAllProfiles('chrono_drift'), 5400);
    expect(formatPlayDuration(5400), '1 sa 30 dk');
  });
}
