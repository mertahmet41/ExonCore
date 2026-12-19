import 'package:flutter/material.dart';

import '../models/download_task.dart';
import '../models/game.dart';
import '../models/platform_core.dart';
import '../models/profile.dart';
import '../services/download_manager.dart';
import '../services/profile_service.dart';
import '../services/store_catalog_service.dart';
import '../theme/exon_theme.dart';

/// Magaza sekmesi: D-Pad erisilebilir anlik arama cubugu ("Oyun ara..."),
/// hizli filtre/siralama cipleri, bos sonuc durumu ve tek tikla indirme.
class StoreView extends StatefulWidget {
  const StoreView({
    super.key,
    required this.catalogService,
    required this.downloadManager,
    required this.profileService,
    required this.languageCode,
  });

  final StoreCatalogService catalogService;
  final DownloadManager downloadManager;
  final ProfileService profileService;
  final String languageCode;

  @override
  State<StoreView> createState() => _StoreViewState();
}

class _StoreViewState extends State<StoreView> {
  final TextEditingController _searchCtrl = TextEditingController();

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
        final List<GameEntry> games = widget.catalogService.filteredGames();

        return Padding(
          padding: const EdgeInsets.fromLTRB(32, 20, 32, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Anlik Arama Cubugu + Siralama + Sadece Indirilebilir
              Row(
                children: <Widget>[
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (String v) => widget.catalogService
                          .updateQuery(q.copyWith(searchText: v)),
                      decoration: InputDecoration(
                        hintText: 'Oyun ara... (isim, platform veya etiket)',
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
                  const SizedBox(width: 12),
                  FilterChip(
                    label: const Text('Sadece Indirilebilir'),
                    selected: q.onlyDownloadable,
                    onSelected: (bool v) => widget.catalogService
                        .updateQuery(q.copyWith(onlyDownloadable: v)),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Populer'),
                    selected: q.sortBy == StoreSortBy.popularity,
                    onSelected: (_) => widget.catalogService
                        .updateQuery(q.copyWith(sortBy: StoreSortBy.popularity)),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text('Yil'),
                    selected: q.sortBy == StoreSortBy.newestYear,
                    onSelected: (_) => widget.catalogService
                        .updateQuery(q.copyWith(sortBy: StoreSortBy.newestYear)),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text('A-Z'),
                    selected: q.sortBy == StoreSortBy.titleAsc,
                    onSelected: (_) => widget.catalogService
                        .updateQuery(q.copyWith(sortBy: StoreSortBy.titleAsc)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Platform filtre cipleri
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('Tum Platformlar'),
                        selected: q.platform == null,
                        onSelected: (_) => widget.catalogService
                            .updateQuery(q.copyWith(clearPlatform: true)),
                      ),
                    ),
                    for (final PlatformSpec p in PlatformCatalog.all)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(p.shortLabel),
                          selected: q.platform == p.platform,
                          onSelected: (_) => widget.catalogService
                              .updateQuery(q.copyWith(platform: p.platform)),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: games.isEmpty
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
                              'Arama terimini veya secili filtreleri degistirin.',
                              style: TextStyle(color: ExonColors.textSecondary),
                            ),
                            if (q.hasActiveFilters) ...<Widget>[
                              const SizedBox(height: 16),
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
                          maxCrossAxisExtent: 300,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                          childAspectRatio: 1.25,
                        ),
                        itemCount: games.length,
                        itemBuilder: (BuildContext context, int index) {
                          final GameEntry g = games[index];
                          final DownloadTask? dl =
                              widget.downloadManager.taskById(g.id);
                          final int accountSec = widget.profileService
                              .playSecondsForActiveProfile(g.id);
                          final int totalSec = widget.profileService
                              .totalPlaySecondsAcrossAllProfiles(g.id);
                          return _StoreGameCard(
                            game: g,
                            task: dl,
                            languageCode: widget.languageCode,
                            accountPlayText: formatPlayDuration(accountSec),
                            totalPlayText: formatPlayDuration(totalSec),
                            onDownload: g.isDownloadable
                                ? () => widget.downloadManager.enqueueGame(g)
                                : null,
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

class _StoreGameCard extends StatelessWidget {
  const _StoreGameCard({
    required this.game,
    required this.task,
    required this.languageCode,
    required this.accountPlayText,
    required this.totalPlayText,
    required this.onDownload,
  });

  final GameEntry game;
  final DownloadTask? task;
  final String languageCode;
  final String accountPlayText;
  final String totalPlayText;
  final VoidCallback? onDownload;

  @override
  Widget build(BuildContext context) {
    final PlatformSpec spec = PlatformCatalog.byPlatform(game.platform);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ExonColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ExonColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: ExonColors.bg1,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: ExonColors.line2),
                ),
                child: Text(
                  spec.shortLabel,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: ExonColors.accentText,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${game.genre} • ${game.year}',
                style: const TextStyle(fontSize: 12, color: ExonColors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            game.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: ExonColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Text(
              game.descriptionForLocale(languageCode),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: ExonColors.textSecondary),
            ),
          ),
          Text(
            'Bu Hesap: $accountPlayText  •  Toplam: $totalPlayText',
            style: const TextStyle(fontSize: 11, color: ExonColors.textMuted),
          ),
          const SizedBox(height: 8),
          if (task != null && task!.status != DownloadStatus.completed)
            LinearProgressIndicator(
              value: task!.progress,
              minHeight: 4,
              backgroundColor: ExonColors.line,
              valueColor: const AlwaysStoppedAnimation<Color>(ExonColors.warn),
            )
          else
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: game.isInstalled ? null : onDownload,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                child: Text(game.isInstalled ? 'Yuklu' : 'Indir ve Yukle'),
              ),
            ),
        ],
      ),
    );
  }
}
