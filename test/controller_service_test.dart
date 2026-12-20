import 'dart:io';

import 'package:exoncore/models/controller_slot.dart';
import 'package:exoncore/services/controller_service.dart';
import 'package:exoncore/services/storage_paths.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Atari Kolu modu tus haritasini degistirir, kaydeder ve emulatore cozumler',
      () async {
    final Directory tmp = await Directory.systemTemp.createTemp('exon_ctrl_');
    addTearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    final StoragePaths paths = await StoragePaths.initialize(customRoot: tmp);
    final ControllerService svc = ControllerService(paths);
    await svc.load();

    // Atari Kolu (Arcade) moduna gec ve Tus 1'i 'K' tusuna ata
    await svc.setSlotMode('p1', ControllerLayoutMode.classicArcade);
    await svc.assignButton(slotId: 'p1', buttonId: 'b1', keyLabel: 'K');

    // Yeni servis ornegiyle diskten yeniden yukleyerek kaliciligi dogrula
    final ControllerService reloaded = ControllerService(paths);
    await reloaded.load();
    final ControllerSlot p1 = reloaded.slots.first;
    expect(p1.mode, ControllerLayoutMode.classicArcade);
    expect(p1.bindings['b1'], 'K');
    expect(reloaded.resolveLibretroButton(0, 'K'), 0); // RETRO_DEVICE_ID_JOYPAD_B
    expect(reloaded.resolveLibretroButton(0, '5'), 2); // COIN -> SELECT
  });
}
