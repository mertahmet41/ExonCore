import 'saved_archives.dart';
import 'widgets/exon_motion.dart';
import 'package:flutter/material.dart';

import '../models/download_task.dart';
import '../services/store_catalog_service.dart';
import 'widgets/exon_art.dart';
import '../services/download_manager.dart';
import '../theme/exon_theme.dart';

/// Steam tarzi acilir Indirme Kuyrugu Cekmecesi.
/// MB/sn hiz, ETA, Duraklat / Devam Et / Iptal kontrolleri.
class DownloadDrawerSheet extends StatelessWidget {
  const DownloadDrawerSheet({
    super.key,
    required this.downloadManager,
    this.catalog,
  });

  final DownloadManager downloadManager;
  final StoreCatalogService? catalog;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: downloadManager,
      builder: (BuildContext context, Widget? _) {
        final tasks = downloadManager.queue;
        final wide = MediaQuery.sizeOf(context).width >= 950;
        final primary = tasks
                .where((t) => t.status == DownloadStatus.downloading)
                .firstOrNull ??
            tasks
                .where((t) => t.status != DownloadStatus.completed)
                .firstOrNull ??
            tasks.firstOrNull;
        final rest = tasks.where((t) => t != primary).toList();
        final inset = wide ? 48.0 : 14.0;
        return Container(
          height: (MediaQuery.sizeOf(context).height * .62).clamp(0.0, 576.0),
          padding: EdgeInsets.fromLTRB(inset, 12, inset, 16),
          decoration: const BoxDecoration(
            color: ExonColors.bg1,
            border: Border(top: BorderSide(color: ExonColors.line2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Flexible(
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('İndirme Kuyruğu',
                              style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: ExonColors.textPrimary)))),
                  const SizedBox(width: 12),
                  Text(
                    '${tasks.length} öğe',
                    style: const TextStyle(color: ExonColors.textMuted),
                  ),
                  const Spacer(),
                  IconButton(
                      tooltip: 'Oyun arşivleri',
                      onPressed: () =>
                          showSavedArchives(context, downloadManager),
                      icon: const Icon(Icons.folder_open_outlined)),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Divider(height: 20),
              Expanded(
                child: tasks.isEmpty
                    ? const Center(
                        child: Text(
                          'Aktif veya bekleyen indirme yok.',
                          style: TextStyle(color: ExonColors.textSecondary),
                        ),
                      )
                    : wide && primary != null
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                                Expanded(
                                    flex: 14,
                                    child: ListView(children: [
                                      _task(primary, large: true)
                                    ])),
                                const SizedBox(width: 24),
                                Expanded(
                                    flex: 10,
                                    child: ListView(children: [
                                      const Text('SIRADAKİLER',
                                          style: TextStyle(
                                              fontSize: 11,
                                              letterSpacing: 1.6,
                                              color: ExonColors.textMuted)),
                                      const SizedBox(height: 10),
                                      if (rest.isEmpty)
                                        const Text('Kuyrukta başka öğe yok.'),
                                      for (final task in rest)
                                        Padding(
                                            padding: const EdgeInsets.only(
                                                bottom: 10),
                                            child: _task(task))
                                    ]))
                              ])
                        : ListView.separated(
                            itemCount: tasks.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, i) => _task(tasks[i])),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _metric(String key, String value) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(key,
            style: const TextStyle(color: ExonColors.textMuted, fontSize: 11)),
        Text(value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))
      ]);
  Widget _task(DownloadTask t, {bool large = false}) {
    final game =
        large ? catalog?.allGames.where((g) => g.id == t.id).firstOrNull : null;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ExonColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: ExonColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (large)
            Row(children: [
              if (game != null)
                SizedBox(
                    width: 104, height: 138, child: ExonGameCover(game: game)),
              const SizedBox(width: 16),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    ExonBadge(label: t.platform?.name.toUpperCase() ?? 'ARŞİV'),
                    const SizedBox(height: 10),
                    Text(t.title,
                        style: const TextStyle(
                            fontSize: 19, fontWeight: FontWeight.w700)),
                    Text(_statusText(t),
                        style:
                            const TextStyle(color: ExonColors.textSecondary)),
                  ]))
            ]),
          if (large)
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Wrap(spacing: 18, runSpacing: 10, children: [
                  _metric('İNDİRİLEN',
                      '${(t.receivedBytes / 1048576).toStringAsFixed(1)} MB'),
                  _metric(
                      'TOPLAM',
                      t.totalBytes == 0
                          ? '—'
                          : '${(t.totalBytes / 1048576).toStringAsFixed(1)} MB'),
                  _metric('HIZ', '${t.speedMbPerSec.toStringAsFixed(1)} MB/sn'),
                  _metric(
                      'KALAN', t.eta == null ? '—' : '${t.eta!.inSeconds} sn')
                ])),
          Row(
            children: <Widget>[
              if (large) const Spacer(),
              if (!large)
                Expanded(
                  child: Text(
                    t.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: ExonColors.textPrimary,
                    ),
                  ),
                ),
              if (!large)
                Flexible(
                    child: Text(
                  _statusText(t),
                  style: const TextStyle(
                    fontSize: 12,
                    color: ExonColors.textSecondary,
                  ),
                )),
              const SizedBox(width: 12),
              if (t.status == DownloadStatus.downloading ||
                  t.status == DownloadStatus.queued)
                IconButton(
                  tooltip: 'Duraklat',
                  icon: const Icon(Icons.pause, size: 18),
                  onPressed: () => downloadManager.pause(t.id),
                )
              else if (t.status == DownloadStatus.paused ||
                  t.status == DownloadStatus.waitingNetwork ||
                  t.status == DownloadStatus.failed)
                IconButton(
                  tooltip: 'Devam Et',
                  icon: const Icon(Icons.play_arrow, size: 18),
                  onPressed: () => downloadManager.resume(t.id),
                ),
              IconButton(
                tooltip: 'Kuyruktan Kaldır',
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => downloadManager.cancel(t.id),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TweenAnimationBuilder<double>(
              key: ValueKey(t.id),
              tween: Tween(end: t.progress),
              duration: const Duration(milliseconds: 250),
              builder: (_, value, __) => DownloadStripes(
                  progress: t.status == DownloadStatus.downloading ? value : 0,
                  child: LinearProgressIndicator(
                    value: t.totalBytes == 0 &&
                            t.status == DownloadStatus.downloading
                        ? null
                        : value,
                    minHeight: 4,
                    backgroundColor: ExonColors.line,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      t.status == DownloadStatus.completed
                          ? ExonColors.ok
                          : t.status == DownloadStatus.failed
                              ? ExonColors.err
                              : ExonColors.warn,
                    ),
                  ))),
          if (t.errorMessage != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              t.errorMessage!,
              style: const TextStyle(
                fontSize: 11,
                color: ExonColors.err,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _statusText(DownloadTask t) {
    final int pct = (t.progress * 100).round();
    switch (t.status) {
      case DownloadStatus.downloading:
        final String eta =
            t.eta != null ? ' • Kalan: ${t.eta!.inSeconds} sn' : '';
        return '%$pct • ${t.speedMbPerSec.toStringAsFixed(1)} MB/sn$eta';
      case DownloadStatus.paused:
        return 'Duraklatıldı (%$pct)';
      case DownloadStatus.waitingNetwork:
        return 'Bağlantı bekleniyor (%$pct)';
      case DownloadStatus.verifying:
        return 'Doğrulanıyor...';
      case DownloadStatus.extracting:
        return 'Çıkarılıyor...';
      case DownloadStatus.completed:
        return 'Tamamlandı';
      case DownloadStatus.failed:
        return 'Hata';
      case DownloadStatus.queued:
        return 'Sırada';
    }
  }
}
