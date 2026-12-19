import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/build_target.dart';
import '../models/game.dart';
import '../models/platform_core.dart';
import '../services/libretro_ffi_service.dart';
import '../theme/exon_theme.dart';

/// Oyun ici katman:
/// - C++17 libretro video tamponunu `RawImage` olarak canli cizer
/// - Klavye/gamepad girislerini port 0'a iletir
/// - `Esc` ile acilan Hizli Menu (Devam Et, Hizli Kaydet, Son Kaydi Yukle, Oyundan Cik)
/// - `mobile` flavor'da otomatik cikan ozellestirilebilir sanal kontrolcu katmani
class InGameOverlay extends StatefulWidget {
  const InGameOverlay({
    super.key,
    required this.game,
    required this.targetConfig,
    required this.ffiService,
    required this.saveStatePath,
    required this.onExit,
  });

  final GameEntry game;
  final BuildTargetConfig targetConfig;
  final LibretroFfiService ffiService;
  final String saveStatePath;
  final ValueChanged<int> onExit;

  @override
  State<InGameOverlay> createState() => _InGameOverlayState();
}

class _InGameOverlayState extends State<InGameOverlay> {
  final DateTime _startedAt = DateTime.now();
  bool _quickMenuOpen = false;
  double _touchOpacity = 0.65;
  Timer? _frameTimer;
  ui.Image? _frameImage;
  bool _decoding = false;
  String? _toast;

  static final Map<LogicalKeyboardKey, int> _keyToLibretro =
      <LogicalKeyboardKey, int>{
    LogicalKeyboardKey.keyZ: 0, // B
    LogicalKeyboardKey.keyA: 1, // Y
    LogicalKeyboardKey.keyV: 2, // SELECT
    LogicalKeyboardKey.enter: 3, // START
    LogicalKeyboardKey.keyC: 3, // START
    LogicalKeyboardKey.arrowUp: 4, // UP
    LogicalKeyboardKey.arrowDown: 5, // DOWN
    LogicalKeyboardKey.arrowLeft: 6, // LEFT
    LogicalKeyboardKey.arrowRight: 7, // RIGHT
    LogicalKeyboardKey.keyX: 8, // A
    LogicalKeyboardKey.keyS: 9, // X
    LogicalKeyboardKey.keyW: 10, // L
    LogicalKeyboardKey.keyR: 11, // R
  };

  @override
  void initState() {
    super.initState();
    _frameTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (_quickMenuOpen || !widget.ffiService.isBridgeAttached) return;
      widget.ffiService.runFrame();
      if (_decoding) return;
      final FrameSnapshot? snap = widget.ffiService.readVideoFrameRgba();
      if (snap == null) return;
      _decoding = true;
      ui.decodeImageFromPixels(
        snap.rgbaBytes,
        snap.width,
        snap.height,
        ui.PixelFormat.rgba8888,
        (ui.Image img) {
          _decoding = false;
          if (!mounted) {
            img.dispose();
            return;
          }
          final ui.Image? old = _frameImage;
          setState(() => _frameImage = img);
          old?.dispose();
        },
      );
    });
  }

  @override
  void dispose() {
    _frameTimer?.cancel();
    _frameImage?.dispose();
    super.dispose();
  }

  void _showNotice(String msg) {
    setState(() => _toast = msg);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  void _exitSession() {
    final int elapsed = DateTime.now().difference(_startedAt).inSeconds;
    widget.ffiService.stopSession();
    widget.onExit(elapsed < 1 ? 1 : elapsed);
  }

  @override
  Widget build(BuildContext context) {
    final PlatformSpec spec = PlatformCatalog.byPlatform(widget.game.platform);
    return Focus(
      autofocus: true,
      onKeyEvent: (FocusNode _, KeyEvent event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          setState(() => _quickMenuOpen = !_quickMenuOpen);
          return KeyEventResult.handled;
        }
        if (!_quickMenuOpen) {
          final int? btnId = _keyToLibretro[event.logicalKey];
          if (btnId != null) {
            final bool pressed = event is KeyDownEvent || event is KeyRepeatEvent;
            widget.ffiService.setButton(
              port: 0,
              buttonId: btnId,
              pressed: pressed,
            );
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: <Widget>[
            Center(
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: Container(
                  decoration: BoxDecoration(
                    color: ExonColors.bg0,
                    border: Border.all(color: ExonColors.line),
                  ),
                  alignment: Alignment.center,
                  child: _frameImage != null
                      ? RawImage(
                          image: _frameImage,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.none,
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              spec.shortLabel,
                              style: const TextStyle(
                                fontSize: 12,
                                letterSpacing: 3,
                                fontWeight: FontWeight.w800,
                                color: ExonColors.accentText,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              widget.game.title,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: ExonColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              widget.ffiService.isBridgeAttached
                                  ? 'Native libretro oturumu aktif (60 FPS)'
                                  : 'Cekirdek koprusu hazirlaniyor...',
                              style: const TextStyle(
                                fontSize: 12,
                                color: ExonColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),

            if (widget.targetConfig.enableTouchVirtualControls && !_quickMenuOpen)
              Positioned.fill(
                child: Opacity(
                  opacity: _touchOpacity,
                  child: _MobileVirtualControls(
                    onButtonChange: (int buttonId, bool pressed) {
                      widget.ffiService.setButton(
                        port: 0,
                        buttonId: buttonId,
                        pressed: pressed,
                      );
                    },
                    onOpenMenu: () => setState(() => _quickMenuOpen = true),
                  ),
                ),
              ),

            if (!_quickMenuOpen)
              Positioned(
                top: 18,
                right: 20,
                child: OutlinedButton(
                  onPressed: () => setState(() => _quickMenuOpen = true),
                  child: const Text('Menu (Esc)'),
                ),
              ),

            if (_toast != null)
              Positioned(
                top: 20,
                left: 24,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: ExonColors.surface,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: ExonColors.accent),
                  ),
                  child: Text(
                    _toast!,
                    style: const TextStyle(color: ExonColors.textPrimary),
                  ),
                ),
              ),

            if (_quickMenuOpen)
              Positioned.fill(
                child: Container(
                  color: Colors.black54,
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 340,
                    padding: const EdgeInsets.all(24),
                    color: ExonColors.bg1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          widget.game.title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: ExonColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          spec.name,
                          style: const TextStyle(
                            fontSize: 12,
                            color: ExonColors.textMuted,
                          ),
                        ),
                        const Divider(height: 28),
                        _qmButton('Oyuna Devam Et', () {
                          setState(() => _quickMenuOpen = false);
                        }),
                        _qmButton('Hizli Kaydet (Slot 1)', () {
                          widget.ffiService
                              .saveStateToFile(widget.saveStatePath);
                          _showNotice('Hizli kayit alindi (Slot 1)');
                        }),
                        _qmButton('Son Kaydi Yukle', () {
                          widget.ffiService
                              .loadStateFromFile(widget.saveStatePath);
                          _showNotice('Kayit yuklendi');
                        }),
                        if (widget.targetConfig.enableTouchVirtualControls) ...<Widget>[
                          const SizedBox(height: 12),
                          const Text(
                            'Sanal Kontrolcu Saydamligi',
                            style: TextStyle(
                              fontSize: 12,
                              color: ExonColors.textSecondary,
                            ),
                          ),
                          Slider(
                            value: _touchOpacity,
                            min: 0.25,
                            max: 0.95,
                            onChanged: (double v) =>
                                setState(() => _touchOpacity = v),
                          ),
                        ],
                        const Spacer(),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: _exitSession,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: ExonColors.err,
                              side: const BorderSide(color: ExonColors.err),
                            ),
                            child: const Text('Oyundan Cik ve Kabuga Don'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _qmButton(String label, VoidCallback onPressed) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: onPressed,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(label),
          ),
        ),
      ),
    );
  }
}

class _MobileVirtualControls extends StatelessWidget {
  const _MobileVirtualControls({
    required this.onButtonChange,
    required this.onOpenMenu,
  });

  final void Function(int buttonId, bool pressed) onButtonChange;
  final VoidCallback onOpenMenu;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                _padBtn('L', 10, width: 72, height: 38),
                const Spacer(),
                OutlinedButton(
                  onPressed: onOpenMenu,
                  child: const Text('MENU'),
                ),
                const Spacer(),
                _padBtn('R', 11, width: 72, height: 38),
              ],
            ),
            const Spacer(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                SizedBox(
                  width: 148,
                  height: 148,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      Align(alignment: Alignment.topCenter, child: _padBtn('UP', 4)),
                      Align(alignment: Alignment.bottomCenter, child: _padBtn('DN', 5)),
                      Align(alignment: Alignment.centerLeft, child: _padBtn('LT', 6)),
                      Align(alignment: Alignment.centerRight, child: _padBtn('RT', 7)),
                    ],
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: 156,
                  height: 156,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      Align(alignment: Alignment.topCenter, child: _padBtn('Y', 9, circle: true)),
                      Align(alignment: Alignment.bottomCenter, child: _padBtn('B', 0, circle: true)),
                      Align(alignment: Alignment.centerLeft, child: _padBtn('X', 1, circle: true)),
                      Align(alignment: Alignment.centerRight, child: _padBtn('A', 8, circle: true)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _padBtn(
    String label,
    int buttonId, {
    double width = 48,
    double height = 48,
    bool circle = false,
  }) {
    return Listener(
      onPointerDown: (_) => onButtonChange(buttonId, true),
      onPointerUp: (_) => onButtonChange(buttonId, false),
      onPointerCancel: (_) => onButtonChange(buttonId, false),
      child: Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: ExonColors.surface2,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(8),
          border: Border.all(color: ExonColors.line2),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: ExonColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
