import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  String? _lastHitBtnId;
  String? _lastHitKey;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
  }

  @override
  void dispose() {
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

  bool _onKey(KeyEvent event, ControllerSlot slot) {
    final String keyLabel = _keyLabelFromEvent(event);

    if (_assigningBtnId != null) {
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        setState(() => _assigningBtnId = null);
        return true;
      }
      final String targetBtn = _assigningBtnId!;
      setState(() {
        _assigningBtnId = null;
        _lastHitBtnId = targetBtn;
        _lastHitKey = keyLabel;
      });
      widget.controllerService.assignButton(
        slotId: slot.id,
        buttonId: targetBtn,
        keyLabel: keyLabel,
      );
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
        return false;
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

        return Row(
          children: <Widget>[
              // Sol: 5 Gamepad + 2 TV Kumandasi slotlari
              Container(
                width: 280,
                decoration: const BoxDecoration(
                  color: ExonColors.bg1,
                  border: Border(right: BorderSide(color: ExonColors.line)),
                ),
                child: ListView(
                  padding: const EdgeInsets.all(14),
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
                    for (final ControllerSlot s in slots
                        .where((ControllerSlot x) =>
                            x.kind == ControllerSlotKind.gamepad))
                      _slotCard(s, s.id == slot.id),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(4, 14, 4, 8),
                      child: Text(
                        'TV KUMANDALARI (1-2)',
                        style: TextStyle(
                          fontSize: 10.5,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w700,
                          color: ExonColors.textMuted,
                        ),
                      ),
                    ),
                    for (final ControllerSlot s in slots
                        .where((ControllerSlot x) =>
                            x.kind == ControllerSlotKind.tvRemote))
                      _slotCard(s, s.id == slot.id),
                  ],
                ),
              ),
              // Sag: Mod Secimi + Canli Vektor Sema + Tus Esleme Listesi
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(32, 24, 32, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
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
                                slot.deviceLabel,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: ExonColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          if (slot.kind == ControllerSlotKind.gamepad)
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: ExonColors.bg1,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: ExonColors.line),
                              ),
                              child: Row(
                                children: <Widget>[
                                  _modeSwitchBtn(
                                    label: 'Modern Gamepad',
                                    icon: Icons.sports_esports_outlined,
                                    selected: slot.mode ==
                                        ControllerLayoutMode.modernGamepad,
                                    onTap: () {
                                      setState(() => _assigningBtnId = null);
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
                                      setState(() => _assigningBtnId = null);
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
                                      setState(() => _assigningBtnId = null);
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
                              label: 'TV Kumandasi (D-Pad) Modu',
                              tone: PillTone.accent,
                            ),
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            onPressed: () {
                              setState(() => _assigningBtnId = null);
                              widget.controllerService
                                  .resetSlotDefaults(slot.id);
                            },
                            icon: const Icon(Icons.restart_alt, size: 16),
                            label: const Text('Sifirla'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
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
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: <Widget>[
                                        Text(
                                          slot.mode ==
                                                  ControllerLayoutMode
                                                      .classicArcade
                                              ? 'ATARI KOLU / ARCADE SEMASI'
                                              : slot.mode ==
                                                      ControllerLayoutMode
                                                          .keyboardPc
                                                  ? 'PC KLAVYE SEMASI (WASD + J/K/U/I)'
                                                  : slot.mode ==
                                                          ControllerLayoutMode
                                                              .tvRemoteDpad
                                                      ? 'TV KUMANDASI SEMASI'
                                                      : 'MODERN GAMEPAD SEMASI',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            letterSpacing: 1.5,
                                            fontWeight: FontWeight.w700,
                                            color: ExonColors.textMuted,
                                          ),
                                        ),
                                        ExonStatusPill(
                                          label: _assigningBtnId != null
                                              ? 'Tus Bekleniyor'
                                              : 'Canli Test Hazir',
                                          tone: _assigningBtnId != null
                                              ? PillTone.accent
                                              : PillTone.ok,
                                        ),
                                      ],
                                    ),
                                    Expanded(
                                      child: CustomPaint(
                                        size: Size.infinite,
                                        painter: _ControllerDiagramPainter(
                                          mode: slot.mode,
                                          highlightedBtn:
                                              _assigningBtnId ?? _lastHitBtnId,
                                          isAssigning: _assigningBtnId != null,
                                        ),
                                      ),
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
                                            ? 'Yeni tus bekleniyor — klavyeden atamak istediginiz tusa basin (Iptal: Esc)'
                                            : _lastHitKey != null
                                                ? 'Algilanan tus: $_lastHitKey -> $_lastHitBtnId (Degisiklikler otomatik kaydedilir ve emulatore uygulanir)'
                                                : 'Sagdaki listeden bir fonksiyona tiklayip tusa basin; degisiklikler aninda emulatore kaydedilir.',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: ExonColors.textSecondary,
                                        ),
                                      ),
                                    ),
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
                                        setState(() => _assigningBtnId = b.id);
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
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border: Border.all(
                                            color: assigning
                                                ? ExonColors.accent
                                                : Colors.transparent,
                                          ),
                                        ),
                                        child: Row(
                                          children: <Widget>[
                                            Container(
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
                                                    ? 'Tus Bekleniyor...'
                                                    : bound,
                                                style: TextStyle(
                                                  fontFamily: 'monospace',
                                                  fontSize: 11.5,
                                                  color: assigning
                                                      ? ExonColors.warn
                                                      : ExonColors.accentText,
                                                ),
                                              ),
                                            ),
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
                                  ? 'TV Kumandasi'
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
                label: s.status == ControllerSlotStatus.connected
                    ? 'Bagli'
                    : 'Beklemede',
                tone: s.status == ControllerSlotStatus.connected
                    ? PillTone.ok
                    : PillTone.neutral,
              ),
            ],
          ),
        ),
      ),
    );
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
              color: selected ? ExonColors.accentText : ExonColors.textSecondary,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color:
                    selected ? ExonColors.textPrimary : ExonColors.textSecondary,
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
    final Paint detailPaint = Paint()
      ..color = const Color(0xFF2E3540)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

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
      _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx - 132, cy - 34), width: 40, height: 36), 'up', 'W');
      _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx - 176, cy + 8), width: 40, height: 36), 'left', 'A');
      _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx - 132, cy + 8), width: 40, height: 36), 'down', 'S');
      _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx - 88, cy + 8), width: 40, height: 36), 'right', 'D');

      // Sag aksiyon tuslari (U/I/O/P ve J/K)
      _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx + 42, cy - 34), width: 40, height: 36), 'x', 'U');
      _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx + 86, cy - 34), width: 40, height: 36), 'y', 'I');
      _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx + 130, cy - 34), width: 40, height: 36), 'l1', 'O');
      _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx + 174, cy - 34), width: 40, height: 36), 'r1', 'P');
      _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx + 58, cy + 8), width: 40, height: 36), 'a', 'J');
      _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx + 102, cy + 8), width: 40, height: 36), 'b', 'K');

      // Alt Select / Start
      _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx - 56, cy + 62), width: 92, height: 32), 'select', 'SHIFT');
      _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx + 112, cy + 62), width: 108, height: 32), 'start', 'ENTER');
      return;
    }

    if (mode == ControllerLayoutMode.tvRemoteDpad) {
      final RRect remote = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: 112, height: 270),
        const Radius.circular(32),
      );
      canvas.drawRRect(remote, bodyPaint);
      canvas.drawRRect(remote, borderPaint);
      canvas.drawCircle(Offset(cx, cy - 52), 46, detailPaint);
      _drawCircleBtn(canvas, Offset(cx, cy - 52), 20, 'ok', 'OK');
      _drawCircleBtn(canvas, Offset(cx, cy - 90), 13, 'up', 'U');
      _drawCircleBtn(canvas, Offset(cx, cy - 14), 13, 'down', 'D');
      _drawCircleBtn(canvas, Offset(cx - 38, cy - 52), 13, 'left', 'L');
      _drawCircleBtn(canvas, Offset(cx + 38, cy - 52), 13, 'right', 'R');
      _drawCircleBtn(canvas, Offset(cx - 24, cy + 36), 15, 'back', 'GERI');
      _drawCircleBtn(canvas, Offset(cx + 24, cy + 36), 15, 'start', 'OYN');
      return;
    }

    if (mode == ControllerLayoutMode.classicArcade) {
      // Gercek Atari / Arcade kontrol paneli: Sol Joystick + 6 buyuk kavisli tus + Jeton/1P Start
      final RRect panel = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: 420, height: 220),
        const Radius.circular(14),
      );
      canvas.drawRRect(panel, bodyPaint);
      canvas.drawRRect(panel, borderPaint);

      // Sol Joystick kapisi + 4 yon + top baslik
      final Offset joy = Offset(cx - 128, cy + 6);
      canvas.drawCircle(joy, 60, detailPaint);
      _drawCircleBtn(canvas, joy.translate(0, -44), 14, 'up', 'U');
      _drawCircleBtn(canvas, joy.translate(0, 44), 14, 'down', 'D');
      _drawCircleBtn(canvas, joy.translate(-44, 0), 14, 'left', 'L');
      _drawCircleBtn(canvas, joy.translate(44, 0), 14, 'right', 'R');
      canvas.drawCircle(joy, 22, Paint()..color = const Color(0xFF2A303A));
      canvas.drawCircle(
        joy,
        22,
        Paint()
          ..color = ExonColors.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );

      // Orta: 6 kavisli arcade aksiyon tusu
      _drawCircleBtn(canvas, Offset(cx - 18, cy - 16), 20, 'b1', '1');
      _drawCircleBtn(canvas, Offset(cx + 34, cy - 28), 20, 'b2', '2');
      _drawCircleBtn(canvas, Offset(cx + 86, cy - 28), 20, 'b3', '3');
      _drawCircleBtn(canvas, Offset(cx - 18, cy + 40), 20, 'b4', '4');
      _drawCircleBtn(canvas, Offset(cx + 34, cy + 28), 20, 'b5', '5');
      _drawCircleBtn(canvas, Offset(cx + 86, cy + 28), 20, 'b6', '6');

      // Sag: Jeton & 1P Start
      _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx + 160, cy - 30), width: 62, height: 26), 'coin', 'COIN');
      _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx + 160, cy + 12), width: 62, height: 26), 'start', '1P');
      return;
    }

    // Modern Gamepad semasi (L1/R1, D-Pad, SEL/STA, A/B/X/Y)
    _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx - 110, cy - 102), width: 88, height: 20), 'l1', 'L1');
    _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx + 110, cy - 102), width: 88, height: 20), 'r1', 'R1');

    final RRect shell = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy), width: 380, height: 186),
      const Radius.circular(56),
    );
    canvas.drawRRect(shell, bodyPaint);
    canvas.drawRRect(shell, borderPaint);

    final Offset dpad = Offset(cx - 106, cy + 4);
    canvas.drawCircle(dpad, 44, detailPaint);
    _drawCircleBtn(canvas, dpad.translate(0, -28), 14, 'up', 'U');
    _drawCircleBtn(canvas, dpad.translate(0, 28), 14, 'down', 'D');
    _drawCircleBtn(canvas, dpad.translate(-28, 0), 14, 'left', 'L');
    _drawCircleBtn(canvas, dpad.translate(28, 0), 14, 'right', 'R');

    _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx - 28, cy - 8), width: 42, height: 18), 'select', 'SEL');
    _drawRectBtn(canvas, Rect.fromCenter(center: Offset(cx + 28, cy - 8), width: 42, height: 18), 'start', 'STA');

    final Offset face = Offset(cx + 106, cy + 4);
    canvas.drawCircle(face, 46, detailPaint);
    _drawCircleBtn(canvas, face.translate(0, -30), 15, 'y', 'Y');
    _drawCircleBtn(canvas, face.translate(0, 30), 15, 'a', 'A');
    _drawCircleBtn(canvas, face.translate(-30, 0), 15, 'x', 'X');
    _drawCircleBtn(canvas, face.translate(30, 0), 15, 'b', 'B');
  }

  void _drawCircleBtn(
    Canvas canvas,
    Offset center,
    double r,
    String id,
    String label,
  ) {
    final bool active = highlightedBtn == id;
    if (active && isAssigning) {
      canvas.drawCircle(
        center,
        r + 6,
        Paint()
          ..color = ExonColors.accentRing
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    canvas.drawCircle(
      center,
      r,
      Paint()..color = active ? ExonColors.accent : ExonColors.surface2,
    );
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = active ? ExonColors.accentText : const Color(0xFF4A5363)
        ..style = PaintingStyle.stroke
        ..strokeWidth = active ? 2.2 : 1.5,
    );
    _paintText(canvas, center, label, active ? Colors.white : ExonColors.textSecondary);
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
    _paintText(canvas, rect.center, label, active ? Colors.white : ExonColors.textSecondary);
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
