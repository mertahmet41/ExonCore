import 'package:flutter/material.dart';

import '../models/download_task.dart';
import '../models/game.dart';
import '../models/platform_core.dart';
import '../models/profile.dart';
import '../services/download_manager.dart';
import '../services/profile_service.dart';
import '../services/store_catalog_service.dart';
import '../theme/exon_theme.dart';

enum _LibFilter { all, installed, favorites }

/// Steam Kutuphanesi duzeninde bolunmus gorunum:
/// Sol: Arama + durum filtreleri + kompakt platform listesi
/// Sag: Genis detay, cekirdek durumu, hesap/toplam oynama suresi ve tek net aksiyon
class LibraryView extends StatefulWidget {
  const LibraryView({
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
  State<LibraryView> createState() => _LibraryViewState();
}

class _LibraryViewState extends State<LibraryView> {
  final TextEditingController _searchCtrl = TextEditingController();
  _LibFilter _filter = _LibFilter.all;
  String? _selectedId;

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
        widget.profileService,
        widget.downloadManager,
      ]),
      builder: (BuildContext context, Widget? _) {
        final String needle = _searchCtrl.text.trim().toLowerCase();
        final UserProfile? active = widget.profileService.activeProfile;
        final List<GameEntry> items = widget.catalogService.allGames.where((GameEntry g) {
          if (_filter == _LibFilter.installed && !g.isInstalled) return false;
          if (_filter == _LibFilter.favorites &&
              active?.gameStats[g.id]?.isFavorite != true) {
            return false;
          }
          if (needle.isNotEmpty && !g.title.toLowerCase().contains(needle)) {
            return false;
          }
          return true;
        }).toList();

        final GameEntry? selected = items.isEmpty
            ? null
            : items.firstWhere(
                (GameEntry g) => g.id == _selectedId,
                orElse: () => items.first,
              );

        return Row(
          children: <Widget>[
            // Sol Panel (Steam tarzi liste)
            Container(
              width: 300,
              decoration: const BoxDecoration(
                color: ExonColors.bg1,
                border: Border(right: BorderSide(color: ExonColors.line)),
              ),
              child: Column(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: <Widget>[
                        TextField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Kutuphanede ara...',
                            prefixIcon: Icon(Icons.search, size: 18),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            _filterBtn('Tumu', _LibFilter.all),
                            const SizedBox(width: 6),
                            _filterBtn('Yuklu', _LibFilter.installed),
                            const SizedBox(width: 6),
                            _filterBtn('Favori', _LibFilter.favorites),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: items.isEmpty
                        ? const Center(
                            child: Text(
                              'Eslesen oyun yok',
                              style: TextStyle(color: ExonColors.textMuted),
                            ),
                          )
                        : ListView.builder(
                            itemCount: items.length,
                            itemBuilder: (BuildContext context, int i) {
                              final GameEntry g = items[i];
                              final bool isSel = selected?.id == g.id;
                              final PlatformSpec ps =
                                  PlatformCatalog.byPlatform(g.platform);
                              return ListTile(
                                dense: true,
                                selected: isSel,
                                selectedTileColor: ExonColors.surface2,
                                title: Text(
                                  g.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: g.isInstalled
                                        ? ExonColors.textPrimary
                                        : ExonColors.textSecondary,
                                    fontWeight: isSel
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                                subtitle: Text(
                                  ps.shortLabel,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ExonColors.textMuted,
                                  ),
                                ),
                                trailing: Text(
                                  g.isInstalled ? 'Yuklu' : '',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ExonColors.ok,
                                  ),
                                ),
                                onTap: () => setState(() => _selectedId = g.id),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            // Sag Detay Paneli
            Expanded(
              child: selected == null
                  ? const Center(
                      child: Text(
                        'Soldan bir oyun secin.',
                        style: TextStyle(color: ExonColors.textSecondary),
                      ),
                    )
                  : _buildDetail(context, selected),
            ),
          ],
        );
      },
    );
  }

  Widget _filterBtn(String label, _LibFilter value) {
    final bool active = _filter == value;
    return Expanded(
      child: OutlinedButton(
        onPressed: () => setState(() => _filter = value),
        style: OutlinedButton.styleFrom(
          backgroundColor: active ? ExonColors.accentSoft : Colors.transparent,
          side: BorderSide(
            color: active ? ExonColors.accent : ExonColors.line,
          ),
          padding: const EdgeInsets.symmetric(vertical: 8),
        ),
        child: Text(label, style: const TextStyle(fontSize: 12)),
      ),
    );
  }

  Widget _buildDetail(BuildContext context, GameEntry g) {
    final PlatformSpec spec = PlatformCatalog.byPlatform(g.platform);
    final DownloadTask? dl = widget.downloadManager.taskById(g.id);
    final int accountSec =
        widget.profileService.playSecondsForActiveProfile(g.id);
    final int totalSec =
        widget.profileService.totalPlaySecondsAcrossAllProfiles(g.id);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${spec.name}  •  ${g.genre}  •  ${g.year}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: ExonColors.accentText,
            ),
          ),
          const SizedBox(height: 8),
          Text(g.title, style: Theme.of(context).textTheme.displaySmall),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: ExonColors.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: ExonColors.line),
            ),
            child: Row(
              children: <Widget>[
                if (g.isInstalled)
                  ElevatedButton.icon(
                    onPressed: () => widget.onLaunchGame(g),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Oyna'),
                  )
                else if (dl != null && dl.status != DownloadStatus.completed)
                  OutlinedButton.icon(
                    onPressed: widget.onOpenDownloads,
                    icon: const Icon(Icons.downloading),
                    label: Text(
                      'Indiriliyor (%${(dl.progress * 100).round()})',
                    ),
                  )
                else
                  ElevatedButton.icon(
                    onPressed: g.isDownloadable
                        ? () => widget.downloadManager.enqueueGame(g)
                        : null,
                    icon: const Icon(Icons.download),
                    label: const Text('Yukle'),
                  ),
                const SizedBox(width: 24),
                _MetaStat(
                  label: 'Bu Hesap',
                  value: formatPlayDuration(accountSec),
                ),
                const SizedBox(width: 24),
                _MetaStat(
                  label: 'Toplam Sure',
                  value: formatPlayDuration(totalSec),
                ),
                const SizedBox(width: 24),
                _MetaStat(
                  label: 'Cekirdek',
                  value: spec.coreDisplayName,
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Text(
            g.descriptionForLocale(widget.languageCode),
            style: const TextStyle(
              fontSize: 15,
              color: ExonColors.textSecondary,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Hedef Dizin: /roms/${spec.dirName}/${g.fileName}',
            style: const TextStyle(
              fontSize: 12,
              fontFamily: 'monospace',
              color: ExonColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaStat extends StatelessWidget {
  const _MetaStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 10,
            letterSpacing: 1,
            color: ExonColors.textMuted,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: ExonColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
