import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/download_manager.dart';
import '../services/roms_games.dart';
import '../services/store_catalog_service.dart';
import '../theme/exon_theme.dart';

class RomsGamesView extends StatefulWidget {
  const RomsGamesView(
      {super.key,
      required this.catalog,
      required this.downloads,
      this.initial,
      this.query = ''});
  final StoreCatalogService catalog;
  final DownloadManager downloads;
  final String query;
  final WebSystem? initial;
  static Future<void> open(BuildContext context, StoreCatalogService catalog,
          DownloadManager downloads, [String query = '', WebSystem? initial]) =>
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => RomsGamesView(
                  catalog: catalog,
                  downloads: downloads,
                  initial: initial,
                  query: query)));
  @override
  State<RomsGamesView> createState() => _RomsGamesState();
}

class _RomsGamesState extends State<RomsGamesView> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  List<WebSystem> _all = RomsGames.packaged;
  WebSystem? _system;
  WebPage? _listing;
  String _search = '';
  String? _error;
  bool _busy = false;
  int _page = 1;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initial != null) {
      _system = widget.initial;
      _fetch(1);
      return;
    }
    if (widget.query.isNotEmpty) {
      _text.text = widget.query;
      _find();
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _reset() {
    _request++;
    _text.clear();
    setState(() {
      _system = null;
      _listing = null;
      _search = '';
      _error = null;
      _busy = false;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _find() {
    final q = _text.text.trim();
    if (q.isEmpty) {
      _reset();
      return;
    }
    _search = q;
    _system = null;
    _fetch(1);
  }

  Future<void> _fetch(int page) async {
    final n = ++_request;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_system == null && _search.isEmpty) {
        final list = RomsGames.systems(await RomsGames.read(RomsGames.root));
        if (mounted && n == _request) setState(() => _all = list);
      } else {
        final uri = RomsGames.listing(_system, _search, page);
        final results = RomsGames.games(await RomsGames.read(uri), _all, page);
        if (!mounted || n != _request) return;
        setState(() {
          _listing = results;
          _page = page;
        });
      }
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } catch (e) {
      if (mounted && n == _request) {
        setState(() => _error = 'Liste yüklenemedi. $e');
      }
    } finally {
      if (mounted && n == _request) setState(() => _busy = false);
    }
  }

  void _message(String s) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
    }
  }

  Future<void> _show(WebGame game) async {
    final action = await showExonDialog<int>(
        context: context,
        builder: (ctx) => AlertDialog(
                backgroundColor: ExonColors.surface,
                title: Text(game.title),
                scrollable: true,
                content: Text(game.system.platform == null
                    ? '${game.system.name} için uyumlu çekirdek yok. Bu oyunun sayfasını tarayıcıda inceleyebilirsin.'
                    : '${game.system.name} • Sitede Save Game ile kullanım hakkına sahip olduğun dosyayı kaydet. Buraya dönüp Dosya seç ile kütüphaneye ekle.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Kapat')),
                  if (game.system.platform != null)
                    OutlinedButton.icon(
                        onPressed: () => Navigator.pop(ctx, 2),
                        icon: const Icon(Icons.file_open_outlined),
                        label: const Text('Dosya seç')),
                  FilledButton.icon(
                      onPressed: () => Navigator.pop(ctx, 1),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('RomsGames’te aç')),
                ]));
    if (!mounted || action == null) return;
    try {
      if (action == 1) {
        if (!await launchUrl(game.page, mode: LaunchMode.externalApplication)) {
          _message('Tarayıcı bulunamadı.');
        }
        return;
      }
      final picked = await openFile();
      if (picked == null || !mounted) return;
      setState(() => _busy = true);
      final path =
          await widget.downloads.importPicked(picked, game.system.platform!);
      await widget.catalog.registerPicked(path, game);
      _message('${game.title} kütüphaneye eklendi.');
    } catch (e) {
      _message('İşlem tamamlanamadı. $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewing = _system != null || _search.isNotEmpty;
    final q = _text.text.trim().toLowerCase();
    final systems = _all
        .where((s) => s.name.toLowerCase().contains(q) || s.slug.contains(q))
        .toList();
    final list = _listing?.games ?? [];
    return PopScope(
        canPop: !viewing,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _reset();
        },
        child: Scaffold(
            backgroundColor: ExonColors.bg0,
            appBar: AppBar(
                leading: BackButton(
                    onPressed: viewing ? _reset : () => Navigator.pop(context)),
                title: Text(_system?.name ?? 'RomsGames',
                    overflow: TextOverflow.ellipsis),
                actions: [
                  IconButton(
                      tooltip: 'Yenile',
                      onPressed:
                          _busy ? null : () => _fetch(viewing ? _page : 1),
                      icon: const Icon(Icons.refresh))
                ]),
            body: SafeArea(
                child: Padding(
                    padding: EdgeInsets.symmetric(
                        horizontal:
                            MediaQuery.sizeOf(context).width < 680 ? 14 : 40),
                    child: Column(children: [
                      Row(children: [
                        Expanded(
                            child: TextField(
                                controller: _text,
                                onSubmitted: (_) => _find(),
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                    hintText: 'Platform filtrele veya oyun ara',
                                    suffixIcon: IconButton(
                                        tooltip: 'Temizle',
                                        onPressed: _reset,
                                        icon: const Icon(Icons.close))))),
                        IconButton(
                            tooltip: 'RomsGames’te ara',
                            onPressed: _busy ? null : _find,
                            icon: const Icon(Icons.search))
                      ]),
                      Row(children: [
                        Expanded(
                            child: Text(
                                viewing
                                    ? '${list.length} oyun • Sayfa $_page'
                                    : '${systems.length} platform',
                                style: const TextStyle(
                                    color: ExonColors.textSecondary))),
                        if (viewing) ...[
                          IconButton(
                              tooltip: 'Önceki sayfa',
                              onPressed: _page <= 1 || _busy
                                  ? null
                                  : () => _fetch(_page - 1),
                              icon: const Icon(Icons.chevron_left)),
                          IconButton(
                              tooltip: 'Sonraki sayfa',
                              onPressed: _listing?.more != true || _busy
                                  ? null
                                  : () => _fetch(_page + 1),
                              icon: const Icon(Icons.chevron_right))
                        ] else
                          const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Text('Katalog ve çekirdekler',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: ExonColors.textMuted)))
                      ]),
                      if (_busy) const LinearProgressIndicator(),
                      if (_error != null)
                        Text(_error!,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                      Expanded(
                          child: viewing && list.isEmpty && !_busy
                              ? const Center(child: Text('Oyun bulunamadı.'))
                              : GridView.builder(
                                  controller: _scroll,
                                  gridDelegate:
                                      SliverGridDelegateWithMaxCrossAxisExtent(
                                          maxCrossAxisExtent:
                                              viewing ? 230 : 340,
                                          mainAxisExtent: viewing ? 224 : 94,
                                          mainAxisSpacing: 10,
                                          crossAxisSpacing: 10),
                                  itemCount:
                                      viewing ? list.length : systems.length,
                                  itemBuilder: (ctx, i) {
                                    final game = viewing ? list[i] : null;
                                    final system = game?.system ?? systems[i];
                                    final icon = Icon(
                                        system.platform == null
                                            ? Icons.public
                                            : Icons.sports_esports,
                                        color: system.platform == null
                                            ? ExonColors.textMuted
                                            : ExonColors.accentText);
                                    return Material(
                                        color: ExonColors.surface,
                                        borderRadius: BorderRadius.circular(10),
                                        clipBehavior: Clip.antiAlias,
                                        child: InkWell(
                                            focusColor: ExonColors.accentSoft,
                                            onTap: _busy
                                                ? null
                                                : () {
                                                    if (game != null) {
                                                      _show(game);
                                                    } else {
                                                      _text.clear();
                                                      _listing = null;
                                                      _system = system;
                                                      _fetch(1);
                                                    }
                                                  },
                                            child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                children: [
                                                  if (game != null)
                                                    Expanded(
                                                        child: game.cover ==
                                                                null
                                                            ? icon
                                                            : Image.network(
                                                                game.cover
                                                                    .toString(),
                                                                fit: BoxFit
                                                                    .contain,
                                                                cacheWidth: 360,
                                                                errorBuilder: (_,
                                                                        __,
                                                                        ___) =>
                                                                    icon)),
                                                  Padding(
                                                      padding:
                                                          const EdgeInsets.all(
                                                              10),
                                                      child: Row(children: [
                                                        if (game == null) ...[
                                                          icon,
                                                          const SizedBox(
                                                              width: 10)
                                                        ],
                                                        Expanded(
                                                            child: Column(
                                                                crossAxisAlignment:
                                                                    CrossAxisAlignment
                                                                        .start,
                                                                children: [
                                                              Text(
                                                                  game?.title ??
                                                                      system
                                                                          .name,
                                                                  maxLines: 2,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: const TextStyle(
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .bold,
                                                                      fontSize:
                                                                          14)),
                                                              const SizedBox(
                                                                  height: 5),
                                                              Text(
                                                                  game != null
                                                                      ? system
                                                                          .name
                                                                      : system.platform ==
                                                                              null
                                                                          ? 'Yalnızca katalog'
                                                                          : 'Dosya eklenebilir',
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: const TextStyle(
                                                                      fontSize:
                                                                          12,
                                                                      color: ExonColors
                                                                          .textSecondary))
                                                            ]))
                                                      ]))
                                                ])));
                                  }))
                    ])))));
  }
}
