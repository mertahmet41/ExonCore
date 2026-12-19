import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

typedef _LoadStrNative = Int32 Function(Pointer<Utf8>);
typedef _LoadStrDart = int Function(Pointer<Utf8>);
typedef _VoidNative = Void Function();
typedef _VoidDart = void Function();
typedef _SetBtnNative = Void Function(Uint32, Uint32, Int16);
typedef _SetBtnDart = void Function(int, int, int);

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

  bool get isBridgeAttached => _lib != null;

  /// Platforma gore `exon_bridge.dll` (Windows) veya `libexon_bridge.so` (Android) yukler.
  bool attachBridge({String? customLibraryPath}) {
    if (_lib != null) return true;
    try {
      final String libName = customLibraryPath ??
          (Platform.isWindows ? 'exon_bridge.dll' : 'libexon_bridge.so');
      final DynamicLibrary dylib = DynamicLibrary.open(libName);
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
      return true;
    } catch (_) {
      return false;
    }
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
