import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../config/build_target.dart';
import '../i18n/app_strings.dart';
import '../models/game.dart';
import '../models/platform_core.dart';
import '../services/app_settings_service.dart';
import '../services/controller_service.dart';
import '../services/game_macro_service.dart';
import '../services/libretro_ffi_service.dart';
import '../theme/exon_theme.dart';
import 'widgets/exon_art.dart';

class _SaveSlotInfo {
  const _SaveSlotInfo({
    required this.slotIndex,
    required this.statePath,
    required this.thumbPath,
    required this.exists,
    this.savedAt,
  });

  final int slotIndex;
  final String statePath;
  final String thumbPath;
  final bool exists;
  final DateTime? savedAt;
}

/// Oyun ici katman:
/// - `RawImage` tam boyutlu cizilir (4:3, 16:9, Ekrana Sigdir + Keskin/Yumusak/CRT)
/// - 3 slotlu gercek Save State + tarih/saat + kucuk ekran goruntusu onizlemesi
/// - Esc / TV Kumandasi Menu/Back menusu icinde oyuna ozel Makrolar (Aduket, Shoryuken vb.)
///   ve kullanicinin kendi ozel makrosunu olusturma destegi
class InGameOverlay extends StatefulWidget {
  const InGameOverlay({
    super.key,
    required this.game,
    required this.profileId,
    required this.targetConfig,
    required this.ffiService,
    required this.controllerService,
    required this.macroService,
    required this.settingsService,
    required this.strings,
    required this.saveStatePath,
    required this.onExit,
    this.launchError,
  });

  final GameEntry game;
  final String profileId;
  final BuildTargetConfig targetConfig;
  final LibretroFfiService ffiService;
  final ControllerService controllerService;
  final GameMacroService macroService;
  final AppSettingsService settingsService;
  final AppStrings strings;
  final String saveStatePath;
  final ValueChanged<int> onExit;
  final String? launchError;

  @override
  State<InGameOverlay> createState() => _InGameOverlayState();
}

class _InGameOverlayState extends State<InGameOverlay> {
  final DateTime _startedAt = DateTime.now();
  bool _menuShown = false;
  bool get _quickMenuOpen => _menuShown;
  set _quickMenuOpen(bool open) {
    _menuShown = open;
    widget.controllerService.input.capture(!open && widget.launchError == null);
    if (open) widget.ffiService.clearInputs();
  }

  StreamSubscription? _physical;
  AppLifecycleListener? _lifecycle;
  double _touchOpacity = 0.65;
  Timer? _frameTimer;
  ui.Image? _frameImage;
  bool _decoding = false;
  String? _toast;
  int _selectedSlot = 1;
  bool _facingRight = true;
  List<_SaveSlotInfo> _slots = const <_SaveSlotInfo>[];

  String get _saveDir => p.dirname(widget.saveStatePath);

  String _slotStatePath(int slot) => p.join(_saveDir, 'slot_$slot.state');
  String _slotThumbPath(int slot) => p.join(_saveDir, 'slot_$slot.png');
  String _slotMetaPath(int slot) => p.join(_saveDir, 'slot_$slot.json');

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    if (widget.launchError == null) {
      final input = widget.controllerService.input;
      _physical = input.events.listen((e) {
        if (!mounted || _quickMenuOpen) return;
        final action = widget.controllerService.route(e);
        if (action != null) {
          widget.ffiService.setButton(
              port: action.port, buttonId: action.button, pressed: e.down);
        }
      });
      input.capture(true);
      _lifecycle = AppLifecycleListener(
          onInactive: () {
            input.focus(false);
            widget.ffiService.clearInputs();
          },
          onResume: () => input.focus(true));
    }
    _refreshSlots();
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
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _lifecycle?.dispose();
    _physical?.cancel();
    widget.controllerService.input.capture(false);
    widget.controllerService.input.focus(true);
    _frameTimer?.cancel();
    _frameImage?.dispose();
    super.dispose();
  }

  Future<void> _refreshSlots() async {
    final List<_SaveSlotInfo> next = <_SaveSlotInfo>[];
    for (int s = 1; s <= 3; s++) {
      final File stFile = File(_slotStatePath(s));
      final File metaFile = File(_slotMetaPath(s));
      final bool exists = await stFile.exists() && (await stFile.length()) > 0;
      DateTime? savedAt;
      if (exists) {
        if (await metaFile.exists()) {
          try {
            final Map<String, dynamic> j =
                jsonDecode(await metaFile.readAsString())
                    as Map<String, dynamic>;
            savedAt = DateTime.tryParse(j['savedAt'] as String? ?? '');
          } catch (_) {}
        }
        savedAt ??= await stFile.lastModified();
      }
      next.add(
        _SaveSlotInfo(
          slotIndex: s,
          statePath: stFile.path,
          thumbPath: _slotThumbPath(s),
          exists: exists,
          savedAt: savedAt,
        ),
      );
    }
    if (mounted) setState(() => _slots = next);
  }

  Future<void> _saveToSlot(int slot) async {
    final Directory dir = Directory(_saveDir);
    if (!await dir.exists()) await dir.create(recursive: true);

    final int rc = widget.ffiService.saveStateToFile(_slotStatePath(slot));
    if (rc != 0) {
      _showNotice('Kayıt hatası: ${widget.ffiService.lastError}');
      return;
    }

    // Tarih/saat metadatasi ve anlik ekran goruntusu kaydet
    final DateTime now = DateTime.now();
    try {
      await File(_slotMetaPath(slot)).writeAsString(
        jsonEncode(<String, dynamic>{
          'slot': slot,
          'gameId': widget.game.id,
          'savedAt': now.toIso8601String(),
        }),
        flush: true,
      );
      if (_frameImage != null) {
        final ByteData? pngData =
            await _frameImage!.toByteData(format: ui.ImageByteFormat.png);
        if (pngData != null) {
          await File(_slotThumbPath(slot)).writeAsBytes(
            pngData.buffer.asUint8List(),
            flush: true,
          );
        }
      }
    } catch (_) {}

    await _refreshSlots();
    _showNotice('Hızlı kayıt alındı (Slot $slot)');
  }

  Future<void> _loadFromSlot(int slot) async {
    final int rc = widget.ffiService.loadStateFromFile(_slotStatePath(slot));
    if (rc != 0) {
      _showNotice('Yükleme hatası: ${widget.ffiService.lastError}');
      return;
    }
    setState(() => _quickMenuOpen = false);
    _showNotice('Slot $slot yüklendi');
  }

  Future<void> _triggerMacro(GameMacro macro) async {
    if (_quickMenuOpen) {
      setState(() => _quickMenuOpen = false);
      // Menunun kapanip bir kare akmasi icin kisa bekleme
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    _showNotice('Makro: ${macro.name}');
    await widget.macroService.executeMacro(
      macro: macro,
      facingRight: _facingRight,
      setButton: (int port, int buttonId, bool pressed) {
        widget.ffiService.setButton(
          port: port,
          buttonId: buttonId,
          pressed: pressed,
        );
      },
    );
  }

  Future<void> _openCustomMacroDialog() async {
    final TextEditingController nameCtrl = TextEditingController();
    final TextEditingController notationCtrl =
        TextEditingController(text: 'D, DR, R+Y');
    String? error;

    await showExonDialog<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setDlg) {
            return AlertDialog(
              backgroundColor: ExonColors.surface,
              title: const Text('Yeni Özel Makro Oluştur'),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TextField(
                      controller: nameCtrl,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Makro Adı',
                        hintText: 'Örn. Süper Aduket',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notationCtrl,
                      decoration: InputDecoration(
                        labelText: 'Tuş Dizisi (virgülle ayrılmış)',
                        hintText:
                            'D, DR, R+Y  (Yönler: U/D/L/R/DR/DL, Tuşlar: A/B/X/Y/L1/R1)',
                        errorText: error,
                      ),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Vazgeç'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final String name = nameCtrl.text.trim();
                    final List<MacroStep> steps =
                        GameMacroService.parseNotation(notationCtrl.text);
                    if (name.isEmpty || steps.isEmpty) {
                      setDlg(
                          () => error = 'Geçerli bir ad ve tuş dizisi girin.');
                      return;
                    }
                    await widget.macroService.addCustomMacro(
                      profileId: widget.profileId,
                      gameId: widget.game.id,
                      name: name,
                      comboText: notationCtrl.text.trim().toUpperCase(),
                      steps: steps,
                    );
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  child: const Text('Kaydet'),
                ),
              ],
            );
          },
        );
      },
    );
    nameCtrl.dispose();
    notationCtrl.dispose();
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (!mounted) return false;
    final LogicalKeyboardKey key = event.logicalKey;
    if (event is KeyDownEvent &&
        (key == LogicalKeyboardKey.escape ||
            key == LogicalKeyboardKey.goBack ||
            key == LogicalKeyboardKey.contextMenu)) {
      if (widget.launchError != null) {
        _exitSession();
      } else {
        widget.ffiService.clearInputs();
        setState(() => _quickMenuOpen = !_quickMenuOpen);
        if (_quickMenuOpen) _refreshSlots();
      }
      return true;
    }
    if (_quickMenuOpen || widget.launchError != null) return false;

    final String lbl =
        key.keyLabel.isNotEmpty ? key.keyLabel : (key.debugName ?? '');

    // Makro kisayol tuslari (F1-F4 vb.)
    if (event is KeyDownEvent) {
      for (final GameMacro m
          in widget.macroService.macrosForGame(widget.game)) {
        if (m.hotkey != null && m.hotkey!.toLowerCase() == lbl.toLowerCase()) {
          _triggerMacro(m);
          return true;
        }
      }
    }

    final gamepad = <LogicalKeyboardKey, int>{
      LogicalKeyboardKey.gameButtonA: 0,
      LogicalKeyboardKey.gameButtonB: 8,
      LogicalKeyboardKey.gameButtonX: 1,
      LogicalKeyboardKey.gameButtonY: 9,
      LogicalKeyboardKey.gameButtonLeft1: 10,
      LogicalKeyboardKey.gameButtonRight1: 11,
      LogicalKeyboardKey.gameButtonLeft2: 12,
      LogicalKeyboardKey.gameButtonRight2: 13,
      LogicalKeyboardKey.gameButtonSelect: 2,
      LogicalKeyboardKey.gameButtonStart: 3,
      LogicalKeyboardKey.select: 0,
    };
    final port = widget.controllerService.keyboardPort();
    final int? btnId =
        widget.controllerService.resolveLibretroButton(port, lbl) ??
            gamepad[key];
    if (btnId != null) {
      final bool pressed = event is KeyDownEvent || event is KeyRepeatEvent;
      widget.ffiService.setButton(
        port: port,
        buttonId: btnId,
        pressed: pressed,
      );
      return true;
    }
    return false;
  }

  void _showNotice(String msg) {
    if (!mounted) return;
    setState(() => _toast = msg);
    Future<void>.delayed(const Duration(seconds: 3), () {
      if (mounted && _toast == msg) setState(() => _toast = null);
    });
  }

  void _exitSession() {
    if (widget.launchError == null &&
        widget.settingsService.settings.autoSaveOnExit) {
      widget.ffiService.saveStateToFile(_slotStatePath(1));
    }
    final int elapsed = DateTime.now().difference(_startedAt).inSeconds;
    widget.ffiService.stopSession();
    widget.onExit(elapsed < 1 ? 1 : elapsed);
  }

  void _cycleAspect() {
    const List<GameAspectRatio> vals = GameAspectRatio.values;
    final int next =
        (vals.indexOf(widget.settingsService.settings.aspectRatio) + 1) %
            vals.length;
    widget.settingsService.setAspectRatio(vals[next]);
  }

  void _cycleFilter() {
    const List<GameVideoFilter> vals = GameVideoFilter.values;
    final int next =
        (vals.indexOf(widget.settingsService.settings.videoFilter) + 1) %
            vals.length;
    widget.settingsService.setVideoFilter(vals[next]);
  }

  String _aspectLabel(GameAspectRatio a) {
    switch (a) {
      case GameAspectRatio.original4x3:
        return 'Orijinal (4:3)';
      case GameAspectRatio.wide16x9:
        return 'Geniş (16:9)';
      case GameAspectRatio.fillScreen:
        return 'Ekrana Sığdır';
    }
  }

  String _filterLabel(GameVideoFilter f) {
    switch (f) {
      case GameVideoFilter.sharpPixel:
        return 'Keskin Piksel';
      case GameVideoFilter.smoothBilinear:
        return 'Yumuşatılmış';
      case GameVideoFilter.crtScanlines:
        return 'Klasik CRT';
    }
  }

  String _fmtDate(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}.${two(dt.month)}.${dt.year} ${two(dt.hour)}:${two(dt.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final PlatformSpec spec = PlatformCatalog.byPlatform(widget.game.platform);

    if (widget.launchError != null) {
      return Scaffold(
        backgroundColor: ExonColors.bg0,
        body: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 560),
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
                      'Oyun Başlatılamadı',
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
                    autofocus: true,
                    onPressed: _exitSession,
                    child: const Text('Kütüphaneye Dön'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        widget.settingsService,
        widget.macroService,
      ]),
      builder: (BuildContext context, Widget? _) {
        final AppSettings st = widget.settingsService.settings;
        final List<GameMacro> macros =
            widget.macroService.macrosForGame(widget.game);
        final FilterQuality fq =
            st.videoFilter == GameVideoFilter.smoothBilinear
                ? FilterQuality.medium
                : FilterQuality.none;

        final Widget videoSurface = _frameImage != null
            ? Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  RawImage(
                    image: _frameImage,
                    width: double.infinity,
                    height: double.infinity,
                    fit: st.aspectRatio == GameAspectRatio.fillScreen
                        ? BoxFit.fill
                        : BoxFit.contain,
                    filterQuality: fq,
                  ),
                  if (st.videoFilter == GameVideoFilter.crtScanlines)
                    const IgnorePointer(
                      child: CustomPaint(painter: _CrtScanlinesPainter()),
                    ),
                ],
              )
            : Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const CircularProgressIndicator(color: ExonColors.accent),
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
              );

        Widget stage;
        if (st.aspectRatio == GameAspectRatio.fillScreen) {
          stage = SizedBox.expand(child: videoSurface);
        } else {
          final double ratio =
              st.aspectRatio == GameAspectRatio.wide16x9 ? (16 / 9) : (4 / 3);
          stage = Center(
            child: AspectRatio(
              aspectRatio: ratio,
              child: Container(
                width: double.infinity,
                height: double.infinity,
                color: Colors.black,
                child: videoSurface,
              ),
            ),
          );
        }

        final _SaveSlotInfo? activeSlot = _slots.isEmpty
            ? null
            : _slots.firstWhere(
                (_SaveSlotInfo s) => s.slotIndex == _selectedSlot,
                orElse: () => _slots.first,
              );

        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: <Widget>[
              Positioned.fill(child: stage),
              if (widget.launchError == null &&
                  !MediaQuery.disableAnimationsOf(context))
                Positioned.fill(
                    child: IgnorePointer(
                        child: TweenAnimationBuilder<double>(
                  duration: const Duration(milliseconds: 1400),
                  tween: Tween(begin: 0, end: 1),
                  builder: (_, t, child) => Opacity(
                      opacity: 1 -
                          const Interval(1 / 1.4, 1, curve: Curves.ease)
                              .transform(t),
                      child: child),
                  child: ColoredBox(
                      color: const Color(0xff0b0d10),
                      child: Center(
                          child: ExonEntrance(
                              duration: const Duration(milliseconds: 500),
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const ExonLogoMark(size: 48),
                                    const SizedBox(height: 18),
                                    Text(widget.game.title,
                                        textAlign: TextAlign.center,
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineMedium),
                                    Text(spec.name),
                                  ])))),
                ))),
              if (widget.targetConfig.enableTouchVirtualControls &&
                  !_quickMenuOpen)
                Positioned.fill(
                  child: Opacity(
                    opacity: _touchOpacity,
                    child: MobileVirtualControls(
                      onButtonChange: (int buttonId, bool pressed) {
                        widget.ffiService.setButton(
                          port: 0,
                          buttonId: buttonId,
                          pressed: pressed,
                        );
                      },
                      onOpenMenu: () {
                        widget.ffiService.clearInputs();
                        setState(() => _quickMenuOpen = true);
                        _refreshSlots();
                      },
                    ),
                  ),
                ),
              if (!_quickMenuOpen &&
                  !widget.targetConfig.enableTouchVirtualControls)
                Positioned(
                  top: 18,
                  right: 20,
                  child: OutlinedButton(
                    onPressed: () {
                      widget.ffiService.clearInputs();
                      setState(() => _quickMenuOpen = true);
                      _refreshSlots();
                    },
                    child: Text(widget.targetConfig.target == ExonBuildTarget.tv
                        ? 'Menü'
                        : 'Menü (Esc)'),
                  ),
                ),
              Positioned(
                  top: 20,
                  right: 24,
                  child: IgnorePointer(
                      child: AnimatedSwitcher(
                    duration: Duration(
                        milliseconds:
                            MediaQuery.disableAnimationsOf(context) ? 0 : 300),
                    transitionBuilder: (child, animation) => AnimatedBuilder(
                        animation: animation,
                        child: child,
                        builder: (_, content) {
                          final t = const Cubic(.2, .7, .2, 1)
                              .transform(animation.value);
                          return Opacity(
                              opacity: t,
                              child: Transform.translate(
                                  offset: Offset(20 * (1 - t), 0),
                                  child: content));
                        }),
                    child: _toast == null
                        ? const SizedBox.shrink()
                        : Container(
                            key: ValueKey(_toast),
                            constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.sizeOf(context).width - 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: ExonColors.surface,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: ExonColors.accent),
                            ),
                            child: Text(
                              _toast!,
                              style: const TextStyle(
                                  color: ExonColors.textPrimary),
                            ),
                          ),
                  ))),
              if (_quickMenuOpen)
                Positioned.fill(
                    child: Container(
                  decoration: const BoxDecoration(color: Color(0x8a000000)),
                  alignment: Alignment.centerLeft,
                  child: ExonEntrance(
                    duration: const Duration(milliseconds: 250),
                    from: const Offset(-30, 0),
                    child: Container(
                      width: 416,
                      padding: const EdgeInsets.all(24),
                      color: ExonColors.bg1,
                      child: SingleChildScrollView(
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
                            const Divider(height: 24),
                            _qmButton(
                              widget.strings.quickMenuResume,
                              '',
                              () => setState(() => _quickMenuOpen = false),
                              autofocus: true,
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'HIZLI KAYIT / YÜKLEME (SAVE STATE)',
                              style: TextStyle(
                                fontSize: 10.5,
                                letterSpacing: 1.4,
                                fontWeight: FontWeight.w700,
                                color: ExonColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: <Widget>[
                                for (int s = 1; s <= 3; s++)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text('Slot $s'),
                                      selected: _selectedSlot == s,
                                      onSelected: (_) =>
                                          setState(() => _selectedSlot = s),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if (activeSlot != null)
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: ExonColors.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: ExonColors.line),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Container(
                                      width: 68,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        color: ExonColors.bg0,
                                        borderRadius: BorderRadius.circular(4),
                                        border:
                                            Border.all(color: ExonColors.line2),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: activeSlot.exists &&
                                              File(activeSlot.thumbPath)
                                                  .existsSync()
                                          ? Image.file(
                                              File(activeSlot.thumbPath),
                                              fit: BoxFit.cover,
                                              key: ValueKey<String>(
                                                '${activeSlot.thumbPath}_${activeSlot.savedAt?.millisecondsSinceEpoch}',
                                              ),
                                            )
                                          : const Icon(
                                              Icons.save_outlined,
                                              size: 20,
                                              color: ExonColors.textMuted,
                                            ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            activeSlot.exists
                                                ? 'Slot ${activeSlot.slotIndex} Kayıtlı'
                                                : 'Slot ${activeSlot.slotIndex} Boş',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: ExonColors.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            activeSlot.savedAt != null
                                                ? _fmtDate(activeSlot.savedAt!)
                                                : 'Henüz kayıt alınmadı',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: ExonColors.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 8),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () => _saveToSlot(_selectedSlot),
                                    icon: const Icon(Icons.save_alt, size: 16),
                                    label: Text('Kaydet (S$_selectedSlot)'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () =>
                                        _loadFromSlot(_selectedSlot),
                                    icon: const Icon(Icons.restore, size: 16),
                                    label: Text('Yükle (S$_selectedSlot)'),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 24),
                            // OYUNA OZEL MAKROLAR (Aduket, Shoryuken vb.)
                            Row(
                              children: <Widget>[
                                const Expanded(
                                  child: Text(
                                    'MAKROLAR / ÖZEL HAREKETLER',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      letterSpacing: 1.4,
                                      fontWeight: FontWeight.w700,
                                      color: ExonColors.textMuted,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => setState(
                                    () => _facingRight = !_facingRight,
                                  ),
                                  child: Text(
                                    _facingRight ? 'Yön: Sağ →' : 'Yön: ← Sol',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            for (final GameMacro m in macros)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: OutlinedButton(
                                  onPressed: () => _triggerMacro(m),
                                  child: Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              m.name,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              m.comboText,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: ExonColors.textMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (m.hotkey != null)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: ExonColors.surface2,
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            m.hotkey!,
                                            style: const TextStyle(
                                              fontFamily: 'monospace',
                                              fontSize: 11,
                                              color: ExonColors.accentText,
                                            ),
                                          ),
                                        ),
                                      if (m.isCustom)
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            size: 16,
                                            color: ExonColors.err,
                                          ),
                                          onPressed: () => widget.macroService
                                              .deleteCustomMacro(
                                            profileId: widget.profileId,
                                            gameId: widget.game.id,
                                            macroId: m.id,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: _openCustomMacroDialog,
                                icon: const Icon(Icons.add, size: 16),
                                label: const Text('Özel Makro Oluştur'),
                              ),
                            ),
                            const Divider(height: 20),
                            _qmButton(
                              'En-Boy Oranı',
                              _aspectLabel(st.aspectRatio),
                              _cycleAspect,
                            ),
                            _qmButton(
                              'Görüntü Filtresi',
                              _filterLabel(st.videoFilter),
                              _cycleFilter,
                            ),
                            if (widget.targetConfig
                                .enableTouchVirtualControls) ...<Widget>[
                              const SizedBox(height: 10),
                              const Text(
                                'Sanal Kontrolcü Saydamlığı',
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
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton(
                                onPressed: _exitSession,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: ExonColors.err,
                                  side: const BorderSide(color: ExonColors.err),
                                ),
                                child: Text(widget.strings.quickMenuExit),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )),
            ],
          ),
        );
      },
    );
  }

  Widget _qmButton(
    String label,
    String trailing,
    VoidCallback onPressed, {
    bool autofocus = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          autofocus: autofocus,
          onPressed: onPressed,
          child: Row(
            children: <Widget>[
              Text(label),
              const Spacer(),
              if (trailing.isNotEmpty)
                Text(
                  trailing,
                  style: const TextStyle(
                    fontSize: 12,
                    color: ExonColors.accentText,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CrtScanlinesPainter extends CustomPainter {
  const _CrtScanlinesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint line = Paint()..color = const Color(0x40000000);
    for (double y = 0; y < size.height; y += 4) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1.5), line);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class MobileVirtualControls extends StatelessWidget {
  const MobileVirtualControls({
    super.key,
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
                  child: const Text('MENÜ'),
                ),
                const Spacer(),
                _padBtn('R', 11, width: 72, height: 38),
              ],
            ),
            const Spacer(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Flexible(
                    flex: 6,
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _TouchStick(onButtonChange: onButtonChange))),
                const SizedBox(width: 8),
                const Spacer(),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  _padBtn('Start', 3),
                  _padBtn('Select', 2),
                ]),
                const Spacer(),
                Flexible(
                    flex: 6,
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SizedBox(
                          width: 156,
                          height: 156,
                          child: Stack(
                            alignment: Alignment.center,
                            children: <Widget>[
                              Align(
                                  alignment: Alignment.topCenter,
                                  child: _padBtn('Y', 1, circle: true)),
                              Align(
                                  alignment: Alignment.bottomCenter,
                                  child: _padBtn('B', 0, circle: true)),
                              Align(
                                  alignment: Alignment.centerLeft,
                                  child: _padBtn('X', 9, circle: true)),
                              Align(
                                  alignment: Alignment.centerRight,
                                  child: _padBtn('A', 8, circle: true)),
                            ],
                          ),
                        ))),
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

class _TouchStick extends StatefulWidget {
  const _TouchStick({required this.onButtonChange});
  final void Function(int, bool) onButtonChange;
  @override
  State<_TouchStick> createState() => _TouchStickState();
}

class _TouchStickState extends State<_TouchStick> {
  Offset position = Offset.zero;
  Set<int> held = {};
  int? pointer;

  void move(Offset delta) {
    final offset = delta.distance > 48 ? delta * (48 / delta.distance) : delta;
    final next = {
      if (offset.dy < -14) 4,
      if (offset.dy > 14) 5,
      if (offset.dx < -14) 6,
      if (offset.dx > 14) 7,
    };
    for (final id in held.difference(next)) {
      widget.onButtonChange(id, false);
    }
    for (final id in next.difference(held)) {
      widget.onButtonChange(id, true);
    }
    held = next;
    setState(() => position = offset);
  }

  void release(PointerEvent e) {
    if (pointer != e.pointer) return;
    pointer = null;
    move(Offset.zero);
  }

  @override
  void dispose() {
    for (final id in held) {
      widget.onButtonChange(id, false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Yön çubuğu',
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            if (pointer != null) return;
            pointer = e.pointer;
            move(e.localPosition - const Offset(74, 74));
          },
          onPointerMove: (e) {
            if (pointer == e.pointer) {
              move(e.localPosition - const Offset(74, 74));
            }
          },
          onPointerUp: release,
          onPointerCancel: release,
          child: Container(
            width: 148,
            height: 148,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ExonColors.surface,
                border: Border.all(color: ExonColors.line2)),
            child: Transform.translate(
                offset: position,
                child: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ExonColors.surface3,
                        border: Border.all(color: ExonColors.accentText)))),
          ),
        ),
      );
}
