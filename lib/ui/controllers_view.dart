import 'dart:async';
import 'widgets/controller_rings.dart';
import 'widgets/exon_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/controller_slot.dart';
import '../services/controller_service.dart';
import '../theme/exon_theme.dart';
import 'widgets/exon_art.dart';

/// Sade, anlasilir ve tutarli Kontrolcu Ayarlari ekrani.
/// - 5 Gamepad + 2 TV Kumandasi slotu
/// - Modern Gamepad <-> Atari Kolu (Arcade/Joystick) mod gecisinde sema ve tus
///   listesi anlik degisir, kalici kaydedilir ve emulatore dogrudan uygulanir.
class ControllersView extends StatefulWidget {
  const ControllersView({
    super.key,
    required this.controllerService,
  });

  final ControllerService controllerService;

  @override
  State<ControllersView> createState() => _ControllersViewState();
}

class _ControllersViewState extends State<ControllersView> {
  String _selectedSlotId = 'p1';
  String? _assigningBtnId;
  bool _sequential = false;
  bool _liveTest = false;
  String? _lastHitBtnId;
  String? _lastHitKey;
  StreamSubscription? _physical;
  bool _capturing = false;
  void _syncCapture() {
    final needed = _assigningBtnId != null || _liveTest;
    if (needed == _capturing) return;
    _capturing = needed;
    widget.controllerService.input.capture(needed);
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    final service = widget.controllerService;
    _physical = service.input.events.listen((e) {
      if (!mounted || !e.down) return;
      final index = service.deviceSlot(e.device);
      if (index == null) return;
      final slot = service.slots[index];
      if (slot.id != _selectedSlotId) return;
      if (_assigningBtnId != null) {
        _bind(slot, 'Pad ${e.button}');
        return;
      }
      final action = service.route(e);
      final def = ControllerService.buttonsForMode(slot.mode)
          .where((b) => b.libretroId == action?.button)
          .firstOrNull;
      setState(() {
        _lastHitBtnId = def?.id;
        _lastHitKey = 'Pad ${e.button}';
      });
    });
  }

  @override
  void dispose() {
    _physical?.cancel();
    widget.controllerService.input.capture(false);
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    super.dispose();
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (!mounted || event is! KeyDownEvent) return false;
    final List<ControllerSlot> slots = widget.controllerService.slots;
    if (slots.isEmpty) return false;
    final ControllerSlot slot = slots.firstWhere(
      (ControllerSlot s) => s.id == _selectedSlotId,
      orElse: () => slots.first,
    );
    return _onKey(event, slot);
  }

  String _keyLabelFromEvent(KeyEvent event) {
    final String lbl = event.logicalKey.keyLabel;
    if (lbl.isNotEmpty) return lbl;
    return event.logicalKey.debugName ?? 'Key';
  }

  void _bind(ControllerSlot slot, String keyLabel) {
    final String targetBtn = _assigningBtnId!;
    setState(() {
      final defs = ControllerService.buttonsForMode(slot.mode);
      final next = defs.indexWhere((b) => b.id == targetBtn) + 1;
      _assigningBtnId =
          _sequential && next > 0 && next < defs.length ? defs[next].id : null;
      if (_assigningBtnId == null) _sequential = false;
      _lastHitBtnId = targetBtn;
      _lastHitKey = keyLabel;
    });
    widget.controllerService.assignButton(
      slotId: slot.id,
      buttonId: targetBtn,
      keyLabel: keyLabel,
    );
  }

  Widget _devicePicker(ControllerSlot slot) {
    final service = widget.controllerService;
    final selected = service.selectedDevice(slot.id);
    final devices = service.input.devices;
    return Row(key: const ValueKey('device-picker'), children: [
      Expanded(
          child: DropdownButton<String>(
              value: selected ?? '',
              isExpanded: true,
              menuMaxHeight: 320,
              items: [
                DropdownMenuItem(
                    value: '',
                    child: Text(
                        slot.id == 'p1' ? 'Cihaz • Otomatik' : 'Cihaz seç')),
                if (selected != null && !devices.any((d) => d.id == selected))
                  DropdownMenuItem(
                      value: selected,
                      child: Text(service.deviceName(slot.id),
                          overflow: TextOverflow.ellipsis)),
                for (final d in devices)
                  DropdownMenuItem(
                      value: d.id,
                      child: Text(
                          '${d.remote ? "TV kumandası" : "Oyun kolu"} • ${d.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (value) {
                setState(() {
                  _liveTest = false;
                  _assigningBtnId = null;
                  _lastHitBtnId = null;
                });
                service.selectDevice(slot.id, value);
              })),
      IconButton(
          tooltip: 'Cihazları yenile',
          icon: const Icon(Icons.refresh),
          onPressed: () async {
            await service.input.refresh();
            if (mounted && service.input.devices.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text(
                      'Cihaz bulunamadı. Oyun kolunu veya TV kumandasını sistem ayarlarından eşleştirin.')));
            }
          })
    ]);
  }

  bool _onKey(KeyEvent event, ControllerSlot slot) {
    final String keyLabel = _keyLabelFromEvent(event);

    if (_assigningBtnId != null) {
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        setState(() {
          _assigningBtnId = null;
          _sequential = false;
        });
        return true;
      }
      _bind(slot, keyLabel);
      return true;
    }

    if (_liveTest && event.logicalKey == LogicalKeyboardKey.escape) {
      setState(() => _liveTest = false);
      return true;
    }
    // Canli giris testi
    for (final ControlButtonDef b
        in ControllerService.buttonsForMode(slot.mode)) {
      final String bound = slot.bindings[b.id] ?? b.defaultKey;
      if (bound.toLowerCase() == keyLabel.toLowerCase()) {
        setState(() {
          _lastHitBtnId = b.id;
          _lastHitKey = keyLabel;
        });
        return _liveTest;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controllerService,
      builder: (BuildContext context, Widget? _) {
        final List<ControllerSlot> slots = widget.controllerService.slots;
        if (slots.isEmpty) return const SizedBox.shrink();
        final ControllerSlot slot = slots.firstWhere(
          (ControllerSlot s) => s.id == _selectedSlotId,
          orElse: () => slots.first,
        );
        final List<ControlButtonDef> defs =
            ControllerService.buttonsForMode(slot.mode);

        _syncCapture();
        if (MediaQuery.sizeOf(context).width < 1150) {
          return ListView(padding: const EdgeInsets.all(16), children: [
            DropdownButton<String>(
                value: slot.id,
                isExpanded: true,
                items: [
                  for (final s in slots)
                    DropdownMenuItem(value: s.id, child: Text(s.name))
                ],
                onChanged: (id) {
                  if (id != null) {
                    setState(() {
                      _selectedSlotId = id;
                      _assigningBtnId = null;
                      _lastHitBtnId = null;
                    });
                  }
                }),
            if (slot.kind == ControllerSlotKind.gamepad)
              DropdownButton<ControllerLayoutMode>(
                  value: slot.mode,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(
                        value: ControllerLayoutMode.modernGamepad,
                        child: Text('Modern Gamepad')),
                    DropdownMenuItem(
                        value: ControllerLayoutMode.classicArcade,
                        child: Text('Atari Kolu (Arcade)')),
                    DropdownMenuItem(
                        value: ControllerLayoutMode.keyboardPc,
                        child: Text('Klavye (PC)')),
                  ],
                  onChanged: (mode) {
                    if (mode == null) return;
                    setState(() {
                      _assigningBtnId = null;
                      _sequential = false;
                    });
                    widget.controllerService.setSlotMode(slot.id, mode);
                  }),
            if (slot.mode != ControllerLayoutMode.keyboardPc)
              _devicePicker(slot),
            SizedBox(height: 220, child: _diagram(slot)),
            for (final b in defs)
              ListTile(
                  title: Text(b.functionLabel),
                  leading: Text(b.shortLabel),
                  trailing: Text(_assigningBtnId == b.id
                      ? 'Tuş bekleniyor…'
                      : slot.bindings[b.id] ?? b.defaultKey),
                  onTap: () => setState(() {
                        _assigningBtnId = b.id;
                        _sequential = false;
                      })),
            OutlinedButton.icon(
                icon: const Icon(Icons.restart_alt),
                label: const Text('Sıfırla'),
                onPressed: () {
                  setState(() {
                    _assigningBtnId = null;
                    _sequential = false;
                  });
                  widget.controllerService.resetSlotDefaults(slot.id);
                }),
          ]);
        }

        return Row(
          children: <Widget>[
            // Sol: 5 Gamepad + 2 TV Kumandasi slotlari
            Container(
              width: 296,
              decoration: const BoxDecoration(
                color: ExonColors.bg1,
                border: Border(right: BorderSide(color: ExonColors.line)),
              ),
              child: ListView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                children: <Widget>[
                  const Padding(
                    padding: EdgeInsets.fromLTRB(4, 4, 4, 8),
                    child: Text(
                      'OYUNCU GAMEPAD SLOTLARI (1-5)',
                      style: TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w700,
                        color: ExonColors.textMuted,
                      ),
                    ),
                  ),
                  for (final ControllerSlot s in slots.where(
                      (ControllerSlot x) =>
                          x.kind == ControllerSlotKind.gamepad))
                    _slotCard(s, s.id == slot.id),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(4, 14, 4, 8),
                    child: Text(
                      'TV / TV BOX KUMANDALARI (1–2)',
                      style: TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w700,
                        color: ExonColors.textMuted,
                      ),
                    ),
                  ),
                  for (final ControllerSlot s in slots.where(
                      (ControllerSlot x) =>
                          x.kind == ControllerSlotKind.tvRemote))
                    _slotCard(s, s.id == slot.id),
                ],
              ),
            ),
            // Sag: Mod Secimi + Canli Vektor Sema + Tus Esleme Listesi
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(32, 20, 32, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              slot.name,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: ExonColors.textPrimary,
                              ),
                            ),
                            Text(
                              slot.mode == ControllerLayoutMode.keyboardPc
                                  ? 'Klavye'
                                  : slot.kind == ControllerSlotKind.tvRemote
                                      ? 'TV kumandası • Oyuncu ${slot.id.substring(1)}'
                                      : 'Oyuncu girişi',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: ExonColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                        if (slot.kind == ControllerSlotKind.gamepad)
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: ExonColors.bg1,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: ExonColors.line),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                _modeSwitchBtn(
                                  label: 'Modern Gamepad',
                                  icon: Icons.sports_esports_outlined,
                                  selected: slot.mode ==
                                      ControllerLayoutMode.modernGamepad,
                                  onTap: () {
                                    setState(() {
                                      _assigningBtnId = null;
                                      _sequential = false;
                                    });
                                    widget.controllerService.setSlotMode(
                                      slot.id,
                                      ControllerLayoutMode.modernGamepad,
                                    );
                                  },
                                ),
                                const SizedBox(width: 4),
                                _modeSwitchBtn(
                                  label: 'Atari Kolu (Arcade)',
                                  icon: Icons.gamepad_outlined,
                                  selected: slot.mode ==
                                      ControllerLayoutMode.classicArcade,
                                  onTap: () {
                                    setState(() {
                                      _assigningBtnId = null;
                                      _sequential = false;
                                    });
                                    widget.controllerService.setSlotMode(
                                      slot.id,
                                      ControllerLayoutMode.classicArcade,
                                    );
                                  },
                                ),
                                const SizedBox(width: 4),
                                _modeSwitchBtn(
                                  label: 'Klavye (PC)',
                                  icon: Icons.keyboard_outlined,
                                  selected: slot.mode ==
                                      ControllerLayoutMode.keyboardPc,
                                  onTap: () {
                                    setState(() {
                                      _assigningBtnId = null;
                                      _sequential = false;
                                    });
                                    widget.controllerService.setSlotMode(
                                      slot.id,
                                      ControllerLayoutMode.keyboardPc,
                                    );
                                  },
                                ),
                              ],
                            ),
                          )
                        else
                          const ExonStatusPill(
                            label: 'TV Kumandası (D-Pad) Modu',
                            tone: PillTone.accent,
                          ),
                      ],
                    ),
                    if (slot.mode != ControllerLayoutMode.keyboardPc)
                      _devicePicker(slot),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          // Sol: Canli degisen vektor kontrolcu semasi
                          Expanded(
                            flex: 6,
                            child: Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: ExonColors.surface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: ExonColors.line),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    runSpacing: 6,
                                    children: <Widget>[
                                      Text(
                                        slot.mode ==
                                                ControllerLayoutMode
                                                    .classicArcade
                                            ? 'ATARI KOLU / ARCADE ŞEMASI'
                                            : slot.mode ==
                                                    ControllerLayoutMode
                                                        .keyboardPc
                                                ? 'PC KLAVYE ŞEMASI (WASD + J/K/U/I)'
                                                : slot.mode ==
                                                        ControllerLayoutMode
                                                            .tvRemoteDpad
                                                    ? 'TV KUMANDASI ŞEMASI'
                                                    : 'MODERN GAMEPAD ŞEMASI',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          letterSpacing: 1.5,
                                          fontWeight: FontWeight.w700,
                                          color: ExonColors.textMuted,
                                        ),
                                      ),
                                      ExonStatusPill(
                                        label: _assigningBtnId != null
                                            ? 'Tuş Bekleniyor'
                                            : _liveTest
                                                ? 'Canlı Test Açık'
                                                : 'Canlı Test Hazır',
                                        tone: _assigningBtnId != null
                                            ? PillTone.accent
                                            : PillTone.ok,
                                      ),
                                    ],
                                  ),
                                  Expanded(
                                    child: _diagram(slot),
                                  ),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: ExonColors.bg1,
                                      borderRadius: BorderRadius.circular(6),
                                      border:
                                          Border.all(color: ExonColors.line),
                                    ),
                                    child: Text(
                                      _assigningBtnId != null
                                          ? 'Yeni tuş bekleniyor — klavyeden atamak istediğiniz tuşa basın (İptal: Esc)'
                                          : _lastHitKey != null
                                              ? 'Algılanan tuş: $_lastHitKey -> $_lastHitBtnId (Değişiklikler otomatik kaydedilir ve emülatöre uygulanır)'
                                              : 'Sağdaki listeden bir fonksiyona tıklayıp tuşa basın; değişiklikler anında emülatöre kaydedilir.',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: ExonColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(spacing: 8, children: [
                                        OutlinedButton.icon(
                                            onPressed: () => setState(() {
                                                  _liveTest = !_liveTest;
                                                  _assigningBtnId = null;
                                                  _sequential = false;
                                                }),
                                            icon: const Icon(Icons.bolt,
                                                size: 16),
                                            label: Text(_liveTest
                                                ? 'Testi Bitir'
                                                : 'Canlı Giriş Testi')),
                                        OutlinedButton.icon(
                                            onPressed: defs.isEmpty
                                                ? null
                                                : () => setState(() {
                                                      _assigningBtnId =
                                                          defs.first.id;
                                                      _sequential = true;
                                                      _liveTest = false;
                                                    }),
                                            icon: const Icon(
                                                Icons.format_list_numbered,
                                                size: 16),
                                            label: const Text(
                                                'Sırayla Tümünü Ata')),
                                        TextButton.icon(
                                            onPressed: () {
                                              setState(() {
                                                _assigningBtnId = null;
                                                _sequential = false;
                                                _liveTest = false;
                                              });
                                              widget.controllerService
                                                  .resetSlotDefaults(slot.id);
                                            },
                                            icon: const Icon(Icons.restart_alt,
                                                size: 16),
                                            label: const Text(
                                                'Varsayılana Sıfırla'))
                                      ])),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 18),
                          // Sag: Secilen moda ozel tus esleme listesi
                          Expanded(
                            flex: 5,
                            child: Container(
                              decoration: BoxDecoration(
                                color: ExonColors.surface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: ExonColors.line),
                              ),
                              child: ListView.separated(
                                padding: const EdgeInsets.all(10),
                                itemCount: defs.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 4),
                                itemBuilder: (BuildContext _, int i) {
                                  final ControlButtonDef b = defs[i];
                                  final String bound =
                                      slot.bindings[b.id] ?? b.defaultKey;
                                  final bool assigning =
                                      _assigningBtnId == b.id;
                                  final bool hit = _lastHitBtnId == b.id;
                                  return InkWell(
                                    onTap: () {
                                      setState(() {
                                        _assigningBtnId = b.id;
                                        _sequential = false;
                                      });
                                    },
                                    borderRadius: BorderRadius.circular(6),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: assigning
                                            ? ExonColors.accentSoft
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: assigning
                                              ? ExonColors.accent
                                              : Colors.transparent,
                                        ),
                                      ),
                                      child: Row(
                                        children: <Widget>[
                                          AnimatedContainer(
                                            duration: const Duration(
                                                milliseconds: 120),
                                            width: 44,
                                            height: 28,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: hit
                                                  ? ExonColors.accent
                                                  : ExonColors.bg1,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              border: Border.all(
                                                color: ExonColors.line2,
                                              ),
                                            ),
                                            child: Text(
                                              b.shortLabel,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: ExonColors.textPrimary,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              b.functionLabel,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: ExonColors.textPrimary,
                                              ),
                                            ),
                                          ),
                                          _assignmentLabel(
                                              assigning,
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: ExonColors.bg1,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                  border: Border.all(
                                                    color: assigning
                                                        ? ExonColors.warn
                                                        : ExonColors.line2,
                                                  ),
                                                ),
                                                child: Text(
                                                  assigning
                                                      ? 'Tuş Bekleniyor...'
                                                      : bound,
                                                  style: TextStyle(
                                                    fontFamily: 'monospace',
                                                    fontSize: 11.5,
                                                    color: assigning
                                                        ? ExonColors.warn
                                                        : ExonColors.accentText,
                                                  ),
                                                ),
                                              )),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _slotCard(ControllerSlot s, bool selected) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: InkWell(
        onTap: () => setState(() {
          _selectedSlotId = s.id;
          _assigningBtnId = null;
          _lastHitBtnId = null;
        }),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: selected ? ExonColors.surface2 : ExonColors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? ExonColors.accent : ExonColors.line,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: ExonColors.bg1,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: ExonColors.line2),
                ),
                child: Icon(
                  s.kind == ControllerSlotKind.tvRemote
                      ? Icons.settings_remote
                      : s.mode == ControllerLayoutMode.classicArcade
                          ? Icons.gamepad_outlined
                          : s.mode == ControllerLayoutMode.keyboardPc
                              ? Icons.keyboard_outlined
                              : Icons.sports_esports_outlined,
                  size: 18,
                  color: selected
                      ? ExonColors.accentText
                      : ExonColors.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      s.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: ExonColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.mode == ControllerLayoutMode.classicArcade
                          ? 'Atari Kolu (Arcade)'
                          : s.mode == ControllerLayoutMode.keyboardPc
                              ? 'Klavye (PC)'
                              : s.mode == ControllerLayoutMode.tvRemoteDpad
                                  ? 'TV Kumandası'
                                  : 'Modern Gamepad',
                      style: const TextStyle(
                        fontSize: 11,
                        color: ExonColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              ExonStatusPill(
                label: widget.controllerService.connected(s)
                    ? 'Bağlı'
                    : 'Beklemede',
                tone: widget.controllerService.connected(s)
                    ? PillTone.ok
                    : PillTone.neutral,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _assignmentLabel(bool active, Widget text) {
    if (!active) return text;
    return ExonLoop(
        duration: const Duration(seconds: 1),
        child: text,
        builder: (phase, child) => Opacity(
            opacity: 1 - .65 * Curves.ease.transform(1 - (phase * 2 - 1).abs()),
            child: child));
  }

  Widget _diagram(ControllerSlot slot) {
    final hit = _assigningBtnId ?? _lastHitBtnId;
    if (slot.mode == ControllerLayoutMode.keyboardPc) {
      return FittedBox(
          child: CustomPaint(
              size: const Size(480, 240),
              painter: _ControllerDiagramPainter(
                  mode: slot.mode,
                  highlightedBtn: hit,
                  isAssigning: _assigningBtnId != null)));
    }
    final name = switch (slot.mode) {
      ControllerLayoutMode.classicArcade => 'arcade',
      ControllerLayoutMode.tvRemoteDpad => 'remote',
      _ => 'modern',
    };
    final diagram = AnimatedSwitcher(
        duration: const Duration(milliseconds: 120),
        child: SvgPicture.asset('assets/controllers/$name.svg',
            key: ValueKey((name, hit, _assigningBtnId)),
            colorMapper: hit == null
                ? null
                : _ButtonColor(hit, _assigningBtnId != null)));
    final ring = controllerRings['$name/$_assigningBtnId'];
    if (ring == null) return diagram;
    final size = name == 'remote' ? const Size(240, 520) : const Size(640, 400);
    final pivot =
        Alignment(2 * ring.$1 / size.width - 1, 2 * ring.$2 / size.height - 1);
    return Stack(clipBehavior: Clip.none, children: [
      diagram,
      Positioned.fill(
          child: IgnorePointer(
              child: FittedBox(
                  child: SizedBox.fromSize(
                      size: size,
                      child: ExonLoop(
                          key: ValueKey('$name/$_assigningBtnId'),
                          duration: const Duration(milliseconds: 1100),
                          child: SvgPicture.string(
                              '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${size.width} ${size.height}"><g fill="none" stroke="#3B82F6" stroke-width="3">${ring.$3}</g></svg>'),
                          builder: (phase, child) {
                            final t = Curves.easeOut.transform(phase);
                            return Opacity(
                                opacity: 1 - t,
                                child: Transform.scale(
                                    scale: 1 + .6 * t,
                                    alignment: pivot,
                                    child: child));
                          })))))
    ]);
  }

  Widget _modeSwitchBtn({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? ExonColors.surface2 : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? ExonColors.accent : Colors.transparent,
          ),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              icon,
              size: 16,
              color:
                  selected ? ExonColors.accentText : ExonColors.textSecondary,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? ExonColors.textPrimary
                    : ExonColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Modern Gamepad, Atari Kolu (Arcade/Joystick) ve TV Kumandasi icin ayri teknik semalar.
class _ControllerDiagramPainter extends CustomPainter {
  _ControllerDiagramPainter({
    required this.mode,
    required this.highlightedBtn,
    required this.isAssigning,
  });

  final ControllerLayoutMode mode;
  final String? highlightedBtn;
  final bool isAssigning;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint bodyPaint = Paint()..color = const Color(0xFF171A20);
    final Paint borderPaint = Paint()
      ..color = const Color(0xFF3A4250)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final double cx = size.width / 2;
    final double cy = size.height / 2;

    if (mode == ControllerLayoutMode.keyboardPc) {
      // PC Klavye semasi: Sol W/A/S/D yon blogu + Sag J/K/U/I + O/P + Shift/Enter
      final RRect kb = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: 440, height: 210),
        const Radius.circular(12),
      );
      canvas.drawRRect(kb, bodyPaint);
      canvas.drawRRect(kb, borderPaint);

      // Sol W/A/S/D
      _drawRectBtn(
          canvas,
          Rect.fromCenter(
              center: Offset(cx - 132, cy - 34), width: 40, height: 36),
          'up',
          'W');
      _drawRectBtn(
          canvas,
          Rect.fromCenter(
              center: Offset(cx - 176, cy + 8), width: 40, height: 36),
          'left',
          'A');
      _drawRectBtn(
          canvas,
          Rect.fromCenter(
              center: Offset(cx - 132, cy + 8), width: 40, height: 36),
          'down',
          'S');
      _drawRectBtn(
          canvas,
          Rect.fromCenter(
              center: Offset(cx - 88, cy + 8), width: 40, height: 36),
          'right',
          'D');

      // Sag aksiyon tuslari (U/I/O/P ve J/K)
      _drawRectBtn(
          canvas,
          Rect.fromCenter(
              center: Offset(cx + 42, cy - 34), width: 40, height: 36),
          'x',
          'U');
      _drawRectBtn(
          canvas,
          Rect.fromCenter(
              center: Offset(cx + 86, cy - 34), width: 40, height: 36),
          'y',
          'I');
      _drawRectBtn(
          canvas,
          Rect.fromCenter(
              center: Offset(cx + 130, cy - 34), width: 40, height: 36),
          'l1',
          'O');
      _drawRectBtn(
          canvas,
          Rect.fromCenter(
              center: Offset(cx + 174, cy - 34), width: 40, height: 36),
          'r1',
          'P');
      _drawRectBtn(
          canvas,
          Rect.fromCenter(
              center: Offset(cx + 58, cy + 8), width: 40, height: 36),
          'a',
          'J');
      _drawRectBtn(
          canvas,
          Rect.fromCenter(
              center: Offset(cx + 102, cy + 8), width: 40, height: 36),
          'b',
          'K');

      // Alt Select / Start
      _drawRectBtn(
          canvas,
          Rect.fromCenter(
              center: Offset(cx - 56, cy + 62), width: 92, height: 32),
          'select',
          'SHIFT');
      _drawRectBtn(
          canvas,
          Rect.fromCenter(
              center: Offset(cx + 112, cy + 62), width: 108, height: 32),
          'start',
          'ENTER');
      return;
    }
  }

  void _drawRectBtn(Canvas canvas, Rect rect, String id, String label) {
    final bool active = highlightedBtn == id;
    final RRect rr = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    canvas.drawRRect(
      rr,
      Paint()..color = active ? ExonColors.accent : ExonColors.surface2,
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..color = active ? ExonColors.accentText : const Color(0xFF4A5363)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    _paintText(canvas, rect.center, label,
        active ? Colors.white : ExonColors.textSecondary);
  }

  void _paintText(Canvas canvas, Offset center, String text, Color color) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _ControllerDiagramPainter oldDelegate) {
    return oldDelegate.mode != mode ||
        oldDelegate.highlightedBtn != highlightedBtn ||
        oldDelegate.isAssigning != isAssigning;
  }
}

class _ButtonColor extends ColorMapper {
  const _ButtonColor(this.button, this.assigning);
  final String button;
  final bool assigning;

  @override
  Color substitute(
      String? id, String elementName, String attributeName, Color color) {
    if (id == 'lbl-$button') return Colors.white;
    if (id == 'shape-$button') {
      if (attributeName == 'stroke') return ExonColors.accentText;
      if (attributeName == 'fill') {
        return assigning ? const Color(0xff1e2a3f) : ExonColors.accent;
      }
    }
    return color;
  }

  @override
  bool operator ==(Object other) =>
      other is _ButtonColor &&
      other.button == button &&
      other.assigning == assigning;
  @override
  int get hashCode => Object.hash(button, assigning);
}
