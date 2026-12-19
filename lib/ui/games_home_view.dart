import 'dart:io';

import 'package:flutter/material.dart';

import '../models/download_task.dart';
import '../models/game.dart';
import '../models/platform_core.dart';
import '../models/profile.dart';
import '../services/download_manager.dart';
import '../services/profile_service.dart';
import '../services/store_catalog_service.dart';
import '../theme/exon_theme.dart';

/// Oyunlar (Ana Ekran): Dinamik Hero + preview.mp4 video onizleme hazirligi
/// (video yoksa/cevrimdisiysa akici hero gorseline duser) ve yatay koleksiyon seritleri.
class GamesHomeView extends StatefulWidget {
  const GamesHomeView({
    super.key,
    required this.catalogService,
    required this.profileService,
    required this.downloadManager,
    required this.languageCode,
    required this.onLaunchGame,
    required this.onOpenDownloads,
  });

  final StoreCatalogService catalogService;
  final ProfileService profileService;
  final DownloadManager downloadManager;
  final String languageCode;
  final ValueChanged<GameEntry> onLaunchGame;
  final VoidCallback onOpenDownloads;

  @override
  State<GamesHomeView> createState() => _GamesHomeViewState();
}

class _GamesHomeViewState extends State<GamesHomeView> {
  String? _selectedGameId;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        widget.catalogService,
        widget.profileService,
        widget.downloadManager,
      ]),
      builder: (BuildContext context, Widget? _) {
        final List<GameEntry> all = widget.catalogService.allGames;
        if (all.isEmpty) {
          return const Center(
            child: Text(
              'Kutuphanenizde henuz oyun yok. Magaza sekmesinden oyun ekleyebilirsiniz.',
              style: TextStyle(color: ExonColors.textSecondary),
            ),
          );
        }

        final GameEntry heroGame = all.firstWhere(
          (GameEntry g) => g.id == _selectedGameId,
          orElse: () => all.first,
        );
        final PlatformSpec spec = PlatformCatalog.byPlatform(heroGame.platform);
        final DownloadTask? dl = widget.downloadManager.taskById(heroGame.id);
        final int accountSec =
            widget.profileService.playSecondsForActiveProfile(heroGame.id);
        final int totalSec =
            widget.profileService.totalPlaySecondsAcrossAllProfiles(heroGame.id);
        final bool hasVideoPreview = heroGame.media.localVideoPath != null &&
            File(heroGame.media.localVideoPath!).existsSync();

        return Column(
          children: <Widget>[
            // Dinamik Hero / Video Onizleme Alani
            Container(
              height: 290,
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    ExonColors.bg1,
                    ExonColors.surface,
                    ExonColors.bg0,
                  ],
                ),
                border: const Border(bottom: BorderSide(color: ExonColors.line)),
              ),
              child: Stack(
                children: <Widget>[
                  if (heroGame.media.localHeroPath != null &&
                      File(heroGame.media.localHeroPath!).existsSync())
                    Positioned.fill(
                      child: Opacity(
                        opacity: 0.32,
                        child: Image.file(
                          File(heroGame.media.localHeroPath!),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(36, 28, 36, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            _TagBadge(label: spec.shortLabel, accent: true),
                            const SizedBox(width: 8),
                            _TagBadge(
                                label: '${heroGame.genre} • ${heroGame.year}'),
                            const SizedBox(width: 8),
                            _TagBadge(
                              label: hasVideoPreview
                                  ? 'Video Onizleme Hazir (Sessiz)'
                                  : 'Hero Gorsel Modu',
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          heroGame.title,
                          style: Theme.of(context).textTheme.displaySmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Bu Hesap: ${formatPlayDuration(accountSec)}   •   Toplam Sure: ${formatPlayDuration(totalSec)}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: ExonColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: 620,
                          child: Text(
                            heroGame.descriptionForLocale(widget.languageCode),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              color: ExonColors.textSecondary,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Row(
                          children: <Widget>[
                            if (heroGame.isInstalled)
                              ElevatedButton.icon(
                                onPressed: () => widget.onLaunchGame(heroGame),
                                icon: const Icon(Icons.play_arrow, size: 20),
                                label: const Text('Oyna'),
                              )
                            else if (dl != null &&
                                dl.status != DownloadStatus.completed)
                              OutlinedButton.icon(
                                onPressed: widget.onOpenDownloads,
                                icon: const Icon(Icons.downloading, size: 18),
                                label: Text(
                                    'Indiriliyor (%${(dl.progress * 100).round()})'),
                              )
                            else
                              ElevatedButton.icon(
                                onPressed: heroGame.isDownloadable
                                    ? () => widget.downloadManager
                                        .enqueueGame(heroGame)
                                    : null,
                                icon: const Icon(Icons.download, size: 18),
                                label: const Text('Yukle'),
                              ),
                            const SizedBox(width: 12),
                            OutlinedButton.icon(
                              onPressed: () => widget.profileService
                                  .toggleFavorite(heroGame.id),
                              icon: Icon(
                                widget.profileService.activeProfile
                                            ?.gameStats[heroGame.id]
                                            ?.isFavorite ==
                                        true
                                    ? Icons.star
                                    : Icons.star_border,
                                size: 18,
                              ),
                              label: const Text('Favori'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Yatay Koleksiyon Seridi
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(36, 20, 36, 24),
                children: <Widget>[
                  const Text(
                    'Kutuphanendeki ve Vitrindeki Oyunlar',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: ExonColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 196,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: all.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 14),
                      itemBuilder: (BuildContext context, int index) {
                        final GameEntry g = all[index];
                        final bool selected = g.id == heroGame.id;
                        final PlatformSpec ps =
                            PlatformCatalog.byPlatform(g.platform);
                        return Focus(
                          onFocusChange: (bool hasFocus) {
                            if (hasFocus) {
                              setState(() => _selectedGameId = g.id);
                            }
                          },
                          child: InkWell(
                            onTap: () {
                              if (selected && g.isInstalled) {
                                widget.onLaunchGame(g);
                              } else {
                                setState(() => _selectedGameId = g.id);
                              }
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              width: 148,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: selected
                                    ? ExonColors.surface2
                                    : ExonColors.surface,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: selected
                                      ? ExonColors.accent
                                      : ExonColors.line,
                                  width: selected ? 2 : 1,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    ps.shortLabel,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: ExonColors.accentText,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    g.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: ExonColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    g.isInstalled ? 'Yuklu' : 'Indirilebilir',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: g.isInstalled
                                          ? ExonColors.ok
                                          : ExonColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TagBadge extends StatelessWidget {
  const _TagBadge({required this.label, this.accent = false});
  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: accent ? ExonColors.accentSoft : ExonColors.bg1,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: accent ? ExonColors.accent : ExonColors.line2,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: accent ? ExonColors.accentText : ExonColors.textSecondary,
        ),
      ),
    );
  }
}
