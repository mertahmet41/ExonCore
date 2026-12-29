import 'roms_download.dart';
import 'widgets/exon_motion.dart';
import 'package:flutter/material.dart';
import '../services/app_settings_service.dart';

import '../models/download_task.dart';
import '../models/game.dart';
import '../models/platform_core.dart';
import '../models/profile.dart';
import '../services/core_manager.dart';
import '../services/download_manager.dart';
import '../services/profile_service.dart';
import '../services/store_catalog_service.dart';
import '../theme/exon_theme.dart';
import 'widgets/exon_art.dart';

/// Mockup'taki Oyunlar (Ana Ekran) ile birebir tasarim:
/// Tam ekran dinamik Hero Backdrop + vinyet, sol ustte secili oyun bilgisi ve
/// birincil aksiyon, alt kisimda yatay kayan 3:4 kapakli koleksiyon seritleri.
class GamesHomeView extends StatefulWidget {
  const GamesHomeView({
    super.key,
    this.preferences = const AppSettings(),
    this.onEditHome,
    required this.catalogService,
    required this.profileService,
    required this.downloadManager,
    required this.coreManager,
    required this.languageCode,
    required this.onLaunchGame,
    required this.onOpenDownloads,
    required this.onOpenSourcesSettings,
    required this.onOpenInLibrary,
  });

  final AppSettings preferences;
  final VoidCallback? onEditHome;
  final StoreCatalogService catalogService;
  final ProfileService profileService;
  final DownloadManager downloadManager;
  final CoreManager coreManager;
  final String languageCode;
  final ValueChanged<GameEntry> onLaunchGame;
  final VoidCallback onOpenDownloads;
  final VoidCallback onOpenSourcesSettings;
  final ValueChanged<String> onOpenInLibrary;

  @override
  State<GamesHomeView> createState() => _GamesHomeViewState();
}

class _GamesHomeViewState extends State<GamesHomeView> {
  String? _selectedGameId;
  List<_HomeRow>? _rows;
  void _invalidateRows() => _rows = null;
  @override
  void initState() {
    super.initState();
    widget.catalogService.addListener(_invalidateRows);
    widget.profileService.addListener(_invalidateRows);
  }

  @override
  void didUpdateWidget(covariant GamesHomeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preferences != widget.preferences) _invalidateRows();
    if (oldWidget.catalogService != widget.catalogService ||
        oldWidget.profileService != widget.profileService) {
      oldWidget.catalogService.removeListener(_invalidateRows);
      oldWidget.profileService.removeListener(_invalidateRows);
      widget.catalogService.addListener(_invalidateRows);
      widget.profileService.addListener(_invalidateRows);
      _invalidateRows();
    }
  }

  @override
  void dispose() {
    widget.catalogService.removeListener(_invalidateRows);
    widget.profileService.removeListener(_invalidateRows);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        widget.catalogService,
        widget.profileService,
        widget.downloadManager,
      ]),
      builder: (BuildContext context, Widget? _) {
        final all = widget.catalogService.visibleGames
            .where((g) =>
                g.isInstalled || !g.hasBrokenSource || canDownloadCard(g))
            .toList();
        if (all.isEmpty) {
          return _EmptyHomeState(
            onOpenSourcesSettings: widget.onOpenSourcesSettings,
          );
        }

        final profile = widget.profileService.activeProfile;
        final rows = _rows ??= _buildRows(all, profile);
        if (rows.isEmpty) {
          return Center(
              child: OutlinedButton.icon(
                  onPressed: widget.onEditHome,
                  icon: const Icon(Icons.tune),
                  label: const Text('Ana sayfayı düzenle')));
        }
        final GameEntry heroGame = rows.expand((row) => row.games).firstWhere(
              (GameEntry g) => g.id == _selectedGameId,
              orElse: () => rows.first.games.first,
            );
        widget.catalogService.artworkFor(heroGame);
        final PlatformSpec spec = PlatformCatalog.byPlatform(heroGame.platform);
        final DownloadTask? dl =
            cardTask(widget.downloadManager, heroGame, widget.catalogService);

        final int accountSec =
            widget.profileService.playSecondsForActiveProfile(heroGame.id);
        final lastPlayed = profile?.gameStats[heroGame.id]?.lastPlayedAt;
        final bool isFav = profile?.gameStats[heroGame.id]?.isFavorite == true;

        final compact = MediaQuery.sizeOf(context).width < 700;
        final inset = compact ? 16.0 : 48.0;
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Tam ekran yumusak gecisli dinamik Hero arka plani
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 800),
              switchInCurve: const Cubic(.2, .7, .2, 1),
              switchOutCurve: const Cubic(.2, .7, .2, 1),
              child: TweenAnimationBuilder<double>(
                key: ValueKey<String>(heroGame.id),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(seconds: 6),
                tween: Tween(begin: 1.04, end: 1),
                builder: (_, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: ExonHeroBackdrop(game: heroGame),
              ),
            ),
            CustomScrollView(
              slivers: [
                // Ust Hero bilgi alani (mockup #hero-info ile birebir)
                SliverToBoxAdapter(
                    child: ExonEntrance(
                  key: ValueKey(heroGame.id),
                  duration: const Duration(milliseconds: 450),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                        inset, compact ? 16 : 36, inset, compact ? 12 : 20),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              ExonBadge(label: spec.shortLabel),
                              ExonBadge(
                                label: '${heroGame.genre} • ${heroGame.year}',
                                soft: true,
                              ),
                              FutureBuilder<bool>(
                                future: widget.coreManager
                                    .isCoreInstalled(heroGame.platform),
                                builder:
                                    (BuildContext _, AsyncSnapshot<bool> s) {
                                  final bool ready = s.data ?? false;
                                  return ExonStatusPill(
                                    label: ready
                                        ? 'Çekirdek Hazır'
                                        : 'Otomatik İndirilecek',
                                    tone: ready ? PillTone.ok : PillTone.warn,
                                  );
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            heroGame.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: compact ? 32 : 48,
                              height: 1.04,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.9,
                              color: ExonColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 20,
                            runSpacing: 6,
                            children: <Widget>[
                              _HeroMetaItem(
                                icon: Icons.schedule,
                                text:
                                    'Son oynama: ${lastPlayedLabel(lastPlayed)}',
                              ),
                              _HeroMetaItem(
                                icon: Icons.sports_esports,
                                text: formatPlayDuration(accountSec),
                              ),
                              _HeroMetaItem(
                                icon: Icons.folder_outlined,
                                text: '/roms/${spec.dirName}/',
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            heroGame.descriptionForLocale(widget.languageCode),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              height: 1.5,
                              color: ExonColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: <Widget>[
                              if (heroGame.isInstalled)
                                ElevatedButton.icon(
                                  onPressed: () =>
                                      widget.onLaunchGame(heroGame),
                                  icon: const Icon(Icons.play_arrow, size: 20),
                                  label: const Text('Oyna'),
                                )
                              else if (dl != null &&
                                  dl.status != DownloadStatus.completed &&
                                  dl.status != DownloadStatus.failed)
                                OutlinedButton.icon(
                                  onPressed: widget.onOpenDownloads,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: ExonColors.warn,
                                    side: const BorderSide(
                                        color: ExonColors.warn),
                                  ),
                                  icon: const Icon(Icons.downloading, size: 18),
                                  label: Text(
                                    'İndiriliyor (%${(dl.progress * 100).round()})',
                                  ),
                                )
                              else
                                ElevatedButton.icon(
                                  onPressed: canDownloadCard(heroGame)
                                      ? () => downloadCard(
                                          context,
                                          heroGame,
                                          widget.downloadManager,
                                          widget.catalogService,
                                          widget.onOpenDownloads)
                                      : null,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: ExonColors.textPrimary,
                                    foregroundColor: ExonColors.bg0,
                                  ),
                                  icon: const Icon(Icons.download, size: 18),
                                  label: const Text('Yükle'),
                                ),
                              OutlinedButton(
                                onPressed: () => widget.profileService
                                    .toggleFavorite(heroGame.id),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: isFav
                                      ? ExonColors.warn
                                      : ExonColors.textPrimary,
                                ),
                                child: Icon(
                                  isFav ? Icons.star : Icons.star_border,
                                  size: 20,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () =>
                                    widget.onOpenInLibrary(heroGame.id),
                                icon: const Icon(Icons.library_books_outlined,
                                    size: 18),
                                label: const Text('Kütüphanede Göster'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                )),
                // Yatay koleksiyon seritleri (mockup .rows / .row-track)
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 24),
                  sliver: SliverList.builder(
                    itemCount: rows.length,
                    itemBuilder: (BuildContext context, int rIdx) {
                      final _HomeRow row = rows[rIdx];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Padding(
                            padding: EdgeInsets.fromLTRB(inset, 6, inset, 0),
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                Text(
                                  row.title,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: ExonColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${row.games.length}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: ExonColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            height: 274,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding:
                                  EdgeInsets.fromLTRB(inset, 16, inset, 24),
                              itemCount: row.games.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 16),
                              itemBuilder: (BuildContext context, int i) {
                                final GameEntry g = row.games[i];
                                widget.catalogService.artworkFor(g);
                                final bool sel = g.id == heroGame.id;
                                final DownloadTask? q = cardTask(
                                    widget.downloadManager,
                                    g,
                                    widget.catalogService);
                                return _GamePosterCard(
                                  game: g,
                                  selected: sel,
                                  autofocus: rIdx == 0 && i == 0,
                                  downloadTask: q,
                                  onFocus: () =>
                                      setState(() => _selectedGameId = g.id),
                                  onTap: () {
                                    if (sel) {
                                      if (g.isInstalled) {
                                        widget.onLaunchGame(g);
                                      } else if (canDownloadCard(g)) {
                                        downloadCard(
                                            context,
                                            g,
                                            widget.downloadManager,
                                            widget.catalogService,
                                            widget.onOpenDownloads);
                                      }
                                    } else {
                                      setState(() => _selectedGameId = g.id);
                                    }
                                  },
                                );
                              },
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  List<_HomeRow> _buildRows(List<GameEntry> all, UserProfile? profile) {
    final List<_HomeRow> out = <_HomeRow>[];
    final sorted = all.toList()
      ..sort((a, b) {
        if (a.isInstalled != b.isInstalled) return a.isInstalled ? -1 : 1;
        return a.title.compareTo(b.title);
      });
    final seen = <String>{};
    for (final key in widget.preferences.homeRows) {
      final candidates = sorted
          .where((g) => switch (key) {
                'recent' => profile?.gameStats[g.id]?.lastPlayedAt != null,
                'favorites' => profile?.gameStats[g.id]?.isFavorite == true,
                'installed' => g.isInstalled,
                'arcade' => g.platform == ExonPlatform.arcade ||
                    g.platform == ExonPlatform.atari,
                'portable' => g.platform == ExonPlatform.gba ||
                    g.platform == ExonPlatform.psp,
                'catalog' => true,
                _ => false
              })
          .toList();
      if (key == 'recent') {
        candidates.sort((a, b) => profile!.gameStats[b.id]!.lastPlayedAt!
            .compareTo(profile.gameStats[a.id]!.lastPlayedAt!));
      }
      final games = candidates
          .where(
              (g) => seen.add(StoreCatalogService.canonicalTitleKey(g.title)))
          .take(widget.preferences.homeLimit)
          .toList();
      if (games.isNotEmpty) out.add(_HomeRow(homeLabels[key]!, games));
    }
    return out;
  }
}

class _HomeRow {
  const _HomeRow(this.title, this.games);
  final String title;
  final List<GameEntry> games;
}

class _HeroMetaItem extends StatelessWidget {
  const _HeroMetaItem({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 15, color: ExonColors.textSecondary),
        const SizedBox(width: 6),
        Flexible(
            child: Text(text,
                style: const TextStyle(
                    fontSize: 13, color: ExonColors.textSecondary))),
      ],
    );
  }
}

class _GamePosterCard extends StatefulWidget {
  const _GamePosterCard({
    required this.game,
    required this.selected,
    required this.downloadTask,
    required this.onFocus,
    required this.onTap,
    this.autofocus = false,
  });

  final GameEntry game;
  final bool selected;
  final DownloadTask? downloadTask;
  final VoidCallback onFocus;
  final VoidCallback onTap;
  final bool autofocus;

  @override
  State<_GamePosterCard> createState() => _GamePosterCardState();
}

class _GamePosterCardState extends State<_GamePosterCard> {
  @override
  Widget build(BuildContext context) {
    final bool active = widget.selected;
    return FocusableActionDetector(
      autofocus: widget.autofocus,
      onFocusChange: (v) {
        if (v) widget.onFocus();
      },
      onShowHoverHighlight: (bool v) {
        if (v) widget.onFocus();
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap();
            return null;
          },
        ),
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: active ? 1.08 : 1.0,
          duration: const Duration(milliseconds: 180),
          curve: const Cubic(.2, .7, .2, 1),
          child: SizedBox(
            width: 156,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: active
                            ? ExonColors.accent
                            : const Color(0x14FFFFFF),
                        width: active ? 2.5 : 1,
                      ),
                      boxShadow: active
                          ? const <BoxShadow>[
                              BoxShadow(
                                color: ExonColors.accentRing,
                                blurRadius: 0,
                                spreadRadius: 5,
                              ),
                              BoxShadow(
                                color: Color(0xA6000000),
                                blurRadius: 44,
                                offset: Offset(0, 22),
                              ),
                            ]
                          : const <BoxShadow>[
                              BoxShadow(
                                color: Color(0x73000000),
                                blurRadius: 16,
                                offset: Offset(0, 8),
                              ),
                            ],
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        ExonGameCover(game: widget.game),
                        Positioned(
                          top: 7,
                          right: 7,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: const Color(0xCC0D0F12),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: ExonColors.line2),
                            ),
                            child: Icon(
                              widget.game.isInstalled
                                  ? Icons.check
                                  : Icons.download,
                              size: 13,
                              color: widget.game.isInstalled
                                  ? ExonColors.ok
                                  : widget.downloadTask != null
                                      ? ExonColors.warn
                                      : ExonColors.textSecondary,
                            ),
                          ),
                        ),
                        if (widget.downloadTask != null &&
                            widget.downloadTask!.status !=
                                DownloadStatus.completed)
                          Positioned(
                            left: 8,
                            right: 8,
                            bottom: 8,
                            child: DownloadStripes(
                                progress: widget.downloadTask!.status ==
                                        DownloadStatus.downloading
                                    ? widget.downloadTask!.progress
                                    : 0,
                                child: LinearProgressIndicator(
                                  value: widget.downloadTask!.progress,
                                  minHeight: 4,
                                  backgroundColor: ExonColors.line,
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                    ExonColors.warn,
                                  ),
                                )),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.game.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.25,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    color: active
                        ? ExonColors.textPrimary
                        : ExonColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyHomeState extends StatelessWidget {
  const _EmptyHomeState({required this.onOpenSourcesSettings});
  final VoidCallback onOpenSourcesSettings;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
          child: Container(
        constraints: const BoxConstraints(maxWidth: 540),
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: ExonColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: ExonColors.line),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const ExonLogoMark(size: 44),
            const SizedBox(height: 18),
            const Text(
              'Henüz ROM Kaynağı Eklenmedi',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: ExonColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Ayarlar > ROM Kaynakları bölümünden bir ROM indirme sitesi, Archive.org koleksiyonu veya JSON katalog URL adresi ekleyin. Eklediğiniz kaynaklardaki oyunlar doğrudan Mağaza aramasında ve burada görünecektir.',
              textAlign: TextAlign.center,
              style: TextStyle(color: ExonColors.textSecondary, height: 1.55),
            ),
            const SizedBox(height: 22),
            ElevatedButton.icon(
              onPressed: onOpenSourcesSettings,
              icon: const Icon(Icons.link, size: 18),
              label: const Text('Ayarlar > ROM Kaynağı Ekle'),
            ),
          ],
        ),
      )),
    );
  }
}
