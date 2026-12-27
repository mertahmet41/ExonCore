import 'dart:convert';
import 'package:html/parser.dart' show parse;
import 'package:http/http.dart' as http;
import '../models/platform_core.dart';

class WebSystem {
  const WebSystem(this.slug, this.name);
  final String slug, name;
  ExonPlatform? get platform => switch (slug) {
        'nintendo' => ExonPlatform.nes,
        'super-nintendo' => ExonPlatform.snes,
        'gameboy' || 'gameboy-color' || 'gameboy-advance' => ExonPlatform.gba,
        'sega-genesis' => ExonPlatform.genesis,
        'playstation' => ExonPlatform.ps1,
        'playstation-portable' => ExonPlatform.psp,
        'commodore-64' => ExonPlatform.c64,
        'atari-2600' => ExonPlatform.atari,
        'capcom-play-system' ||
        'capcom-play-system-2' ||
        'capcom-play-system-3' ||
        'snk-neo-geo' ||
        'mame-037b11' =>
          ExonPlatform.arcade,
        _ => null
      };
}

typedef WebGame = ({WebSystem system, String title, Uri page, Uri? cover});
typedef WebPage = ({List<WebGame> games, bool more});

class RomsGames {
  static const host = 'www.romsgames.net';
  static bool delivery(Uri uri) {
    final host = uri.host.toLowerCase();
    return uri.scheme == 'https' &&
        uri.userInfo.isEmpty &&
        uri.port == 443 &&
        const ['romsgames.net', 'downloadroms.io']
            .any((domain) => host == domain || host.endsWith('.$domain')) &&
        (uri.queryParameters.containsKey('attach') ||
            RegExp(r'\.(zip|nes|gba|gbc|gb|smc|sfc|md|a26|iso|chd)$',
                    caseSensitive: false)
                .hasMatch(uri.path));
  }

  static final root = Uri.https(host, '/roms/');
  // Offline platform index from https://www.romsgames.net/roms/
  static const packaged = <WebSystem>[
    WebSystem('nintendo-ds', 'Nintendo DS'),
    WebSystem('playstation-portable', 'Playstation Portable'),
    WebSystem('gameboy-advance', 'Gameboy Advance'),
    WebSystem('playstation-2', 'Playstation 2'),
    WebSystem('super-nintendo', 'Super Nintendo'),
    WebSystem('gamecube', 'GameCube'),
    WebSystem('nintendo-wii', 'Nintendo Wii'),
    WebSystem('playstation', 'Playstation'),
    WebSystem('nintendo-64', 'Nintendo 64'),
    WebSystem('nintendo', 'Nintendo'),
    WebSystem('sega-genesis', 'SEGA Genesis'),
    WebSystem('gameboy-color', 'Gameboy Color'),
    WebSystem('gameboy', 'Gameboy'),
    WebSystem('dreamcast', 'Dreamcast'),
    WebSystem('microsoft-xbox', 'Microsoft Xbox'),
    WebSystem('mame-037b11', 'MAME 037b11'),
    WebSystem('sega-saturn', 'Sega Saturn'),
    WebSystem('atari-2600', 'Atari 2600'),
    WebSystem('snk-neo-geo', 'SNK Neo Geo'),
    WebSystem('zx-spectrum', 'ZX Spectrum'),
    WebSystem('amiga-500', 'Amiga 500'),
    WebSystem('sega-master-system', 'Sega Master System'),
    WebSystem('game-gear', 'Game Gear'),
    WebSystem('amstrad-cpc', 'Amstrad CPC'),
    WebSystem('commodore-64', 'Commodore 64'),
    WebSystem('turbografx-16', 'TurboGrafx-16'),
    WebSystem('capcom-play-system', 'Capcom Play System'),
    WebSystem('atari-800', 'Atari 800'),
    WebSystem('capcom-play-system-2', 'Capcom Play System 2'),
    WebSystem('apple-ii', 'Apple II'),
    WebSystem('sega-32x', 'Sega 32X'),
    WebSystem('colecovision', 'ColecoVision'),
    WebSystem('atari-7800-prosystem', 'Atari 7800 ProSystem'),
    WebSystem('msx-computer', 'MSX Computer'),
    WebSystem('wonderswan', 'WonderSwan'),
    WebSystem('nintendo-virtual-boy', 'Nintendo Virtual Boy'),
    WebSystem('nintendo-famicom-disk-system', 'Nintendo Famicom Disk System'),
    WebSystem('nokia-n-gage', 'Nokia N Gage'),
    WebSystem('atari-lynx', 'Atari Lynx'),
    WebSystem('neo-geo-pocket-color', 'Neo Geo Pocket Color'),
    WebSystem('intellivision', 'Intellivision'),
    WebSystem('bbc-micro', 'BBC Micro'),
    WebSystem('atari-5200-supersystem', 'Atari 5200 SuperSystem'),
    WebSystem('atari-jaguar', 'Atari Jaguar'),
    WebSystem('atari-st', 'Atari ST'),
    WebSystem('nintendo-pokemon-mini', 'Nintendo Pokemon Mini'),
    WebSystem('acorn-electron', 'Acorn Electron'),
    WebSystem('sega-pico', 'Sega Pico'),
    WebSystem('capcom-play-system-3', 'Capcom Play System 3'),
    WebSystem('msx-2', 'MSX-2'),
    WebSystem('acorn-8-bit', 'Acorn 8 bit'),
    WebSystem('commodore-vic20', 'Commodore VIC20'),
    WebSystem('sharp-x68000', 'Sharp X68000'),
    WebSystem('sega-sg1000', 'Sega SG1000'),
    WebSystem('apple-ii-gs', 'Apple II GS'),
    WebSystem('tangerine-oric', 'Tangerine Oric'),
    WebSystem('magnavox-odyssey-2', 'Magnavox Odyssey 2'),
    WebSystem('dragon-data-dragon', 'Dragon Data Dragon'),
    WebSystem('robotron-z1013', 'Robotron Z1013'),
    WebSystem('gce-vectrex', 'GCE Vectrex'),
    WebSystem('nintendo-3ds', 'Nintendo 3DS'),
    WebSystem('colecovision-adam', 'ColecoVision ADAM'),
    WebSystem('acorn-archimedes', 'Acorn Archimedes'),
    WebSystem('vtech-v-smile', 'VTech V Smile'),
    WebSystem('sinclair-zx81', 'Sinclair ZX81'),
    WebSystem('thomson-mo5', 'Thomson MO5'),
    WebSystem('neo-geo-pocket', 'Neo Geo Pocket'),
    WebSystem('miles-gordon-sam-coupe', 'Miles Gordon Sam Coupe'),
    WebSystem('tiger-game-com', 'Tiger Game Com'),
    WebSystem('amstrad-gx4000', 'Amstrad GX4000'),
    WebSystem('watara-supervision', 'Watara Supervision'),
    WebSystem('tandy-color-computer', 'Tandy Color Computer'),
    WebSystem('sega-visual-memory-system', 'Sega Visual Memory System'),
    WebSystem('fairchild-channel-f', 'Fairchild Channel F'),
    WebSystem('sufami-turbo', 'SuFami Turbo'),
    WebSystem('z-machine-infocom', 'Z-Machine Infocom'),
    WebSystem('super-grafx', 'Super Grafx'),
    WebSystem('camputers-lynx', 'Camputers Lynx'),
    WebSystem('sharp-mz-700', 'Sharp MZ 700'),
    WebSystem('memotech-mtx512', 'Memotech MTX512'),
    WebSystem('emerson-arcadia-2001', 'Emerson Arcadia 2001'),
    WebSystem('philips-videopac', 'Philips Videopac'),
    WebSystem('bally-pro-arcade-astrocade', 'Bally Pro Arcade Astrocade'),
    WebSystem('pel-varazdin-orao', 'Pel Varazdin Orao'),
    WebSystem('epoch-super-cassette-vision', 'Epoch Super Cassette Vision'),
    WebSystem('commodore-plus4-c16', 'Commodore Plus4 C16'),
    WebSystem('gamepark-gp32', 'GamePark GP32'),
    WebSystem('elektronika-bk', 'Elektronika BK'),
    WebSystem('vtech-creativision', 'VTech CreatiVision'),
    WebSystem('commodore-pet', 'Commodore Pet'),
    WebSystem('mattel-aquarius', 'Mattel Aquarius'),
    WebSystem('galaksija', 'Galaksija'),
    WebSystem('funtech-super-acan', 'Funtech Super Acan'),
    WebSystem('interact-family-computer', 'Interact Family Computer'),
    WebSystem('entex-adventure-vision', 'Entex Adventure Vision'),
    WebSystem('hartung-game-master', 'Hartung Game Master'),
    WebSystem('apple-1', 'Apple 1'),
    WebSystem('casio-loopy', 'Casio Loopy'),
    WebSystem('sega-super-control-station', 'Sega Super Control Station'),
    WebSystem('casio-pv1000', 'Casio PV1000'),
    WebSystem('commodore-max-machine', 'Commodore Max Machine'),
    WebSystem('luxor-abc-800', 'Luxor ABC 800'),
    WebSystem('rca-studio-ii', 'RCA Studio II'),
    WebSystem('wang-vs', 'Wang VS'),
    WebSystem('kaypro-ii', 'Kaypro II'),
  ];

  static Future<String> read(Uri uri) async {
    if (uri.host != host || uri.scheme != 'https') {
      throw const FormatException('Geçersiz katalog adresi.');
    }
    final response = await http.get(uri).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw FormatException('RomsGames HTTP ${response.statusCode}');
    }
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  static List<WebSystem> systems(String body) {
    final entries = <String, WebSystem>{};
    for (final a in parse(body).querySelectorAll('a[href]')) {
      final m =
          RegExp(r'^/roms/([a-z0-9-]+)/$').firstMatch(a.attributes['href']!);
      final name = a.querySelector('img')?.attributes['alt']?.trim();
      if (m != null && name != null && name.isNotEmpty) {
        entries[m[1]!] = WebSystem(m[1]!, name);
      }
    }
    if (entries.isEmpty) {
      throw const FormatException('Platform listesi alınamadı.');
    }
    return entries.values.toList();
  }

  static Uri listing(WebSystem? system, String text, int page) => system == null
      ? Uri.https(host, '/search/', {'q': text, if (page > 1) 'page': '$page'})
      : Uri.https(host, '/roms/${system.slug}/',
          page == 1 ? null : {'page': '$page', 'sort': 'popularity'});
  static WebPage games(String body, List<WebSystem> systems, int current) {
    final doc = parse(body);
    if (doc.querySelector('h1') == null) {
      throw const FormatException('Katalog bu sayfada kullanılamıyor.');
    }
    final entries = <String, WebGame>{};
    var more = false;
    for (final a in doc.querySelectorAll('a[href]')) {
      final href = a.attributes['href']!;
      final url = Uri.tryParse(href);
      if (url == null || !href.startsWith('/') || href.startsWith('//')) {
        continue;
      }
      if (url.queryParameters['page'] == '${current + 1}' &&
          (url.path.startsWith('/roms/') || url.path == '/search/')) {
        more = true;
      }
      final match = RegExp(r'^/([a-z0-9-]+?)-rom-[^/]+/$').firstMatch(href);
      final img = a.querySelector('img');
      if (match == null || img == null) continue;
      final sys = systems.where((s) => s.slug == match[1]).firstOrNull;
      final title = img.attributes['alt']?.trim();
      if (sys == null || title == null || title.isEmpty) continue;
      final image = root.resolve(img.attributes['src'] ?? '');
      entries[href] = (
        system: sys,
        title: title,
        page: root.resolve(href),
        cover: image.scheme == 'https' && image.host == 'cache.downloadroms.io'
            ? image
            : null
      );
    }
    return (games: entries.values.toList(), more: more);
  }
}
