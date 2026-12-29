import '../services/roms_index.dart';
import '../services/roms_games.dart';
import '../services/roms_feed.dart';
import 'roms_download.dart';

import 'widgets/exon_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/download_task.dart';
import '../models/game.dart';
import '../models/platform_core.dart';
import '../services/download_manager.dart';
import '../services/media_metadata_service.dart';
import '../services/profile_service.dart';
import '../services/store_catalog_service.dart';
import '../theme/exon_theme.dart';
import 'widgets/exon_art.dart';

/// Mockup Magaza sekmesi ile birebir tasarim + anlik arama cubugu.
/// Ayarlar > ROM Kaynaklari'ndan eklenen tum linklerdeki oyunlari aninda arar,
/// platform/siralama filtreler ve tek tikla indirir.
class StoreView extends StatefulWidget {
  const StoreView({
    super.key,
    required this.catalogService,
    this.webCatalog = false,
    this.initialSystem,
    this.webReader = RomsGames.read,
    required this.downloadManager,
    required this.profileService,
    required this.mediaService,
    required this.languageCode,
    required this.onLaunchGame,
    required this.onOpenDownloads,
    required this.onOpenSourcesSettings,
  });

  final bool webCatalog;
  final WebSystem? initialSystem;
  final Future<String> Function(Uri) webReader;
  final StoreCatalogService catalogService;
  final DownloadManager downloadManager;
  final ProfileService profileService;
  final MediaMetadataService mediaService;
  final String languageCode;
  final ValueChanged<GameEntry> onLaunchGame;
  final VoidCallback onOpenDownloads;
  final VoidCallback onOpenSourcesSettings;

  @override
  State<StoreView> createState() => _StoreViewState();
}

class _StoreViewState extends State<StoreView> {
  late final _web = RomsFeed(read: widget.webReader);
  late final _index = RomsIndex(widget.webReader, onCountChanged: () {
    if (mounted) setState(() {});
  });
  bool get _indexed {
    final q = widget.catalogService.query;
    return widget.webCatalog &&
        q.searchText.trim().isEmpty &&
        q.genre == null &&
        q.year == null;
  }

  late WebSystem? _specific = widget.initialSystem;
  void _platform(ExonPlatform? value) {
    setState(() => _specific = null);
    widget.catalogService.updateQuery(widget.catalogService.query
        .copyWith(platform: value, clearPlatform: value == null));
    _syncWeb();
  }

  void _syncWeb() {
    if (widget.webCatalog) {
      _web.configure(widget.catalogService.query,
          system: _specific, enabled: !_indexed);
    }
  }

  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.webCatalog) {
      _index.refresh().then((_) {
        if (!mounted) return;
        _web.systems = _index.systems;
        setState(() {
          _specific = _index.systems
              .where((s) => s.slug == _specific?.slug)
              .firstOrNull;
        });
        _syncWeb();
      });
    }
    widget.catalogService.addListener(_syncWeb);
    _syncWeb();
    _searchCtrl.text = widget.catalogService.query.searchText;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.catalogService.ensureStarterCatalog();
    });
  }

  @override
  void dispose() {
    widget.catalogService.removeListener(_syncWeb);
    _web.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        widget.catalogService,
        _web,
        widget.downloadManager,
        widget.profileService,
      ]),
      builder: (BuildContext context, Widget? _) {
        final StoreQuery q = widget.catalogService.query;
        final List<GameEntry> all = widget.catalogService.visibleGames;
        final systems = _index.systems
            .where((s) => _specific != null
                ? s.slug == _specific!.slug
                : q.platform == null || q.platform == s.platform)
            .toList();
        final visibleWebPaths = _web.items.map((e) => e.page.path).toSet();
        final games = widget.catalogService.filteredGames().where((g) {
          if (_specific != null && g.platform != _specific!.platform) {
            return false;
          }
          if (!_indexed) {
            return !g.tags.any(visibleWebPaths.contains) &&
                !visibleWebPaths.contains(RomsGames.replacement(g)?.page.path);
          }
          // An installed site edition is already represented by its catalog card.
          return !g.tags.contains('RomsGames') &&
              RomsGames.replacement(g) == null;
        }).toList();
        final remoteCount = _indexed
            ? systems.fold<int>(0, (n, s) => n + _index.count(s))
            : _web.items.length;
        final total = games.length + remoteCount;
        int countFor(ExonPlatform? platform) {
          final local = all
              .where((g) =>
                  (platform == null || g.platform == platform) &&
                  (!widget.webCatalog ||
                      (!g.tags.contains('RomsGames') &&
                          RomsGames.replacement(g) == null)))
              .length;
          if (!widget.webCatalog) return local;
          return local +
              _index.systems
                  .where((s) => platform == null || s.platform == platform)
                  .fold<int>(0, (n, s) => n + _index.count(s));
        }

        final int activeSources = widget.catalogService.sources.length;

        final compact = MediaQuery.sizeOf(context).width < 900;
        final inset = compact ? 16.0 : 48.0;
        return Padding(
          padding: EdgeInsets.fromLTRB(inset, compact ? 12 : 24, inset, 20),
          child: CustomScrollView(
              key: ValueKey(
                  (_specific?.slug, q.platform, q.searchText, q.genre)),
              slivers: [
                SliverToBoxAdapter(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                      // Ust Anlik Arama Cubugu + Siralama + Kaynak Ekle Kisayolu
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (String v) => widget.catalogService
                                  .updateQuery(q.copyWith(searchText: v)),
                              onSubmitted: (String v) {
                                if (_isUrl(v)) {
                                  _addUrl(v, q.platform);
                                  return;
                                }
                                if (!widget.webCatalog &&
                                    v.trim().isNotEmpty &&
                                    widget.catalogService
                                        .filteredGames()
                                        .isEmpty) {
                                  widget.catalogService.searchOnline(
                                    v,
                                    platform: q.platform,
                                  );
                                }
                              },
                              decoration: InputDecoration(
                                hintText:
                                    'Oyun ara veya doğrudan bağlantı yapıştır',
                                prefixIcon: const Icon(Icons.search, size: 20),
                                suffixIcon: q.searchText.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.close, size: 18),
                                        onPressed: () {
                                          _searchCtrl.clear();
                                          widget.catalogService.updateQuery(
                                              q.copyWith(searchText: ''));
                                        },
                                      )
                                    : null,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (compact)
                            IconButton(
                                tooltip: 'Çevrimiçi Ara',
                                icon: const Icon(Icons.travel_explore),
                                onPressed: widget.catalogService.isScanning ||
                                        _searchCtrl.text.trim().isEmpty
                                    ? null
                                    : () => _search(q.platform))
                          else
                            ElevatedButton.icon(
                              onPressed: widget.catalogService.isScanning ||
                                      _searchCtrl.text.trim().isEmpty
                                  ? null
                                  : () => _search(q.platform),
                              icon: const Icon(Icons.travel_explore, size: 18),
                              label: Text(widget.catalogService.isScanning
                                  ? 'Aranıyor...'
                                  : _isUrl(_searchCtrl.text)
                                      ? 'Kaynak Ekle'
                                      : 'Çevrimiçi Ara'),
                            ),
                          const SizedBox(width: 10),
                          if (compact)
                            IconButton(
                                tooltip: 'Hazır kataloglar',
                                onPressed: widget.catalogService.isScanning
                                    ? null
                                    : _pickCatalog,
                                icon: const Icon(
                                    Icons.collections_bookmark_outlined))
                          else
                            OutlinedButton.icon(
                                onPressed: widget.catalogService.isScanning
                                    ? null
                                    : _pickCatalog,
                                icon: const Icon(
                                    Icons.collections_bookmark_outlined,
                                    size: 18),
                                label: const Text('Hazır kataloglar')),
                          if (compact)
                            IconButton(
                                tooltip: 'Kaynaklar',
                                icon: const Icon(Icons.add_link),
                                onPressed: widget.onOpenSourcesSettings)
                          else
                            OutlinedButton.icon(
                              onPressed: widget.onOpenSourcesSettings,
                              icon: const Icon(Icons.add_link, size: 18),
                              label: Text('Kaynaklar ($activeSources)'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (games.isNotEmpty) ...[
                        _feature(games.first, compact),
                        const SizedBox(height: 24),
                      ],
                      ...[
                        // Platform filtre satiri (mockup .filter-line)
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: <Widget>[
                              const SizedBox(
                                width: 96,
                                child: Text(
                                  'PLATFORM',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.4,
                                    color: ExonColors.textMuted,
                                  ),
                                ),
                              ),
                              if (widget.webCatalog) ...[
                                SizedBox(
                                    width: 225,
                                    child: DropdownButton<String>(
                                        isExpanded: true,
                                        value: _specific?.slug ?? '',
                                        menuMaxHeight: 360,
                                        items: [
                                          DropdownMenuItem(
                                              value: '',
                                              child: Text(
                                                  '${_index.systems.length} platform')),
                                          for (final system in _index.systems)
                                            DropdownMenuItem(
                                                value: system.slug,
                                                child: Text(
                                                    '${system.name} • ${_index.count(system)}',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis))
                                        ],
                                        onChanged: (value) {
                                          setState(() {
                                            _specific = _index.systems
                                                .where((s) => s.slug == value)
                                                .firstOrNull;
                                          });
                                          widget.catalogService.updateQuery(
                                              StoreQuery(
                                                  searchText:
                                                      _searchCtrl.text));
                                          _syncWeb();
                                        })),
                                const SizedBox(width: 10),
                              ],
                              _StoreChip(
                                label: 'Tümü',
                                count: countFor(null),
                                selected:
                                    q.platform == null && _specific == null,
                                onTap: () => _platform(null),
                              ),
                              for (final p in PlatformCatalog.all)
                                _StoreChip(
                                    label: p.name,
                                    count: countFor(p.platform),
                                    selected: _specific == null &&
                                        q.platform == p.platform,
                                    onTap: () => _platform(p.platform)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(children: [
                              const SizedBox(
                                  width: 96,
                                  child: Text('TÜR',
                                      style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.4,
                                          color: ExonColors.textMuted))),
                              _StoreChip(
                                  label: 'Tümü',
                                  selected: q.genre == null,
                                  onTap: () => widget.catalogService
                                      .updateQuery(
                                          q.copyWith(clearGenre: true))),
                              for (final genre
                                  in (all
                                      .map((g) => g.genre.trim())
                                      .where((v) => v.isNotEmpty)
                                      .toSet()
                                      .toList()
                                    ..sort()))
                                _StoreChip(
                                    label: genre,
                                    selected: q.genre == genre,
                                    onTap: () => widget.catalogService
                                        .updateQuery(q.copyWith(genre: genre))),
                            ])),
                        const SizedBox(height: 8),
                        // Siralama + Sadece Indirilebilir satiri
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: <Widget>[
                              const SizedBox(
                                width: 96,
                                child: Text(
                                  'SIRALA',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.4,
                                    color: ExonColors.textMuted,
                                  ),
                                ),
                              ),
                              _StoreChip(
                                label: 'En Popüler',
                                selected: q.sortBy == StoreSortBy.popularity,
                                onTap: () => widget.catalogService.updateQuery(
                                    q.copyWith(sortBy: StoreSortBy.popularity)),
                              ),
                              _StoreChip(
                                  label: 'Yeni Eklenenler',
                                  selected: q.sortBy == StoreSortBy.recent,
                                  onTap: () => widget.catalogService
                                      .updateQuery(q.copyWith(
                                          sortBy: StoreSortBy.recent))),
                              _StoreChip(
                                label: 'Yıl',
                                selected: q.sortBy == StoreSortBy.newestYear,
                                onTap: () => widget.catalogService.updateQuery(
                                    q.copyWith(sortBy: StoreSortBy.newestYear)),
                              ),
                              _StoreChip(
                                label: 'A - Z',
                                selected: q.sortBy == StoreSortBy.titleAsc,
                                onTap: () => widget.catalogService.updateQuery(
                                    q.copyWith(sortBy: StoreSortBy.titleAsc)),
                              ),
                              const SizedBox(width: 8),
                              _StoreChip(
                                label: 'Sadece İndirilebilir',
                                selected: q.onlyDownloadable,
                                onTap: () => widget.catalogService.updateQuery(
                                  q.copyWith(
                                      onlyDownloadable: !q.onlyDownloadable),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      Text(
                        '$total OYUN • $activeSources ETKİN KAYNAK',
                        style: const TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.6,
                          fontWeight: FontWeight.w700,
                          color: ExonColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ])),
                if (total == 0 && !_web.more && !_web.loading)
                  SliverToBoxAdapter(
                      child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Text(
                          'Sonuç bulunamadı',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: ExonColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Arama terimini veya filtreleri değiştirin.',
                          style: TextStyle(color: ExonColors.textSecondary),
                        ),
                        if (q.hasActiveFilters ||
                            _specific != null) ...<Widget>[
                          const SizedBox(height: 14),
                          OutlinedButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _specific = null);
                              widget.catalogService.resetFilters();
                              _syncWeb();
                            },
                            child: const Text('Filtreleri Sıfırla'),
                          ),
                        ],
                      ],
                    ),
                  ))
                else
                  SliverGrid.builder(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 280,
                      mainAxisSpacing: 16,
                      crossAxisSpacing: 16,
                      mainAxisExtent: 278,
                    ),
                    itemCount: total,
                    itemBuilder: (BuildContext context, int i) {
                      // Interleave local and online entries without materializing the entire catalog.
                      final pairs = games.length < remoteCount
                          ? games.length
                          : remoteCount;
                      final paired = i < 2 * pairs;
                      final online =
                          paired ? i.isOdd : remoteCount > games.length;
                      final offset = paired ? i ~/ 2 : i - pairs;
                      if (online && _indexed) {
                        final pos = _index.locate(offset, _specific, systems);
                        return FutureBuilder<List<WebGame>>(
                            key: ValueKey(
                                (pos.system.slug, pos.page, pos.offset)),
                            future: _index.page(pos),
                            builder: (_, snapshot) {
                              if (snapshot.connectionState !=
                                  ConnectionState.done) {
                                return const Center(
                                    child: CircularProgressIndicator());
                              }
                              final data = snapshot.data;
                              if (data == null || pos.offset >= data.length) {
                                return Center(
                                    child: TextButton.icon(
                                        icon: const Icon(Icons.refresh),
                                        label: Text(
                                            '${pos.system.name} • ${pos.page}\nYeniden dene'),
                                        onPressed: () => setState(() {
                                              _index.page(pos, retry: true);
                                            })));
                              }
                              return _webCard(data[pos.offset]);
                            });
                      }
                      if (i >= total - 8 &&
                          _web.more &&
                          !_web.loading &&
                          _web.error == null) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted && _web.error == null) _web.next();
                        });
                      }
                      if (online) return _webCard(_web.items[offset]);
                      final GameEntry g = games[offset];
                      widget.catalogService.artworkFor(g);
                      final DownloadTask? dl = cardTask(
                          widget.downloadManager, g, widget.catalogService);
                      return _StoreVitrinCard(
                        game: g,
                        task: dl,
                        onTap: () => _activate(g),
                      );
                    },
                  ),
                if (_web.more || _web.loading || _web.error != null)
                  SliverToBoxAdapter(
                      child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(children: [
                            if (_web.loading)
                              const LinearProgressIndicator()
                            else ...[
                              if (_web.error != null)
                                Text(_web.error!,
                                    style:
                                        const TextStyle(color: ExonColors.err)),
                              Wrap(children: [
                                TextButton(
                                    onPressed: () => _web.next(),
                                    child: Text(_web.error == null
                                        ? 'Daha fazla oyun'
                                        : 'Yeniden dene')),
                                if (_web.error != null)
                                  TextButton(
                                      onPressed: () => _web.next(skip: true),
                                      child: const Text('Bu sayfayı atla'))
                              ])
                            ]
                          ]))),
              ]),
        );
      },
    );
  }

  Widget _webCard(WebGame game) {
    final task = webTask(game, widget.downloadManager, widget.catalogService);
    final installed = installedWebGame(game, widget.catalogService);
    final active = task != null &&
        task.status != DownloadStatus.completed &&
        task.status != DownloadStatus.failed;
    final label =
        webAction(game, widget.downloadManager, widget.catalogService);
    final fallback = _IndexedArt(
        key: ValueKey(game.page), game: game, service: widget.mediaService);
    return Material(
        key: ValueKey(game.page),
        color: ExonColors.surface,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
            focusColor: ExonColors.accentSoft,
            onTap: () {
              if (installed != null) {
                widget.onLaunchGame(installed);
                return;
              }
              downloadWebGame(
                  context, game, widget.downloadManager, widget.catalogService,
                  showDownloads: widget.onOpenDownloads);
            },
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                      child: ColoredBox(
                          color: ExonColors.bg1,
                          child: game.cover == null
                              ? fallback
                              : Image.network(game.cover.toString(),
                                  cacheWidth: 400,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => fallback))),
                  if (active)
                    LinearProgressIndicator(
                        value: task.totalBytes > 0 ? task.progress : null,
                        minHeight: 3),
                  Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(game.title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 15),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 4),
                            Text(game.system.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: ExonColors.textSecondary,
                                    fontSize: 12)),
                            const SizedBox(height: 12),
                            Text(label,
                                style: TextStyle(
                                    color: game.system.platform == null
                                        ? ExonColors.textMuted
                                        : ExonColors.accentText,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13))
                          ]))
                ])));
  }

  Future<void> _pickCatalog() async {
    final selected = await showExonDialog<(String, ExonPlatform)>(
        context: context,
        builder: (ctx) {
          Widget option(String label, String url, ExonPlatform platform) {
            final known =
                widget.catalogService.sources.any((s) => s.url == url);
            return ListTile(
                leading: Icon(known ? Icons.refresh : Icons.add_circle_outline,
                    color: ExonColors.accentText),
                title: Text(label),
                trailing: Text(known ? 'Yenile' : 'Ekle'),
                onTap: () => Navigator.pop(ctx, (url, platform)));
          }

          return AlertDialog(
              backgroundColor: ExonColors.surface,
              title: const Text('Hazır kataloglar'),
              content: SizedBox(
                  width: 480,
                  child: ListView(shrinkWrap: true, children: [
                    const Text(
                        'Platform seçerek oyun listesini mağazaya ekle. Dosyalar yalnızca Yükle düğmesiyle indirilir.',
                        style: TextStyle(
                            fontSize: 13, color: ExonColors.textSecondary)),
                    const SizedBox(height: 18),
                    const Text('RETROBREWS',
                        style: TextStyle(
                            color: ExonColors.accentText,
                            fontWeight: FontWeight.bold)),
                    for (final e in StoreCatalogService.retroBrews.entries)
                      option(
                          e.key == 'gbc'
                              ? 'Game Boy Color'
                              : e.key == 'gba'
                                  ? 'Game Boy Advance'
                                  : PlatformCatalog.byPlatform(e.value).name,
                          StoreCatalogService.retroBrewsUrl(e.key),
                          e.value),
                    const Divider(),
                    const Text('LIBRETRO',
                        style: TextStyle(
                            color: ExonColors.accentText,
                            fontWeight: FontWeight.bold)),
                    for (final e in StoreCatalogService.libretro.entries)
                      option(e.key, StoreCatalogService.libretroUrl(e.key),
                          e.value)
                  ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Kapat'))
              ]);
        });
    if (selected != null && mounted) {
      await _addUrl(selected.$1, selected.$2);
    }
  }

  bool _isUrl(String value) =>
      RegExp(r'^https?://', caseSensitive: false).hasMatch(value.trim());
  void _search(ExonPlatform? platform) {
    final value = _searchCtrl.text.trim();
    if (_isUrl(value)) {
      _addUrl(value, platform);
      return;
    }
    if (widget.webCatalog && !_indexed) _web.reload();
    widget.catalogService.searchOnline(value, platform: platform);
  }

  Future<void> _addUrl(String value, ExonPlatform? platform) async {
    if (widget.catalogService.isScanning) return;
    try {
      final count = await widget.catalogService
          .importFromUrl(value, forcedPlatform: platform);
      if (!mounted) return;
      _searchCtrl.clear();
      widget.catalogService.resetFilters();
      if (count > 0) {
        widget.catalogService
            .updateQuery(const StoreQuery(sortBy: StoreSortBy.recent));
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(count > 0
              ? '$count oyun eklendi.'
              : 'Yeni oyun bulunamadı. ZIP için platform seçin veya doğrudan dosya bağlantısı kullanın.')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Kaynak eklenemedi: $error')));
      }
    }
  }

  Future<String?> _chooseSource(GameEntry game, String? error) async {
    var entered = '';
    final official = game.officialStoreUrl;
    return showExonDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
                backgroundColor: ExonColors.surface,
                title: Text(game.title),
                scrollable: true,
                content: SizedBox(
                    width: 440,
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(error ??
                              'Bu kaynaktaki ZIP dosyası oyun içermiyor. Kullanım hakkına sahip olduğun bir oyun dosyasının doğrudan bağlantısını ekleyebilirsin.'),
                          if (official != null) ...[
                            const SizedBox(height: 12),
                            const Text(
                                'Resmî PC sürümü Steam’de ayrı çalışır. ExonCore için ROM sağlamaz.'),
                            TextButton.icon(
                                onPressed: () async {
                                  await Clipboard.setData(
                                      ClipboardData(text: official));
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                            content: Text(
                                                'Steam bağlantısı kopyalandı.')));
                                  }
                                },
                                icon: const Icon(Icons.copy),
                                label:
                                    const Text('Steam bağlantısını kopyala')),
                          ],
                          const SizedBox(height: 12),
                          TextField(
                              keyboardType: TextInputType.url,
                              onChanged: (v) => entered = v.trim(),
                              onSubmitted: (value) {
                                if (value.trim().isNotEmpty) {
                                  Navigator.pop(ctx, value.trim());
                                }
                              },
                              decoration: const InputDecoration(
                                  labelText: 'Doğrudan dosya bağlantısı',
                                  hintText: 'https://…')),
                        ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Kapat')),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, 'romsgames'),
                      child: const Text('Mağazada ara')),
                  if (error != null)
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, ''),
                        child: const Text('Tekrar dene')),
                  FilledButton(
                      onPressed: () {
                        if (entered.isNotEmpty) Navigator.pop(ctx, entered);
                      },
                      child: const Text('Bağlantıdan indir'))
                ]));
  }

  Future<void> _activate(GameEntry g) async {
    final dl = cardTask(widget.downloadManager, g, widget.catalogService);
    if (g.isInstalled) {
      widget.onLaunchGame(g);
      return;
    }
    if (dl != null &&
        dl.status != DownloadStatus.completed &&
        dl.status != DownloadStatus.failed) {
      if (dl.status == DownloadStatus.paused ||
          dl.status == DownloadStatus.waitingNetwork) {
        widget.downloadManager.resume(dl.id);
      }
      widget.onOpenDownloads();
      return;
    }
    try {
      if (RomsGames.replacement(g) != null) {
        await downloadCard(context, g, widget.downloadManager,
            widget.catalogService, widget.onOpenDownloads);
        return;
      }
      if (g.hasBrokenSource ||
          (dl?.status == DownloadStatus.failed && dl?.url == g.downloadUrl)) {
        final source =
            await _chooseSource(g, g.hasBrokenSource ? null : dl?.errorMessage);
        if (source == null || !mounted) return;
        if (source == 'romsgames') {
          setState(() {
            _specific = null;
            _searchCtrl.text = g.title;
          });
          widget.catalogService.updateQuery(StoreQuery(searchText: g.title));
          _syncWeb();
          return;
        }
        if (source.isNotEmpty) {
          g = await widget.catalogService.replaceGameLink(g, source);
        }
      }
      if (!mounted) return;
      if (!canDownloadCard(g)) {
        widget.onOpenSourcesSettings();
        return;
      }
      await widget.downloadManager.enqueueGame(g);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${g.title} indirme kuyruğuna eklendi.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('İndirme başlatılamadı: $error')));
      }
    }
  }

  Widget _feature(GameEntry g, bool compact) {
    widget.catalogService.artworkFor(g);
    final dl = cardTask(widget.downloadManager, g, widget.catalogService);
    final active = dl != null &&
        dl.status != DownloadStatus.completed &&
        dl.status != DownloadStatus.failed;
    return Container(
        height: compact ? 228 : 272,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: ExonColors.line)),
        child: Stack(fit: StackFit.expand, children: [
          ExonHeroBackdrop(game: g, showMask: false),
          const DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [
            Color(0xf20d0f12),
            Color(0x990d0f12),
            Color(0x000d0f12)
          ], stops: [
            0,
            .45,
            .8
          ]))),
          Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 32),
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ExonBadge(
                                label:
                                    'ÖNE ÇIKAN  •  ${PlatformCatalog.byPlatform(g.platform).shortLabel}'),
                            const SizedBox(height: 10),
                            Text(g.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: compact ? 24 : 35,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -.7)),
                            const SizedBox(height: 8),
                            Text(g.descriptionForLocale(widget.languageCode),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: ExonColors.textSecondary,
                                    height: 1.5,
                                    fontSize: 14)),
                            const SizedBox(height: 16),
                            FittedBox(
                                fit: BoxFit.scaleDown,
                                child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                        backgroundColor: ExonColors.textPrimary,
                                        foregroundColor: ExonColors.bg0),
                                    onPressed: () => _activate(g),
                                    icon: Icon(g.isInstalled
                                        ? Icons.play_arrow
                                        : active
                                            ? Icons.downloading
                                            : canDownloadCard(g)
                                                ? Icons.download
                                                : Icons.source),
                                    label: Text(g.isInstalled
                                        ? 'Oyna'
                                        : active
                                            ? 'İndirmeleri Aç'
                                            : canDownloadCard(g)
                                                ? 'Kütüphaneye Ekle ve Yükle'
                                                : g.hasBrokenSource
                                                    ? 'Kaynağı değiştir'
                                                    : 'Kaynakları Aç'))),
                          ])))),
        ]));
  }
}

class _StoreChip extends StatelessWidget {
  const _StoreChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? ExonColors.accentSoft : ExonColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? ExonColors.accent : ExonColors.line,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: selected
                      ? ExonColors.textPrimary
                      : ExonColors.textSecondary,
                ),
              ),
              if (count != null) ...<Widget>[
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: const TextStyle(
                    fontSize: 11,
                    color: ExonColors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Mockup `.store-card` ile birebir 16:9 kapakli vitrin karti.
class _StoreVitrinCard extends StatefulWidget {
  const _StoreVitrinCard({
    required this.game,
    required this.task,
    required this.onTap,
  });

  final GameEntry game;
  final DownloadTask? task;
  final VoidCallback onTap;

  @override
  State<_StoreVitrinCard> createState() => _StoreVitrinCardState();
}

class _StoreVitrinCardState extends State<_StoreVitrinCard> {
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final PlatformSpec spec = PlatformCatalog.byPlatform(widget.game.platform);
    final DownloadTask? t = widget.task;
    final bool activeDl = t != null &&
        t.status != DownloadStatus.completed &&
        t.status != DownloadStatus.failed;

    Color ctaColor = ExonColors.accentText;
    IconData ctaIcon = Icons.download;
    String ctaText =
        widget.game.hasBrokenSource && !canDownloadCard(widget.game)
            ? 'Kaynağı değiştir'
            : t?.status == DownloadStatus.failed
                ? 'Yeniden dene / kaynak değiştir'
                : canDownloadCard(widget.game)
                    ? 'İndir ve Yükle'
                    : 'Kaynakları Aç';
    if (widget.game.isInstalled) {
      ctaColor = ExonColors.ok;
      ctaIcon = Icons.play_arrow;
      ctaText = 'Yüklü • Oyna';
    } else if (activeDl) {
      ctaColor = ExonColors.warn;
      ctaIcon = Icons.downloading;
      ctaText = 'İndiriliyor (%${(t.progress * 100).round()})';
    }

    final highlighted = _hover || _focus;
    return TweenAnimationBuilder<double>(
        tween: Tween(end: highlighted ? -3 : 0),
        duration: const Duration(milliseconds: 180),
        curve: const Cubic(.2, .7, .2, 1),
        builder: (_, dy, child) =>
            Transform.translate(offset: Offset(0, dy), child: child),
        child: MouseRegion(
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: InkWell(
            onFocusChange: (v) => setState(() => _focus = v),
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(10),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              decoration: BoxDecoration(
                color: ExonColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: highlighted ? ExonColors.accent : ExonColors.line,
                  width: highlighted ? 1.5 : 1,
                ),
                boxShadow: highlighted
                    ? const <BoxShadow>[
                        BoxShadow(
                          color: ExonColors.accentRing,
                          spreadRadius: 3,
                        ),
                      ]
                    : null,
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: ClipRect(
                        child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        AnimatedScale(
                            scale: highlighted ? 1.04 : 1,
                            duration: const Duration(milliseconds: 400),
                            curve: const Cubic(.2, .7, .2, 1),
                            child: ExonHeroBackdrop(
                                game: widget.game, showMask: false)),
                        Positioned(
                          left: 10,
                          top: 10,
                          child: ExonBadge(label: spec.shortLabel),
                        ),
                      ],
                    )),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            widget.game.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: ExonColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${widget.game.genre} • ${widget.game.year} • ${widget.game.developer}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: ExonColors.textMuted,
                            ),
                          ),
                          const Spacer(),
                          if (!activeDl)
                            Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(children: [
                                  const Flexible(
                                      child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text('Popülerlik',
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  color:
                                                      ExonColors.textMuted)))),
                                  const SizedBox(width: 8),
                                  Expanded(
                                      child: LinearProgressIndicator(
                                          value: (widget.game.popularity / 100)
                                              .clamp(0.0, 1.0),
                                          minHeight: 4,
                                          color: ExonColors.accent,
                                          backgroundColor: ExonColors.line)),
                                  const SizedBox(width: 8),
                                  Text('${widget.game.popularity}',
                                      style: const TextStyle(
                                          fontSize: 11,
                                          color: ExonColors.textMuted))
                                ])),
                          if (activeDl) ...<Widget>[
                            DownloadStripes(
                                progress: t.status == DownloadStatus.downloading
                                    ? t.progress
                                    : 0,
                                child: LinearProgressIndicator(
                                  value: t.progress,
                                  minHeight: 3,
                                  backgroundColor: ExonColors.line,
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                    ExonColors.warn,
                                  ),
                                )),
                            const SizedBox(height: 8),
                          ],
                          FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                children: <Widget>[
                                  Icon(ctaIcon, size: 16, color: ctaColor),
                                  const SizedBox(width: 6),
                                  Text(
                                    ctaText,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: ctaColor,
                                    ),
                                  ),
                                ],
                              )),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ));
  }
}

class _IndexedArt extends StatefulWidget {
  const _IndexedArt({super.key, required this.game, required this.service});
  final WebGame game;
  final MediaMetadataService service;
  @override
  State<_IndexedArt> createState() => _IndexedArtState();
}

class _IndexedArtState extends State<_IndexedArt> {
  late final _art =
      widget.service.storeArt(widget.game.system.slug, widget.game.title);
  @override
  Widget build(BuildContext context) {
    const fallback = Center(
        child: Icon(Icons.sports_esports_outlined,
            size: 48, color: ExonColors.textMuted));
    return FutureBuilder<String?>(
        future: _art,
        builder: (context, state) {
          final url = state.data;
          if (url == null) return fallback;
          return Image.network(url,
              cacheWidth: 400,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => fallback);
        });
  }
}
