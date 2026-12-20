/// 5 Oyuncu Gamepad + 2 TV Kumandasi slot modeli.
enum ControllerSlotKind {
  gamepad,
  tvRemote,
}

enum ControllerLayoutMode {
  modernGamepad,
  classicArcade,
  keyboardPc,
  tvRemoteDpad,
}

enum ControllerSlotStatus {
  connected,
  waiting,
  assigning,
}

class ControllerSlot {
  const ControllerSlot({
    required this.id,
    required this.name,
    required this.kind,
    required this.status,
    required this.deviceLabel,
    required this.mode,
    required this.bindings,
  });

  final String id;
  final String name;
  final ControllerSlotKind kind;
  final ControllerSlotStatus status;
  final String deviceLabel;
  final ControllerLayoutMode mode;

  /// Mantiksal tus ID ('a', 'b', 'up', 'start' vb.) -> teknik kod ('KeyZ', 'GP:B0' vb.)
  final Map<String, String> bindings;

  ControllerSlot copyWith({
    ControllerSlotStatus? status,
    String? deviceLabel,
    ControllerLayoutMode? mode,
    Map<String, String>? bindings,
  }) {
    return ControllerSlot(
      id: id,
      name: name,
      kind: kind,
      status: status ?? this.status,
      deviceLabel: deviceLabel ?? this.deviceLabel,
      mode: mode ?? this.mode,
      bindings: bindings ?? this.bindings,
    );
  }

  static List<ControllerSlot> defaultSlots() {
    const Map<String, String> defaultModern = <String, String>{
      'up': 'ArrowUp',
      'down': 'ArrowDown',
      'left': 'ArrowLeft',
      'right': 'ArrowRight',
      'a': 'KeyZ',
      'b': 'KeyX',
      'x': 'KeyA',
      'y': 'KeyS',
      'l1': 'KeyW',
      'r1': 'KeyR',
      'select': 'KeyV',
      'start': 'KeyC',
      'home': 'KeyH',
    };
    const Map<String, String> defaultRemote = <String, String>{
      'up': 'ArrowUp',
      'down': 'ArrowDown',
      'left': 'ArrowLeft',
      'right': 'ArrowRight',
      'ok': 'Enter',
      'back': 'Escape',
      'menu': 'KeyM',
    };
    return <ControllerSlot>[
      const ControllerSlot(
        id: 'p1',
        name: 'Oyuncu 1',
        kind: ControllerSlotKind.gamepad,
        status: ControllerSlotStatus.connected,
        deviceLabel: 'Birincil Giris (Klavye / Gamepad)',
        mode: ControllerLayoutMode.modernGamepad,
        bindings: defaultModern,
      ),
      const ControllerSlot(
        id: 'p2',
        name: 'Oyuncu 2',
        kind: ControllerSlotKind.gamepad,
        status: ControllerSlotStatus.waiting,
        deviceLabel: 'Bagli cihaz yok',
        mode: ControllerLayoutMode.classicArcade,
        bindings: defaultModern,
      ),
      const ControllerSlot(
        id: 'p3',
        name: 'Oyuncu 3',
        kind: ControllerSlotKind.gamepad,
        status: ControllerSlotStatus.waiting,
        deviceLabel: 'Bagli cihaz yok',
        mode: ControllerLayoutMode.modernGamepad,
        bindings: defaultModern,
      ),
      const ControllerSlot(
        id: 'p4',
        name: 'Oyuncu 4',
        kind: ControllerSlotKind.gamepad,
        status: ControllerSlotStatus.waiting,
        deviceLabel: 'Bagli cihaz yok',
        mode: ControllerLayoutMode.modernGamepad,
        bindings: defaultModern,
      ),
      const ControllerSlot(
        id: 'p5',
        name: 'Oyuncu 5',
        kind: ControllerSlotKind.gamepad,
        status: ControllerSlotStatus.waiting,
        deviceLabel: 'Bagli cihaz yok',
        mode: ControllerLayoutMode.classicArcade,
        bindings: defaultModern,
      ),
      const ControllerSlot(
        id: 'r1',
        name: 'Kumanda 1',
        kind: ControllerSlotKind.tvRemote,
        status: ControllerSlotStatus.connected,
        deviceLabel: 'TV / TV Box Kumandasi',
        mode: ControllerLayoutMode.tvRemoteDpad,
        bindings: defaultRemote,
      ),
      const ControllerSlot(
        id: 'r2',
        name: 'Kumanda 2',
        kind: ControllerSlotKind.tvRemote,
        status: ControllerSlotStatus.waiting,
        deviceLabel: 'Bagli cihaz yok',
        mode: ControllerLayoutMode.tvRemoteDpad,
        bindings: defaultRemote,
      ),
    ];
  }
}
