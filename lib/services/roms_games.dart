import 'dart:convert';
import 'package:html/parser.dart' show parse;
import 'package:http/http.dart' as http;
import '../models/platform_core.dart';
import '../models/game.dart';

class WebSystem {
  const WebSystem(this.slug, this.name, [this.count = 0]);
  final int count;
  final String slug, name;
  ExonPlatform? get platform => switch (slug) {
        'nintendo' => ExonPlatform.nes,
        'super-nintendo' => ExonPlatform.snes,
        'gameboy' || 'gameboy-color' || 'gameboy-advance' => ExonPlatform.gba,
        'sega-genesis' ||
        'sega-master-system' ||
        'game-gear' ||
        'sega-sg1000' =>
          ExonPlatform.genesis,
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
        'nintendo-ds' => ExonPlatform.nds,
        'zx-spectrum' => ExonPlatform.spectrum,
        'amiga-500' => ExonPlatform.amiga,
        'amstrad-cpc' => ExonPlatform.cpc,
        'turbografx-16' => ExonPlatform.pce,
        'atari-800' => ExonPlatform.atari800,
        'apple-ii' => ExonPlatform.apple2,
        'sega-32x' => ExonPlatform.sega32x,
        'colecovision' => ExonPlatform.coleco,
        'atari-7800-prosystem' => ExonPlatform.a7800,
        'msx-computer' => ExonPlatform.msx,
        'wonderswan' => ExonPlatform.ws,
        'nintendo-virtual-boy' => ExonPlatform.vb,
        'atari-lynx' => ExonPlatform.lynx,
        'neo-geo-pocket' => ExonPlatform.ngp,
        'intellivision' => ExonPlatform.intv,
        'bbc-micro' => ExonPlatform.bbc,
        'atari-5200-supersystem' => ExonPlatform.a5200,
        'atari-jaguar' => ExonPlatform.jaguar,
        'atari-st' => ExonPlatform.atariST,
        'nintendo-pokemon-mini' => ExonPlatform.mini,
        'commodore-vic20' => ExonPlatform.vic20,
        'sharp-x68000' => ExonPlatform.x68k,
        'magnavox-odyssey-2' => ExonPlatform.odyssey,
        'gce-vectrex' => ExonPlatform.vectrex,
        'sinclair-zx81' => ExonPlatform.zx81,
        'thomson-mo5' => ExonPlatform.mo5,
        'watara-supervision' => ExonPlatform.supervision,
        'sega-visual-memory-system' => ExonPlatform.vmu,
        'fairchild-channel-f' => ExonPlatform.channelF,
        'super-grafx' => ExonPlatform.sgx,
        'emerson-arcadia-2001' => ExonPlatform.arcadia,
        'epoch-super-cassette-vision' => ExonPlatform.scv,
        'commodore-plus4-c16' => ExonPlatform.plus4,
        'elektronika-bk' => ExonPlatform.bk,
        'commodore-pet' => ExonPlatform.pet,
        'galaksija' => ExonPlatform.galaksija,
        'funtech-super-acan' => ExonPlatform.acan,
        'z-machine-infocom' => ExonPlatform.zmachine,
        'casio-pv1000' => ExonPlatform.pv1000,
        'sega-saturn' => ExonPlatform.saturn,
        'neo-geo-pocket-color' => ExonPlatform.ngp,
        'philips-videopac' => ExonPlatform.odyssey,
        'msx-2' => ExonPlatform.msx,
        'amstrad-gx4000' => ExonPlatform.cpc,
        'colecovision-adam' => ExonPlatform.coleco,
        'sega-pico' || 'sega-super-control-station' => ExonPlatform.sega32x,
        'nintendo-famicom-disk-system' => ExonPlatform.nes,
        'sufami-turbo' => ExonPlatform.snes,
        'acorn-electron' => ExonPlatform.electron,
        'acorn-8-bit' => ExonPlatform.bbcb,
        'apple-ii-gs' => ExonPlatform.apple2gs,
        'tangerine-oric' => ExonPlatform.oric1,
        'dragon-data-dragon' => ExonPlatform.dragon32,
        'robotron-z1013' => ExonPlatform.z1013,
        'acorn-archimedes' => ExonPlatform.aa3000,
        'vtech-v-smile' => ExonPlatform.vsmile,
        'miles-gordon-sam-coupe' => ExonPlatform.samcoupe,
        'tiger-game-com' => ExonPlatform.gamecom,
        'tandy-color-computer' => ExonPlatform.coco,
        'camputers-lynx' => ExonPlatform.lynx48k,
        'sharp-mz-700' => ExonPlatform.mz700,
        'memotech-mtx512' => ExonPlatform.mtx512,
        'bally-pro-arcade-astrocade' => ExonPlatform.astrocde,
        'pel-varazdin-orao' => ExonPlatform.orao,
        'vtech-creativision' => ExonPlatform.crvision,
        'mattel-aquarius' => ExonPlatform.aquarius,
        'interact-family-computer' => ExonPlatform.interact,
        'entex-adventure-vision' => ExonPlatform.advision,
        'hartung-game-master' => ExonPlatform.gmaster,
        'apple-1' => ExonPlatform.apple1,
        'casio-loopy' => ExonPlatform.casloopy,
        'commodore-max-machine' => ExonPlatform.vic10,
        'luxor-abc-800' => ExonPlatform.abc800c,
        'rca-studio-ii' => ExonPlatform.studio2,
        'kaypro-ii' => ExonPlatform.kayproii,
        'nintendo-64' => ExonPlatform.n64,
        'playstation-2' => ExonPlatform.ps2,
        'gamecube' => ExonPlatform.cube,
        'nintendo-wii' => ExonPlatform.wii,
        'dreamcast' => ExonPlatform.dreamcast,
        'microsoft-xbox' => ExonPlatform.xbox,
        'nokia-n-gage' => ExonPlatform.ngage,
        'nintendo-3ds' => ExonPlatform.n3ds,
        _ => null
      };
}

typedef WebGame = ({WebSystem system, String title, Uri page, Uri? cover});
typedef WebPage = ({List<WebGame> games, bool more});

class RomsGames {
  static const host = 'www.romsgames.net';
  // Only replace known challenge pages. Keep the user's working sources.
  static WebGame? replacement(GameEntry game) {
    if (game.isInstalled ||
        !game.hasBrokenSource ||
        game.platform != ExonPlatform.arcade) {
      return null;
    }
    final slug = switch (game.fileName.toLowerCase()) {
      'captcomm.zip' ||
      'captain commando (world 911014).zip' =>
        'captain-commando-world-911014',
      'punisher.zip' ||
      'the punisher (world 930422).zip' =>
        'the-punisher-world-930422',
      _ => null
    };
    if (slug == null) return null;
    return (
      system: packaged.firstWhere((s) => s.slug == 'capcom-play-system'),
      title: game.title,
      page: Uri.https(host, '/capcom-play-system-rom-$slug/'),
      cover: Uri.tryParse(game.coverUrl ?? '')?.hasAuthority == true
          ? Uri.parse(game.coverUrl!)
          : null
    );
  }

  static const archiveFormats = {
    'zip',
    '7z',
    'rar',
    'iso',
    'chd',
    'cso',
    'rvz',
    'wbfs',
    'gcz',
    'gcm',
    'nkit',
    'cdi',
    'z64',
    'n64',
    'v64',
    '3ds',
    'cci',
    'rom',
    'bin',
    'img',
    'dsk',
    'ssd',
    'dsd',
    'uef',
    'tap',
    'tzx',
    'cas',
    'wav',
    'sna',
    'snp',
    'st2',
    'adf',
    'woz',
    'po',
    '2mg',
    'adfs',
    'ngc',
    'sg',
    'smc',
    'mzt',
    'mtx',
    'z80',
    'jvc',
    'sdf',
    'xiso',
    'nds',
    'gdi',
    '3dsx',
    'cia',
    'do',
    'c64',
    'cpr',
    'car',
    'ddp',
    'sfc',
    'ngage',
    'j64',
    'col',
    'vsm',
    'gg',
    'gma',
    'd64',
    'crt',
    't64',
    'prg',
    'a26'
  };
  static bool delivery(Uri uri) {
    final host = uri.host.toLowerCase();
    return uri.scheme == 'https' &&
        uri.userInfo.isEmpty &&
        uri.port == 443 &&
        const ['romsgames.net', 'downloadroms.io']
            .any((domain) => host == domain || host.endsWith('.$domain')) &&
        (uri.queryParameters.containsKey('attach') ||
            archiveFormats
                .any((ext) => uri.path.toLowerCase().endsWith('.$ext')) ||
            PlatformCatalog.all.any((s) => s.extensions
                .any((ext) => uri.path.toLowerCase().endsWith('.$ext'))));
  }

  static final root = Uri.https(host, '/roms/');
  // Offline platform index from https://www.romsgames.net/roms/
  static const packaged = <WebSystem>[
    WebSystem('nintendo-ds', 'Nintendo DS', 6195),
    WebSystem('playstation-portable', 'Playstation Portable', 2207),
    WebSystem('gameboy-advance', 'Gameboy Advance', 2304),
    WebSystem('playstation-2', 'Playstation 2', 1718),
    WebSystem('super-nintendo', 'Super Nintendo', 1594),
    WebSystem('gamecube', 'GameCube', 600),
    WebSystem('nintendo-wii', 'Nintendo Wii', 1295),
    WebSystem('playstation', 'Playstation', 2534),
    WebSystem('nintendo-64', 'Nintendo 64', 465),
    WebSystem('nintendo', 'Nintendo', 2578),
    WebSystem('sega-genesis', 'SEGA Genesis', 1386),
    WebSystem('gameboy-color', 'Gameboy Color', 863),
    WebSystem('gameboy', 'Gameboy', 1161),
    WebSystem('dreamcast', 'Dreamcast', 377),
    WebSystem('microsoft-xbox', 'Microsoft Xbox', 19),
    WebSystem('mame-037b11', 'MAME 037b11', 2243),
    WebSystem('sega-saturn', 'Sega Saturn', 270),
    WebSystem('atari-2600', 'Atari 2600', 1262),
    WebSystem('snk-neo-geo', 'SNK Neo Geo', 275),
    WebSystem('zx-spectrum', 'ZX Spectrum', 5938),
    WebSystem('amiga-500', 'Amiga 500', 3756),
    WebSystem('sega-master-system', 'Sega Master System', 358),
    WebSystem('game-gear', 'Game Gear', 424),
    WebSystem('amstrad-cpc', 'Amstrad CPC', 5042),
    WebSystem('commodore-64', 'Commodore 64', 1027),
    WebSystem('turbografx-16', 'TurboGrafx-16', 701),
    WebSystem('capcom-play-system', 'Capcom Play System', 157),
    WebSystem('atari-800', 'Atari 800', 918),
    WebSystem('capcom-play-system-2', 'Capcom Play System 2', 169),
    WebSystem('apple-ii', 'Apple II', 1304),
    WebSystem('sega-32x', 'Sega 32X', 26),
    WebSystem('colecovision', 'ColecoVision', 304),
    WebSystem('atari-7800-prosystem', 'Atari 7800 ProSystem', 76),
    WebSystem('msx-computer', 'MSX Computer', 484),
    WebSystem('wonderswan', 'WonderSwan', 176),
    WebSystem('nintendo-virtual-boy', 'Nintendo Virtual Boy', 20),
    WebSystem(
        'nintendo-famicom-disk-system', 'Nintendo Famicom Disk System', 159),
    WebSystem('nokia-n-gage', 'Nokia N Gage', 62),
    WebSystem('atari-lynx', 'Atari Lynx', 78),
    WebSystem('neo-geo-pocket-color', 'Neo Geo Pocket Color', 76),
    WebSystem('intellivision', 'Intellivision', 171),
    WebSystem('bbc-micro', 'BBC Micro', 1103),
    WebSystem('atari-5200-supersystem', 'Atari 5200 SuperSystem', 96),
    WebSystem('atari-jaguar', 'Atari Jaguar', 66),
    WebSystem('atari-st', 'Atari ST', 285),
    WebSystem('nintendo-pokemon-mini', 'Nintendo Pokemon Mini', 16),
    WebSystem('acorn-electron', 'Acorn Electron', 784),
    WebSystem('sega-pico', 'Sega Pico', 79),
    WebSystem('capcom-play-system-3', 'Capcom Play System 3', 4),
    WebSystem('msx-2', 'MSX-2', 145),
    WebSystem('acorn-8-bit', 'Acorn 8 bit', 598),
    WebSystem('commodore-vic20', 'Commodore VIC20', 204),
    WebSystem('sharp-x68000', 'Sharp X68000', 385),
    WebSystem('sega-sg1000', 'Sega SG1000', 69),
    WebSystem('apple-ii-gs', 'Apple II GS', 424),
    WebSystem('tangerine-oric', 'Tangerine Oric', 464),
    WebSystem('magnavox-odyssey-2', 'Magnavox Odyssey 2', 99),
    WebSystem('dragon-data-dragon', 'Dragon Data Dragon', 465),
    WebSystem('robotron-z1013', 'Robotron Z1013', 461),
    WebSystem('gce-vectrex', 'GCE Vectrex', 63),
    WebSystem('nintendo-3ds', 'Nintendo 3DS', 1),
    WebSystem('colecovision-adam', 'ColecoVision ADAM', 73),
    WebSystem('acorn-archimedes', 'Acorn Archimedes', 152),
    WebSystem('vtech-v-smile', 'VTech V Smile', 67),
    WebSystem('sinclair-zx81', 'Sinclair ZX81', 85),
    WebSystem('thomson-mo5', 'Thomson MO5', 194),
    WebSystem('neo-geo-pocket', 'Neo Geo Pocket', 10),
    WebSystem('miles-gordon-sam-coupe', 'Miles Gordon Sam Coupe', 142),
    WebSystem('tiger-game-com', 'Tiger Game Com', 18),
    WebSystem('amstrad-gx4000', 'Amstrad GX4000', 19),
    WebSystem('watara-supervision', 'Watara Supervision', 23),
    WebSystem('tandy-color-computer', 'Tandy Color Computer', 80),
    WebSystem('sega-visual-memory-system', 'Sega Visual Memory System', 34),
    WebSystem('fairchild-channel-f', 'Fairchild Channel F', 14),
    WebSystem('sufami-turbo', 'SuFami Turbo', 15),
    WebSystem('z-machine-infocom', 'Z-Machine Infocom', 60),
    WebSystem('super-grafx', 'Super Grafx', 5),
    WebSystem('camputers-lynx', 'Camputers Lynx', 51),
    WebSystem('sharp-mz-700', 'Sharp MZ 700', 55),
    WebSystem('memotech-mtx512', 'Memotech MTX512', 74),
    WebSystem('emerson-arcadia-2001', 'Emerson Arcadia 2001', 26),
    WebSystem('philips-videopac', 'Philips Videopac', 20),
    WebSystem('bally-pro-arcade-astrocade', 'Bally Pro Arcade Astrocade', 20),
    WebSystem('pel-varazdin-orao', 'Pel Varazdin Orao', 19),
    WebSystem('epoch-super-cassette-vision', 'Epoch Super Cassette Vision', 20),
    WebSystem('commodore-plus4-c16', 'Commodore Plus4 C16', 17),
    WebSystem('gamepark-gp32', 'GamePark GP32', 15),
    WebSystem('elektronika-bk', 'Elektronika BK', 20),
    WebSystem('vtech-creativision', 'VTech CreatiVision', 18),
    WebSystem('commodore-pet', 'Commodore Pet', 10),
    WebSystem('mattel-aquarius', 'Mattel Aquarius', 18),
    WebSystem('galaksija', 'Galaksija', 26),
    WebSystem('funtech-super-acan', 'Funtech Super Acan', 8),
    WebSystem('interact-family-computer', 'Interact Family Computer', 20),
    WebSystem('entex-adventure-vision', 'Entex Adventure Vision', 5),
    WebSystem('hartung-game-master', 'Hartung Game Master', 12),
    WebSystem('apple-1', 'Apple 1', 4),
    WebSystem('casio-loopy', 'Casio Loopy', 7),
    WebSystem('sega-super-control-station', 'Sega Super Control Station', 10),
    WebSystem('casio-pv1000', 'Casio PV1000', 5),
    WebSystem('commodore-max-machine', 'Commodore Max Machine', 3),
    WebSystem('luxor-abc-800', 'Luxor ABC 800', 4),
    WebSystem('rca-studio-ii', 'RCA Studio II', 3),
    WebSystem('wang-vs', 'Wang VS', 3),
    WebSystem('kaypro-ii', 'Kaypro II', 1),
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
        entries[m[1]!] = WebSystem(
            m[1]!,
            name,
            int.tryParse(RegExp(r'(\d+)\s+Games?', caseSensitive: false)
                        .firstMatch(a.text)?[1] ??
                    '') ??
                0);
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
      if (url == null ||
          href.startsWith('//') ||
          (!href.startsWith('/') &&
              !href.startsWith('https://$host/') &&
              !href.startsWith('?'))) {
        continue;
      }
      if (url.queryParameters['page'] == '${current + 1}' &&
          (url.path.startsWith('/roms/') || url.path == '/search/')) {
        more = true;
      }
      final match =
          RegExp(r'^/([a-z0-9-]+?)-rom-[^/]+/?$').firstMatch(url.path);
      final img = a.querySelector('img');
      if (match == null || img == null) continue;
      // Older Atari entries retain their original, misspelled detail URL.
      final slug = match[1] == 'atari-2006' ? 'atari-2600' : match[1];
      final sys = systems.where((s) => s.slug == slug).firstOrNull;
      final title = img.attributes['alt']?.trim();
      if (sys == null || title == null || title.isEmpty) continue;
      final image = root
          .resolve(img.attributes['data-src'] ?? img.attributes['src'] ?? '');
      entries[url.path] = (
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
