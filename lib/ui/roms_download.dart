import 'saved_archives.dart';
import '../models/game.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path_provider/path_provider.dart';
import '../models/download_task.dart';
import '../services/download_manager.dart';
import '../services/roms_games.dart';
import '../services/store_catalog_service.dart';
import '../theme/exon_theme.dart';

bool canDownloadCard(GameEntry game) =>
    game.isDownloadable || RomsGames.replacement(game) != null;

DownloadTask? cardTask(DownloadManager manager, GameEntry game) {
  final web = RomsGames.replacement(game);
  return manager.taskById(web == null ? game.id : DownloadManager.webId(web));
}

Future<void> downloadCard(
    BuildContext context,
    GameEntry game,
    DownloadManager manager,
    StoreCatalogService catalog,
    VoidCallback showDownloads) async {
  final web = RomsGames.replacement(game);
  if (web != null) {
    await downloadWebGame(context, web, manager, catalog,
        showDownloads: showDownloads);
  } else {
    await manager.enqueueGame(game);
  }
}

GameEntry? installedWebGame(WebGame game, StoreCatalogService catalog) =>
    catalog.allGames
        .where((g) =>
            g.isInstalled &&
            g.platform == game.system.platform &&
            (g.tags.contains(game.page.path) ||
                (!g.tags.contains('RomsGames') && g.title == game.title)))
        .firstOrNull;

String webAction(
    WebGame game, DownloadManager manager, StoreCatalogService catalog) {
  final t = manager.taskById(DownloadManager.webId(game));
  if (t != null &&
      t.status != DownloadStatus.completed &&
      t.status != DownloadStatus.failed) {
    if (t.status == DownloadStatus.paused ||
        t.status == DownloadStatus.waitingNetwork) {
      return 'Devam et';
    }
    return 'İndiriliyor • %${(t.progress * 100).round()}';
  }
  if (installedWebGame(game, catalog) != null) return 'Oyna';
  final file = manager.savedArchive(game);
  if (file != null) {
    return manager.canInstallArchive(game, file) ? 'Arşivden kur' : 'Arşivde';
  }
  if (t?.status == DownloadStatus.failed) return 'Yeniden dene';
  return game.system.platform == null ? 'Arşive indir' : 'İndir';
}

final _opening = <String>{};
Future<void> downloadWebGame(BuildContext context, WebGame game,
    DownloadManager manager, StoreCatalogService catalog,
    {VoidCallback? showDownloads,
    ValueChanged<GameEntry>? onPlay,
    Future<Uri?> Function()? requestDelivery}) async {
  final messenger = ScaffoldMessenger.of(context);
  void info(String message) {
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  final saved = manager.savedArchive(game);
  if (saved != null && installedWebGame(game, catalog) == null) {
    if (manager.canInstallArchive(game, saved)) {
      try {
        await manager.installArchive(game, catalog);
        info('${game.title} kütüphaneye kuruldu.');
      } catch (error) {
        info('Arşiv kurulamadı. $error');
      }
    } else {
      await showArchiveActions(context, manager, saved);
    }
    return;
  }
  final id = DownloadManager.webId(game);
  final old = manager.taskById(id);
  if (old != null &&
      old.status != DownloadStatus.failed &&
      old.status != DownloadStatus.completed) {
    if (old.status == DownloadStatus.paused ||
        old.status == DownloadStatus.waitingNetwork) {
      manager.resume(id);
    }
    showDownloads?.call();
    return;
  }
  final installed = installedWebGame(game, catalog);
  if (installed != null) {
    if (onPlay != null) {
      onPlay(installed);
    } else {
      info('Bu oyun kütüphanende yüklü.');
    }
    return;
  }
  if (!_opening.add(id)) return;
  try {
    final url = await (requestDelivery?.call() ??
        Navigator.push<Uri>(context,
            MaterialPageRoute(builder: (_) => _SiteDownload(game: game))));
    if (url == null) return;
    await manager.enqueueWeb(game, url, catalog);
    info('${game.title} indirme kuyruğuna eklendi.');
    final path = await manager.waitForCompletion(id);
    final task = manager.taskById(id);
    if (path != null) {
      info(task?.type == DownloadItemType.archive
          ? '${game.title} arşive kaydedildi.'
          : '${game.title} kütüphaneye kuruldu.');
    } else if (task?.status == DownloadStatus.failed) {
      info(task?.errorMessage ?? 'İndirme başarısız.');
    }
  } catch (e) {
    info('İndirme başlatılamadı. $e');
  } finally {
    _opening.remove(id);
  }
}

class _SiteDownload extends StatefulWidget {
  const _SiteDownload({required this.game});
  final WebGame game;
  @override
  State<_SiteDownload> createState() => _SiteDownloadState();
}

class _SiteDownloadState extends State<_SiteDownload> {
  static WebViewEnvironment? _windows;
  bool ready = false, started = false, finished = false;
  String? error;
  String message = 'RomsGames açılıyor…';
  int attempt = 0;
  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    try {
      if (Platform.isWindows && _windows == null) {
        if (await WebViewEnvironment.getAvailableVersion() == null) {
          throw const FormatException(
              'Microsoft Edge WebView2 Runtime gerekli.');
        }
        final dir = await getApplicationSupportDirectory();
        _windows = await WebViewEnvironment.create(
            settings: WebViewEnvironmentSettings(
                userDataFolder: '${dir.path}/RomsGamesWeb'));
      }
      if (mounted) setState(() => ready = true);
    } catch (e) {
      if (mounted) setState(() => error = 'Uygulama içi sayfa açılamadı. $e');
    }
  }

  void _receive(Uri uri) {
    if (!mounted || finished || !started) return;
    if (!RomsGames.delivery(uri)) {
      setState(
          () => error = 'Kaynak, desteklenen bir dosya bağlantısı sunmadı.');
      return;
    }
    finished = true;
    Navigator.of(context).pop(uri);
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.game.page;
    return Scaffold(
        backgroundColor: ExonColors.bg0,
        appBar: AppBar(title: Text(widget.game.title), actions: [
          IconButton(
              tooltip: 'Yeniden dene',
              icon: const Icon(Icons.refresh),
              onPressed: () {
                setState(() {
                  error = null;
                  attempt++;
                  started = false;
                  message = 'Yeniden deneniyor…';
                });
                if (!ready) _prepare();
              })
        ]),
        body: SafeArea(
            child: Column(children: [
          Padding(
              padding: const EdgeInsets.all(12),
              child: Text(error ?? message,
                  style: TextStyle(
                      color: error == null
                          ? ExonColors.textPrimary
                          : ExonColors.err))),
          if (!started && error == null) const LinearProgressIndicator(),
          if (ready && error == null)
            Expanded(
                child: InAppWebView(
              key: ValueKey(attempt),
              webViewEnvironment: _windows,
              onWebViewCreated: (controller) {
                final generation = attempt;
                controller.addJavaScriptHandler(
                    handlerName: 'exonDelivery',
                    callback: (args) async {
                      if (!mounted ||
                          finished ||
                          !started ||
                          generation != attempt) {
                        return false;
                      }
                      // Only inspect the main document, never trust a URL supplied by an iframe.
                      final current = await controller.getUrl();
                      if (current?.origin != page.origin ||
                          current?.path != page.path) {
                        return false;
                      }
                      final value =
                          await controller.evaluateJavascript(source: r'''
                    (() => {
                      const f=document.getElementById('download-form');
                      if(!f || f.method.toLowerCase()!=='get')return null;
                      const url=new URL(f.action,location.href);
                      if(url.origin===location.origin && url.pathname===location.pathname)return null;
                      for(const [k,v] of new FormData(f)){
                        if((k==='attach'||k==='mediaId') && typeof v==='string')url.searchParams.set(k,v);
                      }
                      return url.href;
                    })()
                  ''');
                      final next = value is String ? Uri.tryParse(value) : null;
                      if (!mounted ||
                          generation != attempt ||
                          next == null ||
                          !RomsGames.delivery(next)) {
                        return false;
                      }
                      _receive(next);
                      return true;
                    });
              },
              initialUrlRequest: URLRequest(url: WebUri(page.toString())),
              initialSettings: InAppWebViewSettings(
                  useShouldOverrideUrlLoading: true,
                  useOnDownloadStart: true,
                  javaScriptCanOpenWindowsAutomatically: false,
                  supportMultipleWindows: false,
                  allowFileAccess: false,
                  allowContentAccess: false,
                  mediaPlaybackRequiresUserGesture: true),
              onPermissionRequest: (_, __) async =>
                  PermissionResponse(action: PermissionResponseAction.DENY),
              shouldOverrideUrlLoading: (_, action) async {
                if (!action.isForMainFrame) return NavigationActionPolicy.ALLOW;
                final next = Uri.tryParse(action.request.url?.toString() ?? '');
                if (next == null || next.scheme != 'https') {
                  return NavigationActionPolicy.CANCEL;
                }
                if (started &&
                    (RomsGames.delivery(next) ||
                        next.queryParameters.containsKey('attach'))) {
                  _receive(next);
                  return NavigationActionPolicy.CANCEL;
                }
                return next.host == page.host && next.path == page.path
                    ? NavigationActionPolicy.ALLOW
                    : NavigationActionPolicy.CANCEL;
              },
              onDownloadStartRequest: (_, request) =>
                  _receive(Uri.parse(request.url.toString())),
              onReceivedError: (_, req, err) {
                if (mounted &&
                    !finished &&
                    req.isForMainFrame == true &&
                    err.type != WebResourceErrorType.CANCELLED) {
                  setState(
                      () => error = 'Sayfa yüklenemedi. ${err.description}');
                }
              },
              onLoadStop: (controller, url) async {
                if (!mounted ||
                    finished ||
                    started ||
                    url?.host != page.host ||
                    url?.path != page.path) {
                  return;
                }
                setState(() {
                  started = true;
                  message =
                      'Site doğrulama isterse burada tamamla. İndirme otomatik başlayacak.';
                });
                // Trigger only the ordinary, visible Save Game control. The site owns verification and the countdown.
                try {
                  final clicked =
                      await controller.evaluateJavascript(source: r'''
                    (() => {
                      const b=document.querySelector('button[data-media-id]');
                      const form=document.getElementById('download-form');
                      if(!b || b.disabled || !form || !window.jQuery)return false;
                      // Wait for the site's normal submit, including its own verification and delay.
                      window.jQuery(form).on('submit.exon',event=>{
                        if(event.isDefaultPrevented() || form.method.toLowerCase()!=='get' ||
                            !window.flutter_inappwebview?.callHandler)return;
                        event.preventDefault();
                        const fallback=()=>HTMLFormElement.prototype.submit.call(form);
                        window.flutter_inappwebview.callHandler('exonDelivery')
                          .then(ok=>{if(!ok)fallback();},fallback);
                      });
                      b.click();
                      return true;
                    })()
                    ''');
                  if (mounted && !finished && clicked != true) {
                    setState(() => message =
                        'Otomatik indirme başlatılamadı. Sayfadaki indirme düğmesini kullanabilirsin.');
                  }
                } catch (_) {
                  if (mounted && !finished) {
                    setState(() =>
                        message = 'İndirmeyi bu sayfadan başlatabilirsin.');
                  }
                }
              },
            ))
        ])));
  }
}
