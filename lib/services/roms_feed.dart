import 'game_visibility.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'roms_games.dart';
import 'store_catalog_service.dart';

/// Interleave systems a page at a time. Only load more when the grid needs it.
class RomsFeed extends ChangeNotifier {
  RomsFeed({this.read = RomsGames.read});
  final Future<String> Function(Uri) read;
  List<WebSystem> systems = RomsGames.packaged;
  final items = <WebGame>[];
  final _seen = <String>{};
  final _pages = <({WebSystem? system, int page})>[];
  Timer? _debounce;
  int _generation = 0;
  Object? _key;
  WebSystem? _filter;
  void reload() {
    _key = null;
    configure(_query, system: _filter);
  }

  StoreQuery _query = const StoreQuery();
  String? error;
  bool loading = false;
  bool get more => _pages.isNotEmpty;
  void configure(StoreQuery q, {WebSystem? system, bool enabled = true}) {
    final text = q.searchText.trim();
    final key = (
      text,
      system?.slug,
      q.platform,
      q.genre,
      q.year,
      q.onlyDownloadable,
      enabled
    );
    if (_key == key) return;
    _key = key;
    _filter = system;
    _query = q;
    _generation++;
    _debounce?.cancel();
    _seen.clear();
    items.clear();
    _pages.clear();
    error = null;
    loading = false;
    if (enabled &&
        q.genre == null &&
        q.year == null &&
        !text.startsWith('https://') &&
        !text.startsWith('http://')) {
      if (text.isNotEmpty) {
        _pages.add((system: null, page: 1));
      } else {
        final pool = system == null ? systems : [system];
        for (final compatible in [true, false]) {
          for (final s in pool) {
            if ((s.platform != null) == compatible &&
                (q.platform == null || s.platform == q.platform)) {
              _pages.add((system: s, page: 1));
            }
          }
        }
      }
    }
    notifyListeners();
    if (more) {
      _debounce = Timer(Duration(milliseconds: text.isEmpty ? 0 : 450), () {
        _debounce = null;
        next();
      });
    } else {
      _debounce = null;
    }
  }

  Future<void> next({bool skip = false}) async {
    if (loading || !more || _debounce != null) return;
    if (skip) _pages.removeAt(0);
    error = null;
    final generation = _generation;
    loading = true;
    notifyListeners();
    try {
      for (int i = 0; i < 3 && more; i++) {
        final cursor = _pages.first;
        final uri = RomsGames.listing(
            cursor.system, _query.searchText.trim(), cursor.page);
        final body = await read(uri);
        if (generation != _generation) return;
        final result = RomsGames.games(body, systems, cursor.page);
        _pages.removeAt(0);
        var added = 0;
        for (final game in result.games) {
          if (GameVisibility.restrictedTitle(
              game.title, game.system.platform)) {
            continue;
          }
          if (cursor.system != null &&
              game.system.slug != cursor.system!.slug) {
            continue;
          }
          if (_filter != null && game.system.slug != _filter!.slug) continue;
          if (_query.platform != null &&
              game.system.platform != _query.platform) {
            continue;
          }
          if (!_seen.add(game.page.path)) continue;
          items.add(game);
          added++;
        }
        if (result.more && result.games.isNotEmpty) {
          _pages.add((system: cursor.system, page: cursor.page + 1));
        }
        if (added > 0) break;
      }
    } catch (_) {
      if (generation == _generation) {
        error = 'Çevrimiçi oyun listesi alınamadı. Bağlantıyı kontrol edin.';
      }
    } finally {
      if (generation == _generation) {
        loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _generation++;
    _debounce?.cancel();
    super.dispose();
  }
}
