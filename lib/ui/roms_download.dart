import 'package:flutter/services.dart' show MethodChannel;
import 'dart:async';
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

DownloadTask? cardTask(
    DownloadManager manager, GameEntry game, StoreCatalogService catalog) {
  final web = RomsGames.replacement(game);
  return web == null
      ? manager.taskById(game.id)
      : webTask(web, manager, catalog);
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

bool _sameEdition(WebGame game, GameEntry entry) {
  if (entry.tags.contains(game.page.path)) return true;
  final set = DownloadManager.arcadeSetFor(game);
  return set != null &&
      DownloadManager.arcadeFileName(entry.fileName).toLowerCase() == set;
}

// Several store systems share a core. A file extension can identify a
// cartridge even when the platform alone cannot (e.g. NES versus FDS).
bool _sameSystem(WebGame game, GameEntry entry) {
  final ext = entry.fileName.split('.').last.toLowerCase();
  final slug = switch (ext) {
    'nes' => 'nintendo',
    'fds' => 'nintendo-famicom-disk-system',
    'sfc' || 'smc' => 'super-nintendo',
    'gb' => 'gameboy',
    'gbc' => 'gameboy-color',
    'gba' => 'gameboy-advance',
    'md' || 'gen' || 'smd' => 'sega-genesis',
    'sms' => 'sega-master-system',
    'gg' => 'game-gear',
    'sg' => 'sega-sg1000',
    _ => null,
  };
  if (slug != null) return slug == game.system.slug;
  return RomsGames.packaged.where((s) => s.platform == entry.platform).length ==
      1;
}

GameEntry? installedWebGame(WebGame game, StoreCatalogService catalog) {
  final hasSet = DownloadManager.arcadeSetFor(game) != null;
  return catalog.allGames
      .where((g) =>
          g.isInstalled &&
          g.platform == game.system.platform &&
          (_sameEdition(game, g) ||
              (!hasSet &&
                  !g.tags.contains('RomsGames') &&
                  g.title.trim().toLowerCase() ==
                      game.title.trim().toLowerCase() &&
                  (_sameSystem(game, g) ||
                      g.fileName.toLowerCase().endsWith('.zip')))))
      .firstOrNull;
}

DownloadTask? webTask(
    WebGame game, DownloadManager manager, StoreCatalogService catalog) {
  final primary = manager.taskById(DownloadManager.webId(game));
  if (primary != null && primary.status != DownloadStatus.failed) {
    return primary;
  }
  DownloadTask? previous = primary;
  for (final local in directStoreSources(game, catalog)) {
    final task = manager.taskById(local.id);
    if (task == null) continue;
    if (task.status != DownloadStatus.failed) return task;
    previous ??= task;
  }
  return previous;
}

String webAction(
    WebGame game, DownloadManager manager, StoreCatalogService catalog) {
  final t = webTask(game, manager, catalog);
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
  final old = webTask(game, manager, catalog);
  if (old != null &&
      old.status != DownloadStatus.failed &&
      old.status != DownloadStatus.completed) {
    if (old.status == DownloadStatus.paused ||
        old.status == DownloadStatus.waitingNetwork) {
      manager.resume(old.id);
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
    final sources = directStoreSources(game, catalog);
    if (sources.isNotEmpty) {
      final tried = <String>{};
      String? failure;
      for (final source in sources) {
        if (!tried.add(source.downloadUrl!)) continue;
        final task = await manager.enqueueGame(source);
        info('${game.title} indirme kuyruğuna eklendi.');
        final path = await manager.waitForCompletion(task.id);
        if (path != null) {
          info('${game.title} kütüphaneye kuruldu.');
          return;
        }
        final result = manager.taskById(task.id);
        // Never restart a cancelled, paused or offline transfer.
        if (result?.status != DownloadStatus.failed) return;
        failure = result?.errorMessage;
      }
      info(failure ?? 'İndirme başarısız.');
      return;
    }
    final url =
        await (requestDelivery?.call() ?? _inlineDelivery(context, game));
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

List<GameEntry> directStoreSources(WebGame game, StoreCatalogService catalog) {
  final platform = game.system.platform;
  if (platform == null) return const [];
  final exact = <GameEntry>[];
  final names = <GameEntry>[];

  final title = game.title.trim().toLowerCase();
  for (final g in catalog.allGames) {
    if (g.isInstalled || g.platform != platform) continue;
    final matches = _sameEdition(game, g);
    if (!matches &&
        (g.title.trim().toLowerCase() != title || !_sameSystem(game, g))) {
      continue;
    }
    if (!g.isDownloadable ||
        !StoreCatalogService.validName(g.id) ||
        !StoreCatalogService.accepts(g.fileName, platform)) {
      continue;
    }
    final uri = StoreCatalogService.webUrl(Uri(), g.downloadUrl);
    if (uri == null ||
        uri.scheme != 'https' ||
        !StoreCatalogService.accepts(
            StoreCatalogService.fileForUrl(uri), platform)) {
      continue;
    }
    (matches ? exact : names).add(g);
  }
  // Never substitute a different edition when the exact one is available.
  if (exact.isNotEmpty) return exact;
  // Different revisions can share a display title. Only retry the same file.
  return names.where((g) => g.fileName == names.first.fileName).toList();
}

// Keep a single source verification panel in the current store overlay.
// Only the delivery handshake is serialized, file transfers stay in DownloadManager.
Future<void> _lastDelivery = Future.value();
Future<Uri?> _inlineDelivery(BuildContext context, WebGame game) async {
  final overlay = Overlay.of(context, rootOverlay: true);
  final before = _lastDelivery;
  final next = Completer<void>();
  _lastDelivery = next.future;
  try {
    await before;
    if (!overlay.mounted) return null;
    if (Platform.isLinux) {
      final value = await const MethodChannel('exoncore/store')
          .invokeMethod<String>('request', game.page.toString());
      if (value == null) return null;
      final uri = Uri.parse(value);
      if (!RomsGames.delivery(uri)) {
        throw const FormatException('Geçersiz oyun adresi.');
      }
      return uri;
    }
    final result = Completer<Uri?>();
    void finish(Uri? uri) {
      if (!result.isCompleted) result.complete(uri);
    }

    final entry =
        OverlayEntry(builder: (_) => _StoreDelivery(game: game, onEnd: finish));
    overlay.insert(entry);
    try {
      return await result.future;
    } finally {
      entry.remove();
      entry.dispose();
    }
  } finally {
    next.complete();
  }
}

class _StoreDelivery extends StatefulWidget {
  const _StoreDelivery({required this.game, required this.onEnd});
  final ValueChanged<Uri?> onEnd;
  final WebGame game;
  @override
  State<_StoreDelivery> createState() => _StoreDeliveryState();
}

class _StoreDeliveryState extends State<_StoreDelivery> {
  static WebViewEnvironment? _windows;
  bool ready = false, started = false, finished = false;
  String? error;
  String message = 'İndirme hazırlanıyor…';
  bool verification = false, _prepared = false;
  Timer? deadline;
  void _watch() {
    deadline?.cancel();
    deadline = Timer(const Duration(seconds: 50), () {
      if (mounted && !finished && !verification) {
        setState(() =>
            error = 'Kaynak dosya bağlantısı vermedi. Yeniden deneyebilirsin.');
      }
    });
  }

  @override
  void dispose() {
    deadline?.cancel();
    super.dispose();
  }

  int attempt = 0;
  @override
  void initState() {
    super.initState();
    _watch();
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
      if (mounted) setState(() => error = 'İndirme hazırlanamadı. $e');
    }
  }

  void _receive(Uri uri) {
    if (!mounted || finished || !started || error != null) return;
    if (!RomsGames.delivery(uri)) {
      setState(
          () => error = 'Kaynak, desteklenen bir dosya bağlantısı sunmadı.');
      return;
    }
    finished = true;
    widget.onEnd(uri);
  }

  @override
  Widget build(BuildContext context) {
    final display = verification && error == null;
    return Positioned.fill(
        child: SafeArea(
            child: Align(
                alignment: display ? Alignment.center : Alignment.bottomRight,
                child: Padding(
                    padding: EdgeInsets.all(display ? 4 : 14),
                    child: Material(
                        color: ExonColors.surface,
                        elevation: 14,
                        clipBehavior: Clip.antiAlias,
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                            width: display ? 460 : 385,
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(children: [
                                    const SizedBox(width: 12),
                                    const Icon(Icons.download_outlined,
                                        size: 20, color: ExonColors.accentText),
                                    const SizedBox(width: 8),
                                    Expanded(
                                        child: Text(widget.game.title,
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 1,
                                            style: const TextStyle(
                                                color: ExonColors.textPrimary,
                                                fontWeight: FontWeight.w700))),
                                    if (error != null)
                                      IconButton(
                                          tooltip: 'Yeniden dene',
                                          icon: const Icon(Icons.refresh),
                                          onPressed: () {
                                            setState(() {
                                              error = null;
                                              attempt++;
                                              _prepared = false;
                                              started = false;
                                              verification = false;
                                              message = 'Yeniden deneniyor…';
                                            });
                                            _watch();
                                            if (!ready) _prepare();
                                          }),
                                    IconButton(
                                        tooltip: 'İptal',
                                        icon: const Icon(Icons.close),
                                        onPressed: () {
                                          finished = true;
                                          widget.onEnd(null);
                                        })
                                  ]),
                                  Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          14, 0, 14, 12),
                                      child: Text(
                                          error ??
                                              (display
                                                  ? 'İndirme için kaynak doğrulamasını tamamla.'
                                                  : message),
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 13,
                                              color: error == null
                                                  ? ExonColors.textSecondary
                                                  : ExonColors.err))),
                                  if (error == null)
                                    const LinearProgressIndicator(minHeight: 2),
                                  if (ready && error == null)
                                    Flexible(
                                        child: SizedBox(
                                            height: display ? 560 : 68,
                                            child: Stack(
                                                fit: StackFit.expand,
                                                children: [
                                                  _sourceControl(),
                                                  if (!_prepared)
                                                    const ColoredBox(
                                                        color:
                                                            ExonColors.surface),
                                                ])))
                                ])))))));
  }

  Widget _sourceControl() {
    final page = widget.game.page;
    final generation = attempt;
    return InAppWebView(
      key: ValueKey(attempt),
      webViewEnvironment: _windows,
      onWebViewCreated: (controller) {
        controller.addJavaScriptHandler(
            handlerName: 'exonVerification',
            callback: (args) {
              if (!mounted ||
                  generation != attempt ||
                  finished ||
                  error != null) {
                return;
              }
              setState(() => verification = true);
              deadline?.cancel();
            });
        controller.addJavaScriptHandler(
            handlerName: 'exonFailure',
            callback: (_) {
              if (mounted && !finished && generation == attempt) {
                setState(() => error = 'Kaynak dosyayı sunamadı. Tekrar dene.');
              }
            });
        controller.addJavaScriptHandler(
            handlerName: 'exonDelivery',
            callback: (args) async {
              if (!mounted || finished || !started || generation != attempt) {
                return false;
              }
              // Only inspect the main document, never trust a URL supplied by an iframe.
              final current = await controller.getUrl();
              if (current?.origin != page.origin ||
                  current?.path != page.path) {
                return false;
              }
              final value = await controller.evaluateJavascript(source: r'''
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
        if (generation != attempt || finished || error != null) {
          return NavigationActionPolicy.CANCEL;
        }
        if (!action.isForMainFrame) {
          return NavigationActionPolicy.ALLOW;
        }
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
      onDownloadStartRequest: (_, request) {
        if (generation == attempt) {
          _receive(Uri.parse(request.url.toString()));
        }
      },
      onReceivedError: (_, req, err) {
        if (mounted &&
            !finished &&
            generation == attempt &&
            req.isForMainFrame == true &&
            err.type != WebResourceErrorType.CANCELLED) {
          setState(() => error = 'Sayfa yüklenemedi. ${err.description}');
        }
      },
      onLoadStop: (controller, url) async {
        if (!mounted ||
            finished ||
            started ||
            generation != attempt ||
            url?.host != page.host ||
            url?.path != page.path) {
          return;
        }
        setState(() {
          started = true;
          message = 'Dosya bağlantısı bekleniyor…';
        });
        // Trigger only the ordinary, visible Save Game control. The site owns verification and the countdown.
        try {
          final clicked = await controller.evaluateJavascript(source: r'''
                    (() => {
                      const b=document.querySelector('button[data-media-id]');
                      const form=document.getElementById('download-form');
                      if(!b || b.disabled || !form || !window.jQuery)return false;
                      // The store only displays the provider's verification controls.
                      const style=document.createElement('style');
                      style.textContent='html,body{background:#14171b!important;overflow:hidden!important}body{visibility:hidden!important}body .grecaptcha-badge,body #recaptcha,body iframe[src*="/recaptcha/"]{visibility:visible}';
                      document.head.appendChild(style);
                      const showChallenge=()=>{
                        const frame=document.querySelector('iframe[src*="/recaptcha/"][src*="/bframe"]');
                        if(!frame || !window.flutter_inappwebview?.callHandler)return;
                        const rect=frame.getBoundingClientRect();
                        if(rect.width>40 && rect.height>40 && rect.right>0 && rect.bottom>0 && rect.left<innerWidth && rect.top<innerHeight){
                          window.flutter_inappwebview.callHandler('exonVerification');
                          observer.disconnect();
                        }
                      };
                      const observer=new MutationObserver(showChallenge);
                      observer.observe(document.body,{childList:true,subtree:true,attributes:true,attributeFilter:['style','src']});
                      showChallenge();
                      window.jQuery(document).on('ajaxError.exon',(_,xhr,request)=>{
                        if(request.url?.includes('?download'))window.flutter_inappwebview?.callHandler('exonFailure');
                      });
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
          if (mounted && !finished && generation == attempt) {
            setState(() {
              if (clicked != true) {
                error = 'Kaynak doğrudan indirme bağlantısı sunmadı.';
              } else {
                _prepared = true;
              }
            });
          }
        } catch (_) {
          if (mounted && !finished && generation == attempt) {
            setState(() => error = 'İndirme isteği başlatılamadı.');
          }
        }
      },
    );
  }
}
