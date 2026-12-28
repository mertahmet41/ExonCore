import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../models/controller_slot.dart';
import '../input/physical_input.dart';
import 'storage_paths.dart';

class ControlButtonDef {
  const ControlButtonDef({
    required this.id,
    required this.shortLabel,
    required this.functionLabel,
    required this.libretroId,
    required this.defaultKey,
  });

  final String id;
  final String shortLabel;
  final String functionLabel;

  /// libretro RETRO_DEVICE_ID_JOYPAD_* (0:B, 1:Y, 2:SELECT, 3:START, 4:UP, 5:DOWN, 6:LEFT, 7:RIGHT, 8:A, 9:X, 10:L, 11:R)
  final int libretroId;
  final String defaultKey;
}

/// 5 Gamepad + 2 TV Kumandasi slotunu, mod secimini (Modern Gamepad / Atari Kolu / TV Kumandasi)
/// ve tus atamalarini diske kalici olarak kaydeden ve emulatore dogrudan uygulayan servis.
class ControllerService extends ChangeNotifier {
  ControllerService(this._paths);

  final input = PhysicalInput();
  final _selected = <String, String>{};
  final _labels = <String, String>{};
  void startInput() {
    input.onChanged = notifyListeners;
    input.start();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  String? selectedDevice(String slot) {
    final assigned = _selected[slot];
    if (assigned != null) return assigned;
    if (slot != 'r1' && slot != 'r2') return null;
    final free =
        input.devices.where((d) => d.remote && !_selected.containsValue(d.id));
    return free
        .skip(slot == 'r2' && !_selected.containsKey('r1') ? 1 : 0)
        .firstOrNull
        ?.id;
  }

  String deviceName(String slot) {
    final id = selectedDevice(slot);
    if (id == null) return slot == 'p1' ? 'Otomatik' : 'Cihaz seçilmedi';
    return input.devices.where((d) => d.id == id).firstOrNull?.name ??
        '${_labels[slot] ?? id} • Bağlı değil';
  }

  bool connected(ControllerSlot s) =>
      s.mode == ControllerLayoutMode.keyboardPc ||
      (selectedDevice(s.id) == null
          ? s.id == 'p1'
          : input.devices.any((d) => d.id == selectedDevice(s.id)));
  Future<void> selectDevice(String slot, String? device) async {
    final s = _slots.firstWhere((s) => s.id == slot);
    if (s.mode == ControllerLayoutMode.keyboardPc) return;
    _selected.remove(slot);
    _labels.remove(slot);
    if (device != null && device.isNotEmpty) {
      final pad = input.devices.firstWhere((d) => d.id == device);
      _selected.removeWhere((_, id) => id == device);
      _selected[slot] = device;
      _labels[slot] = pad.name;
    }
    notifyListeners();
    await _persist();
  }

  int keyboardPort() {
    final index =
        _slots.indexWhere((s) => s.mode == ControllerLayoutMode.keyboardPc);
    return index < 0 ? 0 : index;
  }

  int? deviceSlot(String device) {
    final slot = _slots.indexWhere((s) =>
        s.mode != ControllerLayoutMode.keyboardPc &&
        selectedDevice(s.id) == device);
    if (slot >= 0) return slot;
    if (_slots.isEmpty ||
        _selected.containsKey('p1') ||
        _slots.first.mode == ControllerLayoutMode.keyboardPc) {
      return null;
    }
    return 0;
  }

  ({int port, int button})? route(PadEvent e) {
    final index = deviceSlot(e.device);
    if (index == null) return null;
    final slot = _slots[index];
    final id = resolveLibretroButton(index, 'Pad ${e.button}') ?? e.button;
    return (
      port: slot.kind == ControllerSlotKind.tvRemote ? index - 5 : index,
      button: id
    );
  }

  final StoragePaths _paths;
  final List<ControllerSlot> _slots = <ControllerSlot>[];

  /// Slot ID -> { modeName: { btnId: keyLabel } }
  final Map<String, Map<String, Map<String, String>>> _modeBindings =
      <String, Map<String, Map<String, String>>>{};

  List<ControllerSlot> get slots => List<ControllerSlot>.unmodifiable(_slots);

  File get _file => File(p.join(_paths.profilesRoot.path, 'controllers.json'));

  static const List<ControlButtonDef> modernButtons = <ControlButtonDef>[
    ControlButtonDef(
        id: 'up',
        shortLabel: 'UP',
        functionLabel: 'D-Pad Yukari',
        libretroId: 4,
        defaultKey: 'Arrow Up'),
    ControlButtonDef(
        id: 'down',
        shortLabel: 'DN',
        functionLabel: 'D-Pad Asagi',
        libretroId: 5,
        defaultKey: 'Arrow Down'),
    ControlButtonDef(
        id: 'left',
        shortLabel: 'LT',
        functionLabel: 'D-Pad Sol',
        libretroId: 6,
        defaultKey: 'Arrow Left'),
    ControlButtonDef(
        id: 'right',
        shortLabel: 'RT',
        functionLabel: 'D-Pad Sag',
        libretroId: 7,
        defaultKey: 'Arrow Right'),
    ControlButtonDef(
        id: 'a',
        shortLabel: 'A',
        functionLabel: 'Ziplama / Onay',
        libretroId: 0,
        defaultKey: 'Z'),
    ControlButtonDef(
        id: 'b',
        shortLabel: 'B',
        functionLabel: 'Tekme / Ikincil Aksiyon',
        libretroId: 8,
        defaultKey: 'X'),
    ControlButtonDef(
        id: 'x',
        shortLabel: 'X',
        functionLabel: 'Ates Et / Yumruk',
        libretroId: 1,
        defaultKey: 'A'),
    ControlButtonDef(
        id: 'y',
        shortLabel: 'Y',
        functionLabel: 'Ozel Hareket',
        libretroId: 9,
        defaultKey: 'S'),
    ControlButtonDef(
        id: 'l1',
        shortLabel: 'L1',
        functionLabel: 'Sol Omuz',
        libretroId: 10,
        defaultKey: 'W'),
    ControlButtonDef(
        id: 'r1',
        shortLabel: 'R1',
        functionLabel: 'Sag Omuz',
        libretroId: 11,
        defaultKey: 'R'),
    ControlButtonDef(
        id: 'select',
        shortLabel: 'SEL',
        functionLabel: 'Select / Harita',
        libretroId: 2,
        defaultKey: 'V'),
    ControlButtonDef(
        id: 'start',
        shortLabel: 'STA',
        functionLabel: 'Baslat / Duraklat',
        libretroId: 3,
        defaultKey: 'Enter'),
  ];

  static const List<ControlButtonDef> arcadeButtons = <ControlButtonDef>[
    ControlButtonDef(
        id: 'up',
        shortLabel: 'UP',
        functionLabel: 'Joystick Yukari',
        libretroId: 4,
        defaultKey: 'Arrow Up'),
    ControlButtonDef(
        id: 'down',
        shortLabel: 'DN',
        functionLabel: 'Joystick Asagi',
        libretroId: 5,
        defaultKey: 'Arrow Down'),
    ControlButtonDef(
        id: 'left',
        shortLabel: 'LT',
        functionLabel: 'Joystick Sol',
        libretroId: 6,
        defaultKey: 'Arrow Left'),
    ControlButtonDef(
        id: 'right',
        shortLabel: 'RT',
        functionLabel: 'Joystick Sag',
        libretroId: 7,
        defaultKey: 'Arrow Right'),
    ControlButtonDef(
        id: 'b1',
        shortLabel: '1',
        functionLabel: 'Ates Et / Yumruk (Tus 1)',
        libretroId: 0,
        defaultKey: 'A'),
    ControlButtonDef(
        id: 'b2',
        shortLabel: '2',
        functionLabel: 'Tekme / Ikincil (Tus 2)',
        libretroId: 8,
        defaultKey: 'S'),
    ControlButtonDef(
        id: 'b3',
        shortLabel: '3',
        functionLabel: 'Ziplama (Tus 3)',
        libretroId: 1,
        defaultKey: 'Z'),
    ControlButtonDef(
        id: 'b4',
        shortLabel: '4',
        functionLabel: 'Guclu Yumruk (Tus 4)',
        libretroId: 9,
        defaultKey: 'X'),
    ControlButtonDef(
        id: 'b5',
        shortLabel: '5',
        functionLabel: 'Guclu Tekme (Tus 5)',
        libretroId: 10,
        defaultKey: 'D'),
    ControlButtonDef(
        id: 'b6',
        shortLabel: '6',
        functionLabel: 'Ozel / Bomba (Tus 6)',
        libretroId: 11,
        defaultKey: 'C'),
    ControlButtonDef(
        id: 'coin',
        shortLabel: 'COIN',
        functionLabel: 'Jeton At (Arcade)',
        libretroId: 2,
        defaultKey: '5'),
    ControlButtonDef(
        id: 'start',
        shortLabel: '1P',
        functionLabel: '1P Baslat',
        libretroId: 3,
        defaultKey: '1'),
  ];

  static const List<ControlButtonDef> keyboardButtons = <ControlButtonDef>[
    ControlButtonDef(
        id: 'up',
        shortLabel: 'W',
        functionLabel: 'Yukari Hareket',
        libretroId: 4,
        defaultKey: 'W'),
    ControlButtonDef(
        id: 'down',
        shortLabel: 'S',
        functionLabel: 'Asagi Hareket',
        libretroId: 5,
        defaultKey: 'S'),
    ControlButtonDef(
        id: 'left',
        shortLabel: 'A',
        functionLabel: 'Sola Hareket',
        libretroId: 6,
        defaultKey: 'A'),
    ControlButtonDef(
        id: 'right',
        shortLabel: 'D',
        functionLabel: 'Saga Hareket',
        libretroId: 7,
        defaultKey: 'D'),
    ControlButtonDef(
        id: 'a',
        shortLabel: 'J',
        functionLabel: 'Ziplama / Onay (B)',
        libretroId: 0,
        defaultKey: 'J'),
    ControlButtonDef(
        id: 'b',
        shortLabel: 'K',
        functionLabel: 'Tekme / Ikincil (A)',
        libretroId: 8,
        defaultKey: 'K'),
    ControlButtonDef(
        id: 'x',
        shortLabel: 'U',
        functionLabel: 'Ates Et / Yumruk (Y)',
        libretroId: 1,
        defaultKey: 'U'),
    ControlButtonDef(
        id: 'y',
        shortLabel: 'I',
        functionLabel: 'Ozel Hareket (X)',
        libretroId: 9,
        defaultKey: 'I'),
    ControlButtonDef(
        id: 'l1',
        shortLabel: 'O',
        functionLabel: 'Sol Omuz (L)',
        libretroId: 10,
        defaultKey: 'O'),
    ControlButtonDef(
        id: 'r1',
        shortLabel: 'P',
        functionLabel: 'Sag Omuz (R)',
        libretroId: 11,
        defaultKey: 'P'),
    ControlButtonDef(
        id: 'select',
        shortLabel: 'SHF',
        functionLabel: 'Select / Jeton',
        libretroId: 2,
        defaultKey: 'Shift Right'),
    ControlButtonDef(
        id: 'start',
        shortLabel: 'ENT',
        functionLabel: 'Baslat / Duraklat',
        libretroId: 3,
        defaultKey: 'Enter'),
  ];

  static const List<ControlButtonDef> remoteButtons = <ControlButtonDef>[
    ControlButtonDef(
        id: 'up',
        shortLabel: 'UP',
        functionLabel: 'Yon Yukari',
        libretroId: 4,
        defaultKey: 'Arrow Up'),
    ControlButtonDef(
        id: 'down',
        shortLabel: 'DN',
        functionLabel: 'Yon Asagi',
        libretroId: 5,
        defaultKey: 'Arrow Down'),
    ControlButtonDef(
        id: 'left',
        shortLabel: 'LT',
        functionLabel: 'Yon Sol',
        libretroId: 6,
        defaultKey: 'Arrow Left'),
    ControlButtonDef(
        id: 'right',
        shortLabel: 'RT',
        functionLabel: 'Yon Sag',
        libretroId: 7,
        defaultKey: 'Arrow Right'),
    ControlButtonDef(
        id: 'ok',
        shortLabel: 'OK',
        functionLabel: 'Sec / Ziplama',
        libretroId: 0,
        defaultKey: 'Enter'),
    ControlButtonDef(
        id: 'back',
        shortLabel: 'GERI',
        functionLabel: 'Geri / Ates Et',
        libretroId: 8,
        defaultKey: 'Backspace'),
    ControlButtonDef(
        id: 'start',
        shortLabel: 'OYN',
        functionLabel: 'Baslat / Duraklat',
        libretroId: 3,
        defaultKey: ' '),
  ];

  static List<ControlButtonDef> buttonsForMode(ControllerLayoutMode mode) {
    switch (mode) {
      case ControllerLayoutMode.classicArcade:
        return arcadeButtons;
      case ControllerLayoutMode.keyboardPc:
        return keyboardButtons;
      case ControllerLayoutMode.tvRemoteDpad:
        return remoteButtons;
      case ControllerLayoutMode.modernGamepad:
        return modernButtons;
    }
  }

  static Map<String, String> defaultMapForMode(ControllerLayoutMode mode) {
    return <String, String>{
      for (final ControlButtonDef b in buttonsForMode(mode)) b.id: b.defaultKey,
    };
  }

  Future<void> load() async {
    _selected.clear();
    _labels.clear();
    _slots
      ..clear()
      ..addAll(ControllerSlot.defaultSlots());
    _modeBindings.clear();
    for (final ControllerSlot s in _slots) {
      _modeBindings[s.id] = <String, Map<String, String>>{
        ControllerLayoutMode.modernGamepad.name:
            defaultMapForMode(ControllerLayoutMode.modernGamepad),
        ControllerLayoutMode.classicArcade.name:
            defaultMapForMode(ControllerLayoutMode.classicArcade),
        ControllerLayoutMode.keyboardPc.name:
            defaultMapForMode(ControllerLayoutMode.keyboardPc),
        ControllerLayoutMode.tvRemoteDpad.name:
            defaultMapForMode(ControllerLayoutMode.tvRemoteDpad),
      };
    }

    if (await _file.exists()) {
      try {
        final Map<String, dynamic> raw =
            jsonDecode(await _file.readAsString()) as Map<String, dynamic>;
        for (int i = 0; i < _slots.length; i++) {
          final ControllerSlot s = _slots[i];
          final dynamic saved = raw[s.id];
          if (saved is! Map<String, dynamic>) continue;
          final String? modeStr = saved['mode'] as String?;
          final ControllerLayoutMode mode =
              ControllerLayoutMode.values.firstWhere(
            (ControllerLayoutMode m) => m.name == modeStr,
            orElse: () => s.mode,
          );
          final pad = saved['device'];
          if (pad is String &&
              pad.isNotEmpty &&
              mode != ControllerLayoutMode.keyboardPc &&
              !_selected.containsValue(pad)) {
            _selected[s.id] = pad;
            _labels[s.id] = saved['deviceName'] as String? ?? pad;
          }
          final dynamic savedModes = saved['modes'];
          if (savedModes is Map<String, dynamic>) {
            for (final MapEntry<String, dynamic> me in savedModes.entries) {
              if (me.value is Map<String, dynamic>) {
                _modeBindings[s.id]![me.key] =
                    (me.value as Map<String, dynamic>).map(
                        (String k, dynamic v) =>
                            MapEntry<String, String>(k, '$v'));
              }
            }
          }
          _slots[i] = s.copyWith(
            mode: mode,
            bindings: Map<String, String>.from(
              _modeBindings[s.id]![mode.name] ?? defaultMapForMode(mode),
            ),
          );
        }
      } catch (_) {}
    } else {
      for (int i = 0; i < _slots.length; i++) {
        final ControllerSlot s = _slots[i];
        _slots[i] = s.copyWith(bindings: defaultMapForMode(s.mode));
      }
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    await _paths.ensureBaseDirectories();
    final Map<String, dynamic> out = <String, dynamic>{};
    for (final ControllerSlot s in _slots) {
      out[s.id] = <String, dynamic>{
        'mode': s.mode.name,
        if (_selected.containsKey(s.id)) 'device': _selected[s.id],
        if (_selected.containsKey(s.id)) 'deviceName': _labels[s.id],
        'modes': _modeBindings[s.id],
      };
    }
    await _file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(out),
      flush: true,
    );
  }

  Future<void> setSlotMode(String slotId, ControllerLayoutMode mode) async {
    final int idx = _slots.indexWhere((ControllerSlot s) => s.id == slotId);
    if (idx < 0) return;
    final Map<String, String> map = Map<String, String>.from(
      _modeBindings[slotId]?[mode.name] ?? defaultMapForMode(mode),
    );
    if (mode == ControllerLayoutMode.keyboardPc) {
      _selected.remove(slotId);
      _labels.remove(slotId);
    }
    _slots[idx] = _slots[idx].copyWith(mode: mode, bindings: map);
    await _persist();
    notifyListeners();
  }

  Future<void> assignButton({
    required String slotId,
    required String buttonId,
    required String keyLabel,
  }) async {
    final int idx = _slots.indexWhere((ControllerSlot s) => s.id == slotId);
    if (idx < 0) return;
    final ControllerSlot slot = _slots[idx];
    final Map<String, String> map = Map<String, String>.from(
      _modeBindings[slotId]?[slot.mode.name] ?? defaultMapForMode(slot.mode),
    );
    map[buttonId] = keyLabel;
    _modeBindings[slotId]![slot.mode.name] = map;
    _slots[idx] = slot.copyWith(
      status: ControllerSlotStatus.connected,
      bindings: map,
    );
    await _persist();
    notifyListeners();
  }

  Future<void> resetSlotDefaults(String slotId) async {
    final int idx = _slots.indexWhere((ControllerSlot s) => s.id == slotId);
    if (idx < 0) return;
    final ControllerSlot slot = _slots[idx];
    final Map<String, String> def = defaultMapForMode(slot.mode);
    _modeBindings[slotId]![slot.mode.name] = def;
    _slots[idx] = slot.copyWith(bindings: def);
    await _persist();
    notifyListeners();
  }

  /// Klavyeden basilan tusu aktif Oyuncu 1 (veya verilen port) profiline gore
  /// dogrudan libretro RETRO_DEVICE_ID_JOYPAD_* koduna cevirir.
  int? resolveLibretroButton(int port, String keyLabel) {
    if (port < 0 || port >= _slots.length) return null;
    final ControllerSlot slot = _slots[port];
    final String normalized = keyLabel.trim().toLowerCase();
    for (final ControlButtonDef def in buttonsForMode(slot.mode)) {
      final String bound =
          (slot.bindings[def.id] ?? def.defaultKey).trim().toLowerCase();
      if (bound == normalized) {
        return def.libretroId;
      }
    }
    return null;
  }
}
