// Ring geometry from mockup/controllers-svg.js, in each controller's SVG coordinates.
const controllerRings = <String, (double, double, String)>{
  'modern/l2': (
    211.0,
    41.0,
    '<rect x="164" y="22" width="94" height="38" rx="13"/>'
  ),
  'modern/r2': (
    429.0,
    41.0,
    '<rect x="382" y="22" width="94" height="38" rx="13"/>'
  ),
  'modern/l1': (
    205.0,
    73.0,
    '<rect x="142" y="58" width="126" height="30" rx="14"/>'
  ),
  'modern/r1': (
    435.0,
    73.0,
    '<rect x="372" y="58" width="126" height="30" rx="14"/>'
  ),
  'modern/ls': (190, 168, '<circle cx="190" cy="168" r="39"/>'),
  'modern/up': (250, 220, '<path d="M238 206 h24 v28 h-24 Z"/>'),
  'modern/down': (250, 272, '<path d="M238 258 h24 v28 h-24 Z"/>'),
  'modern/left': (224, 246, '<path d="M210 234 h28 v24 h-28 Z"/>'),
  'modern/right': (276, 246, '<path d="M262 234 h28 v24 h-28 Z"/>'),
  'modern/y': (470, 134, '<circle cx="470" cy="134" r="22"/>'),
  'modern/a': (470, 206, '<circle cx="470" cy="206" r="22"/>'),
  'modern/x': (434, 170, '<circle cx="434" cy="170" r="22"/>'),
  'modern/b': (506, 170, '<circle cx="506" cy="170" r="22"/>'),
  'modern/rs': (390, 246, '<circle cx="390" cy="246" r="35"/>'),
  'modern/select': (
    289.0,
    159.5,
    '<rect x="268" y="148" width="42" height="23" rx="11"/>'
  ),
  'modern/start': (
    351.0,
    159.5,
    '<rect x="330" y="148" width="42" height="23" rx="11"/>'
  ),
  'modern/home': (320, 122, '<circle cx="320" cy="122" r="18"/>'),
  'remote/power': (120, 70, '<circle cx="120" cy="70" r="17"/>'),
  'remote/up': (
    120,
    141,
    '<path d="M83.23 135.23 A52 52 0 0 1 156.77 135.23 L138.38 153.62 A26 26 0 0 0 101.62 153.62 Z"/>'
  ),
  'remote/right': (
    151,
    172,
    '<path d="M156.77 135.23 A52 52 0 0 1 156.77 208.77 L138.38 190.38 A26 26 0 0 0 138.38 153.62 Z"/>'
  ),
  'remote/down': (
    120,
    203,
    '<path d="M156.77 208.77 A52 52 0 0 1 83.23 208.77 L101.62 190.38 A26 26 0 0 0 138.38 190.38 Z"/>'
  ),
  'remote/left': (
    89,
    172,
    '<path d="M83.23 208.77 A52 52 0 0 1 83.23 135.23 L101.62 153.62 A26 26 0 0 0 101.62 190.38 Z"/>'
  ),
  'remote/ok': (120, 172, '<circle cx="120" cy="172" r="27"/>'),
  'remote/back': (88, 256, '<circle cx="88" cy="256" r="20"/>'),
  'remote/home': (152, 256, '<circle cx="152" cy="256" r="20"/>'),
  'remote/menu': (88, 302, '<circle cx="88" cy="302" r="20"/>'),
  'remote/play': (152, 302, '<circle cx="152" cy="302" r="20"/>'),
  'remote/volup': (
    120.0,
    361.0,
    '<rect x="102" y="336" width="36" height="50" rx="18"/>'
  ),
  'remote/voldown': (
    120.0,
    407.0,
    '<rect x="102" y="382" width="36" height="50" rx="18"/>'
  ),
  'arcade/up': (150, 158, '<path d="M122 140 L178 140 L164 176 L136 176 Z"/>'),
  'arcade/down': (
    150,
    294,
    '<path d="M136 276 L164 276 L178 312 L122 312 Z"/>'
  ),
  'arcade/left': (82, 226, '<path d="M64 198 L100 212 L100 240 L64 254 Z"/>'),
  'arcade/right': (
    218,
    226,
    '<path d="M200 212 L236 198 L236 254 L200 240 Z"/>'
  ),
  'arcade/b1': (318, 196, '<circle cx="318" cy="196" r="30"/>'),
  'arcade/b2': (386, 182, '<circle cx="386" cy="182" r="30"/>'),
  'arcade/b3': (454, 182, '<circle cx="454" cy="182" r="30"/>'),
  'arcade/b4': (318, 268, '<circle cx="318" cy="268" r="30"/>'),
  'arcade/b5': (386, 254, '<circle cx="386" cy="254" r="30"/>'),
  'arcade/b6': (454, 254, '<circle cx="454" cy="254" r="30"/>'),
  'arcade/coin': (
    557.0,
    163.0,
    '<rect x="516" y="144" width="82" height="38" rx="10"/>'
  ),
  'arcade/start': (
    557.0,
    211.0,
    '<rect x="516" y="192" width="82" height="38" rx="10"/>'
  ),
};
