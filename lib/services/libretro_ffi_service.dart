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
  external int pixelFormat; // 3: RGBA8888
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

typedef _SetDirsNative = Void Function(Pointer<Utf8>, Pointer<Utf8>);
typedef _SetDirsDart = void Function(Pointer<Utf8>, Pointer<Utf8>);
typedef _LoadStrNative = Int32 Function(Pointer<Utf8>);
typedef _LoadStrDart = int Function(Pointer<Utf8>);
typedef _GetStrNative = Pointer<Utf8> Function();
typedef _GetStrDart = Pointer<Utf8> Function();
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
  _SetDirsDart? _setDirectories;
  _LoadStrDart? _loadCore;
  _LoadStrDart? _loadGame;
  _GetStrDart? _getLastError;
  _VoidDart? _runFrame;
  _VoidDart? _unloadGame;
  _VoidDart? _unloadCore;
  _SetBtnDart? _setInputButton;
  _VoidDart? _clearInputs;
  _LoadStrDart? _saveState;
  _LoadStrDart? _loadState;
  _GetInfoDart? _getFrameInfo;
  _GetVideoDart? _getVideoBuffer;
  String? _attachError;

  bool get isBridgeAttached => _lib != null;

  String get lastError {
    if (_getLastError != null) {
      final Pointer<Utf8> ptr = _getLastError!();
      if (ptr != nullptr) {
        final String msg = ptr.toDartString().trim();
        if (msg.isNotEmpty) return msg;
      }
    }
    return _attachError ?? 'Bilinmeyen emulasyon hatasi.';
  }

  bool attachBridge({String? customLibraryPath}) {
    if (_lib != null) return true;
    final List<String> candidates = <String>[
      if (customLibraryPath != null) customLibraryPath,
      if (Platform.isWindows) ...<String>[
        '${File(Platform.resolvedExecutable).parent.path}\\exon_bridge.dll',
        'exon_bridge.dll',
      ] else ...<String>[
        if (Platform.isLinux)
          '${File(Platform.resolvedExecutable).parent.path}/lib/libexon_bridge.so',
        'libexon_bridge.so',
      ],
    ];
    for (final String path in candidates) {
      try {
        final DynamicLibrary dylib = DynamicLibrary.open(path);
        _lib = dylib;
        _setDirectories = dylib.lookupFunction<_SetDirsNative, _SetDirsDart>(
            'exon_set_directories');
        _loadCore = dylib
            .lookupFunction<_LoadStrNative, _LoadStrDart>('exon_load_core');
        _loadGame = dylib
            .lookupFunction<_LoadStrNative, _LoadStrDart>('exon_load_game');
        _getLastError = dylib
            .lookupFunction<_GetStrNative, _GetStrDart>('exon_get_last_error');
        _runFrame =
            dylib.lookupFunction<_VoidNative, _VoidDart>('exon_run_frame');
        _unloadGame =
            dylib.lookupFunction<_VoidNative, _VoidDart>('exon_unload_game');
        _unloadCore =
            dylib.lookupFunction<_VoidNative, _VoidDart>('exon_unload_core');
        _setInputButton = dylib.lookupFunction<_SetBtnNative, _SetBtnDart>(
            'exon_set_input_button');
        _clearInputs =
            dylib.lookupFunction<_VoidNative, _VoidDart>('exon_clear_inputs');
        _saveState = dylib.lookupFunction<_LoadStrNative, _LoadStrDart>(
            'exon_save_state_to_file');
        _loadState = dylib.lookupFunction<_LoadStrNative, _LoadStrDart>(
            'exon_load_state_from_file');
        _getFrameInfo = dylib.lookupFunction<_GetInfoNative, _GetInfoDart>(
            'exon_get_frame_info');
        _getVideoBuffer = dylib.lookupFunction<_GetVideoNative, _GetVideoDart>(
            'exon_get_video_buffer');
        _attachError = null;
        return true;
      } catch (e) {
        _attachError = 'Native emulasyon koprusu ($path) yuklenemedi: $e';
      }
    }
    return false;
  }

  void setDirectories({required String systemDir, required String saveDir}) {
    if (_setDirectories == null) return;
    final Pointer<Utf8> sysPtr = systemDir.toNativeUtf8();
    final Pointer<Utf8> savePtr = saveDir.toNativeUtf8();
    try {
      _setDirectories!(sysPtr, savePtr);
    } finally {
      calloc.free(sysPtr);
      calloc.free(savePtr);
    }
  }

  void setMameMedia(int slot) {
    _lib!.lookupFunction<Void Function(Int32), void Function(int)>(
        'exon_set_mame_media')(slot);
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

  /// C++ tarafinda dogrudan RGBA8888 olarak hazirlanmis video tamponunu kopyalar.
  FrameSnapshot? readVideoFrameRgba() {
    if (_getFrameInfo == null || _getVideoBuffer == null) return null;
    final Pointer<_ExonFrameInfo> infoPtr = calloc<_ExonFrameInfo>();
    final Pointer<Size> sizePtr = calloc<Size>();
    try {
      if (_getFrameInfo!(infoPtr) != 0) return null;
      final int w = infoPtr.ref.width;
      final int h = infoPtr.ref.height;
      if (w <= 0 || h <= 0) return null;

      final Pointer<Uint8> bufPtr = _getVideoBuffer!(sizePtr);
      final int byteLen = sizePtr.value;
      if (bufPtr == nullptr || byteLen < w * h * 4) return null;

      final Uint8List copy = Uint8List.fromList(bufPtr.asTypedList(w * h * 4));
      return FrameSnapshot(width: w, height: h, rgbaBytes: copy);
    } finally {
      calloc.free(infoPtr);
      calloc.free(sizePtr);
    }
  }

  void setButton(
      {required int port, required int buttonId, required bool pressed}) {
    _setInputButton?.call(port, buttonId, pressed ? 1 : 0);
  }

  void clearInputs() => _clearInputs?.call();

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
    _clearInputs?.call();
    _unloadGame?.call();
    _unloadCore?.call();
  }
}
