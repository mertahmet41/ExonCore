import 'package:exoncore/models/game.dart';
import 'package:exoncore/models/platform_core.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('No-Intro ROM dosya adini temizler', () {
    expect(
      StoreCatalogService.cleanRomTitle('Pixel Knight Saga (USA) (Rev 1) [!].nes'),
      'Pixel Knight Saga',
    );
    expect(
      StoreCatalogService.cleanRomTitle('Signal_Lost_(Japan)_[T-En].gba'),
      'Signal Lost',
    );
  });

  test('magaza arama ve filtreleme isim/platform/etiket bazli calisir', () {
    final StoreCatalogService catalog = StoreCatalogService();
    catalog.seedBuiltInShowcase(const <GameEntry>[
      GameEntry(
        id: 'g1',
        title: 'Chrono Drift',
        platform: ExonPlatform.snes,
        genre: 'RPG',
        year: 1995,
        sizeBytes: 4096,
        fileName: 'chrono.sfc',
        originalDescription: 'RPG',
        tags: <String>['Zaman', 'Klasik'],
        downloadUrl: 'https://example.com/chrono.sfc',
      ),
      GameEntry(
        id: 'g2',
        title: 'Metal Protocol',
        platform: ExonPlatform.ps1,
        genre: 'Gizlilik',
        year: 1998,
        sizeBytes: 8192,
        fileName: 'metal.chd',
        originalDescription: 'Gizlilik',
      ),
    ]);

    expect(
      catalog.filteredGames(const StoreQuery(searchText: 'zaman')).length,
      1,
    );
    expect(
      catalog.filteredGames(const StoreQuery(onlyDownloadable: true)).length,
      1,
    );
    expect(
      catalog.filteredGames(const StoreQuery(searchText: 'olmayan_oyun')),
      isEmpty,
    );
  });

  test('HTML/ZIP baglamindan platformu akilli tespit eder', () {
    expect(
      StoreCatalogService.detectPlatformSmart(
        'Super Game (USA).zip',
        contextUrl: 'https://example.com/files/No-Intro/Nintendo%20-%20Super%20Nintendo/',
      ),
      ExonPlatform.snes,
    );
    expect(
      StoreCatalogService.detectPlatformSmart(
        'Pitfall (USA).zip',
        contextUrl: 'https://example.com/atari-2600/',
      ),
      ExonPlatform.atari,
    );
  });
}
