import 'package:path/path.dart' as p;

/// Kisa Arcade/MAME/FBNeo/Konsol romset adlarini (`sf2ce`, `dino`, `captcomm` vb.)
/// resmi tam oyun adina, cikis yilina, ture, gelistiriciye ve aciklamaya cozumler.
class ResolvedGameMeta {
  const ResolvedGameMeta({
    required this.fullTitle,
    required this.year,
    required this.genre,
    required this.developer,
    required this.descriptionTr,
    this.thumbnailHint,
  });

  final String fullTitle;
  final int year;
  final String genre;
  final String developer;
  final String descriptionTr;
  final String? thumbnailHint;
}

abstract final class GameTitleResolver {
  static const Map<String, ResolvedGameMeta> _romsetDb =
      <String, ResolvedGameMeta>{
    // Street Fighter serisi
    'sf2': ResolvedGameMeta(
      fullTitle: 'Street Fighter II: The World Warrior',
      year: 1991,
      genre: 'Dövüş',
      developer: 'Capcom',
      descriptionTr:
          'Dünyanın dört bir yanından sekiz dövüşçünün katıldığı efsanevi bire bir arcade dövüş klasiği.',
    ),
    'sf2ce': ResolvedGameMeta(
      fullTitle: "Street Fighter II': Champion Edition",
      year: 1992,
      genre: 'Dövüş',
      developer: 'Capcom',
      descriptionTr:
          'Dört boss karakterinin de oynanabilir olduğu ve aynı karakterle eşleşmeye izin veren efsanevi Street Fighter II sürümü.',
    ),
    'sf2hf': ResolvedGameMeta(
      fullTitle: "Street Fighter II': Hyper Fighting",
      year: 1992,
      genre: 'Dövüş',
      developer: 'Capcom',
      descriptionTr:
          'Daha yüksek oyun hızı ve yeni özel hareketlerle geliştirilmiş Street Fighter II Turbo sürümü.',
    ),
    'ssf2': ResolvedGameMeta(
      fullTitle: 'Super Street Fighter II: The New Challengers',
      year: 1993,
      genre: 'Dövüş',
      developer: 'Capcom',
      descriptionTr:
          'Cammy, Dee Jay, Fei Long ve T. Hawk karakterlerinin eklendiği CPS2 dönemi dövüş klasiği.',
    ),
    'ssf2t': ResolvedGameMeta(
      fullTitle: 'Super Street Fighter II Turbo',
      year: 1994,
      genre: 'Dövüş',
      developer: 'Capcom',
      descriptionTr:
          'Super Combo barı ve gizli karakter Akuma ile arcade dövüş standartlarını belirleyen başyapıt.',
    ),
    'sfa': ResolvedGameMeta(
      fullTitle: 'Street Fighter Alpha: Warriors\' Dreams',
      year: 1995,
      genre: 'Dövüş',
      developer: 'Capcom',
      descriptionTr:
          'Anime estetiği ve çok katmanlı Super Combo sistemiyle Street Fighter evreninin başlangıcını anlatır.',
    ),
    'sfa2': ResolvedGameMeta(
      fullTitle: 'Street Fighter Alpha 2',
      year: 1996,
      genre: 'Dövüş',
      developer: 'Capcom',
      descriptionTr:
          'Custom Combo mekaniği ve yenilenmiş sahneleriyle sevilen 2D arcade dövüş oyunu.',
    ),
    'sfa3': ResolvedGameMeta(
      fullTitle: 'Street Fighter Alpha 3',
      year: 1998,
      genre: 'Dövüş',
      developer: 'Capcom',
      descriptionTr:
          'Üç farklı ISM dövüş stili ve geniş karakter kadrosuyla en kapsamlı Alpha sürümü.',
    ),
    'mvsc': ResolvedGameMeta(
      fullTitle: 'Marvel vs. Capcom: Clash of Super Heroes',
      year: 1998,
      genre: 'Dövüş',
      developer: 'Capcom',
      descriptionTr:
          'Marvel süper kahramanları ile Capcom efsanelerini ikiye iki hızlı takım savaşında buluşturan klasik.',
    ),
    'xmvsf': ResolvedGameMeta(
      fullTitle: 'X-Men vs. Street Fighter',
      year: 1996,
      genre: 'Dövüş',
      developer: 'Capcom',
      descriptionTr:
          'Tag-team mekaniğini ve dev süper saldırıları arcade salonlarına taşıyan hızlı dövüş oyunu.',
    ),

    // Capcom Beat 'em up klasikleri
    'dino': ResolvedGameMeta(
      fullTitle: 'Cadillacs and Dinosaurs',
      year: 1993,
      genre: "Beat 'em up",
      developer: 'Capcom',
      descriptionTr:
          'Jack, Hannah, Mustapha ve Mess ile dinozorların geri döndüğü 26. yüzyılda aksiyon dolu iş birliği macerası.',
    ),
    'captcomm': ResolvedGameMeta(
      fullTitle: 'Captain Commando',
      year: 1991,
      genre: "Beat 'em up",
      developer: 'Capcom',
      descriptionTr:
          '2026 yılının Metro City şehrinde Captain Commando ve ekibiyle süper suçlulara karşı mücadele.',
    ),
    'punisher': ResolvedGameMeta(
      fullTitle: 'The Punisher',
      year: 1993,
      genre: "Beat 'em up",
      developer: 'Capcom',
      descriptionTr:
          'Frank Castle ve Nick Fury olarak Kingpin suç imparatorluğuna karşı aksiyon dolu sokak mücadelesi.',
    ),
    'ffight': ResolvedGameMeta(
      fullTitle: 'Final Fight',
      year: 1989,
      genre: "Beat 'em up",
      developer: 'Capcom',
      descriptionTr:
          'Haggar, Cody ve Guy ile Metro City sokaklarını Mad Gear çetesinden temizleyen türünün öncüsü.',
    ),
    'wof': ResolvedGameMeta(
      fullTitle: 'Warriors of Fate',
      year: 1992,
      genre: "Beat 'em up",
      developer: 'Capcom',
      descriptionTr:
          'Üç Krallık destanından uyarlanan, at üstünde savaş ve güçlü kılıç komboları sunan arcade klasiği.',
    ),
    'knights': ResolvedGameMeta(
      fullTitle: 'Knights of the Round',
      year: 1991,
      genre: "Beat 'em up",
      developer: 'Capcom',
      descriptionTr:
          'Kral Arthur, Lancelot ve Perceval ile seviye atlayarak zırh güçlendirdiğiniz orta çağ aksiyonu.',
    ),
    'avsp': ResolvedGameMeta(
      fullTitle: 'Alien vs. Predator',
      year: 1994,
      genre: "Beat 'em up",
      developer: 'Capcom',
      descriptionTr:
          'İki Predator ve iki sömürge askeriyle Xenomorph istilasına karşı nefes kesen CPS2 aksiyonu.',
    ),

    // SNK / Neo Geo klasikleri
    'mslug': ResolvedGameMeta(
      fullTitle: 'Metal Slug - Super Vehicle-001',
      year: 1996,
      genre: "Run 'n' Gun",
      developer: 'Nazca / SNK',
      descriptionTr:
          'El çizimi piksel animasyonları, mizahı ve yoğun aksiyonuyla efsanevi 2D nişancı başyapıtı.',
    ),
    'mslug2': ResolvedGameMeta(
      fullTitle: 'Metal Slug 2 - Super Vehicle-001/II',
      year: 1998,
      genre: "Run 'n' Gun",
      developer: 'SNK',
      descriptionTr:
          'Yeni karakterler, yeni araçlar ve çöl tapınaklarıyla aksiyonu büyüten devam oyunu.',
    ),
    'mslugx': ResolvedGameMeta(
      fullTitle: 'Metal Slug X - Super Vehicle-001',
      year: 1999,
      genre: "Run 'n' Gun",
      developer: 'SNK',
      descriptionTr:
          'Metal Slug 2 nin hızlandırılmış, yeniden dengelenmiş ve yeni silahlarla zenginleştirilmiş sürümü.',
    ),
    'mslug3': ResolvedGameMeta(
      fullTitle: 'Metal Slug 3',
      year: 2000,
      genre: "Run 'n' Gun",
      developer: 'SNK',
      descriptionTr:
          'Dallanmış bölüm rotaları ve yaratıcı bölüm sonu canavarlarıyla serinin zirve oyunu.',
    ),
    'kof97': ResolvedGameMeta(
      fullTitle: "The King of Fighters '97",
      year: 1997,
      genre: 'Dövüş',
      developer: 'SNK',
      descriptionTr:
          'Orochi destanının doruk noktasına ulaştığı, üçlü takım sistemli Neo Geo dövüş klasiği.',
    ),
    'kof98': ResolvedGameMeta(
      fullTitle: "The King of Fighters '98 - The Slugfest",
      year: 1998,
      genre: 'Dövüş',
      developer: 'SNK',
      descriptionTr:
          'Dengeli mekanikleri ve rüya kadrosuyla tüm zamanların en sevilen KOF turnuva sürümü.',
    ),
    'kof2002': ResolvedGameMeta(
      fullTitle: 'The King of Fighters 2002',
      year: 2002,
      genre: 'Dövüş',
      developer: 'Eolith / SNK',
      descriptionTr:
          'Hızlı MAX Mode iptalleri ve klasik 3v3 dövüş yapısına dönüş sunan rekabetçi klasik.',
    ),
    'samsho2': ResolvedGameMeta(
      fullTitle: 'Samurai Shodown II',
      year: 1994,
      genre: 'Dövüş',
      developer: 'SNK',
      descriptionTr:
          'Silahlı düelloları, keskin zamanlaması ve atmosferik Japonya sahneleriyle efsanevi dövüş oyunu.',
    ),
    'garou': ResolvedGameMeta(
      fullTitle: 'Garou: Mark of the Wolves',
      year: 1999,
      genre: 'Dövüş',
      developer: 'SNK',
      descriptionTr:
          'Just Defend mekaniği ve üst düzey piksel animasyonlarıyla Fatal Fury serisinin şaheseri.',
    ),
    'fatfury1': ResolvedGameMeta(
      fullTitle: 'Fatal Fury: King of Fighters',
      year: 1991,
      genre: 'Dövüş',
      developer: 'SNK',
      descriptionTr:
          'Terry Bogard, Andy ve Joe ile Geese Howard turnuvasına katıldığınız çift hatlı dövüş klasiği.',
    ),
    'lastblad': ResolvedGameMeta(
      fullTitle: 'The Last Blade',
      year: 1997,
      genre: 'Dövüş',
      developer: 'SNK',
      descriptionTr:
          'Bakumatsu dönemi atmosferinde Hız ve Güç stilleri sunan zarif silahlı dövüş oyunu.',
    ),
    'windjammers': ResolvedGameMeta(
      fullTitle: 'Windjammers - Flying Power Disc',
      year: 1994,
      genre: 'Spor / Arcade',
      developer: 'Data East',
      descriptionTr:
          'Süper atışlar ve yıldırım hızındaki reflekslerle oynanan bağımlılık yapıcı disk sporu klasiği.',
    ),
    'wjammers': ResolvedGameMeta(
      fullTitle: 'Windjammers - Flying Power Disc',
      year: 1994,
      genre: 'Spor / Arcade',
      developer: 'Data East',
      descriptionTr:
          'Süper atışlar ve yıldırım hızındaki reflekslerle oynanan bağımlılık yapıcı disk sporu klasiği.',
    ),
    'shocktro': ResolvedGameMeta(
      fullTitle: 'Shock Troopers',
      year: 1997,
      genre: 'Aksiyon / Nişancı',
      developer: 'Saurus / SNK',
      descriptionTr:
          'Üstten görünümlü, üç kişilik takım değiştirmeli yoğun aksiyon ve kaçınma mekanikli klasik.',
    ),
    'blazstar': ResolvedGameMeta(
      fullTitle: 'Blazing Star',
      year: 1998,
      genre: "Shoot 'em up",
      developer: 'Yumekobo / SNK',
      descriptionTr:
          'Yüksek skor çarpanları ve akıcı 2D uzay savaşlarıyla Neo Geo döneminin en iyi nişancılarından.',
    ),
    'pulstar': ResolvedGameMeta(
      fullTitle: 'Pulstar',
      year: 1995,
      genre: "Shoot 'em up",
      developer: 'Aicom / SNK',
      descriptionTr:
          'Taktiksel silah konumlandırması ve detaylı görselleriyle zorlayıcı yatay uzay nişancısı.',
    ),

    // Mortal Kombat & Konami & Sega & Altin Cag Arcade
    'mk': ResolvedGameMeta(
      fullTitle: 'Mortal Kombat',
      year: 1992,
      genre: 'Dövüş',
      developer: 'Midway',
      descriptionTr:
          'Dijitalleştirilmiş aktör grafikleri ve özel bitiriş hareketleriyle tarih yazan dövüş efsanesi.',
    ),
    'mk2': ResolvedGameMeta(
      fullTitle: 'Mortal Kombat II',
      year: 1993,
      genre: 'Dövüş',
      developer: 'Midway',
      descriptionTr:
          'Genişletilmiş dövüşçü kadrosu ve karanlık Outworld atmosferiyle serinin en sevilen klasiği.',
    ),
    'umk3': ResolvedGameMeta(
      fullTitle: 'Ultimate Mortal Kombat 3',
      year: 1995,
      genre: 'Dövüş',
      developer: 'Midway',
      descriptionTr:
          'Koşma tuşu, zincir kombolar ve geniş ninja kadrosuyla yüksek tempolu arcade dövüş deneyimi.',
    ),
    'tmnt': ResolvedGameMeta(
      fullTitle: 'Teenage Mutant Ninja Turtles',
      year: 1989,
      genre: "Beat 'em up",
      developer: 'Konami',
      descriptionTr:
          'Leonardo, Michelangelo, Donatello ve Raphael ile Shredder ve Foot Clan ordusuna karşı dört oyunculu macera.',
    ),
    'simpsons': ResolvedGameMeta(
      fullTitle: 'The Simpsons',
      year: 1991,
      genre: "Beat 'em up",
      developer: 'Konami',
      descriptionTr:
          'Springfield sokaklarında Homer, Marge, Bart ve Lisa ile Maggie yi kurtarma macerası.',
    ),
    'ssriders': ResolvedGameMeta(
      fullTitle: 'Sunset Riders',
      year: 1991,
      genre: "Run 'n' Gun",
      developer: 'Konami',
      descriptionTr:
          'Vahşi Batı temalı, dört ödül avcısıyla kanun kaçaklarının peşine düştüğünüz renkli arcade klasiği.',
    ),
    'contra': ResolvedGameMeta(
      fullTitle: 'Contra',
      year: 1987,
      genre: "Run 'n' Gun",
      developer: 'Konami',
      descriptionTr:
          'İki komandonun uzaylı istilasına karşı omuz omuza savaştığı efsanevi aksiyon platform oyunu.',
    ),
    'snowbros': ResolvedGameMeta(
      fullTitle: 'Snow Bros. - Nick & Tom',
      year: 1990,
      genre: 'Platform / Arcade',
      developer: 'Toaplan',
      descriptionTr:
          'Düşmanları kar topuna çevirip yuvarlayarak tek seferde temizlediğiniz zamansız tek ekran platform oyunu.',
    ),
    'bublbobl': ResolvedGameMeta(
      fullTitle: 'Bubble Bobble',
      year: 1986,
      genre: 'Platform / Arcade',
      developer: 'Taito',
      descriptionTr:
          'Bub ve Bob ejderhalarıyla düşmanları baloncuklara hapsedip patlattığınız 100 bölümlük klasik.',
    ),
    'pang': ResolvedGameMeta(
      fullTitle: 'Pang',
      year: 1989,
      genre: 'Arcade / Bulmaca',
      developer: 'Mitchell / Capcom',
      descriptionTr:
          'Dünya şehirlerinde zıplayan dev balonları zıpkınla bölerek yok ettiğiniz neşeli arcade klasiği.',
    ),
    'pbobble': ResolvedGameMeta(
      fullTitle: 'Puzzle Bobble',
      year: 1994,
      genre: 'Bulmaca',
      developer: 'Taito',
      descriptionTr:
          'Aynı renk baloncukları eşleştirerek ekranı temizlediğiniz tüm zamanların en popüler bulmaca oyunu.',
    ),
    'ghouls': ResolvedGameMeta(
      fullTitle: "Ghouls'n Ghosts",
      year: 1988,
      genre: 'Aksiyon / Platform',
      developer: 'Capcom',
      descriptionTr:
          'Şövalye Arthur ile altın zırhı kuşanıp karanlık diyarlarda hayatta kalmaya çalıştığınız zorlu klasik.',
    ),
    'strider': ResolvedGameMeta(
      fullTitle: 'Strider',
      year: 1989,
      genre: 'Aksiyon / Platform',
      developer: 'Capcom',
      descriptionTr:
          'Akrobatik tırmanışlar ve plazma kılıcı Cypher ile sinematik aksiyon sunan Capcom klasiği.',
    ),
    'outrun': ResolvedGameMeta(
      fullTitle: 'Out Run',
      year: 1986,
      genre: 'Yarış',
      developer: 'Sega',
      descriptionTr:
          'Sahil yollarında dallanan rotalar ve ikonik müzikler eşliğinde zamana karşı sürüş klasiği.',
    ),
    'shinobi': ResolvedGameMeta(
      fullTitle: 'Shinobi',
      year: 1987,
      genre: 'Aksiyon / Platform',
      developer: 'Sega',
      descriptionTr:
          'Ninja Joe Musashi ile rehineleri kurtarıp Zeed örgütünü çökerttiğiniz keskin nişancı aksiyonu.',
    ),
    'goldnaxe': ResolvedGameMeta(
      fullTitle: 'Golden Axe',
      year: 1989,
      genre: "Beat 'em up",
      developer: 'Sega',
      descriptionTr:
          'Büyülü yaratıklar ve kılıç dövüşleriyle Death Adder a karşı fantastik arcade macerası.',
    ),
    '1942': ResolvedGameMeta(
      fullTitle: '1942',
      year: 1984,
      genre: "Shoot 'em up",
      developer: 'Capcom',
      descriptionTr:
          'P-38 Lightning uçağıyla Pasifik semalarında düşman filolarına karşı dikey uçak savaşı.',
    ),
    'dkong': ResolvedGameMeta(
      fullTitle: 'Donkey Kong',
      year: 1981,
      genre: 'Platform / Arcade',
      developer: 'Nintendo',
      descriptionTr:
          'Varillerden zıplayarak zirveye tırmandığınız video oyun tarihinin en ikonik platform klasiği.',
    ),
    'pacman': ResolvedGameMeta(
      fullTitle: 'Pac-Man',
      year: 1980,
      genre: 'Labirent / Arcade',
      developer: 'Namco',
      descriptionTr:
          'Hayaletlerden kaçıp tüm noktaları topladığınız arcade altın çağının simge oyunu.',
    ),
    'mspacman': ResolvedGameMeta(
      fullTitle: 'Ms. Pac-Man',
      year: 1982,
      genre: 'Labirent / Arcade',
      developer: 'Midway / Namco',
      descriptionTr:
          'Dört farklı labirent ve hareketli meyvelerle orijinal formülü mükemmelleştiren devam klasiği.',
    ),
    'galaga': ResolvedGameMeta(
      fullTitle: 'Galaga',
      year: 1981,
      genre: "Shoot 'em up",
      developer: 'Namco',
      descriptionTr:
          'Çift savaş uçağı birleştirme mekaniğiyle uzaylı filolarına karşı sonsuz arcade mücadelesi.',
    ),
    'frogger': ResolvedGameMeta(
      fullTitle: 'Frogger',
      year: 1981,
      genre: 'Arcade',
      developer: 'Konami',
      descriptionTr:
          'Yoğun trafik ve nehir kütükleri arasından kurbağayı güvenle karşıya geçirme klasiği.',
    ),
    'digdug': ResolvedGameMeta(
      fullTitle: 'Dig Dug',
      year: 1982,
      genre: 'Arcade',
      developer: 'Namco',
      descriptionTr:
          'Yer altında tüneller kazıp düşmanları hava pompası veya kayalarla alt ettiğiniz klasik.',
    ),

    // Commodore 64 (C64) klasikleri
    'boulderdash': ResolvedGameMeta(
      fullTitle: 'Boulder Dash',
      year: 1984,
      genre: 'Bulmaca / Aksiyon',
      developer: 'First Star Software',
      descriptionTr:
          'Mağaralarda kayalardan kaçarak elmas topladığınız Commodore 64 döneminin efsanevi klasiği.',
    ),
    'turrican': ResolvedGameMeta(
      fullTitle: 'Turrican',
      year: 1990,
      genre: 'Aksiyon / Platform',
      developer: 'Rainbow Arts',
      descriptionTr:
          'Geniş keşif haritaları ve unutulmaz SID müzikleriyle C64 donanımının sınırlarını zorlayan başyapıt.',
    ),
    'giana': ResolvedGameMeta(
      fullTitle: 'The Great Giana Sisters',
      year: 1987,
      genre: 'Platform',
      developer: 'Time Warp Productions',
      descriptionTr:
          'Chris Hülsbeck müzikleri ve renkli platform tasarımıyla C64 ün en bilinen platform oyunu.',
    ),
    'lastninja': ResolvedGameMeta(
      fullTitle: 'The Last Ninja',
      year: 1987,
      genre: 'Aksiyon / Macera',
      developer: 'System 3',
      descriptionTr:
          'İzometrik grafikleri ve atmosferik müzikleriyle Commodore 64 tarihinin en çok satan aksiyon macerası.',
    ),
  };

  /// Verilen romset dosya adi veya kisa baslik icin tam oyun bilgisini cozumler.
  /// Klon son eklerini (orn. `sf2ceua` -> `sf2ce`, `captcommu` -> `captcomm`,
  /// `dinou` -> `dino`) de akilli sekilde ana kayda esler.
  static ResolvedGameMeta? resolve(String fileNameOrTitle) {
    final String base = p
        .basenameWithoutExtension(fileNameOrTitle)
        .toLowerCase()
        .replaceAll(RegExp(r'\s*\([^)]*\)'), '')
        .replaceAll(RegExp(r'\s*\[[^\]]*\]'), '')
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (base.isEmpty) return null;

    if (_romsetDb.containsKey(base)) {
      return _romsetDb[base];
    }

    // Klon romset onek eslestirmesi (en uzun anahtar oncelikli)
    String? bestKey;
    for (final String k in _romsetDb.keys) {
      if (k.length >= 3 &&
          base.startsWith(k) &&
          base.length <= k.length + 3 &&
          (bestKey == null || k.length > bestKey.length)) {
        bestKey = k;
      }
    }
    if (bestKey != null) {
      return _romsetDb[bestKey];
    }
    return null;
  }
}
