import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

final class _ExonFrameInfo extends Struct {
  @Uint32()
  external int width;
  @Uint32()
  external int height;
  @Uint32()
  external int pixelFormat; // 0: XRGB8888, 1: RGB565
  @Double()
  external double fps;
  @Double()
  external double sampleRate;
}

class FrameSnapshot {
  const FrameSnapshot({
    required this.width,
    required this.height,
    required this.rgbaBytes,
  });

  final int width;
  final int height;
  final Uint8List rgbaBytes;
}

typedef _LoadStrNative = Int32 Function(Pointer<Utf8>);
typedef _LoadStrDart = int Function(Pointer<Utf8>);
typedef _VoidNative = Void Function();
typedef _VoidDart = void Function();
typedef _SetBtnNative = Void Function(Uint32, Uint32, Int16);
typedef _SetBtnDart = void Function(int, int, int);
typedef _GetInfoNative = Int32 Function(Pointer<_ExonFrameInfo>);
typedef _GetInfoDart = int Function(Pointer<_ExonFrameInfo>);
typedef _GetVideoNative = Pointer<Uint8> Function(Pointer<Size>);
typedef _GetVideoDart = Pointer<Uint8> Function(Pointer<Size>);

/// Dart:ffi uzerinden native `exon_bridge` (.dll / .so) koprusune baglanir.
class LibretroFfiService {
  DynamicLibrary? _lib;
  _LoadStrDart? _loadCore;
  _LoadStrDart? _loadGame;
  _VoidDart? _runFrame;
  _VoidDart? _unloadGame;
  _VoidDart? _unloadCore;
  _SetBtnDart? _setInputButton;
  _LoadStrDart? _saveState;
  _LoadStrDart? _loadState;
  _GetInfoDart? _getFrameInfo;
  _GetVideoDart? _getVideoBuffer;

  bool get isBridgeAttached => _lib != null;

  bool attachBridge({String? customLibraryPath}) {
    if (_lib != null) return true;
    final List<String> candidates = <String>[
      if (customLibraryPath != null) customLibraryPath,
      if (Platform.isWindows) ...<String>[
        '${File(Platform.resolvedExecutable).parent.path}\\exon_bridge.dll',
        'exon_bridge.dll',
      ] else ...<String>[
        'libexon_bridge.so',
      ],
    ];
    for (final String path in candidates) {
      try {
        final DynamicLibrary dylib = DynamicLibrary.open(path);
        _lib = dylib;
        _loadCore = dylib.lookupFunction<_LoadStrNative, _LoadStrDart>('exon_load_core');
        _loadGame = dylib.lookupFunction<_LoadStrNative, _LoadStrDart>('exon_load_game');
        _runFrame = dylib.lookupFunction<_VoidNative, _VoidDart>('exon_run_frame');
        _unloadGame = dylib.lookupFunction<_VoidNative, _VoidDart>('exon_unload_game');
        _unloadCore = dylib.lookupFunction<_VoidNative, _VoidDart>('exon_unload_core');
        _setInputButton =
            dylib.lookupFunction<_SetBtnNative, _SetBtnDart>('exon_set_input_button');
        _saveState =
            dylib.lookupFunction<_LoadStrNative, _LoadStrDart>('exon_save_state_to_file');
        _loadState =
            dylib.lookupFunction<_LoadStrNative, _LoadStrDart>('exon_load_state_from_file');
        _getFrameInfo =
            dylib.lookupFunction<_GetInfoNative, _GetInfoDart>('exon_get_frame_info');
        _getVideoBuffer =
            dylib.lookupFunction<_GetVideoNative, _GetVideoDart>('exon_get_video_buffer');
        return true;
      } catch (_) {}
    }
    return false;
  }

  int loadCore(String coreLibraryPath) {
    if (_loadCore == null) return -100;
    final Pointer<Utf8> ptr = coreLibraryPath.toNativeUtf8();
    try {
      return _loadCore!(ptr);
    } finally {
      calloc.free(ptr);
    }
  }

  int loadGame(String romPath) {
    if (_loadGame == null) return -100;
    final Pointer<Utf8> ptr = romPath.toNativeUtf8();
    try {
      return _loadGame!(ptr);
    } finally {
      calloc.free(ptr);
    }
  }

  void runFrame() => _runFrame?.call();

  /// Native video tamponunu RGBA8888 formatinda okur (Flutter RawImage icin).
  FrameSnapshot? readVideoFrameRgba() {
    if (_getFrameInfo == null || _getVideoBuffer == null) return null;
    final Pointer<_ExonFrameInfo> infoPtr = calloc<_ExonFrameInfo>();
    final Pointer<Size> sizePtr = calloc<Size>();
    try {
      if (_getFrameInfo!(infoPtr) != 0) return null;
      final int w = infoPtr.ref.width;
      final int h = infoPtr.ref.height;
      final int fmt = infoPtr.ref.pixelFormat;
      if (w <= 0 || h <= 0) return null;

      final Pointer<Uint8> bufPtr = _getVideoBuffer!(sizePtr);
      final int byteLen = sizePtr.value;
      if (bufPtr == nullptr || byteLen <= 0) return null;

      final Uint8List src = bufPtr.asTypedList(byteLen);
      final int pixelCount = w * h;
      final Uint8List rgba = Uint8List(pixelCount * 4);

      if (fmt == 0 && byteLen >= pixelCount * 4) {
        // XRGB8888 (little-endian: B, G, R, X) -> R, G, B, 255
        for (int i = 0; i < pixelCount; i++) {
          final int s = i * 4;
          rgba[s] = src[s + 2];
          rgba[s + 1] = src[s + 1];
          rgba[s + 2] = src[s];
          rgba[s + 3] = 255;
        }
      } else if (byteLen >= pixelCount * 2) {
        // RGB565 -> RGBA8888
        for (int i = 0; i < pixelCount; i++) {
          final int s = i * 2;
          final int v = src[s] | (src[s + 1] << 8);
          final int d = i * 4;
          rgba[d] = ((v >> 11) & 0x1F) * 255 ~/ 31;
          rgba[d + 1] = ((v >> 5) & 0x3F) * 255 ~/ 63;
          rgba[d + 2] = (v & 0x1F) * 255 ~/ 31;
          rgba[d + 3] = 255;
        }
      } else {
        return null;
      }

      return FrameSnapshot(width: w, height: h, rgbaBytes: rgba);
    } finally {
      calloc.free(infoPtr);
      calloc.free(sizePtr);
    }
  }

  void setButton({required int port, required int buttonId, required bool pressed}) {
    _setInputButton?.call(port, buttonId, pressed ? 1 : 0);
  }

  int saveStateToFile(String filePath) {
    if (_saveState == null) return -100;
    final Pointer<Utf8> ptr = filePath.toNativeUtf8();
    try {
      return _saveState!(ptr);
    } finally {
      calloc.free(ptr);
    }
  }

  int loadStateFromFile(String filePath) {
    if (_loadState == null) return -100;
    final Pointer<Utf8> ptr = filePath.toNativeUtf8();
    try {
      return _loadState!(ptr);
    } finally {
      calloc.free(ptr);
    }
  }

  void stopSession() {
    _unloadGame?.call();
    _unloadCore?.call();
  }
}
