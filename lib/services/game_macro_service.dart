import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../models/game.dart';
import 'storage_paths.dart';

/// Libretro RETRO_DEVICE_ID_JOYPAD sabitleri.
abstract final class RetroPad {
  static const int b = 0;
  static const int y = 1;
  static const int select = 2;
  static const int start = 3;
  static const int up = 4;
  static const int down = 5;
  static const int left = 6;
  static const int right = 7;
  static const int a = 8;
  static const int x = 9;
  static const int l = 10;
  static const int r = 11;
}

class MacroStep {
  const MacroStep({
    required this.buttons,
    this.frames = 3,
  });

  /// Ayni anda basili tutulacak libretro tus kodlari (bos liste = bekleme).
  final List<int> buttons;

  /// Kac kare (1 kare ~ 16ms) basili tutulacagi.
  final int frames;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'buttons': buttons,
        'frames': frames,
      };

  factory MacroStep.fromJson(Map<String, dynamic> json) {
    return MacroStep(
      buttons: ((json['buttons'] as List<dynamic>?) ?? <dynamic>[])
          .map((dynamic e) => (e as num).toInt())
          .toList(),
      frames: (json['frames'] as num?)?.toInt() ?? 3,
    );
  }
}

class GameMacro {
  const GameMacro({
    required this.id,
    required this.name,
    required this.comboText,
    required this.steps,
    this.hotkey,
    this.isCustom = false,
  });

  final String id;
  final String name;
  final String comboText;
  final List<MacroStep> steps;
  final String? hotkey;
  final bool isCustom;

  GameMacro copyWith({
    String? name,
    String? comboText,
    List<MacroStep>? steps,
    String? hotkey,
    bool clearHotkey = false,
  }) {
    return GameMacro(
      id: id,
      name: name ?? this.name,
      comboText: comboText ?? this.comboText,
      steps: steps ?? this.steps,
      hotkey: clearHotkey ? null : (hotkey ?? this.hotkey),
      isCustom: isCustom,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'comboText': comboText,
        'steps': steps.map((MacroStep s) => s.toJson()).toList(),
        'hotkey': hotkey,
        'isCustom': isCustom,
      };

  factory GameMacro.fromJson(Map<String, dynamic> json) {
    return GameMacro(
      id: json['id'] as String,
      name: json['name'] as String,
      comboText: json['comboText'] as String? ?? '',
      steps: ((json['steps'] as List<dynamic>?) ?? <dynamic>[])
          .map((dynamic e) => MacroStep.fromJson(e as Map<String, dynamic>))
          .toList(),
      hotkey: json['hotkey'] as String?,
      isCustom: json['isCustom'] as bool? ?? true,
    );
  }
}

/// Oyuna ozel makro (Aduket, Shoryuken, Fatality/Spear, Desperation vb.)
/// ve kullanici ozel makro yonetimi + gercek zamanli frame-timed input yurutucusu.
class GameMacroService extends ChangeNotifier {
  GameMacroService(this._paths);

  final StoragePaths _paths;
  final Map<String, List<GameMacro>> _customByGame = <String, List<GameMacro>>{};
  final Map<String, Map<String, String>> _hotkeysByGame =
      <String, Map<String, String>>{};
  bool _isExecuting = false;

  bool get isExecuting => _isExecuting;

  File _storeFile(String profileId) =>
      File(p.join(_paths.profilesRoot.path, '${profileId}_macros.json'));

  Future<void> loadForProfile(String profileId) async {
    _customByGame.clear();
    _hotkeysByGame.clear();
    final File f = _storeFile(profileId);
    if (!await f.exists()) {
      notifyListeners();
      return;
    }
    try {
      final Map<String, dynamic> data =
          jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      final Map<String, dynamic> customRaw =
          (data['custom'] as Map<String, dynamic>?) ?? <String, dynamic>{};
      for (final MapEntry<String, dynamic> e in customRaw.entries) {
        _customByGame[e.key] = (e.value as List<dynamic>)
            .map((dynamic m) => GameMacro.fromJson(m as Map<String, dynamic>))
            .toList();
      }
      final Map<String, dynamic> hkRaw =
          (data['hotkeys'] as Map<String, dynamic>?) ?? <String, dynamic>{};
      for (final MapEntry<String, dynamic> e in hkRaw.entries) {
        _hotkeysByGame[e.key] = (e.value as Map<String, dynamic>)
            .map((String k, dynamic v) => MapEntry<String, String>(k, v.toString()));
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _saveForProfile(String profileId) async {
    final File f = _storeFile(profileId);
    await f.parent.create(recursive: true);
    await f.writeAsString(
      const JsonEncoder.withIndent('  ').convert(<String, dynamic>{
        'custom': _customByGame.map(
          (String k, List<GameMacro> v) => MapEntry<String, dynamic>(
            k,
            v.map((GameMacro m) => m.toJson()).toList(),
          ),
        ),
        'hotkeys': _hotkeysByGame,
      }),
      flush: true,
    );
  }

  /// Secili oyuna gore otomatik degisen hazir makrolar + kullanicinin ozel makrolari.
  List<GameMacro> macrosForGame(GameEntry game) {
    final List<GameMacro> builtIn = _builtInMacrosFor(game);
    final Map<String, String> hkMap =
        _hotkeysByGame[game.id] ?? const <String, String>{};
    final List<GameMacro> withHotkeys = builtIn
        .map((GameMacro m) =>
            hkMap.containsKey(m.id) ? m.copyWith(hotkey: hkMap[m.id]) : m)
        .toList();
    final List<GameMacro> custom = _customByGame[game.id] ?? const <GameMacro>[];
    return <GameMacro>[...withHotkeys, ...custom];
  }

  static List<GameMacro> _builtInMacrosFor(GameEntry game) {
    final String key =
        '${game.title} ${game.fileName} ${game.genre}'.toLowerCase();

    // 1) Street Fighter / Capcom VS serisi
    if (key.contains('street fighter') ||
        key.contains('sf2') ||
        key.contains('sfa') ||
        key.contains('mvsc') ||
        key.contains('xmvsf')) {
      return const <GameMacro>[
        GameMacro(
          id: 'sf_hadouken',
          name: 'Aduket (Hadouken)',
          comboText: '↓  ↘  → + Yumruk',
          hotkey: 'F1',
          steps: <MacroStep>[
            MacroStep(buttons: <int>[RetroPad.down], frames: 3),
            MacroStep(buttons: <int>[RetroPad.down, RetroPad.right], frames: 3),
            MacroStep(buttons: <int>[RetroPad.right, RetroPad.y], frames: 4),
          ],
        ),
        GameMacro(
          id: 'sf_shoryuken',
          name: 'Shoryuken (Ejderha Yumruğu)',
          comboText: '→  ↓  ↘ + Yumruk',
          hotkey: 'F2',
          steps: <MacroStep>[
            MacroStep(buttons: <int>[RetroPad.right], frames: 3),
            MacroStep(buttons: <int>[RetroPad.down], frames: 3),
            MacroStep(
              buttons: <int>[RetroPad.down, RetroPad.right, RetroPad.y],
              frames: 4,
            ),
          ],
        ),
        GameMacro(
          id: 'sf_tatsumaki',
          name: 'Tatsumaki (Kasırga Tekme)',
          comboText: '↓  ↙  ← + Tekme',
          hotkey: 'F3',
          steps: <MacroStep>[
            MacroStep(buttons: <int>[RetroPad.down], frames: 3),
            MacroStep(buttons: <int>[RetroPad.down, RetroPad.left], frames: 3),
            MacroStep(buttons: <int>[RetroPad.left, RetroPad.b], frames: 4),
          ],
        ),
        GameMacro(
          id: 'sf_super',
          name: 'Süper Kombo (Shinku Hadouken)',
          comboText: '↓ ↘ → ↓ ↘ → + Yumruk',
          hotkey: 'F4',
          steps: <MacroStep>[
            MacroStep(buttons: <int>[RetroPad.down], frames: 2),
            MacroStep(buttons: <int>[RetroPad.down, RetroPad.right], frames: 2),
            MacroStep(buttons: <int>[RetroPad.right], frames: 2),
            MacroStep(buttons: <int>[RetroPad.down], frames: 2),
            MacroStep(buttons: <int>[RetroPad.down, RetroPad.right], frames: 2),
            MacroStep(buttons: <int>[RetroPad.right, RetroPad.y], frames: 4),
          ],
        ),
      ];
    }

    // 2) Mortal Kombat serisi
    if (key.contains('mortal kombat') ||
        RegExp(r'\bmk[123u]?\b').hasMatch(key) ||
        key.contains('umk3')) {
      return const <GameMacro>[
        GameMacro(
          id: 'mk_spear',
          name: 'Spear / Ateş Topu',
          comboText: '←  ← + Yumruk',
          hotkey: 'F1',
          steps: <MacroStep>[
            MacroStep(buttons: <int>[RetroPad.left], frames: 3),
            MacroStep(buttons: <int>[], frames: 2),
            MacroStep(buttons: <int>[RetroPad.left, RetroPad.y], frames: 4),
          ],
        ),
        GameMacro(
          id: 'mk_freeze',
          name: 'Buz Dondurma (Freeze)',
          comboText: '↓  → + Yumruk',
          hotkey: 'F2',
          steps: <MacroStep>[
            MacroStep(buttons: <int>[RetroPad.down], frames: 3),
            MacroStep(buttons: <int>[RetroPad.right, RetroPad.y], frames: 4),
          ],
        ),
        GameMacro(
          id: 'mk_uppercut',
          name: 'Yukarı Yumruk (Uppercut)',
          comboText: '↓ + Yüksek Yumruk',
          hotkey: 'F3',
          steps: <MacroStep>[
            MacroStep(buttons: <int>[RetroPad.down, RetroPad.x], frames: 5),
          ],
        ),
      ];
    }

    // 3) King of Fighters / Fatal Fury / Samurai Shodown
    if (key.contains('king of fighters') ||
        key.contains('kof') ||
        key.contains('fatal fury') ||
        key.contains('garou') ||
        key.contains('samurai')) {
      return const <GameMacro>[
        GameMacro(
          id: 'snk_qcf',
          name: 'Power Wave / Hadou',
          comboText: '↓  ↘  → + A',
          hotkey: 'F1',
          steps: <MacroStep>[
            MacroStep(buttons: <int>[RetroPad.down], frames: 3),
            MacroStep(buttons: <int>[RetroPad.down, RetroPad.right], frames: 3),
            MacroStep(buttons: <int>[RetroPad.right, RetroPad.b], frames: 4),
          ],
        ),
        GameMacro(
          id: 'snk_qcb',
          name: 'Burning Knuckle',
          comboText: '↓  ↙  ← + A',
          hotkey: 'F2',
          steps: <MacroStep>[
            MacroStep(buttons: <int>[RetroPad.down], frames: 3),
            MacroStep(buttons: <int>[RetroPad.down, RetroPad.left], frames: 3),
            MacroStep(buttons: <int>[RetroPad.left, RetroPad.b], frames: 4),
          ],
        ),
        GameMacro(
          id: 'snk_dp',
          name: 'Rising Tackle / Shoryu',
          comboText: '→  ↓  ↘ + A',
          hotkey: 'F3',
          steps: <MacroStep>[
            MacroStep(buttons: <int>[RetroPad.right], frames: 3),
            MacroStep(buttons: <int>[RetroPad.down], frames: 3),
            MacroStep(
              buttons: <int>[RetroPad.down, RetroPad.right, RetroPad.b],
              frames: 4,
            ),
          ],
        ),
      ];
    }

    // 4) Beat 'em up (Cadillacs & Dinosaurs, Captain Commando, Final Fight vb.)
    if (key.contains('beat') ||
        key.contains('cadillac') ||
        key.contains('dino') ||
        key.contains('captain commando') ||
        key.contains('captcomm') ||
        key.contains('final fight') ||
        key.contains('punisher') ||
        key.contains('knights') ||
        key.contains('golden axe')) {
      return const <GameMacro>[
        GameMacro(
          id: 'bmu_special',
          name: 'Özel Çevirme Saldırısı (Desperation)',
          comboText: 'Saldır + Zıpla (Aynı Anda)',
          hotkey: 'F1',
          steps: <MacroStep>[
            MacroStep(buttons: <int>[RetroPad.b, RetroPad.a], frames: 6),
          ],
        ),
        GameMacro(
          id: 'bmu_dash',
          name: 'Koşarak Saldırı (Dash Attack)',
          comboText: '→  → + Saldır',
          hotkey: 'F2',
          steps: <MacroStep>[
            MacroStep(buttons: <int>[RetroPad.right], frames: 3),
            MacroStep(buttons: <int>[], frames: 2),
            MacroStep(buttons: <int>[RetroPad.right], frames: 5),
            MacroStep(buttons: <int>[RetroPad.right, RetroPad.b], frames: 5),
          ],
        ),
        GameMacro(
          id: 'bmu_combo',
          name: 'Hızlı 3x Kombo',
          comboText: 'Saldır × 3',
          hotkey: 'F3',
          steps: <MacroStep>[
            MacroStep(buttons: <int>[RetroPad.b], frames: 3),
            MacroStep(buttons: <int>[], frames: 3),
            MacroStep(buttons: <int>[RetroPad.b], frames: 3),
            MacroStep(buttons: <int>[], frames: 3),
            MacroStep(buttons: <int>[RetroPad.b], frames: 4),
          ],
        ),
      ];
    }

    // 5) Genel oyunlar icin hizli kombinasyonlar
    return const <GameMacro>[
      GameMacro(
        id: 'gen_turbo_fire',
        name: 'Turbo Ateş (5x)',
        comboText: 'Ateş × 5',
        hotkey: 'F1',
        steps: <MacroStep>[
          MacroStep(buttons: <int>[RetroPad.b], frames: 2),
          MacroStep(buttons: <int>[], frames: 2),
          MacroStep(buttons: <int>[RetroPad.b], frames: 2),
          MacroStep(buttons: <int>[], frames: 2),
          MacroStep(buttons: <int>[RetroPad.b], frames: 2),
          MacroStep(buttons: <int>[], frames: 2),
          MacroStep(buttons: <int>[RetroPad.b], frames: 2),
          MacroStep(buttons: <int>[], frames: 2),
          MacroStep(buttons: <int>[RetroPad.b], frames: 2),
        ],
      ),
      GameMacro(
        id: 'gen_jump_attack',
        name: 'Zıpla + Saldır',
        comboText: 'Zıpla + Ateş',
        hotkey: 'F2',
        steps: <MacroStep>[
          MacroStep(buttons: <int>[RetroPad.a], frames: 4),
          MacroStep(buttons: <int>[RetroPad.a, RetroPad.b], frames: 5),
        ],
      ),
      GameMacro(
        id: 'gen_coin_start',
        name: 'Jeton At + 1P Başlat',
        comboText: 'Select → Start',
        hotkey: 'F3',
        steps: <MacroStep>[
          MacroStep(buttons: <int>[RetroPad.select], frames: 5),
          MacroStep(buttons: <int>[], frames: 6),
          MacroStep(buttons: <int>[RetroPad.start], frames: 5),
        ],
      ),
    ];
  }

  /// Yon aynalamasi (karakter sola bakiyorsa LEFT <-> RIGHT cevirir).
  static List<int> mirrorButtons(List<int> buttons, {required bool facingRight}) {
    if (facingRight) return buttons;
    return buttons.map((int b) {
      if (b == RetroPad.right) return RetroPad.left;
      if (b == RetroPad.left) return RetroPad.right;
      return b;
    }).toList();
  }

  /// Gercek zamanli ve kare zamanlamali (frame-timed) makro yurutucu.
  /// Her adimda tuslari `setButton` ile basar, kare suresince bekler ve temizce birakir.
  Future<void> executeMacro({
    required GameMacro macro,
    required bool facingRight,
    required void Function(int port, int buttonId, bool pressed) setButton,
    int port = 0,
    Duration frameDuration = const Duration(milliseconds: 16),
  }) async {
    if (_isExecuting) return;
    _isExecuting = true;
    notifyListeners();
    final Set<int> currentlyPressed = <int>{};
    try {
      for (final MacroStep step in macro.steps) {
        final Set<int> nextPressed =
            mirrorButtons(step.buttons, facingRight: facingRight).toSet();
        // Onceki adimda olup simdi olmayan tuslari birak
        for (final int oldBtn in currentlyPressed.difference(nextPressed)) {
          setButton(port, oldBtn, false);
        }
        // Yeni tuslari bas
        for (final int newBtn in nextPressed.difference(currentlyPressed)) {
          setButton(port, newBtn, true);
        }
        currentlyPressed
          ..clear()
          ..addAll(nextPressed);
        await Future<void>.delayed(frameDuration * step.frames);
      }
    } finally {
      for (final int btn in currentlyPressed) {
        setButton(port, btn, false);
      }
      _isExecuting = false;
      notifyListeners();
    }
  }

  Future<void> addCustomMacro({
    required String profileId,
    required String gameId,
    required String name,
    required String comboText,
    required List<MacroStep> steps,
    String? hotkey,
  }) async {
    final List<GameMacro> list = List<GameMacro>.from(
      _customByGame[gameId] ?? const <GameMacro>[],
    );
    list.add(
      GameMacro(
        id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
        name: name.trim(),
        comboText: comboText.trim(),
        steps: steps,
        hotkey: hotkey,
        isCustom: true,
      ),
    );
    _customByGame[gameId] = list;
    await _saveForProfile(profileId);
    notifyListeners();
  }

  Future<void> deleteCustomMacro({
    required String profileId,
    required String gameId,
    required String macroId,
  }) async {
    final List<GameMacro>? list = _customByGame[gameId];
    if (list == null) return;
    list.removeWhere((GameMacro m) => m.id == macroId);
    await _saveForProfile(profileId);
    notifyListeners();
  }

  /// Metin kisaltmasindan (orn. "D, DR, R+Y") adim listesi olusturur.
  static List<MacroStep> parseNotation(String notation) {
    final List<MacroStep> steps = <MacroStep>[];
    for (final String rawToken in notation.split(',')) {
      final String token = rawToken.trim().toUpperCase();
      if (token.isEmpty) continue;
      final List<int> btns = <int>[];
      for (final String part in token.split('+')) {
        switch (part.trim()) {
          case 'U':
          case 'UP':
            btns.add(RetroPad.up);
            break;
          case 'D':
          case 'DOWN':
            btns.add(RetroPad.down);
            break;
          case 'L':
          case 'LEFT':
            btns.add(RetroPad.left);
            break;
          case 'R':
          case 'RIGHT':
            btns.add(RetroPad.right);
            break;
          case 'DR':
          case 'DF':
            btns.addAll(<int>[RetroPad.down, RetroPad.right]);
            break;
          case 'DL':
          case 'DB':
            btns.addAll(<int>[RetroPad.down, RetroPad.left]);
            break;
          case 'A':
            btns.add(RetroPad.a);
            break;
          case 'B':
            btns.add(RetroPad.b);
            break;
          case 'X':
            btns.add(RetroPad.x);
            break;
          case 'Y':
            btns.add(RetroPad.y);
            break;
          case 'L1':
            btns.add(RetroPad.l);
            break;
          case 'R1':
            btns.add(RetroPad.r);
            break;
          case 'START':
            btns.add(RetroPad.start);
            break;
          case 'SELECT':
          case 'COIN':
            btns.add(RetroPad.select);
            break;
        }
      }
      if (btns.isNotEmpty) {
        steps.add(MacroStep(buttons: btns.toSet().toList(), frames: 3));
      }
    }
    return steps;
  }
}
