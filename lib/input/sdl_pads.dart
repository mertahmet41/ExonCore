import 'dart:ffi';
import 'package:ffi/ffi.dart';

typedef SdlDevice = ({String id, String name, Pointer<Void> handle});

class SdlPads {
  final DynamicLibrary lib;
  SdlPads(String path) : lib = DynamicLibrary.open(path) {
    final init = lib.lookupFunction<Bool Function(Uint32), bool Function(int)>(
        'SDL_InitSubSystem');
    if (!init(0x2000)) throw StateError('SDL gamepad init');
    lib.lookupFunction<Void Function(Bool), void Function(bool)>(
        'SDL_SetGamepadEventsEnabled')(false);
  }
  late final _list = lib.lookupFunction<
      Pointer<Uint32> Function(Pointer<Int32>),
      Pointer<Uint32> Function(Pointer<Int32>)>('SDL_GetGamepads');
  late final _free = lib.lookupFunction<Void Function(Pointer<Void>),
      void Function(Pointer<Void>)>('SDL_free');
  late final _open = lib.lookupFunction<Pointer<Void> Function(Uint32),
      Pointer<Void> Function(int)>('SDL_OpenGamepad');
  late final _close = lib.lookupFunction<Void Function(Pointer<Void>),
      void Function(Pointer<Void>)>('SDL_CloseGamepad');
  late final _name = lib.lookupFunction<Pointer<Utf8> Function(Pointer<Void>),
      Pointer<Utf8> Function(Pointer<Void>)>('SDL_GetGamepadName');
  late final _serial = lib.lookupFunction<Pointer<Utf8> Function(Pointer<Void>),
      Pointer<Utf8> Function(Pointer<Void>)>('SDL_GetGamepadSerial');
  late final _pressed = lib.lookupFunction<Bool Function(Pointer<Void>, Int32),
      bool Function(Pointer<Void>, int)>('SDL_GetGamepadButton');
  late final _axis = lib.lookupFunction<Int16 Function(Pointer<Void>, Int32),
      int Function(Pointer<Void>, int)>('SDL_GetGamepadAxis');
  late final update = lib
      .lookupFunction<Void Function(), void Function()>('SDL_UpdateGamepads');
  final devices = <int, SdlDevice>{};
  late final _joysticks = lib.lookupFunction<
      Pointer<Uint32> Function(Pointer<Int32>),
      Pointer<Uint32> Function(Pointer<Int32>)>('SDL_GetJoysticks');
  late final _mapped =
      lib.lookupFunction<Bool Function(Uint32), bool Function(int)>(
          'SDL_IsGamepad');
  late final _openJoy = lib.lookupFunction<Pointer<Void> Function(Uint32),
      Pointer<Void> Function(int)>('SDL_OpenJoystick');
  late final _closeJoy = lib.lookupFunction<Void Function(Pointer<Void>),
      void Function(Pointer<Void>)>('SDL_CloseJoystick');
  late final _mapJoy = lib.lookupFunction<Bool Function(Uint32, Pointer<Utf8>),
      bool Function(int, Pointer<Utf8>)>('SDL_SetGamepadMapping');
  late final _buttons = _counter('Buttons'),
      _axes = _counter('Axes'),
      _hats = _counter('Hats');
  int Function(Pointer<Void>) _counter(String field) => lib.lookupFunction<
      Int32 Function(Pointer<Void>),
      int Function(Pointer<Void>)>('SDL_GetNumJoystick$field');

  static String? fallback(int buttons, int axes, int hats) {
    if (buttons < 2) return null;
    const keys = [
      'a',
      'b',
      'x',
      'y',
      'leftshoulder',
      'rightshoulder',
      'back',
      'start',
      'leftstick',
      'rightstick',
      'lefttrigger',
      'righttrigger',
      'guide'
    ];
    return [
      '00000000000000000000000000000000',
      '*',
      for (int i = 0; i < buttons && i < keys.length; i++) '${keys[i]}:b$i',
      if (hats > 0) 'dpup:h0.1,dpright:h0.2,dpdown:h0.4,dpleft:h0.8',
      if (axes >= 2) 'leftx:a0,lefty:a1',
      ''
    ].join(',');
  }

  void _includeJoysticks(Pointer<Int32> count) {
    final ids = _joysticks(count);
    if (ids == nullptr) return;
    try {
      for (int i = 0; i < count.value; i++) {
        final id = ids[i];
        if (_mapped(id)) continue;
        final joy = _openJoy(id);
        if (joy == nullptr) continue;
        try {
          final mapping = fallback(_buttons(joy), _axes(joy), _hats(joy));
          if (mapping == null) continue;
          final ptr = mapping.toNativeUtf8();
          try {
            _mapJoy(id, ptr);
          } finally {
            malloc.free(ptr);
          }
        } finally {
          _closeJoy(joy);
        }
      }
    } finally {
      _free(ids.cast());
    }
  }

  void scan() {
    final count = calloc<Int32>();
    _includeJoysticks(count);
    final list = _list(count);
    try {
      final connected = {
        if (list != nullptr)
          for (int i = 0; i < count.value; i++) list[i]
      };
      for (final old in devices.keys.toSet().difference(connected)) {
        _close(devices.remove(old)!.handle);
      }
      for (final idx in connected) {
        if (devices.containsKey(idx)) continue;
        final ptr = _open(idx);
        if (ptr == nullptr) continue;
        final label = _name(ptr);
        final name = label == nullptr ? 'Gamepad' : label.toDartString();
        final serial = _serial(ptr);
        final base =
            'sdl:$name:${serial == nullptr ? '' : serial.toDartString()}';
        int number = 1;
        while (devices.values.any((d) => d.id == '$base:$number')) {
          number++;
        }
        devices[idx] =
            (handle: ptr, id: '$base:$number', name: '$name • $number');
      }
    } finally {
      _free(list.cast());
      calloc.free(count);
    }
  }

  Set<int> down(Pointer<Void> pad) {
    const map = [0, 8, 1, 9, 2, -1, 3, 14, 15, 10, 11, 4, 5, 6, 7];
    final x = _axis(pad, 0), y = _axis(pad, 1);
    return {
      for (int i = 0; i < map.length; i++)
        if (map[i] >= 0 && _pressed(pad, i)) map[i],
      if (x < -16000) 6,
      if (x > 16000) 7,
      if (y < -16000) 4,
      if (y > 16000) 5,
      if (_axis(pad, 4) > 10000) 12,
      if (_axis(pad, 5) > 10000) 13
    };
  }

  void dispose() {
    for (final d in devices.values) {
      _close(d.handle);
    }
    devices.clear();
    lib.lookupFunction<Void Function(Uint32), void Function(int)>(
        'SDL_QuitSubSystem')(0x2000);
  }
}
