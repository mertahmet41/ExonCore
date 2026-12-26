import 'package:flutter/material.dart';

import '../models/download_task.dart';
import '../services/download_manager.dart';
import '../theme/exon_theme.dart';

/// Steam tarzi acilir Indirme Kuyrugu Cekmecesi.
/// MB/sn hiz, ETA, Duraklat / Devam Et / Iptal kontrolleri.
class DownloadDrawerSheet extends StatelessWidget {
  const DownloadDrawerSheet({
    super.key,
    required this.downloadManager,
  });

  final DownloadManager downloadManager;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: downloadManager,
      builder: (BuildContext context, Widget? _) {
        final List<DownloadTask> tasks = downloadManager.queue;
        return Container(
          height: (MediaQuery.sizeOf(context).height * .62).clamp(0.0, 576.0),
          padding: const EdgeInsets.fromLTRB(28, 20, 28, 24),
          decoration: const BoxDecoration(
            color: ExonColors.bg1,
            border: Border(top: BorderSide(color: ExonColors.line2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Text(
                    'İndirme Kuyruğu',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: ExonColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${tasks.length} öğe',
                    style: const TextStyle(color: ExonColors.textMuted),
                  ),
                  const Spacer(),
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
                    : ListView.separated(
                        itemCount: tasks.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (BuildContext context, int i) {
                          final DownloadTask t = tasks[i];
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
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        t.title,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: ExonColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Flexible(
                                        child: Text(
                                      _statusText(t),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: ExonColors.textSecondary,
                                      ),
                                    )),
                                    const SizedBox(width: 12),
                                    if (t.status ==
                                            DownloadStatus.downloading ||
                                        t.status == DownloadStatus.queued)
                                      IconButton(
                                        tooltip: 'Duraklat',
                                        icon: const Icon(Icons.pause, size: 18),
                                        onPressed: () =>
                                            downloadManager.pause(t.id),
                                      )
                                    else if (t.status ==
                                            DownloadStatus.paused ||
                                        t.status ==
                                            DownloadStatus.waitingNetwork ||
                                        t.status == DownloadStatus.failed)
                                      IconButton(
                                        tooltip: 'Devam Et',
                                        icon: const Icon(Icons.play_arrow,
                                            size: 18),
                                        onPressed: () =>
                                            downloadManager.resume(t.id),
                                      ),
                                    IconButton(
                                      tooltip: 'Kuyruktan Kaldır',
                                      icon: const Icon(Icons.close, size: 18),
                                      onPressed: () =>
                                          downloadManager.cancel(t.id),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                TweenAnimationBuilder<double>(
                                    key: ValueKey(t.id),
                                    tween: Tween(end: t.progress),
                                    duration: const Duration(milliseconds: 250),
                                    builder: (_, value, __) =>
                                        LinearProgressIndicator(
                                          value: t.totalBytes == 0 &&
                                                  t.status ==
                                                      DownloadStatus.downloading
                                              ? null
                                              : value,
                                          minHeight: 4,
                                          backgroundColor: ExonColors.line,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                            t.status == DownloadStatus.completed
                                                ? ExonColors.ok
                                                : t.status ==
                                                        DownloadStatus.failed
                                                    ? ExonColors.err
                                                    : ExonColors.warn,
                                          ),
                                        )),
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
                        },
                      ),
              ),
            ],
          ),
        );
      },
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
