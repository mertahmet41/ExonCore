import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import '../services/download_manager.dart';

Future<void> showSavedArchives(
    BuildContext context, DownloadManager manager) async {
  await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
              title: const Text('Oyun arşivleri'),
              content: SizedBox(
                  width: 540,
                  height: 360,
                  child: ListenableBuilder(
                      listenable: manager,
                      builder: (_, child) => FutureBuilder<List<File>>(
                          future: manager.archives(),
                          builder: (ctx, snap) {
                            if (snap.hasError) {
                              return const Text('Arşiv dizini okunamadı.');
                            }
                            if (!snap.hasData) {
                              return const Center(
                                  child: CircularProgressIndicator());
                            }
                            final files = snap.data!;
                            if (files.isEmpty) {
                              return const Center(
                                  child: Text('Kayıtlı oyun arşivi yok.'));
                            }
                            return ListView.builder(
                                itemCount: files.length,
                                itemBuilder: (_, i) {
                                  final file = files[i];
                                  return ListTile(
                                      leading:
                                          const Icon(Icons.folder_zip_outlined),
                                      title: Text(p.basename(file.path),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis),
                                      subtitle: Text(
                                          p.basename(file.parent.parent.path)),
                                      onTap: () => showArchiveActions(
                                          ctx, manager, file));
                                });
                          }))),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Kapat'))
              ]));
}

Future<void> showArchiveActions(
    BuildContext context, DownloadManager manager, File file) async {
  final messenger = ScaffoldMessenger.of(context);
  final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
              title: Text(p.basename(file.path)),
              content: SingleChildScrollView(
                  child: SelectableText(
                      'Dosya arşive kaydedildi. Bu dosya için dahili oynatma hazır değil.\n\n${file.path}')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, 'delete'),
                    child: const Text('Sil')),
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Kapat')),
              ]));
  if (action == null || !context.mounted) return;
  try {
    if (action == 'delete') {
      final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: const Text('Arşiv silinsin mi?'),
                  content: Text(p.basename(file.path)),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Vazgeç')),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Sil'))
                  ]));
      if (confirmed == true) await manager.removeArchive(file);
    }
  } on Exception catch (e) {
    if (messenger.mounted) {
      messenger
          .showSnackBar(SnackBar(content: Text('Arşiv işlemi başarısız. $e')));
    }
  }
}
