/* =====================================================================
   ExonCore — Prototip Veri Katmanı
   data.js : Platformlar, çekirdekler, oyun veritabanı, SVG kapak/hero
             üreticileri, kontrolcü şemaları/varsayılanları, katalog verisi
   Not: file:// uyumluluğu için modül kullanılmaz; her şey window.ExonCore
        global ad alanına bağlanır.
   ===================================================================== */
(function () {
  'use strict';
  var EC = (window.ExonCore = window.ExonCore || {});

  /* ------------------------------------------------------------------
     Yardımcılar
     ------------------------------------------------------------------ */
  function hsl(h, s, l, a) {
    s = Math.max(0, Math.min(100, s));
    l = Math.max(0, Math.min(100, l));
    return a == null ? 'hsl(' + h + ',' + s + '%,' + l + '%)' : 'hsla(' + h + ',' + s + '%,' + l + '%,' + a + ')';
  }
  function hash(str) {
    var h = 2166136261;
    for (var i = 0; i < str.length; i++) { h ^= str.charCodeAt(i); h = Math.imul(h, 16777619); }
    return h >>> 0;
  }
  function rng(seed) {
    var x = (seed >>> 0) || 1;
    return function () { x ^= x << 13; x ^= x >>> 17; x ^= x << 5; return ((x >>> 0) % 100000) / 100000; };
  }
  function xml(s) {
    return String(s).replace(/[&<>"']/g, function (c) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
    });
  }
  function uri(svg) { return 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg); }
  function f(n) { return Math.round(n * 10) / 10; }

  var FONT = "Inter,'Segoe UI',Arial,sans-serif";

  /* ------------------------------------------------------------------
     Platformlar ve Sistem Çekirdekleri
     ------------------------------------------------------------------ */
  var PLATFORMS = [
    { id: 'atari',   name: 'Atari 2600 / 7800', short: 'ATARI',   years: '1977 – 1992', hue: 24,  dir: 'atari',   exts: ['a26', 'a78'], res: '160 x 192', maker: 'Atari' },
    { id: 'nes',     name: 'NES',               short: 'NES',     years: '1983 – 1995', hue: 4,   dir: 'nes',     exts: ['nes'], res: '256 x 240', maker: 'Nintendo' },
    { id: 'snes',    name: 'SNES',              short: 'SNES',    years: '1990 – 1998', hue: 40,  dir: 'snes',    exts: ['sfc', 'smc'], res: '256 x 224', maker: 'Nintendo' },
    { id: 'gba',     name: 'Game Boy / GBA',    short: 'GB / GBA', years: '1989 – 2008', hue: 150, dir: 'gba',     exts: ['gb', 'gbc', 'gba'], res: '240 x 160', maker: 'Nintendo' },
    { id: 'genesis', name: 'Sega Genesis',      short: 'GENESIS', years: '1988 – 1997', hue: 205, dir: 'genesis', exts: ['md', 'gen', 'smd'], res: '320 x 224', maker: 'Sega' },
    { id: 'ps1',     name: 'PlayStation',       short: 'PS1',     years: '1994 – 2006', hue: 218, dir: 'ps1',     exts: ['chd', 'cue', 'pbp'], res: '320 x 240', maker: 'Sony' },
    { id: 'psp',     name: 'PSP',               short: 'PSP',     years: '2004 – 2014', hue: 190, dir: 'psp',     exts: ['iso', 'cso'], res: '480 x 272', maker: 'Sony' },
    { id: 'arcade',  name: 'MAME / Arcade',     short: 'ARCADE',  years: '1978 – 2000', hue: 36,  dir: 'arcade',  exts: ['zip', '7z'], res: '384 x 224', maker: 'Çeşitli' }
  ];

  // Kullanıcıya teknik isim yerine "Sistem Çekirdeği" denir; motor adı yalnızca meta bilgidir.
  var CORES = {
    atari:   { id: 'atari',   engine: 'Stella + ProSystem',       sizeMB: 3.8,  installed: true },
    nes:     { id: 'nes',     engine: 'Mesen',                    sizeMB: 4.6,  installed: true },
    snes:    { id: 'snes',    engine: 'Snes9x',                   sizeMB: 5.2,  installed: true },
    gba:     { id: 'gba',     engine: 'mGBA',                     sizeMB: 6.1,  installed: false },
    genesis: { id: 'genesis', engine: 'Genesis Plus GX',          sizeMB: 4.9,  installed: false },
    ps1:     { id: 'ps1',     engine: 'SwanStation',              sizeMB: 12.4, installed: false },
    psp:     { id: 'psp',     engine: 'PPSSPP (Dahili Yüksek Performans)', sizeMB: 38.5, installed: false },
    arcade:  { id: 'arcade',  engine: 'FinalBurn Neo',            sizeMB: 21.7, installed: true }
  };

  /* ------------------------------------------------------------------
     Oyun Veritabanı (özgün, kurgusal başlıklar)
     last: kaç saat önce oynandı (null = hiç)
     ------------------------------------------------------------------ */
  function G(o) {
    return Object.assign({ owned: true, installed: false, fav: false, playMin: 0, last: null, saves: [], pop: 50, sat: 34, isNew: false }, o);
  }
  var GAMES = [
    // Atari
    G({ id: 'asteroid-sweeper', title: 'Asteroid Sweeper', platform: 'atari', genre: 'Nişancı', year: 1981, sizeMB: 0.008, installed: true, fav: true, playMin: 214, last: 30, pop: 71, hue: 28, pattern: 'rays', file: 'Asteroid Sweeper (USA).a26',
      saves: [{ slot: 1, h: 30 }], desc: 'Vektör çizgili bir asteroid kuşağında geminizi döndürün, kayaları parçalayın ve rekor tablosunun zirvesine tırmanın.' }),
    G({ id: 'river-patrol', title: 'River Patrol', platform: 'atari', genre: 'Aksiyon', year: 1982, sizeMB: 0.008, installed: true, playMin: 96, last: 140, pop: 64, hue: 196, pattern: 'stripes', file: 'River Patrol (USA) (Rev A).a26',
      desc: 'Daralan bir nehir boyunca yakıt ikmali yaparak ilerleyin; köprüleri yıkın, düşman botlarından kaçının.' }),
    G({ id: 'castle-quest', title: 'Castle Quest Adventure', platform: 'atari', genre: 'Macera', year: 1980, sizeMB: 0.004, pop: 48, hue: 42, pattern: 'blocks', file: 'Castle Quest Adventure (USA).a26',
      desc: 'Üç renkli kalede gizlenmiş kadehi bulmak için labirentleri keşfedin, ejderhalardan kurtulun.' }),
    G({ id: 'neutron-racer', title: 'Neutron Racer', platform: 'atari', genre: 'Yarış', year: 1984, sizeMB: 0.032, owned: false, pop: 52, hue: 12, pattern: 'grid', file: 'Neutron Racer (USA).a78',
      desc: 'Atari 7800 için hızlı, perspektifli bir neon pist yarışçısı.' }),

    // NES
    G({ id: 'pixel-knight', title: 'Pixel Knight Saga', platform: 'nes', genre: 'Platform', year: 1987, sizeMB: 0.38, installed: true, fav: true, playMin: 862, last: 3, pop: 93, hue: 8, pattern: 'blocks', file: 'Pixel Knight Saga (USA) (Rev 1) [!].nes',
      saves: [{ slot: 1, h: 3 }, { slot: 2, h: 26 }, { slot: 3, h: 190 }], desc: 'Sekiz dünyaya yayılan klasik bir yan kaydırmalı macera. Kılıcınızı kuşanın, gizli geçitleri bulun ve kaleyi kurtarın.' }),
    G({ id: 'sky-commander', title: 'Sky Commander', platform: 'nes', genre: 'Nişancı', year: 1988, sizeMB: 0.25, installed: true, playMin: 175, last: 75, pop: 77, hue: 210, pattern: 'scan', file: 'Sky Commander (Europe).nes',
      saves: [{ slot: 1, h: 75 }], desc: 'Dikey kaydırmalı hava muharebesi: güç toplayın, filoları parçalayın, dev bombardıman uçaklarını düşürün.' }),
    G({ id: 'brick-breaker', title: 'Brick Breaker DX', platform: 'nes', genre: 'Bulmaca', year: 1986, sizeMB: 0.06, pop: 58, hue: 48, pattern: 'grid', file: 'Brick Breaker DX (Japan) (En).nes',
      desc: 'Raketinizi kontrol edin, topu sektirin ve 64 farklı tuğla düzenini temizleyin.' }),
    G({ id: 'ninja-shadow', title: 'Ninja Shadow Run', platform: 'nes', genre: 'Aksiyon', year: 1989, sizeMB: 0.5, pop: 84, hue: 2, pattern: 'stripes', sat: 40, file: 'Ninja Shadow Run (USA).nes',
      desc: 'Duvarlara tırmanın, yıldızlarınızı fırlatın ve gölgelerin içinden hızla ilerleyin.' }),

    // SNES
    G({ id: 'chrono-drift', title: 'Chrono Drift', platform: 'snes', genre: 'RPG', year: 1995, sizeMB: 4.0, installed: true, fav: true, playMin: 2410, last: 20, pop: 96, hue: 205, pattern: 'rings', file: 'Chrono Drift (USA).sfc',
      saves: [{ slot: 1, h: 20 }, { slot: 2, h: 52 }], desc: 'Zaman çizgileri arasında yolculuk eden bir ekibin destansı hikayesi. Sıra tabanlı savaşlar, çoklu sonlar.' }),
    G({ id: 'turbo-kart', title: 'Turbo Kart League', platform: 'snes', genre: 'Yarış', year: 1993, sizeMB: 1.0, installed: true, playMin: 320, last: 48, pop: 88, hue: 30, pattern: 'grid', file: 'Turbo Kart League (Europe) (En,Fr,De).sfc',
      desc: 'Mode-7 pistlerde dört kişilik kart yarışları ve sürpriz kutularla dolu bir lig.' }),
    G({ id: 'steel-fist', title: 'Steel Fist Tournament', platform: 'snes', genre: 'Dövüş', year: 1994, sizeMB: 3.0, pop: 81, hue: 0, pattern: 'rays', file: 'Steel Fist Tournament (USA) (Rev 1).sfc',
      desc: 'On iki dövüşçü, kombo zincirleri ve özel hareketlerle dolu bir turnuva.' }),
    G({ id: 'lost-kingdom', title: 'Lost Kingdom of Aria', platform: 'snes', genre: 'Macera', year: 1996, sizeMB: 3.0, owned: false, pop: 74, hue: 140, pattern: 'hex', file: 'Lost Kingdom of Aria (USA).sfc',
      desc: 'Yukarıdan görünümlü, zindan ve bulmaca ağırlıklı bir aksiyon-macera.' }),

    // GB / GBA
    G({ id: 'monster-tamer', title: 'Monster Tamer Gold', platform: 'gba', genre: 'RPG', year: 2002, sizeMB: 16, owned: true, fav: true, pop: 92, hue: 44, pattern: 'hex', file: 'Monster Tamer Gold (USA, Europe).gba',
      desc: 'Yaratık toplayın, takımınızı eğitin ve sekiz bölge liderine meydan okuyun.' }),
    G({ id: 'pocket-racer', title: 'Pocket Racer Advance', platform: 'gba', genre: 'Yarış', year: 2003, sizeMB: 8, pop: 61, hue: 186, pattern: 'grid', file: 'Pocket Racer Advance (Europe).gba',
      desc: 'Avuç içi ekranda şaşırtıcı derecede akıcı 3B pistler.' }),
    G({ id: 'tiny-tactics', title: 'Tiny Tactics', platform: 'gba', genre: 'Strateji', year: 2004, sizeMB: 16, owned: false, pop: 70, hue: 96, pattern: 'blocks', file: 'Tiny Tactics (USA).gba',
      desc: 'Kare tabanlı haritalarda minyatür ordular yönettiğiniz taktik strateji.' }),
    G({ id: 'moonlit-explorer', title: 'Moonlit Explorer', platform: 'gba', genre: 'Platform', year: 1998, sizeMB: 1, installed: true, playMin: 58, last: 260, pop: 55, hue: 160, pattern: 'rings', file: 'Moonlit Explorer (World) (GB Compatible).gbc',
      desc: 'Ay ışığında bir mağara sistemini keşfeden küçük bir kaşifin hikayesi.' }),

    // Genesis
    G({ id: 'blast-velocity', title: 'Blast Velocity', platform: 'genesis', genre: 'Platform', year: 1991, sizeMB: 0.5, pop: 90, hue: 212, pattern: 'rays', sat: 40, file: 'Blast Velocity (USA, Europe).md',
      desc: 'Döngülerden, rampalardan ve yaylardan geçerek ses hızında ilerleyen bir platform klasiği.' }),
    G({ id: 'urban-brawlers', title: 'Urban Brawlers', platform: 'genesis', genre: "Beat 'em up", year: 1992, sizeMB: 2, installed: true, playMin: 145, last: 98, pop: 83, hue: 20, pattern: 'stripes', file: 'Urban Brawlers (USA).md',
      saves: [{ slot: 1, h: 98 }], desc: 'Şehrin sokaklarını çetelerden temizleyin; iki oyunculu ortak oyun desteği.' }),
    G({ id: 'galaxy-strike', title: 'Galaxy Strike Force', platform: 'genesis', genre: 'Nişancı', year: 1990, sizeMB: 1, pop: 66, hue: 228, pattern: 'scan', file: 'Galaxy Strike Force (Japan, USA).md',
      desc: 'Yatay kaydırmalı, katman katman paralaks arka planlara sahip bir uzay nişancısı.' }),
    G({ id: 'mystic-defender', title: 'Mystic Defender Saga', platform: 'genesis', genre: 'RPG', year: 1993, sizeMB: 3, owned: false, pop: 59, hue: 168, pattern: 'hex', file: 'Mystic Defender Saga (USA).md',
      desc: 'Büyü sistemi derin, karanlık atmosferli bir rol yapma oyunu.' }),

    // PS1
    G({ id: 'metal-protocol', title: 'Metal Protocol', platform: 'ps1', genre: 'Gizlilik', year: 1998, sizeMB: 690, installed: true, fav: true, playMin: 1280, last: 8, pop: 95, hue: 200, pattern: 'grid', sat: 22, file: 'Metal Protocol (USA) (Disc 1).chd',
      saves: [{ slot: 1, h: 8 }, { slot: 2, h: 70 }], desc: 'Kuzey kutbundaki bir üsse sızan ajan için gerilim dolu bir gizlilik operasyonu.' }),
    G({ id: 'ridge-velocity', title: 'Ridge Velocity', platform: 'ps1', genre: 'Yarış', year: 1997, sizeMB: 540, pop: 79, hue: 32, pattern: 'rays', file: 'Ridge Velocity (Europe).chd',
      desc: 'Gün batımında dağ yollarında drift yarışları ve elektronik müzik.' }),
    G({ id: 'crystal-horizon', title: 'Crystal Horizon', platform: 'ps1', genre: 'RPG', year: 1999, sizeMB: 650, pop: 94, hue: 192, pattern: 'rings', file: 'Crystal Horizon (USA) (Disc 1).chd',
      desc: 'Dört diske yayılan kristal temalı bir fantastik rol yapma destanı.' }),
    G({ id: 'dread-mansion', title: 'Dread Mansion', platform: 'ps1', genre: 'Korku', year: 1996, sizeMB: 610, owned: false, pop: 86, hue: 0, sat: 26, pattern: 'tri', file: 'Dread Mansion (USA) (Rev 1).chd',
      desc: 'Sabit kamera açıları ve kısıtlı cephaneyle hayatta kalma korkusu.' }),

    // PSP
    G({ id: 'titan-exile', title: 'Titan Exile', platform: 'psp', genre: 'Aksiyon', year: 2008, sizeMB: 1450, pop: 91, hue: 14, pattern: 'tri', sat: 38, file: 'Titan Exile (USA) (En,Fr,Es).iso',
      desc: 'Sürgün edilmiş bir savaşçının tanrılarla hesaplaşması: sinematik aksiyon.' }),
    G({ id: 'hunter-frontier', title: 'Hunter Frontier', platform: 'psp', genre: 'Aksiyon RPG', year: 2009, sizeMB: 980, installed: true, playMin: 410, last: 52, pop: 87, hue: 100, pattern: 'hex', file: 'Hunter Frontier (Europe).iso',
      saves: [{ slot: 1, h: 52 }], desc: 'Dev yaratıkları avlayın, ekipman üretin ve arkadaşlarınızla ortak avlara çıkın.' }),
    G({ id: 'grid-racer', title: 'Grid Racer Pulse', platform: 'psp', genre: 'Yarış', year: 2005, sizeMB: 420, pop: 76, hue: 205, pattern: 'grid', file: 'Grid Racer Pulse (USA).cso',
      desc: 'Anti-yerçekimli araçlarla elektronik müzik eşliğinde yüksek hız.' }),
    G({ id: 'tactics-chronicle', title: 'Tactics Chronicle', platform: 'psp', genre: 'Strateji', year: 2007, sizeMB: 860, owned: false, pop: 73, hue: 38, pattern: 'blocks', file: 'Tactics Chronicle (USA).iso',
      desc: 'Siyasi entrikalarla dolu, izometrik haritalı taktik rol yapma.' }),

    // Arcade
    G({ id: 'star-defenders', title: "Star Defenders '78", platform: 'arcade', genre: 'Nişancı', year: 1978, sizeMB: 0.02, installed: true, fav: true, playMin: 132, last: 12, pop: 89, hue: 120, sat: 24, pattern: 'blocks', file: 'stardef78.zip',
      saves: [{ slot: 1, h: 12 }], desc: 'Gökten inen istilacı dalgalarına karşı son savunma hattı. Klasik arcade saf hali.' }),
    G({ id: 'dragon-fist', title: 'Dragon Fist Arena', platform: 'arcade', genre: 'Dövüş', year: 1991, sizeMB: 12, installed: true, playMin: 266, last: 36, pop: 92, hue: 6, pattern: 'rays', file: 'dfarena.zip',
      desc: 'Altı tuşlu dövüş düzeni için tasarlanmış efsanevi bir arcade dövüş oyunu.' }),
    G({ id: 'iron-squad', title: 'Iron Squad Assault', platform: 'arcade', genre: 'Run & Gun', year: 1996, sizeMB: 48, pop: 85, hue: 70, pattern: 'stripes', file: 'ironsqd.zip',
      desc: 'El çizimi animasyonlarla dolu, iki oyunculu koşan-ateş eden çılgınlığı.' }),
    G({ id: 'maze-muncher', title: 'Maze Muncher', platform: 'arcade', genre: 'Labirent', year: 1980, sizeMB: 0.016, pop: 80, hue: 46, pattern: 'grid', sat: 44, file: 'mazemnch.zip',
      desc: 'Labirentteki tüm noktaları toplayın, hayaletlerden kaçın, güç haplarıyla tabloyu tersine çevirin.' })
  ];

  /* ------------------------------------------------------------------
     SVG Desen Üretici
     ------------------------------------------------------------------ */
  function pattern(type, W, H, h, s, r, big) {
    var st = hsl(h, s + 12, 72, 0.08);
    var st2 = hsl(h, s + 18, 64, 0.2);
    var ac = hsl(h, s + 22, 56, 0.85);
    var k = big ? 2.6 : 1;
    var cx = big ? W * 0.72 : W * 0.62;
    var cy = big ? H * 0.42 : H * 0.36;
    var o = '', i, j, x, y;
    switch (type) {
      case 'grid': {
        var g = 24 * k;
        for (x = 0; x <= W; x += g) o += '<line x1="' + f(x) + '" y1="0" x2="' + f(x) + '" y2="' + H + '" stroke="' + st + '"/>';
        for (y = 0; y <= H; y += g) o += '<line x1="0" y1="' + f(y) + '" x2="' + W + '" y2="' + f(y) + '" stroke="' + st + '"/>';
        var hy = H * 0.6;
        o += '<circle cx="' + f(cx) + '" cy="' + f(hy - 58 * k) + '" r="' + f(62 * k) + '" fill="' + hsl(h, s + 20, 52, 0.32) + '"/>';
        o += '<rect x="0" y="' + f(hy) + '" width="' + W + '" height="' + f(H - hy) + '" fill="' + hsl(h, s, 8, 0.55) + '"/>';
        for (i = -14; i <= 14; i++) o += '<line x1="' + f(cx) + '" y1="' + f(hy) + '" x2="' + f(cx + i * W * 0.11) + '" y2="' + H + '" stroke="' + st2 + '" stroke-width="' + (big ? 2 : 1) + '"/>';
        for (j = 1; j < 9; j++) { y = hy + (H - hy) * Math.pow(j / 9, 1.8); o += '<line x1="0" y1="' + f(y) + '" x2="' + W + '" y2="' + f(y) + '" stroke="' + st2 + '"/>'; }
        o += '<line x1="0" y1="' + f(hy) + '" x2="' + W + '" y2="' + f(hy) + '" stroke="' + ac + '" stroke-width="' + (big ? 3 : 1.5) + '"/>';
        break;
      }
      case 'stripes': {
        var w = 34 * k;
        for (x = -H; x < W + H; x += w * 2) o += '<polygon points="' + f(x) + ',0 ' + f(x + w) + ',0 ' + f(x + w - H * 0.6) + ',' + H + ' ' + f(x - H * 0.6) + ',' + H + '" fill="' + st + '"/>';
        var bx = big ? W * 0.62 : W * 0.48;
        o += '<polygon points="' + f(bx) + ',0 ' + f(bx + 46 * k) + ',0 ' + f(bx + 46 * k - H * 0.6) + ',' + H + ' ' + f(bx - H * 0.6) + ',' + H + '" fill="' + hsl(h, s + 22, 54, 0.55) + '"/>';
        o += '<polygon points="' + f(bx + 64 * k) + ',0 ' + f(bx + 74 * k) + ',0 ' + f(bx + 74 * k - H * 0.6) + ',' + H + ' ' + f(bx + 64 * k - H * 0.6) + ',' + H + '" fill="' + hsl(h, s + 22, 70, 0.5) + '"/>';
        break;
      }
      case 'rings': {
        for (i = 1; i <= 14; i++) o += '<circle cx="' + f(cx) + '" cy="' + f(cy) + '" r="' + f(i * 20 * k) + '" fill="none" stroke="' + (i % 4 === 0 ? st2 : st) + '" stroke-width="' + (i % 4 === 0 ? 2 : 1) + '"/>';
        o += '<circle cx="' + f(cx) + '" cy="' + f(cy) + '" r="' + f(38 * k) + '" fill="' + hsl(h, s + 20, 50, 0.4) + '"/>';
        o += '<circle cx="' + f(cx) + '" cy="' + f(cy) + '" r="' + f(60 * k) + '" fill="none" stroke="' + ac + '" stroke-width="' + (big ? 3 : 1.5) + '" stroke-dasharray="' + f(6 * k) + ' ' + f(10 * k) + '"/>';
        break;
      }
      case 'tri': {
        for (i = 0; i < 16; i++) {
          x = r() * W; y = r() * H; var sz = (8 + r() * 26) * k;
          o += '<polygon points="' + f(x) + ',' + f(y - sz) + ' ' + f(x + sz) + ',' + f(y + sz * 0.8) + ' ' + f(x - sz) + ',' + f(y + sz * 0.8) + '" fill="none" stroke="' + st2 + '" stroke-width="' + (big ? 2 : 1) + '"/>';
        }
        var ts = 120 * k;
        o += '<polygon points="' + f(cx) + ',' + f(cy - ts) + ' ' + f(cx + ts) + ',' + f(cy + ts * 0.8) + ' ' + f(cx - ts) + ',' + f(cy + ts * 0.8) + '" fill="' + hsl(h, s + 20, 46, 0.28) + '" stroke="' + ac + '" stroke-width="' + (big ? 3 : 1.5) + '"/>';
        break;
      }
      case 'scan': {
        var R = 80 * k;
        for (y = -R; y < R; y += 6 * k) {
          var hw = Math.sqrt(Math.max(0, R * R - y * y));
          var th = Math.max(1, (6 * k) * (0.35 + 0.65 * (1 - (y + R) / (2 * R))));
          o += '<rect x="' + f(cx - hw) + '" y="' + f(cy + y) + '" width="' + f(hw * 2) + '" height="' + f(th) + '" fill="' + hsl(h, s + 24, 56, 0.55) + '"/>';
        }
        for (y = 0; y < H; y += 4 * k) o += '<line x1="0" y1="' + f(y) + '" x2="' + W + '" y2="' + f(y) + '" stroke="' + st + '"/>';
        break;
      }
      case 'hex': {
        var hr = 22 * k, hh = hr * Math.sqrt(3);
        for (y = 0, j = 0; y < H + hh; y += hh / 2, j++) {
          for (x = (j % 2) * hr * 1.5; x < W + hr * 2; x += hr * 3) {
            var pts = '';
            for (i = 0; i < 6; i++) { var a = Math.PI / 3 * i; pts += f(x + hr * Math.cos(a)) + ',' + f(y + hr * Math.sin(a)) + ' '; }
            var fill = r() < 0.07 ? hsl(h, s + 20, 50, 0.35) : 'none';
            o += '<polygon points="' + pts + '" fill="' + fill + '" stroke="' + st + '"/>';
          }
        }
        o += '<circle cx="' + f(cx) + '" cy="' + f(cy) + '" r="' + f(70 * k) + '" fill="none" stroke="' + ac + '" stroke-width="' + (big ? 3 : 1.5) + '"/>';
        break;
      }
      case 'blocks': {
        var b = 14 * k;
        for (x = 0; x < W; x += b) {
          var colH = (0.25 + r() * 0.35) * H;
          for (y = H - colH; y < H; y += b) {
            if (r() < 0.55) o += '<rect x="' + f(x + 1) + '" y="' + f(y + 1) + '" width="' + f(b - 2) + '" height="' + f(b - 2) + '" fill="' + hsl(h, s + 12, 40 + r() * 16, 0.12 + r() * 0.2) + '"/>';
          }
        }
        for (i = 0; i < 6; i++) o += '<rect x="' + f(cx - 40 * k + i * b) + '" y="' + f(cy - 20 * k + (i % 2) * b) + '" width="' + f(b - 2) + '" height="' + f(b - 2) + '" fill="' + ac + '"/>';
        break;
      }
      case 'rays':
      default: {
        for (i = 0; i < 36; i++) {
          var an = (Math.PI * 2 / 36) * i, L = Math.max(W, H) * 1.2;
          o += '<line x1="' + f(cx) + '" y1="' + f(cy) + '" x2="' + f(cx + Math.cos(an) * L) + '" y2="' + f(cy + Math.sin(an) * L) + '" stroke="' + (i % 3 === 0 ? st2 : st) + '" stroke-width="' + (big ? 2 : 1) + '"/>';
        }
        var d = 56 * k;
        o += '<polygon points="' + f(cx) + ',' + f(cy - d) + ' ' + f(cx + d) + ',' + f(cy) + ' ' + f(cx) + ',' + f(cy + d) + ' ' + f(cx - d) + ',' + f(cy) + '" fill="' + hsl(h, s + 20, 48, 0.35) + '" stroke="' + ac + '" stroke-width="' + (big ? 3 : 1.5) + '"/>';
      }
    }
    return o;
  }

  function wrapTitle(t, max) {
    var words = String(t).toUpperCase().split(/\s+/), lines = [], cur = '';
    words.forEach(function (w) {
      if ((cur + ' ' + w).trim().length > max && cur) { lines.push(cur); cur = w; }
      else cur = (cur + ' ' + w).trim();
    });
    if (cur) lines.push(cur);
    return lines.slice(0, 4);
  }

  function platformById(id) { for (var i = 0; i < PLATFORMS.length; i++) if (PLATFORMS[i].id === id) return PLATFORMS[i]; return PLATFORMS[0]; }

  var CACHE = {};

  /* Kapak (3:4) */
  function cover(g) {
    var key = 'c:' + g.id;
    if (CACHE[key]) return CACHE[key];
    var p = platformById(g.platform), h = g.hue, s = g.sat, r = rng(hash(g.id));
    var W = 300, H = 400;
    var lines = wrapTitle(g.title, 11);
    var maxLen = Math.max.apply(null, lines.map(function (l) { return l.length; }));
    var fs = Math.min(34, Math.floor(268 / (maxLen * 0.66)));
    var lh = fs * 1.02;
    var baseY = H - 46 - (lines.length - 1) * lh;
    var txt = lines.map(function (l, i) {
      return '<text x="16" y="' + f(baseY + i * lh) + '" font-family="' + FONT + '" font-size="' + fs + '" font-weight="800" letter-spacing="-0.5" fill="#F3F4F6">' + xml(l) + '</text>';
    }).join('');
    var svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ' + W + ' ' + H + '" width="' + W + '" height="' + H + '">' +
      '<defs><linearGradient id="bg" x1="0" y1="0" x2="0.5" y2="1"><stop offset="0" stop-color="' + hsl(h, s, 27) + '"/><stop offset="1" stop-color="' + hsl(h, s * 0.8, 9) + '"/></linearGradient>' +
      '<linearGradient id="fd" x1="0" y1="0" x2="0" y2="1"><stop offset="0.4" stop-color="#0D0F12" stop-opacity="0"/><stop offset="1" stop-color="#0D0F12" stop-opacity="0.94"/></linearGradient></defs>' +
      '<rect width="' + W + '" height="' + H + '" fill="url(#bg)"/>' + pattern(g.pattern, W, H, h, s, r, false) +
      '<rect width="' + W + '" height="' + H + '" fill="url(#fd)"/>' +
      '<rect width="' + W + '" height="30" fill="#0D0F12" fill-opacity="0.78"/>' +
      '<rect x="0" y="30" width="' + W + '" height="1" fill="' + hsl(h, s + 20, 55, 0.6) + '"/>' +
      '<text x="14" y="20" font-family="' + FONT + '" font-size="11" font-weight="800" letter-spacing="2.6" fill="' + hsl(h, 38, 72) + '">' + xml(p.short) + '</text>' +
      '<text x="286" y="20" text-anchor="end" font-family="' + FONT + '" font-size="10" font-weight="600" letter-spacing="1.5" fill="#9CA3AF">' + g.year + '</text>' +
      '<rect x="16" y="' + f(baseY - fs - 4) + '" width="30" height="3" fill="' + hsl(h, s + 26, 58) + '"/>' + txt +
      '<text x="16" y="' + (H - 22) + '" font-family="' + FONT + '" font-size="11" font-weight="600" letter-spacing="1.4" fill="#9CA3AF">' + xml(g.genre.toUpperCase()) + '</text>' +
      '</svg>';
    return (CACHE[key] = uri(svg));
  }

  /* Hero / Banner (16:9) */
  function hero(g) {
    var key = 'h:' + g.id;
    if (CACHE[key]) return CACHE[key];
    var h = g.hue, s = g.sat, r = rng(hash(g.id + 'hero'));
    var W = 1600, H = 900;
    var word = String(g.title).toUpperCase().split(/\s+/)[0].replace(/[^A-Z0-9']/g, '').slice(0, 9);
    var svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ' + W + ' ' + H + '" width="' + W + '" height="' + H + '" preserveAspectRatio="xMidYMid slice">' +
      '<defs><linearGradient id="bg" x1="0" y1="0" x2="1" y2="0.6"><stop offset="0" stop-color="' + hsl(h, s * 0.7, 7) + '"/><stop offset="0.55" stop-color="' + hsl(h, s, 17) + '"/><stop offset="1" stop-color="' + hsl(h, s, 26) + '"/></linearGradient>' +
      '<radialGradient id="gl" cx="0.72" cy="0.4" r="0.5"><stop offset="0" stop-color="' + hsl(h, s + 18, 40, 0.45) + '"/><stop offset="1" stop-color="' + hsl(h, s, 20, 0) + '"/></radialGradient></defs>' +
      '<rect width="' + W + '" height="' + H + '" fill="url(#bg)"/><rect width="' + W + '" height="' + H + '" fill="url(#gl)"/>' +
      pattern(g.pattern, W, H, h, s, r, true) +
      '<text x="' + (W - 60) + '" y="' + (H - 120) + '" text-anchor="end" font-family="' + FONT + '" font-size="250" font-weight="900" letter-spacing="-8" fill="none" stroke="' + hsl(h, 30, 80, 0.13) + '" stroke-width="3">' + xml(word) + '</text>' +
      '</svg>';
    return (CACHE[key] = uri(svg));
  }

  /* Kayıt (Save State) küçük görseli */
  function saveThumb(g, slot) {
    var key = 's:' + g.id + ':' + slot;
    if (CACHE[key]) return CACHE[key];
    var h = g.hue, s = g.sat, r = rng(hash(g.id + slot));
    var o = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 90" width="160" height="90">' +
      '<rect width="160" height="90" fill="' + hsl(h, s, 16) + '"/><rect y="0" width="160" height="40" fill="' + hsl(h, s + 10, 26) + '"/>';
    for (var x = 0; x < 160; x += 10) o += '<rect x="' + x + '" y="' + f(50 + r() * 16) + '" width="10" height="40" fill="' + hsl(h, s, 10 + r() * 8) + '"/>';
    o += '<rect x="' + f(30 + r() * 80) + '" y="46" width="8" height="10" fill="#F3F4F6"/>';
    o += '<rect x="0" y="78" width="160" height="12" fill="#0D0F12" fill-opacity="0.7"/><text x="6" y="87" font-family="' + FONT + '" font-size="8" font-weight="700" fill="#9CA3AF">SLOT ' + slot + '</text></svg>';
    return (CACHE[key] = uri(o));
  }

  /* Platform kartı görseli */
  function platformArt(p) {
    var key = 'p:' + p.id;
    if (CACHE[key]) return CACHE[key];
    var h = p.hue, s = 30, r = rng(hash(p.id));
    var W = 480, H = 240;
    var types = { atari: 'stripes', nes: 'blocks', snes: 'rings', gba: 'hex', genesis: 'rays', ps1: 'tri', psp: 'grid', arcade: 'scan' };
    var svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ' + W + ' ' + H + '" width="' + W + '" height="' + H + '">' +
      '<defs><linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="' + hsl(h, s, 22) + '"/><stop offset="1" stop-color="' + hsl(h, s, 8) + '"/></linearGradient></defs>' +
      '<rect width="' + W + '" height="' + H + '" fill="url(#bg)"/>' + pattern(types[p.id], W, H, h, s, r, false) +
      '<rect width="' + W + '" height="' + H + '" fill="#0D0F12" fill-opacity="0.25"/>' +
      '<text x="24" y="' + (H - 28) + '" font-family="' + FONT + '" font-size="54" font-weight="900" letter-spacing="-1" fill="#F3F4F6">' + xml(p.short) + '</text>' +
      '<text x="26" y="34" font-family="' + FONT + '" font-size="12" font-weight="700" letter-spacing="3" fill="' + hsl(h, 40, 72) + '">' + xml(p.maker.toUpperCase()) + '</text>' +
      '</svg>';
    return (CACHE[key] = uri(svg));
  }

  /* ------------------------------------------------------------------
     ROM adı temizleme (No-Intro / GoodTools etiketleri)
     ------------------------------------------------------------------ */
  function cleanRomName(raw) {
    var base = String(raw).replace(/\.[a-z0-9]{1,4}$/i, '');
    base = base.replace(/\s*\([^)]*\)/g, '').replace(/\s*\[[^\]]*\]/g, '');
    return base.replace(/_/g, ' ').replace(/\s{2,}/g, ' ').trim();
  }
  function romExt(raw) { var m = /\.([a-z0-9]{1,4})$/i.exec(raw); return m ? m[1].toLowerCase() : ''; }
  function detectPlatform(raw) {
    var ext = romExt(raw);
    if (ext === 'bin' || ext === 'txt' || ext === 'nfo') return null;
    for (var i = 0; i < PLATFORMS.length; i++) if (PLATFORMS[i].exts.indexOf(ext) >= 0) return PLATFORMS[i].id;
    return null;
  }

  /* Archive.org / JSON katalog tarama simülasyonu dosya listesi */
  var SCAN_FILES = [
    { raw: 'Comet Chaser (USA) (Rev 2) [!].nes', genre: 'Nişancı', year: 1989, sizeMB: 0.25, pattern: 'rays', hue: 200 },
    { raw: 'Harbor Hustle (Europe) (En,Fr,De).sfc', genre: 'Bulmaca', year: 1994, sizeMB: 1.5, pattern: 'stripes', hue: 188 },
    { raw: 'Signal Lost (Japan) (Proto) [T-En by Fan].gba', genre: 'Macera', year: 2003, sizeMB: 8, pattern: 'scan', hue: 150 },
    { raw: 'BIOS_scph1001.bin', skip: 'Sistem dosyası (oyun değil), atlandı' },
    { raw: 'Thunder Lane (USA, Europe).md', genre: 'Yarış', year: 1992, sizeMB: 1, pattern: 'grid', hue: 24 },
    { raw: 'Echo Vault (USA) (Disc 1).chd', genre: 'Gizem', year: 1998, sizeMB: 480, pattern: 'rings', hue: 210 },
    { raw: 'readme_collection.txt', skip: 'Metin belgesi, atlandı' },
    { raw: 'Orbit Tactics (USA) (PSN).iso', genre: 'Strateji', year: 2010, sizeMB: 640, pattern: 'hex', hue: 40 },
    { raw: 'rampart_rush (World 910522).zip', genre: 'Arcade', year: 1991, sizeMB: 6, pattern: 'blocks', hue: 12 },
    { raw: 'Deep Space Relay (1983) (Homebrew).a26', genre: 'Nişancı', year: 1983, sizeMB: 0.004, pattern: 'tri', hue: 196 }
  ];

  var SOURCES = [
    { id: 'src-default', name: 'ExonCore Açık Kaynak Vitrini', url: 'https://catalog.exoncore.dev/v1/homebrew.json', type: 'JSON Katalog', status: 'active', count: 32, sync: 'Bugün 09:12' }
  ];

  var SCENARIOS = {
    ok: { url: 'https://archive.org/details/exoncore-homebrew-collection', name: 'Archive.org Homebrew Koleksiyonu' },
    broken: { url: 'https://archive.org/details/exoncore-kaldirilmis-koleksiyon', name: 'Kaldırılmış Koleksiyon' },
    resume: { url: 'https://cdn.exoncore.dev/mirror/ps1/', name: 'İndirme Aynası' }
  };

  /* ------------------------------------------------------------------
     Kontrolcü Modları, Tuş Şemaları ve Varsayılanlar
     ------------------------------------------------------------------ */
  var MODES = {
    modern: {
      id: 'modern', name: 'Modern Gamepad Modu', svg: 'modern',
      buttons: [
        { id: 'up', short: 'UP', label: 'D-Pad Yukarı', fn: 'Yukarı / Tırman' },
        { id: 'down', short: 'DN', label: 'D-Pad Aşağı', fn: 'Aşağı / Eğil' },
        { id: 'left', short: 'LT', label: 'D-Pad Sol', fn: 'Sola Hareket' },
        { id: 'right', short: 'RT', label: 'D-Pad Sağ', fn: 'Sağa Hareket' },
        { id: 'a', short: 'A', label: 'A Tuşu', fn: 'Zıplama / Onay' },
        { id: 'b', short: 'B', label: 'B Tuşu', fn: 'Tekme / İkincil Aksiyon' },
        { id: 'x', short: 'X', label: 'X Tuşu', fn: 'Ateş Et / Yumruk' },
        { id: 'y', short: 'Y', label: 'Y Tuşu', fn: 'Özel Hareket / Envanter' },
        { id: 'l1', short: 'L1', label: 'Sol Omuz', fn: 'Silah Değiştir' },
        { id: 'r1', short: 'R1', label: 'Sağ Omuz', fn: 'Koş / Hızlan' },
        { id: 'l2', short: 'L2', label: 'Sol Tetik', fn: 'Hızlı Kayıt' },
        { id: 'r2', short: 'R2', label: 'Sağ Tetik', fn: 'Hızlı Yükleme' },
        { id: 'ls', short: 'LS', label: 'Sol Analog Basma', fn: 'Nişan Al' },
        { id: 'rs', short: 'RS', label: 'Sağ Analog Basma', fn: 'Kamerayı Sıfırla' },
        { id: 'select', short: 'SEL', label: 'Select', fn: 'Seç / Harita' },
        { id: 'start', short: 'STA', label: 'Start', fn: 'Başlat / Duraklat' },
        { id: 'home', short: 'H', label: 'Ana Tuş', fn: 'Hızlı Menü' }
      ],
      roles: { jump: 'a', fire: 'x', menu: 'home' }
    },
    arcade: {
      id: 'arcade', name: 'Klasik Atari / Arcade Modu', svg: 'arcade',
      buttons: [
        { id: 'up', short: 'UP', label: 'Joystick Yukarı', fn: 'Yukarı' },
        { id: 'down', short: 'DN', label: 'Joystick Aşağı', fn: 'Aşağı / Çömel' },
        { id: 'left', short: 'LT', label: 'Joystick Sol', fn: 'Sola Hareket' },
        { id: 'right', short: 'RT', label: 'Joystick Sağ', fn: 'Sağa Hareket' },
        { id: 'b1', short: '1', label: 'Tuş 1', fn: 'Ateş Et / Yumruk' },
        { id: 'b2', short: '2', label: 'Tuş 2', fn: 'Tekme / İkincil Aksiyon' },
        { id: 'b3', short: '3', label: 'Tuş 3', fn: 'Zıplama' },
        { id: 'b4', short: '4', label: 'Tuş 4', fn: 'Güçlü Yumruk' },
        { id: 'b5', short: '5', label: 'Tuş 5', fn: 'Güçlü Tekme' },
        { id: 'b6', short: '6', label: 'Tuş 6', fn: 'Özel Hareket / Bomba' },
        { id: 'coin', short: 'COIN', label: 'Jeton', fn: 'Jeton At (Arcade)' },
        { id: 'start', short: '1P', label: '1P Start', fn: 'Başlat' }
      ],
      roles: { jump: 'b3', fire: 'b1', menu: null }
    },
    remote: {
      id: 'remote', name: 'TV Kumandası (D-Pad) Modu', svg: 'remote',
      buttons: [
        { id: 'up', short: 'UP', label: 'Yön Yukarı', fn: 'Yukarı Gezin' },
        { id: 'down', short: 'DN', label: 'Yön Aşağı', fn: 'Aşağı Gezin' },
        { id: 'left', short: 'LT', label: 'Yön Sol', fn: 'Sola Gezin / Hareket' },
        { id: 'right', short: 'RT', label: 'Yön Sağ', fn: 'Sağa Gezin / Hareket' },
        { id: 'ok', short: 'OK', label: 'Orta Tuş (OK)', fn: 'Seç / Zıplama' },
        { id: 'back', short: 'GERİ', label: 'Geri', fn: 'Geri / Ateş Et' },
        { id: 'home', short: 'ANA', label: 'Ana Ekran', fn: 'Ana Ekrana Dön' },
        { id: 'menu', short: 'MENÜ', label: 'Menü', fn: 'Hızlı Menü' },
        { id: 'play', short: 'OYN', label: 'Oynat / Duraklat', fn: 'Başlat / Duraklat' },
        { id: 'volup', short: 'SES+', label: 'Ses Artır', fn: 'Ses Seviyesini Artır' },
        { id: 'voldown', short: 'SES-', label: 'Ses Azalt', fn: 'Ses Seviyesini Azalt' },
        { id: 'power', short: 'GÜÇ', label: 'Güç', fn: 'Uyku Modu' }
      ],
      roles: { jump: 'ok', fire: 'back', menu: 'menu' }
    }
  };

  var KEY_DEFAULTS = {
    modern: { up: 'ArrowUp', down: 'ArrowDown', left: 'ArrowLeft', right: 'ArrowRight', a: 'KeyZ', b: 'KeyX', x: 'KeyA', y: 'KeyS', l1: 'KeyW', r1: 'KeyR', l2: 'Digit1', r2: 'Digit2', ls: 'KeyF', rs: 'KeyG', select: 'KeyV', start: 'KeyC', home: 'KeyH' },
    arcade: { up: 'ArrowUp', down: 'ArrowDown', left: 'ArrowLeft', right: 'ArrowRight', b1: 'KeyA', b2: 'KeyS', b3: 'KeyZ', b4: 'KeyX', b5: 'KeyD', b6: 'KeyC', coin: 'Digit5', start: 'Digit1' },
    remote: { up: 'ArrowUp', down: 'ArrowDown', left: 'ArrowLeft', right: 'ArrowRight', ok: 'Enter', back: 'Backspace', home: 'KeyH', menu: 'KeyM', play: 'Space', volup: 'Equal', voldown: 'Minus', power: 'KeyP' }
  };
  var PAD_DEFAULTS = {
    modern: { up: 'GP:B12', down: 'GP:B13', left: 'GP:B14', right: 'GP:B15', a: 'GP:B0', b: 'GP:B1', x: 'GP:B2', y: 'GP:B3', l1: 'GP:B4', r1: 'GP:B5', l2: 'GP:B6', r2: 'GP:B7', ls: 'GP:B10', rs: 'GP:B11', select: 'GP:B8', start: 'GP:B9', home: 'GP:B16' },
    arcade: { up: 'GP:B12', down: 'GP:B13', left: 'GP:B14', right: 'GP:B15', b1: 'GP:B2', b2: 'GP:B0', b3: 'GP:B3', b4: 'GP:B1', b5: 'GP:B5', b6: 'GP:B7', coin: 'GP:B8', start: 'GP:B9' },
    remote: KEY_DEFAULTS.remote
  };

  var PAD_NAMES = ['A', 'B', 'X', 'Y', 'LB', 'RB', 'LT', 'RT', 'Back', 'Start', 'LS', 'RS', 'D-Yukarı', 'D-Aşağı', 'D-Sol', 'D-Sağ', 'Home'];

  function slotBindings(kind) {
    var src = kind === 'keyboard' ? KEY_DEFAULTS : PAD_DEFAULTS;
    return { modern: Object.assign({}, src.modern), arcade: Object.assign({}, src.arcade), remote: Object.assign({}, KEY_DEFAULTS.remote) };
  }

  var SLOTS = [
    { id: 'p1', name: 'Oyuncu 1', kind: 'gamepad', status: 'connected', device: 'Klavye (Birincil Giriş)', mode: 'modern', bindings: slotBindings('keyboard') },
    { id: 'p2', name: 'Oyuncu 2', kind: 'gamepad', status: 'connected', device: 'Kablosuz Gamepad (Simüle)', mode: 'arcade', bindings: slotBindings('pad') },
    { id: 'p3', name: 'Oyuncu 3', kind: 'gamepad', status: 'waiting', device: 'Bağlı cihaz yok', mode: 'modern', bindings: slotBindings('pad') },
    { id: 'p4', name: 'Oyuncu 4', kind: 'gamepad', status: 'waiting', device: 'Bağlı cihaz yok', mode: 'modern', bindings: slotBindings('pad') },
    { id: 'p5', name: 'Oyuncu 5', kind: 'gamepad', status: 'waiting', device: 'Bağlı cihaz yok', mode: 'arcade', bindings: slotBindings('pad') },
    { id: 'r1', name: 'Kumanda 1', kind: 'remote', status: 'connected', device: 'TV Box Kumandası (Simüle)', mode: 'remote', bindings: slotBindings('keyboard') },
    { id: 'r2', name: 'Kumanda 2', kind: 'remote', status: 'waiting', device: 'Bağlı cihaz yok', mode: 'remote', bindings: slotBindings('keyboard') }
  ];

  function formatCode(code) {
    if (!code) return 'Atanmadı';
    var m = /^GP:B(\d+)$/.exec(code);
    if (m) return 'Gamepad Btn ' + m[1] + (PAD_NAMES[+m[1]] ? ' / ' + PAD_NAMES[+m[1]] : '');
    m = /^GP:A(\d+)([+-])$/.exec(code);
    if (m) return 'Gamepad Eksen ' + m[1] + ' ' + (m[2] === '+' ? '+' : '−');
    return code;
  }
  function shortKey(code) {
    if (!code) return '—';
    if (/^Key[A-Z]$/.test(code)) return code.slice(3);
    if (/^Digit\d$/.test(code)) return code.slice(5);
    var map = { ArrowUp: 'Yukarı', ArrowDown: 'Aşağı', ArrowLeft: 'Sol', ArrowRight: 'Sağ', Space: 'Boşluk', Enter: 'Enter', Backspace: 'Geri Sil', Equal: '=', Minus: '-' };
    if (map[code]) return map[code];
    var m = /^GP:B(\d+)$/.exec(code);
    if (m) return 'Pad ' + (PAD_NAMES[+m[1]] || m[1]);
    return code;
  }

  /* ------------------------------------------------------------------
     İnline SVG İkon Yedekleri (Lucide yüklenemezse)
     ------------------------------------------------------------------ */
  var ICONS = {
    'house': '<path d="M15 21v-8a1 1 0 0 0-1-1h-4a1 1 0 0 0-1 1v8"/><path d="M3 10a2 2 0 0 1 .709-1.528l7-5.999a2 2 0 0 1 2.582 0l7 5.999A2 2 0 0 1 21 10v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>',
    'shopping-bag': '<path d="M6 2 3 6v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V6l-3-4Z"/><path d="M3 6h18"/><path d="M16 10a4 4 0 0 1-8 0"/>',
    'library': '<path d="m16 6 4 14"/><path d="M12 6v14"/><path d="M8 8v12"/><path d="M4 4v16"/>',
    'cpu': '<rect width="16" height="16" x="4" y="4" rx="2"/><rect width="6" height="6" x="9" y="9" rx="1"/><path d="M15 2v2M15 20v2M2 15h2M2 9h2M20 15h2M20 9h2M9 2v2M9 20v2"/>',
    'gamepad-2': '<line x1="6" x2="10" y1="11" y2="11"/><line x1="8" x2="8" y1="9" y2="13"/><line x1="15" x2="15.01" y1="12" y2="12"/><line x1="18" x2="18.01" y1="10" y2="10"/><path d="M17.32 5H6.68a4 4 0 0 0-3.978 3.59L2 16a3 3 0 0 0 3 3c1 0 1.5-.5 2-1l1.414-1.414A2 2 0 0 1 9.828 16h4.344a2 2 0 0 1 1.414.586L17 18c.5.5 1 1 2 1a3 3 0 0 0 3-3l-.702-7.41A4 4 0 0 0 17.32 5z"/>',
    'settings': '<circle cx="12" cy="12" r="3"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9l2.1 2.1M17 17l2.1 2.1M4.9 19.1 7 17M17 7l2.1-2.1"/>',
    'download': '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" x2="12" y1="15" y2="3"/>',
    'wifi': '<path d="M12 20h.01"/><path d="M2 8.82a15 15 0 0 1 20 0"/><path d="M5 12.859a10 10 0 0 1 14 0"/><path d="M8.5 16.429a5 5 0 0 1 7 0"/>',
    'wifi-off': '<path d="M12 20h.01"/><path d="M8.5 16.429a5 5 0 0 1 7 0"/><path d="M5 12.859a10 10 0 0 1 5.17-2.69"/><path d="M19 12.859a10 10 0 0 0-2.007-1.523"/><path d="M2 8.82a15 15 0 0 1 4.177-2.643"/><path d="M22 8.82a15 15 0 0 0-11.288-3.764"/><path d="m2 2 20 20"/>',
    'play': '<polygon points="6 3 20 12 6 21 6 3"/>',
    'pause': '<rect x="14" y="4" width="4" height="16" rx="1"/><rect x="6" y="4" width="4" height="16" rx="1"/>',
    'x': '<path d="M18 6 6 18"/><path d="m6 6 12 12"/>',
    'check': '<path d="M20 6 9 17l-5-5"/>',
    'search': '<circle cx="11" cy="11" r="8"/><path d="m21 21-4.3-4.3"/>',
    'star': '<polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"/>',
    'heart': '<path d="M19 14c1.49-1.46 3-3.21 3-5.5A5.5 5.5 0 0 0 16.5 3c-1.76 0-3 .5-4.5 2-1.5-1.5-2.74-2-4.5-2A5.5 5.5 0 0 0 2 8.5c0 2.3 1.5 4.05 3 5.5l7 7Z"/>',
    'trash-2': '<path d="M3 6h18"/><path d="M19 6v14c0 1-1 2-2 2H7c-1 0-2-1-2-2V6"/><path d="M8 6V4c0-1 1-2 2-2h4c1 0 2 1 2 2v2"/>',
    'clock': '<circle cx="12" cy="12" r="10"/><polyline points="12 6 12 12 16 14"/>',
    'hard-drive': '<line x1="22" x2="2" y1="12" y2="12"/><path d="M5.45 5.11 2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.45-6.89A2 2 0 0 0 16.76 4H7.24a2 2 0 0 0-1.79 1.11z"/>',
    'save': '<path d="M19 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11l5 5v11a2 2 0 0 1-2 2z"/><polyline points="17 21 17 13 7 13 7 21"/><polyline points="7 3 7 8 15 8"/>',
    'triangle-alert': '<path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3"/><path d="M12 9v4"/><path d="M12 17h.01"/>',
    'circle-check': '<circle cx="12" cy="12" r="10"/><path d="m9 12 2 2 4-4"/>',
    'circle-x': '<circle cx="12" cy="12" r="10"/><path d="m15 9-6 6"/><path d="m9 9 6 6"/>',
    'info': '<circle cx="12" cy="12" r="10"/><path d="M12 16v-4"/><path d="M12 8h.01"/>',
    'link': '<path d="M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71"/><path d="M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71"/>',
    'refresh-cw': '<path d="M3 12a9 9 0 0 1 9-9 9.75 9.75 0 0 1 6.74 2.74L21 8"/><path d="M21 3v5h-5"/><path d="M21 12a9 9 0 0 1-9 9 9.75 9.75 0 0 1-6.74-2.74L3 16"/><path d="M8 16H3v5"/>',
    'chevron-down': '<path d="m6 9 6 6 6-6"/>',
    'chevron-right': '<path d="m9 18 6-6-6-6"/>',
    'chevron-up': '<path d="m18 15-6-6-6 6"/>',
    'tv': '<rect width="20" height="15" x="2" y="7" rx="2" ry="2"/><polyline points="17 2 12 7 7 2"/>',
    'smartphone': '<rect width="14" height="20" x="5" y="2" rx="2" ry="2"/><path d="M12 18h.01"/>',
    'monitor': '<rect width="20" height="14" x="2" y="3" rx="2"/><line x1="8" x2="16" y1="21" y2="21"/><line x1="12" x2="12" y1="17" y2="21"/>',
    'plus': '<path d="M5 12h14"/><path d="M12 5v14"/>',
    'joystick': '<path d="M21 17a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v2a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2Z"/><path d="M6 15v-2"/><path d="M12 15V9"/><circle cx="12" cy="6" r="3"/>',
    'folder': '<path d="M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2Z"/>',
    'keyboard': '<rect width="20" height="16" x="2" y="4" rx="2"/><path d="M6 8h.01M10 8h.01M14 8h.01M18 8h.01M8 12h.01M12 12h.01M16 12h.01M7 16h10"/>',
    'power': '<path d="M12 2v10"/><path d="M18.4 6.6a9 9 0 1 1-12.77.04"/>',
    'rotate-ccw': '<path d="M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8"/><path d="M3 3v5h5"/>',
    'log-out': '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/><polyline points="16 17 21 12 16 7"/><line x1="21" x2="9" y1="12" y2="12"/>',
    'layers': '<path d="m12.83 2.18a2 2 0 0 0-1.66 0L2.6 6.08a1 1 0 0 0 0 1.83l8.58 3.91a2 2 0 0 0 1.66 0l8.58-3.9a1 1 0 0 0 0-1.83Z"/><path d="m22 17.65-9.17 4.16a2 2 0 0 1-1.66 0L2 17.65"/><path d="m22 12.65-9.17 4.16a2 2 0 0 1-1.66 0L2 12.65"/>',
    'globe': '<circle cx="12" cy="12" r="10"/><path d="M12 2a14.5 14.5 0 0 0 0 20 14.5 14.5 0 0 0 0-20"/><path d="M2 12h20"/>',
    'image': '<rect width="18" height="18" x="3" y="3" rx="2" ry="2"/><circle cx="9" cy="9" r="2"/><path d="m21 15-3.086-3.086a2 2 0 0 0-2.828 0L6 21"/>',
    'list-ordered': '<path d="M10 12h11M10 18h11M10 6h11M4 10h2M4 6h1v4M6 18H4c0-1 2-2 2-3s-1-1.5-2-1"/>',
    'arrow-up-to-line': '<path d="M5 3h14"/><path d="m18 13-6-6-6 6"/><path d="M12 7v14"/>',
    'loader-circle': '<path d="M21 12a9 9 0 1 1-6.219-8.56"/>',
    'database': '<ellipse cx="12" cy="5" rx="9" ry="3"/><path d="M3 5V19A9 3 0 0 0 21 19V5"/><path d="M3 12A9 3 0 0 0 21 12"/>',
    'sliders-horizontal': '<line x1="21" x2="14" y1="4" y2="4"/><line x1="10" x2="3" y1="4" y2="4"/><line x1="21" x2="12" y1="12" y2="12"/><line x1="8" x2="3" y1="12" y2="12"/><line x1="21" x2="16" y1="20" y2="20"/><line x1="12" x2="3" y1="20" y2="20"/><line x1="14" x2="14" y1="2" y2="6"/><line x1="8" x2="8" y1="10" y2="14"/><line x1="16" x2="16" y1="18" y2="22"/>',
    'zap': '<path d="M4 14a1 1 0 0 1-.78-1.63l9.9-10.2a.5.5 0 0 1 .86.46l-1.92 6.02A1 1 0 0 0 13 10h7a1 1 0 0 1 .78 1.63l-9.9 10.2a.5.5 0 0 1-.86-.46l1.92-6.02A1 1 0 0 0 11 14z"/>',
    'camera': '<path d="M14.5 4h-5L7 7H4a2 2 0 0 0-2 2v9a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2V9a2 2 0 0 0-2-2h-3l-2.5-3z"/><circle cx="12" cy="13" r="3"/>',
    'monitor-play': '<path d="M10 7.75a.75.75 0 0 1 1.142-.638l3.664 2.249a.75.75 0 0 1 0 1.278l-3.664 2.25a.75.75 0 0 1-1.142-.64z"/><path d="M12 17v4"/><path d="M8 21h8"/><rect x="2" y="3" width="20" height="14" rx="2"/>',
    'radio-tower': '<path d="M4.9 16.1C1 12.2 1 5.8 4.9 1.9"/><path d="M7.8 4.7a6.14 6.14 0 0 0-.8 7.5"/><circle cx="12" cy="9" r="2"/><path d="M16.2 4.8c2 2 2.26 5.11.8 7.47"/><path d="M19.1 1.9a9.96 9.96 0 0 1 0 14.1"/><path d="M9.5 18h5"/><path d="m8 22 4-11 4 11"/>',
    'user': '<path d="M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2"/><circle cx="12" cy="7" r="4"/>',
    '_default': '<circle cx="12" cy="12" r="9"/>'
  };

  /* ------------------------------------------------------------------
     Dışa aktarım (global ad alanı)
     ------------------------------------------------------------------ */
  EC.data = {
    PLATFORMS: PLATFORMS,
    CORES: CORES,
    GAMES: GAMES,
    MODES: MODES,
    KEY_DEFAULTS: KEY_DEFAULTS,
    PAD_DEFAULTS: PAD_DEFAULTS,
    PAD_NAMES: PAD_NAMES,
    SLOTS: SLOTS,
    SOURCES: SOURCES,
    SCAN_FILES: SCAN_FILES,
    SCENARIOS: SCENARIOS,
    ICONS: ICONS,
    platformById: platformById,
    cover: cover,
    hero: hero,
    saveThumb: saveThumb,
    platformArt: platformArt,
    cleanRomName: cleanRomName,
    detectPlatform: detectPlatform,
    romExt: romExt,
    formatCode: formatCode,
    shortKey: shortKey,
    hash: hash,
    slotBindings: slotBindings
  };
})();
