import 'roms_games.dart';

typedef CatalogPosition = ({WebSystem system, int page, int offset});

/// Page locations are known before fetching titles and covers.
class RomsIndex {
  RomsIndex(this.read);
  final Future<String> Function(Uri) read;
  List<WebSystem> systems = RomsGames.packaged;
  final _pages = <Uri, Future<List<WebGame>>>{};
  static const size = 36;

  Future<void> refresh() async {
    try {
      final live = RomsGames.systems(await read(RomsGames.root));
      if (live.isNotEmpty && live.every((s) => s.count > 0)) {
        systems = live;
        _pages.clear();
      }
    } on Exception {
      // The packaged directory is available even if the directory request fails.
    }
  }

  int get length => systems.fold(0, (n, s) => n + s.count);

  CatalogPosition locate(int index, [WebSystem? only, List<WebSystem>? group]) {
    if (index < 0) throw RangeError.index(index, systems);
    for (final s in only == null ? (group ?? systems) : [only]) {
      if (index < s.count) {
        return (system: s, page: index ~/ size + 1, offset: index % size);
      }
      index -= s.count;
    }
    throw RangeError('Katalog sınırı');
  }

  Future<List<WebGame>> page(CatalogPosition pos, {bool retry = false}) {
    final uri = RomsGames.listing(pos.system, '', pos.page);
    final old = _pages.remove(uri);
    if (!retry && old != null) return _pages[uri] = old;
    if (_pages.length >= 16) _pages.remove(_pages.keys.first);
    return _pages[uri] = read(uri).then((body) {
      final games = RomsGames.games(body, [pos.system], pos.page).games;
      if (games.isEmpty) throw const FormatException('Sayfa boş');
      return games;
    });
  }
}
