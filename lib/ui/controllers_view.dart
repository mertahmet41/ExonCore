import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/controller_slot.dart';
import '../theme/exon_theme.dart';

/// 5 Gamepad + 2 TV Kumandasi slotu, Modern / Atari-Arcade / TV Kumandasi
/// vektor semalari ve canli tus atama + giris testi ekrani.
class ControllersView extends StatefulWidget {
  const ControllersView({super.key});

  @override
  State<ControllersView> createState() => _ControllersViewState();
}

class _ControllersViewState extends State<ControllersView> {
  final List<ControllerSlot> _slots = ControllerSlot.defaultSlots();
  int _selectedIdx = 0;
  String? _assigningBtn;
  String? _lastPressedBtn;
  String? _lastPressedCode;
  final FocusNode _captureFocus = FocusNode();

  static const Map<String, String> _fnLabels = <String, String>{
    'up': 'Yukari / Tirman',
    'down': 'Asagi / Egil',
    'left': 'Sola Hareket',
    'right': 'Saga Hareket',
    'a': 'Ziplama / Onay',
    'b': 'Tekme / Ikincil Aksiyon',
    'x': 'Ates Et / Yumruk',
    'y': 'Ozel Hareket',
    'l1': 'Sol Omuz',
    'r1': 'Sag Omuz',
    'select': 'Sec / Jeton At',
    'start': 'Baslat / Duraklat',
    'home': 'Hizli Menu',
    'ok': 'Orta Tus (OK)',
    'back': 'Geri',
    'menu': 'Hizli Menu',
  };

  @override
  void dispose() {
    _captureFocus.dispose();
    super.dispose();
  }

  ControllerSlot get _current => _slots[_selectedIdx];

  void _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    final String keyLabel = event.logicalKey.keyLabel.isNotEmpty
        ? event.logicalKey.keyLabel
        : event.logicalKey.debugName ?? 'Key';

    if (_assigningBtn != null) {
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        setState(() => _assigningBtn = null);
        return;
      }
      final Map<String, String> updated =
          Map<String, String>.from(_current.bindings);
      updated[_assigningBtn!] = keyLabel;
      setState(() {
        _slots[_selectedIdx] = _current.copyWith(
          status: ControllerSlotStatus.connected,
          bindings: updated,
        );
        _lastPressedBtn = _assigningBtn;
        _lastPressedCode = keyLabel;
        _assigningBtn = null;
      });
      return;
    }

    // Canli giris testi: eslesen tusu sema uzerinde vurgula
    for (final MapEntry<String, String> e in _current.bindings.entries) {
      if (e.value.toLowerCase() == keyLabel.toLowerCase()) {
        setState(() {
          _lastPressedBtn = e.key;
          _lastPressedCode = keyLabel;
        });
        break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ControllerSlot slot = _current;
    return KeyboardListener(
      focusNode: _captureFocus,
      autofocus: true,
      onKeyEvent: _handleKey,
      child: Row(
        children: <Widget>[
          // Sol: 5 Gamepad + 2 TV Kumandasi slot listesi
          Container(
            width: 280,
            decoration: const BoxDecoration(
              color: ExonColors.bg1,
              border: Border(right: BorderSide(color: ExonColors.line)),
            ),
            child: ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: _slots.length,
              itemBuilder: (BuildContext context, int i) {
                final ControllerSlot s = _slots[i];
                final bool sel = i == _selectedIdx;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    onTap: () => setState(() {
                      _selectedIdx = i;
                      _assigningBtn = null;
                    }),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: sel ? ExonColors.surface2 : ExonColors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: sel ? ExonColors.accent : ExonColors.line,
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            s.kind == ControllerSlotKind.tvRemote
                                ? Icons.settings_remote
                                : Icons.sports_esports,
                            color: sel
                                ? ExonColors.accentText
                                : ExonColors.textSecondary,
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
                                Text(
                                  s.deviceLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ExonColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            s.status == ControllerSlotStatus.connected
                                ? 'Bagli'
                                : 'Beklemede',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: s.status == ControllerSlotStatus.connected
                                  ? ExonColors.ok
                                  : ExonColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          // Sag: Mod secimi, vektor sema ve canli tus listesi
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        slot.name,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const Spacer(),
                      if (slot.kind == ControllerSlotKind.gamepad) ...<Widget>[
                        ChoiceChip(
                          label: const Text('Modern Gamepad Modu'),
                          selected: slot.mode == ControllerLayoutMode.modernGamepad,
                          onSelected: (_) => setState(() {
                            _slots[_selectedIdx] = slot.copyWith(
                              mode: ControllerLayoutMode.modernGamepad,
                            );
                          }),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Klasik Atari / Arcade Modu'),
                          selected: slot.mode == ControllerLayoutMode.classicArcade,
                          onSelected: (_) => setState(() {
                            _slots[_selectedIdx] = slot.copyWith(
                              mode: ControllerLayoutMode.classicArcade,
                            );
                          }),
                        ),
                      ] else
                        const Chip(label: Text('TV Kumandasi (D-Pad) Modu')),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: Row(
                      children: <Widget>[
                        // Vektor kontrolcu semasi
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
                              children: <Widget>[
                                Expanded(
                                  child: CustomPaint(
                                    size: Size.infinite,
                                    painter: _ControllerDiagramPainter(
                                      mode: slot.mode,
                                      highlightedBtn:
                                          _assigningBtn ?? _lastPressedBtn,
                                      isAssigning: _assigningBtn != null,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _assigningBtn != null
                                      ? 'Tus bekleniyor (${_fnLabels[_assigningBtn] ?? _assigningBtn}) — Klavyeden veya gamepad uzerinden basin (Iptal: Esc)'
                                      : _lastPressedCode != null
                                          ? 'Son algilanan giris: $_lastPressedCode (${_fnLabels[_lastPressedBtn] ?? _lastPressedBtn})'
                                          : 'Canli test hazir: Atamak icin sagdaki listeden bir fonksiyona tiklayin.',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: ExonColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 18),
                        // Sag: Teknik kod + oyun ici anlasilir karsilik listesi
                        Expanded(
                          flex: 5,
                          child: Container(
                            decoration: BoxDecoration(
                              color: ExonColors.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: ExonColors.line),
                            ),
                            child: ListView(
                              padding: const EdgeInsets.all(10),
                              children: slot.bindings.entries
                                  .map((MapEntry<String, String> entry) {
                                final bool assigning = _assigningBtn == entry.key;
                                return ListTile(
                                  dense: true,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  tileColor: assigning
                                      ? ExonColors.accentSoft
                                      : Colors.transparent,
                                  leading: Container(
                                    width: 44,
                                    height: 28,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: ExonColors.bg1,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: ExonColors.line2),
                                    ),
                                    child: Text(
                                      entry.key.toUpperCase(),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: ExonColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    _fnLabels[entry.key] ?? entry.key,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: ExonColors.textPrimary,
                                    ),
                                  ),
                                  trailing: Text(
                                    assigning ? 'Tus Bekleniyor...' : entry.value,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 12,
                                      color: assigning
                                          ? ExonColors.warn
                                          : ExonColors.accentText,
                                    ),
                                  ),
                                  onTap: () {
                                    setState(() => _assigningBtn = entry.key);
                                    _captureFocus.requestFocus();
                                  },
                                );
                              }).toList(),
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
      ),
    );
  }
}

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
    final Paint bodyPaint = Paint()
      ..color = ExonColors.bg1
      ..style = PaintingStyle.fill;
    final Paint borderPaint = Paint()
      ..color = ExonColors.line2
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final double cx = size.width / 2;
    final double cy = size.height / 2;

    if (mode == ControllerLayoutMode.tvRemoteDpad) {
      final RRect remote = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: 110, height: 280),
        const Radius.circular(28),
      );
      canvas.drawRRect(remote, bodyPaint);
      canvas.drawRRect(remote, borderPaint);
      _drawBtn(canvas, Offset(cx, cy - 55), 24, 'ok');
      _drawBtn(canvas, Offset(cx, cy - 95), 14, 'up');
      _drawBtn(canvas, Offset(cx, cy - 15), 14, 'down');
      _drawBtn(canvas, Offset(cx - 38, cy - 55), 14, 'left');
      _drawBtn(canvas, Offset(cx + 38, cy - 55), 14, 'right');
      _drawBtn(canvas, Offset(cx - 24, cy + 35), 14, 'back');
      _drawBtn(canvas, Offset(cx + 24, cy + 35), 14, 'menu');
      return;
    }

    final RRect shell = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy), width: 340, height: 190),
      Radius.circular(mode == ControllerLayoutMode.classicArcade ? 14 : 46),
    );
    canvas.drawRRect(shell, bodyPaint);
    canvas.drawRRect(shell, borderPaint);

    // Sol D-Pad / Joystick
    final Offset dpad = Offset(cx - 96, cy);
    _drawBtn(canvas, dpad.translate(0, -30), 14, 'up');
    _drawBtn(canvas, dpad.translate(0, 30), 14, 'down');
    _drawBtn(canvas, dpad.translate(-30, 0), 14, 'left');
    _drawBtn(canvas, dpad.translate(30, 0), 14, 'right');

    // Orta tuslar
    _drawBtn(canvas, Offset(cx - 20, cy - 10), 10, 'select');
    _drawBtn(canvas, Offset(cx + 20, cy - 10), 10, 'start');
    _drawBtn(canvas, Offset(cx, cy + 28), 11, 'home');

    // Sag aksiyon tuslari
    final Offset face = Offset(cx + 96, cy);
    _drawBtn(canvas, face.translate(0, 30), 15, 'a');
    _drawBtn(canvas, face.translate(30, 0), 15, 'b');
    _drawBtn(canvas, face.translate(-30, 0), 15, 'x');
    _drawBtn(canvas, face.translate(0, -30), 15, 'y');
  }

  void _drawBtn(Canvas canvas, Offset center, double radius, String id) {
    final bool active = highlightedBtn == id;
    final Paint fill = Paint()
      ..color = active ? ExonColors.accent : ExonColors.surface2;
    final Paint stroke = Paint()
      ..color = active ? ExonColors.accentText : ExonColors.line2
      ..style = PaintingStyle.stroke
      ..strokeWidth = active && isAssigning ? 3 : 1.5;
    canvas.drawCircle(center, radius, fill);
    canvas.drawCircle(center, radius, stroke);
  }

  @override
  bool shouldRepaint(covariant _ControllerDiagramPainter oldDelegate) {
    return oldDelegate.mode != mode ||
        oldDelegate.highlightedBtn != highlightedBtn ||
        oldDelegate.isAssigning != isAssigning;
  }
}
