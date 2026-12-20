import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/build_target.dart';
import '../models/game.dart';
import '../models/platform_core.dart';
import '../services/controller_service.dart';
import '../services/libretro_ffi_service.dart';
import '../theme/exon_theme.dart';

/// Oyun ici katman:
/// - C++17 libretro RGBA8888 video tamponunu `RawImage` olarak 60 FPS cizer
/// - `ControllerService` uzerinden secili modun (Modern Gamepad / Atari Kolu)
///   kalici tus atamalarini dogrudan emulatore uygular
/// - Hata varsa sessizce kapanmaz; net hata mesaji ve kok nedenini gosterir
class InGameOverlay extends StatefulWidget {
  const InGameOverlay({
    super.key,
    required this.game,
    required this.targetConfig,
    required this.ffiService,
    required this.controllerService,
    required this.saveStatePath,
    required this.onExit,
    this.launchError,
  });

  final GameEntry game;
  final BuildTargetConfig targetConfig;
  final LibretroFfiService ffiService;
  final ControllerService controllerService;
  final String saveStatePath;
  final ValueChanged<int> onExit;
  final String? launchError;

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

  @override
  void initState() {
    super.initState();
    if (widget.launchError == null) {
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

    if (widget.launchError != null) {
      return Scaffold(
        backgroundColor: ExonColors.bg0,
        body: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 540),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: ExonColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: ExonColors.err),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Row(
                  children: <Widget>[
                    Icon(Icons.error_outline, color: ExonColors.err, size: 24),
                    SizedBox(width: 10),
                    Text(
                      'Oyun Baslatilamadi',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: ExonColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  widget.launchError!,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: ExonColors.textSecondary,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: _exitSession,
                    child: const Text('Kutuphaneye Don'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Focus(
      autofocus: true,
      onKeyEvent: (FocusNode _, KeyEvent event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          setState(() => _quickMenuOpen = !_quickMenuOpen);
          return KeyEventResult.handled;
        }
        if (!_quickMenuOpen) {
          final String lbl = event.logicalKey.keyLabel.isNotEmpty
              ? event.logicalKey.keyLabel
              : (event.logicalKey.debugName ?? '');
          final int? btnId =
              widget.controllerService.resolveLibretroButton(0, lbl);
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
                            const CircularProgressIndicator(
                              color: ExonColors.accent,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              '${spec.shortLabel} • ${widget.game.title}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: ExonColors.textPrimary,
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
                          final int rc = widget.ffiService
                              .saveStateToFile(widget.saveStatePath);
                          _showNotice(
                            rc == 0
                                ? 'Hizli kayit alindi (Slot 1)'
                                : widget.ffiService.lastError,
                          );
                        }),
                        _qmButton('Son Kaydi Yukle', () {
                          final int rc = widget.ffiService
                              .loadStateFromFile(widget.saveStatePath);
                          _showNotice(
                            rc == 0
                                ? 'Kayit yuklendi'
                                : widget.ffiService.lastError,
                          );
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
