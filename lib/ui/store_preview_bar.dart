import 'package:flutter/material.dart';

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
    required this.downloadManager,
    required this.profileService,
    required this.mediaService,
    required this.languageCode,
    required this.onLaunchGame,
    required this.onOpenDownloads,
    required this.onOpenSourcesSettings,
  });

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
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = widget.catalogService.query.searchText;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        widget.catalogService,
        widget.downloadManager,
        widget.profileService,
      ]),
      builder: (BuildContext context, Widget? _) {
        final StoreQuery q = widget.catalogService.query;
        final List<GameEntry> all = widget.catalogService.allGames;
        final List<GameEntry> games = widget.catalogService.filteredGames();
        final int activeSources = widget.catalogService.sources.length;

        if (all.isEmpty) {
          return Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 520),
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: ExonColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: ExonColors.line),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(Icons.public, size: 36, color: ExonColors.accentText),
                  const SizedBox(height: 14),
                  const Text(
                    'Magaza Icin Kaynak URL Ekleyin',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: ExonColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Ayarlar > ROM Kaynaklari bolumunden eklediginiz tum ROM indirme siteleri, Archive.org koleksiyonlari ve JSON kataloglari burada anlik olarak aranabilir ve indirilebilir.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: ExonColors.textSecondary, height: 1.55),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: widget.onOpenSourcesSettings,
                    icon: const Icon(Icons.add_link, size: 18),
                    label: const Text('ROM Kaynagi Ekle'),
                  ),
                ],
              ),
            ),
          );
        }

        // Binlerce oyun iceren kataloglarda akici render icin ilk 120 sonucu goster
        final List<GameEntry> visible =
            games.length > 120 ? games.sublist(0, 120) : games;

        return Padding(
          padding: const EdgeInsets.fromLTRB(48, 24, 48, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Ust Anlik Arama Cubugu + Siralama + Kaynak Ekle Kisayolu
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (String v) => widget.catalogService
                          .updateQuery(q.copyWith(searchText: v)),
                      onSubmitted: (String v) {
                        if (v.trim().isNotEmpty &&
                            widget.catalogService.filteredGames().isEmpty) {
                          widget.catalogService.searchArchiveOrgLive(
                            v,
                            platform: q.platform,
                          );
                        }
                      },
                      decoration: InputDecoration(
                        hintText:
                            'Oyun ara... (ekli kaynaklarda veya Enter ile Archive.org)',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        suffixIcon: q.searchText.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  widget.catalogService
                                      .updateQuery(q.copyWith(searchText: ''));
                                },
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: widget.catalogService.isScanning ||
                            _searchCtrl.text.trim().isEmpty
                        ? null
                        : () => widget.catalogService.searchArchiveOrgLive(
                              _searchCtrl.text,
                              platform: q.platform,
                            ),
                    icon: const Icon(Icons.travel_explore, size: 18),
                    label: Text(widget.catalogService.isScanning
                        ? 'Araniyor...'
                        : 'Cevrimici Ara'),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: widget.onOpenSourcesSettings,
                    icon: const Icon(Icons.add_link, size: 18),
                    label: Text('Kaynaklar ($activeSources)'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Platform filtre satiri (mockup .filter-line)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    const SizedBox(
                      width: 78,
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
                    _StoreChip(
                      label: 'Tumu',
                      count: all.length,
                      selected: q.platform == null,
                      onTap: () => widget.catalogService
                          .updateQuery(q.copyWith(clearPlatform: true)),
                    ),
                    for (final PlatformSpec p in PlatformCatalog.all)
                      _StoreChip(
                        label: p.name,
                        count: all
                            .where((GameEntry g) => g.platform == p.platform)
                            .length,
                        selected: q.platform == p.platform,
                        onTap: () => widget.catalogService
                            .updateQuery(q.copyWith(platform: p.platform)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Siralama + Sadece Indirilebilir satiri
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    const SizedBox(
                      width: 78,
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
                      label: 'En Populer',
                      selected: q.sortBy == StoreSortBy.popularity,
                      onTap: () => widget.catalogService
                          .updateQuery(q.copyWith(sortBy: StoreSortBy.popularity)),
                    ),
                    _StoreChip(
                      label: 'Yil',
                      selected: q.sortBy == StoreSortBy.newestYear,
                      onTap: () => widget.catalogService
                          .updateQuery(q.copyWith(sortBy: StoreSortBy.newestYear)),
                    ),
                    _StoreChip(
                      label: 'A - Z',
                      selected: q.sortBy == StoreSortBy.titleAsc,
                      onTap: () => widget.catalogService
                          .updateQuery(q.copyWith(sortBy: StoreSortBy.titleAsc)),
                    ),
                    const SizedBox(width: 8),
                    _StoreChip(
                      label: 'Sadece Indirilebilir',
                      selected: q.onlyDownloadable,
                      onTap: () => widget.catalogService.updateQuery(
                        q.copyWith(onlyDownloadable: !q.onlyDownloadable),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '${games.length} OYUN • $activeSources ETKIN KAYNAK'
                '${games.length > visible.length ? ' (ILK ${visible.length} GOSTERILIYOR — ARAMA ILE DARALTIN)' : ''}',
                style: const TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.6,
                  fontWeight: FontWeight.w700,
                  color: ExonColors.textMuted,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: visible.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Text(
                              'Sonuc bulunamadi',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: ExonColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Arama terimini veya filtreleri degistirin.',
                              style: TextStyle(color: ExonColors.textSecondary),
                            ),
                            if (q.hasActiveFilters) ...<Widget>[
                              const SizedBox(height: 14),
                              OutlinedButton(
                                onPressed: () {
                                  _searchCtrl.clear();
                                  widget.catalogService.resetFilters();
                                },
                                child: const Text('Filtreleri Sifirla'),
                              ),
                            ],
                          ],
                        ),
                      )
                    : GridView.builder(
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 280,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 16,
                          childAspectRatio: 0.92,
                        ),
                        itemCount: visible.length,
                        itemBuilder: (BuildContext context, int i) {
                          final GameEntry g = visible[i];
                          // Arka planda otomatik kapak + metadata yukleme
                          if (g.media.localCoverPath == null &&
                              g.media.localHeroPath == null) {
                            widget.mediaService
                                .hydrateIfNeeded(
                              g,
                              languageCode: widget.languageCode,
                            )
                                .then((GameMediaCache? cache) {
                              if (cache != null &&
                                  (cache.localCoverPath != null ||
                                      cache.localHeroPath != null ||
                                      cache.translatedDescriptionTr != null)) {
                                widget.catalogService
                                    .updateGameEntry(g.copyWith(media: cache));
                              }
                            });
                          }
                          final DownloadTask? dl =
                              widget.downloadManager.taskById(g.id);
                          return _StoreVitrinCard(
                            game: g,
                            task: dl,
                            onTap: () {
                              if (g.isInstalled) {
                                widget.onLaunchGame(g);
                              } else if (dl != null &&
                                  dl.status != DownloadStatus.completed &&
                                  dl.status != DownloadStatus.failed) {
                                widget.onOpenDownloads();
                              } else if (g.isDownloadable) {
                                widget.downloadManager.enqueueGame(g);
                              }
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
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
        child: Container(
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

  @override
  Widget build(BuildContext context) {
    final PlatformSpec spec = PlatformCatalog.byPlatform(widget.game.platform);
    final DownloadTask? t = widget.task;
    final bool activeDl = t != null &&
        t.status != DownloadStatus.completed &&
        t.status != DownloadStatus.failed;

    Color ctaColor = ExonColors.accentText;
    IconData ctaIcon = Icons.download;
    String ctaText = 'Indir ve Yukle';
    if (widget.game.isInstalled) {
      ctaColor = ExonColors.ok;
      ctaIcon = Icons.play_arrow;
      ctaText = 'Yuklu • Oyna';
    } else if (activeDl) {
      ctaColor = ExonColors.warn;
      ctaIcon = Icons.downloading;
      ctaText = 'Indiriliyor (%${(t.progress * 100).round()})';
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            color: ExonColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _hover ? ExonColors.accent : ExonColors.line,
              width: _hover ? 1.5 : 1,
            ),
            boxShadow: _hover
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
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    ExonHeroBackdrop(game: widget.game, showMask: false),
                    Positioned(
                      left: 10,
                      top: 10,
                      child: ExonBadge(label: spec.shortLabel),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.game.title,
                        maxLines: 2,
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
                      if (activeDl) ...<Widget>[
                        LinearProgressIndicator(
                          value: t.progress,
                          minHeight: 3,
                          backgroundColor: ExonColors.line,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            ExonColors.warn,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Row(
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
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
