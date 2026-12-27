import 'package:exoncore/services/roms_games.dart';
import 'package:exoncore/services/store_catalog_service.dart';
import 'package:exoncore/input/sdl_pads.dart';
import 'package:exoncore/services/roms_index.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Sega cartridge extensions use Genesis Plus GX', () {
    for (final entry in {
      'game-gear': 'gg',
      'sega-master-system': 'sms',
      'sega-sg1000': 'sg'
    }.entries) {
      final system = RomsGames.packaged.singleWhere((s) => s.slug == entry.key);
      expect(
          StoreCatalogService.accepts('cart.${entry.value}', system.platform!),
          isTrue);
    }
  });
  test('Unmapped digital pad uses a hat without phantom axes', () {
    final map = SdlPads.fallback(16, 0, 1)!;
    expect(map, contains('dpup:h0.1'));
    expect(map, isNot(contains('leftx')));
    expect(SdlPads.fallback(0, 0, 0), isNull);
  });
  test('Whole directory supports boundary jumps and shares page requests',
      () async {
    int calls = 0;
    final index = RomsIndex((uri) async {
      calls++;
      expect(uri.queryParameters['page'], '173');
      return '<h1>Games</h1><a href="https://www.romsgames.net/nintendo-ds-rom-test/"><img alt="Test"></a>';
    });
    expect(index.length, 58068);
    expect(index.locate(6195).system.slug, 'playstation-portable');
    final pos = index.locate(6194);
    expect(pos.offset, 2);
    expect(index.locate(index.length - 1).system, index.systems.last);
    expect(index.page(pos), same(index.page(pos)));
    expect((await index.page(pos)).single.title, 'Test');
    expect(calls, 1);
  });
}
