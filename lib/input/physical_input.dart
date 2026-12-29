import 'sdl_pads.dart';
import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

typedef PadEvent = ({String device, int button, bool down});
typedef InputPad = ({String id, String name, bool remote});

/// The same libretro joypad indices are used by the Android input channel and XInput.
class PhysicalInput {
  static const _channel = MethodChannel('exoncore/pads');
  final _events = StreamController<PadEvent>.broadcast(sync: true);
  Stream<PadEvent> get events => _events.stream;
  final _held = <String, Set<int>>{};
  List<InputPad> devices = [];
  VoidCallback? onChanged;
  Timer? _timer;
  int Function(int, Pointer<Uint8>)? _read;
  Pointer<Uint8>? _state;
  SdlPads? _sdl;
  int _ticks = 0;
  bool _focused = true;
  void start() {
    if (Platform.isAndroid) {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'devices') {
          final rows = (call.arguments as List).cast<Map>();
          updateDevices([
            for (final r in rows)
              (
                id: r['id'] as String,
                name: r['name'] as String,
                remote: r['remote'] as bool
              )
          ]);
        } else if (call.method == 'button') {
          final a = call.arguments as List;
          button(a[0] as String, a[1] as int, a[2] as bool);
        } else if (call.method == 'release') {
          release();
        }
      });
      refresh();
    } else if (Platform.isWindows || Platform.isLinux) {
      try {
        _sdl = SdlPads(Platform.isLinux
            ? '${File(Platform.resolvedExecutable).parent.path}/lib/libSDL3.so.0'
            : '${File(Platform.resolvedExecutable).parent.path}/SDL3.dll');
      } catch (error) {
        debugPrint('SDL: $error');
      }
      if (Platform.isWindows && _sdl == null) {
        for (final dll in ['xinput1_4.dll', 'xinput9_1_0.dll']) {
          try {
            _read = DynamicLibrary.open(
                    '${Platform.environment['SystemRoot']}\\System32\\$dll')
                .lookupFunction<Uint32 Function(Uint32, Pointer<Uint8>),
                    int Function(int, Pointer<Uint8>)>('XInputGetState');
            break;
          } on ArgumentError {
            continue;
          }
        }
      }
      if (_read != null || _sdl != null) {
        _state = calloc<Uint8>(16);
        _poll();
        _timer =
            Timer.periodic(const Duration(milliseconds: 16), (_) => _poll());
      }
    }
  }

  void focus(bool active) {
    _focused = active;
    if (!active) release();
  }

  Future<void> refresh() async {
    if (Platform.isAndroid) {
      await _channel.invokeMethod<void>('refresh');
    }
    if (_state != null) {
      _ticks = 0;
      _poll();
    }
  }

  void capture(bool active) {
    if (Platform.isAndroid) {
      _channel.invokeMethod<void>('capture', active);
    }
    if (!active) release();
  }

  static final _remoteName =
      RegExp('tv|kumanda|remote|televizyon|television', caseSensitive: false);
  void updateDevices(List<InputPad> incoming) {
    final next = <InputPad>[
      for (final d in incoming)
        (
          id: d.id,
          name: d.name,
          remote: d.remote || _remoteName.hasMatch(d.name)
        )
    ];
    if (listEquals(devices, next)) return;
    for (final d in devices) {
      if (!next.any((n) => n.id == d.id)) release(d.id);
    }
    devices = next;
    onChanged?.call();
  }

  void release([String? id]) {
    for (final key in _held.keys.toList()) {
      if (id != null && key != id) continue;
      for (final b in _held[key]!.toList()) {
        button(key, b, false);
      }
      _held.remove(key);
    }
  }

  void button(String device, int button, bool down) {
    if (!_focused && down) return;
    final held = _held.putIfAbsent(device, () => {});
    if (down ? held.add(button) : held.remove(button)) {
      _events.add((device: device, button: button, down: down));
    }
  }

  static Set<int> decode(ByteData state) {
    final keys = state.getUint16(4, Endian.little);
    final x = state.getInt16(8, Endian.little),
        y = state.getInt16(10, Endian.little);
    const mapping = {
      1: 4,
      2: 5,
      4: 6,
      8: 7,
      16: 3,
      32: 2,
      64: 14,
      128: 15,
      256: 10,
      512: 11,
      4096: 0,
      8192: 8,
      16384: 1,
      32768: 9
    };
    return {
      for (final e in mapping.entries)
        if ((keys & e.key) != 0) e.value,
      if (x < -16000) 6,
      if (x > 16000) 7,
      if (y > 16000) 4,
      if (y < -16000) 5,
      if (state.getUint8(6) > 80) 12,
      if (state.getUint8(7) > 80) 13
    };
  }

  void _poll() {
    if (!_focused) return;
    final scan = _ticks++ % 65 == 0;
    final next = <InputPad>[];
    final sdl = _sdl;
    if (sdl != null) {
      sdl.update();
      if (scan) sdl.scan();
      for (final d in sdl.devices.values) {
        next.add((id: d.id, name: d.name, remote: false));
        final now = sdl.down(d.handle);
        for (final old in (_held[d.id] ?? <int>{}).difference(now)) {
          button(d.id, old, false);
        }
        for (final b in now) {
          button(d.id, b, true);
        }
      }
      updateDevices(next);
      return;
    }
    for (int i = 0; i < 4; i++) {
      final id = 'xinput:$i';
      if (!scan && !devices.any((d) => d.id == id)) continue;
      if (_read!(i, _state!) != 0) continue;
      next.add((id: id, name: 'XInput • Oyun kolu ${i + 1}', remote: false));
      final now = decode(ByteData.sublistView(_state!.asTypedList(16)));
      for (final old in (_held[id] ?? <int>{}).difference(now)) {
        button(id, old, false);
      }
      for (final b in now) {
        button(id, b, true);
      }
    }
    updateDevices(next);
  }

  void dispose() {
    _timer?.cancel();
    _sdl?.dispose();
    if (_state != null) calloc.free(_state!);
    if (Platform.isAndroid) {
      capture(false);
      _channel.setMethodCallHandler(null);
    }
    _events.close();
  }
}
