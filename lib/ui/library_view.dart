import '../services/game_visibility.dart';
import 'roms_download.dart';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:flutter/material.dart';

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

enum _LibFilter { all, installed, downloading, favorites }

/// Mockup Steam Kutuphanesi (.lib) ile birebir bolunmus gorunum.
class LibraryView extends StatefulWidget {
  const LibraryView({
    super.key,
    required this.catalogService,
    required this.profileService,
    required this.downloadManager,
    required this.coreManager,
    required this.languageCode,
    required this.onLaunchGame,
    required this.onOpenDownloads,
    this.initialSelectedGameId,
    this.initialPlatformFilter,
  });

  final StoreCatalogService catalogService;
  final ProfileService profileService;
  final DownloadManager downloadManager;
  final CoreManager coreManager;
  final String languageCode;
  final ValueChanged<GameEntry> onLaunchGame;
  final VoidCallback onOpenDownloads;
  final String? initialSelectedGameId;
  final ExonPlatform? initialPlatformFilter;

  @override
  State<LibraryView> createState() => _LibraryViewState();
}

class _LibraryViewState extends State<LibraryView> {
  final TextEditingController _searchCtrl = TextEditingController();
  _LibFilter _filter = _LibFilter.all;
  String? _selectedId;
  ExonPlatform? _platformFilter;
  final Set<ExonPlatform> _collapsed = <ExonPlatform>{};

  @override
  void initState() {
    super.initState();
    _selectedId = widget.initialSelectedGameId;
    _platformFilter = widget.initialPlatformFilter;
  }

  @override
  void didUpdateWidget(covariant LibraryView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSelectedGameId != null &&
        widget.initialSelectedGameId != oldWidget.initialSelectedGameId) {
      _selectedId = widget.initialSelectedGameId;
    }
    if (widget.initialPlatformFilter != oldWidget.initialPlatformFilter) {
      _platformFilter = widget.initialPlatformFilter;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _fmtSize(int bytes) {
    if (bytes <= 0) return 'Bilinmiyor';
    final double mb = bytes / (1024 * 1024);
    if (mb < 1) return '${(bytes / 1024).round()} KB';
    if (mb < 1024) return '${mb.toStringAsFixed(1)} MB';
    return '${(mb / 1024).toStringAsFixed(2)} GB';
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
        final String needle = _searchCtrl.text.trim().toLowerCase();
        final UserProfile? active = widget.profileService.activeProfile;
        final List<GameEntry> all = widget.catalogService.visibleGames;

        final List<GameEntry> items = all.where((GameEntry g) {
          if (_platformFilter != null && g.platform != _platformFilter) {
            return false;
          }
          if (_filter == _LibFilter.installed && !g.isInstalled) return false;
          if (_filter == _LibFilter.downloading &&
              cardTask(widget.downloadManager, g, widget.catalogService) ==
                  null) {
            return false;
          }
          if (_filter == _LibFilter.favorites &&
              active?.gameStats[g.id]?.isFavorite != true) {
            return false;
          }
          if (needle.isNotEmpty && !g.title.toLowerCase().contains(needle)) {
            return false;
          }
          return true;
        }).toList()
          ..sort((GameEntry a, GameEntry b) => a.title.compareTo(b.title));

        final GameEntry? selected = items.isEmpty
            ? null
            : items.firstWhere(
                (GameEntry g) => g.id == _selectedId,
                orElse: () => items.first,
              );

        if (selected != null) widget.catalogService.artworkFor(selected);
        final hiddenTasks = {
          for (final g in widget.catalogService.allGames)
            if (!widget.catalogService.isVisible(g))
              cardTask(widget.downloadManager, g, widget.catalogService)?.id ??
                  g.id
        };
        final List<DownloadTask> activeQueue = widget.downloadManager.queue
            .where((DownloadTask t) =>
                t.status != DownloadStatus.completed &&
                !hiddenTasks.contains(t.id) &&
                !GameVisibility.explicit(t.title))
            .toList();

        final compact = MediaQuery.sizeOf(context).width < 800;
        final showDetail =
            !compact || (_selectedId != null && selected != null);
        return Row(
          children: <Widget>[
            // Sol Panel (mockup .lib-side, 312px)
            if (!compact || !showDetail)
              Container(
                width: compact ? MediaQuery.sizeOf(context).width : 312,
                decoration: const BoxDecoration(
                  color: ExonColors.bg1,
                  border: Border(right: BorderSide(color: ExonColors.line)),
                ),
                child: Column(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                      child: Column(
                        children: <Widget>[
                          TextField(
                            controller: _searchCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              hintText: 'Kütüphanede ara',
                              prefixIcon: Icon(Icons.search, size: 18),
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 10),
                          GridView.count(
                            crossAxisCount: 2,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            mainAxisSpacing: 6,
                            crossAxisSpacing: 6,
                            childAspectRatio: 3.8,
                            children: <Widget>[
                              _filterTile('Tümü', all.length, _LibFilter.all),
                              _filterTile(
                                'Yüklü',
                                all
                                    .where((GameEntry g) => g.isInstalled)
                                    .length,
                                _LibFilter.installed,
                              ),
                              _filterTile(
                                'İndirilen',
                                activeQueue.length,
                                _LibFilter.downloading,
                              ),
                              _filterTile(
                                'Favoriler',
                                all
                                    .where((GameEntry g) =>
                                        active?.gameStats[g.id]?.isFavorite ==
                                        true)
                                    .length,
                                _LibFilter.favorites,
                              ),
                            ],
                          ),
                          if (_platformFilter != null) ...<Widget>[
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: InputChip(
                                label: Text(
                                  'Platform: ${PlatformCatalog.byPlatform(_platformFilter!).name}',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                onDeleted: () =>
                                    setState(() => _platformFilter = null),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: items.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(20),
                                child: Text(
                                  'Eşleşen oyun bulunamadı.',
                                  style: TextStyle(color: ExonColors.textMuted),
                                ),
                              ),
                            )
                          : ListView(
                              padding: const EdgeInsets.all(8),
                              children: <Widget>[
                                for (final PlatformSpec spec
                                    in PlatformCatalog.all)
                                  ..._buildPlatformGroup(spec, items, selected),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            // Sag Detay + Alt Indirme Seridi
            if (showDetail)
              Expanded(
                child: Column(
                  children: <Widget>[
                    if (compact)
                      Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                              onPressed: () =>
                                  setState(() => _selectedId = null),
                              icon: const Icon(Icons.arrow_back),
                              label: const Text('Kütüphane'))),
                    Expanded(
                      child: selected == null
                          ? const Center(
                              child: Text(
                                'Kütüphanenizde görüntülenecek oyun yok.',
                                style:
                                    TextStyle(color: ExonColors.textSecondary),
                              ),
                            )
                          : _buildDetail(context, selected, active),
                    ),
                    if (activeQueue.isNotEmpty)
                      _LibDownloadStrip(
                        task: activeQueue.first,
                        queueCount: activeQueue.length,
                        onOpenDrawer: widget.onOpenDownloads,
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  List<Widget> _buildPlatformGroup(
    PlatformSpec spec,
    List<GameEntry> allItems,
    GameEntry? selected,
  ) {
    final List<GameEntry> group =
        allItems.where((GameEntry g) => g.platform == spec.platform).toList();
    if (group.isEmpty) return const <Widget>[];
    final bool closed = _collapsed.contains(spec.platform);
    final List<GameEntry> capped =
        group.length > 80 ? group.sublist(0, 80) : group;

    return <Widget>[
      InkWell(
        onTap: () => setState(() {
          if (closed) {
            _collapsed.remove(spec.platform);
          } else {
            _collapsed.add(spec.platform);
          }
        }),
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
            children: <Widget>[
              Icon(
                closed ? Icons.chevron_right : Icons.expand_more,
                size: 16,
                color: ExonColors.textMuted,
              ),
              const SizedBox(width: 6),
              Text(
                spec.name.toUpperCase(),
                style: const TextStyle(
                  fontSize: 10.5,
                  letterSpacing: 1.3,
                  fontWeight: FontWeight.w700,
                  color: ExonColors.textMuted,
                ),
              ),
              const Spacer(),
              Text(
                '${group.length}',
                style: const TextStyle(
                  fontSize: 11,
                  color: ExonColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
      if (!closed)
        for (final GameEntry g in capped)
          InkWell(
            onTap: () => setState(() => _selectedId = g.id),
            borderRadius: BorderRadius.circular(4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: selected?.id == g.id
                    ? ExonColors.surface2
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 24,
                    height: 32,
                    child: ExonGameCover(game: g, compact: true),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      g.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: selected?.id == g.id
                            ? ExonColors.textPrimary
                            : g.isInstalled
                                ? ExonColors.textSecondary
                                : ExonColors.textMuted,
                      ),
                    ),
                  ),
                  if (g.isInstalled)
                    const Text(
                      'Yüklü',
                      style: TextStyle(fontSize: 11, color: ExonColors.ok),
                    ),
                ],
              ),
            ),
          ),
    ];
  }

  Widget _filterTile(String label, int count, _LibFilter value) {
    final bool active = _filter == value;
    return InkWell(
      onTap: () => setState(() => _filter = value),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active ? ExonColors.accentSoft : ExonColors.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: active ? ExonColors.accent : ExonColors.line,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(
                child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color:
                    active ? ExonColors.textPrimary : ExonColors.textSecondary,
              ),
            )),
            Text(
              '$count',
              style: const TextStyle(fontSize: 11, color: ExonColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _saveRow(File save) {
    final image = File(p.setExtension(save.path, '.png'));
    final stamp = save.lastModifiedSync().toLocal();
    return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: ExonColors.bg1,
            border: Border.all(color: ExonColors.line),
            borderRadius: BorderRadius.circular(6)),
        child: Row(children: [
          if (image.existsSync())
            Image.file(image,
                width: 72,
                height: 48,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(Icons.save_outlined)),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(
                    'Slot ${p.basenameWithoutExtension(save.path).split('_').last}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                    '${stamp.day}.${stamp.month}.${stamp.year} • ${stamp.hour}:${stamp.minute.toString().padLeft(2, '0')}',
                    style: const TextStyle(
                        fontSize: 12, color: ExonColors.textSecondary))
              ]))
        ]));
  }

  Future<void> _deleteGame(GameEntry game) async {
    final ok = await showExonDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Oyun dosyasını sil?'),
                content: Text(
                    '${game.title} için aşağıdaki dosya silinecek. Kayıtlar, profil ve varsa ek disk parçaları korunur.\n\n${game.localRomPath}'),
                actions: [
                  TextButton(
                      autofocus: true,
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Vazgeç')),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Dosyayı sil',
                          style: TextStyle(color: ExonColors.err)))
                ]));
    if (ok != true || !mounted) return;
    try {
      final manager = widget.downloadManager;
      await widget.catalogService.uninstall(game);
      if (manager.taskById(game.id) != null) await manager.cancel(game.id);
      if (!mounted) return;
      setState(() => _selectedId = null);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Oyun kaldırıldı. Kayıtların korundu.')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Kaldırılamadı: $error')));
      }
    }
  }

  Widget _buildDetail(
    BuildContext context,
    GameEntry g,
    UserProfile? activeProfile,
  ) {
    final PlatformSpec spec = PlatformCatalog.byPlatform(g.platform);
    final DownloadTask? dl =
        cardTask(widget.downloadManager, g, widget.catalogService);
    final bool activeDl = dl != null &&
        dl.status != DownloadStatus.completed &&
        dl.status != DownloadStatus.failed;
    final int accountSec =
        widget.profileService.playSecondsForActiveProfile(g.id);
    final int totalSec =
        widget.profileService.totalPlaySecondsAcrossAllProfiles(g.id);
    final saves = widget.catalogService
        .saveSlots(activeProfile?.id ?? 'default_profile', g);
    final narrow = MediaQuery.sizeOf(context).width < 1000;
    final bool isFav = activeProfile?.gameStats[g.id]?.isFavorite == true;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Genis Hero Banner (mockup .ld-banner, 20rem)
          SizedBox(
            height: MediaQuery.sizeOf(context).width < 800 ? 220 : 320,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                ExonHeroBackdrop(game: g, showMask: false),
                const DecoratedBox(
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            stops: [
                      .02,
                      .55,
                      1
                    ],
                            colors: [
                      Color(0xff0d0f12),
                      Color(0x590d0f12),
                      Color(0x1a0d0f12)
                    ]))),
                Positioned(
                  left: 36,
                  right: 36,
                  bottom: 22,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          ExonBadge(label: spec.shortLabel),
                          ExonBadge(label: spec.name, soft: true),
                          FutureBuilder<bool>(
                            future:
                                widget.coreManager.isCoreInstalled(g.platform),
                            builder: (BuildContext _, AsyncSnapshot<bool> s) {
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
                      const SizedBox(height: 10),
                      Text(
                        g.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize:
                              MediaQuery.sizeOf(context).width < 800 ? 26 : 40,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                          color: ExonColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Aksiyon Bari (mockup .ld-actionbar)
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
                horizontal: narrow ? 16 : 36, vertical: 18),
            decoration: const BoxDecoration(
              color: ExonColors.bg1,
              border: Border(
                top: BorderSide(color: ExonColors.line),
                bottom: BorderSide(color: ExonColors.line),
              ),
            ),
            child: Wrap(
              spacing: 20,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                if (g.isInstalled)
                  ElevatedButton.icon(
                    onPressed: () => widget.onLaunchGame(g),
                    icon: const Icon(Icons.play_arrow, size: 20),
                    label: const Text('Oyna'),
                  )
                else if (activeDl)
                  OutlinedButton.icon(
                    onPressed: widget.onOpenDownloads,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ExonColors.warn,
                      side: const BorderSide(color: ExonColors.warn),
                    ),
                    icon: const Icon(Icons.downloading, size: 18),
                    label: Text(
                      'İndiriliyor (%${(dl.progress * 100).round()})',
                    ),
                  )
                else
                  ElevatedButton.icon(
                    onPressed: canDownloadCard(g)
                        ? () => downloadCard(context, g, widget.downloadManager,
                            widget.catalogService, widget.onOpenDownloads)
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ExonColors.textPrimary,
                      foregroundColor: ExonColors.bg0,
                    ),
                    icon: const Icon(Icons.download, size: 18),
                    label: const Text('Yükle'),
                  ),
                _ActionStat('OYNAMA SÜRESİ', formatPlayDuration(accountSec)),
                _ActionStat(
                    'SON OYNAMA',
                    lastPlayedLabel(
                        activeProfile?.gameStats[g.id]?.lastPlayedAt)),
                _ActionStat('TOPLAM SÜRE', formatPlayDuration(totalSec)),
                _ActionStat('BOYUT', _fmtSize(g.sizeBytes)),
                OutlinedButton.icon(
                  onPressed: () => widget.profileService.toggleFavorite(g.id),
                  style: OutlinedButton.styleFrom(
                    foregroundColor:
                        isFav ? ExonColors.warn : ExonColors.textPrimary,
                  ),
                  icon: Icon(isFav ? Icons.star : Icons.star_border, size: 18),
                  label: Text(isFav ? 'Favoride' : 'Favori'),
                ),
                OutlinedButton.icon(
                    icon: const Icon(Icons.visibility_off_outlined, size: 18),
                    label: const Text('Kütüphanede gizle'),
                    onPressed: () {
                      final catalog = widget.catalogService;
                      setState(() => _selectedId = null);
                      catalog.setHidden(g.id, true);
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content:
                              const Text('Oyun gizlendi. Dosyaların korundu.'),
                          action: SnackBarAction(
                              label: 'Geri al',
                              onPressed: () =>
                                  catalog.setHidden(g.id, false))));
                    }),
                if (g.isInstalled && !activeDl)
                  OutlinedButton.icon(
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Oyunu sil'),
                      onPressed: () => _deleteGame(g)),
              ],
            ),
          ),
          // 2 Sutunlu Bilgi ve Save State Panelleri (mockup .ld-body)
          Padding(
            padding:
                EdgeInsets.fromLTRB(narrow ? 16 : 36, 24, narrow ? 16 : 36, 36),
            child: Flex(
              direction: narrow ? Axis.vertical : Axis.horizontal,
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Flexible(
                  fit: narrow ? FlexFit.loose : FlexFit.tight,
                  flex: 13,
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: ExonColors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: ExonColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'OYUN BİLGİSİ',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.6,
                            fontWeight: FontWeight.w700,
                            color: ExonColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 28,
                          runSpacing: 14,
                          children: <Widget>[
                            _ActionStat('PLATFORM', spec.name),
                            _ActionStat('ÇEKİRDEK', spec.coreDisplayName),
                            _ActionStat('TÜR / YIL', '${g.genre} • ${g.year}'),
                            _ActionStat('KAYNAK', g.developer),
                          ],
                        ),
                        const Divider(height: 28),
                        Text(
                          g.descriptionForLocale(widget.languageCode),
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.6,
                            color: ExonColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          '/roms/${spec.dirName}/${g.isInstalled && g.localRomPath != null ? p.basename(g.localRomPath!) : g.fileName}',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            color: ExonColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 24, height: 16),
                Flexible(
                  fit: narrow ? FlexFit.loose : FlexFit.tight,
                  flex: 9,
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: ExonColors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: ExonColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'KAYITLAR (SAVE STATE)',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.6,
                            fontWeight: FontWeight.w700,
                            color: ExonColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${activeProfile?.displayName ?? 'Varsayılan'} • ${saves.length} hızlı kayıt',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: ExonColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        for (final save in saves) _saveRow(save),
                        if (saves.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: ExonColors.bg1,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: ExonColors.line),
                            ),
                            child: const Text(
                              'Oyun içindeyken Esc > Hızlı Kaydet (Slot 1) ile anlık kayıt alabilirsiniz.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: ExonColors.textMuted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionStat extends StatelessWidget {
  const _ActionStat(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w700,
            color: ExonColors.textMuted,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: ExonColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _LibDownloadStrip extends StatelessWidget {
  const _LibDownloadStrip({
    required this.task,
    required this.queueCount,
    required this.onOpenDrawer,
  });

  final DownloadTask task;
  final int queueCount;
  final VoidCallback onOpenDrawer;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: const BoxDecoration(
        color: ExonColors.bg1,
        border: Border(top: BorderSide(color: ExonColors.line)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.download, size: 16, color: ExonColors.warn),
          const SizedBox(width: 8),
          Expanded(
              child: Text(
            task.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: ExonColors.textPrimary,
            ),
          )),
          const SizedBox(width: 16),
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: LinearProgressIndicator(
                value: task.progress,
                minHeight: 5,
                backgroundColor: ExonColors.line,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(ExonColors.warn),
              ),
            ),
          ),
          const SizedBox(width: 14),
          if (MediaQuery.sizeOf(context).width > 1000)
            Text(
              task.status == DownloadStatus.failed
                  ? 'Hata'
                  : '%${(task.progress * 100).round()} • ${task.speedMbPerSec.toStringAsFixed(1)} MB/sn',
              style: const TextStyle(
                  fontSize: 12, color: ExonColors.textSecondary),
            ),
          OutlinedButton(
            onPressed: onOpenDrawer,
            child: Text('Kuyruğu Aç ($queueCount)'),
          ),
        ],
      ),
    );
  }
}
