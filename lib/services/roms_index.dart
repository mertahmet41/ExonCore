import 'game_visibility.dart';
import 'roms_games.dart';

typedef CatalogPosition = ({WebSystem system, int page, int offset});

/// Page locations are known before fetching titles and covers.
class RomsIndex {
  RomsIndex(this.read, {this.onCountChanged});
  final void Function()? onCountChanged;
  final _removed = <String, Map<int, int>>{};
  int _revision = 0;
  int count(WebSystem system) =>
      system.count -
      (_removed[system.slug]?.values.fold<int>(0, (sum, n) => sum + n) ?? 0);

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
        _removed.clear();
        _revision++;
      }
    } on Exception {
      // The packaged directory is available even if the directory request fails.
    }
  }

  int get length => systems.fold(0, (n, s) => n + count(s));

  CatalogPosition locate(int index, [WebSystem? only, List<WebSystem>? group]) {
    if (index < 0) throw RangeError.index(index, systems);
    for (final s in only == null ? (group ?? systems) : [only]) {
      final available = count(s);
      if (index >= available) {
        index -= available;
        continue;
      }
      final omissions = _removed[s.slug];
      if (omissions != null) {
        for (int page = 1; (page - 1) * size < s.count; page++) {
          final visible = (s.count - (page - 1) * size).clamp(0, size) -
              (omissions[page] ?? 0);
          if (index < visible) return (system: s, page: page, offset: index);
          index -= visible;
        }
      }
      return (system: s, page: index ~/ size + 1, offset: index % size);
    }
    throw RangeError('Katalog sınırı');
  }

  Future<List<WebGame>> page(CatalogPosition pos, {bool retry = false}) {
    final uri = RomsGames.listing(pos.system, '', pos.page);
    final old = _pages.remove(uri);
    if (!retry && old != null) return _pages[uri] = old;
    if (_pages.length >= 16) _pages.remove(_pages.keys.first);
    final revision = _revision;
    return _pages[uri] = read(uri).then((body) {
      final games = RomsGames.games(body, [pos.system], pos.page).games;
      if (games.isEmpty) throw const FormatException('Sayfa boş');
      final visible = games
          .where((g) =>
              !GameVisibility.restrictedTitle(g.title, g.system.platform))
          .toList();
      final missing = games.length - visible.length;
      if (revision == _revision &&
          (_removed[pos.system.slug]?[pos.page] ?? 0) != missing) {
        (_removed[pos.system.slug] ??= {})[pos.page] = missing;
        onCountChanged?.call();
      }
      return visible;
    });
  }
}
