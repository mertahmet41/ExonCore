import '../services/roms_games.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../config/build_target.dart';
import '../i18n/app_strings.dart';
import '../input/dpad_navigation.dart';
import '../models/download_task.dart';
import 'widgets/exon_motion.dart';
import '../models/game.dart';
import '../models/platform_core.dart';
import '../models/profile.dart';
import '../services/app_settings_service.dart';
import '../services/controller_service.dart';
import '../services/core_manager.dart';
import '../services/download_manager.dart';
import '../services/fbneo_parent_resolver.dart';
import '../services/game_macro_service.dart';
import '../services/libretro_ffi_service.dart';
import '../services/media_metadata_service.dart';
import '../services/onboarding_machine.dart';
import '../services/profile_service.dart';
import '../services/storage_paths.dart';
import '../services/store_catalog_service.dart';
import '../services/update_service.dart';
import '../theme/exon_theme.dart';
import 'boot_splash_screen.dart';
import 'controllers_view.dart';
import 'download_drawer.dart';
import 'games_home_view.dart';
import 'in_game_overlay.dart';
import 'library_view.dart';
import 'onboarding_screen.dart';
import 'platforms_settings_view.dart';
import 'profile_select_screen.dart';
import 'store_preview_bar.dart';
import 'widgets/exon_art.dart';

enum _ShellStage {
  boot,
  profileSelect,
  onboarding,
  home,
  inGame,
}

class _TabDef {
  const _TabDef(this.label, this.icon);
  final String label;
  final String icon;
}

class ExonAppShell extends StatefulWidget {
  const ExonAppShell({
    super.key,
    required this.targetConfig,
    required this.paths,
    required this.settingsService,
    required this.profileService,
    required this.controllerService,
    required this.onboardingMachine,
    required this.catalogService,
    required this.mediaService,
    required this.downloadManager,
    required this.coreManager,
    required this.ffiService,
    required this.macroService,
    required this.updateService,
  });

  final BuildTargetConfig targetConfig;
  final StoragePaths paths;
  final AppSettingsService settingsService;
  final ProfileService profileService;
  final ControllerService controllerService;
  final OnboardingMachine onboardingMachine;
  final StoreCatalogService catalogService;
  final MediaMetadataService mediaService;
  final DownloadManager downloadManager;
  final CoreManager coreManager;
  final LibretroFfiService ffiService;
  final GameMacroService macroService;
  final UpdateService updateService;

  @override
  State<ExonAppShell> createState() => _ExonAppShellState();
}

class _ExonAppShellState extends State<ExonAppShell> {
  BuildTargetConfig get _uiTarget {
    final name = widget.settingsService.settings.uiProfile;
    return BuildTargetConfig.resolve(
        override: ExonBuildTarget.values.firstWhere((t) => t.name == name,
            orElse: () => widget.targetConfig.target));
  }

  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final Set<String> _pending = {};
  void _downloadChanged() {
    for (final task in widget.downloadManager.queue) {
      if (task.status != DownloadStatus.completed) {
        _pending.add(task.id);
      } else if (_pending.remove(task.id) &&
          widget.settingsService.settings.notificationsEnabled &&
          _stage == _ShellStage.home) {
        _messenger.currentState?.showSnackBar(SnackBar(
            content: Text('İndirme tamamlandı • ${task.title}'),
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating));
      }
    }
  }

  _ShellStage _stage = _ShellStage.boot;
  int _tabIndex = 0;
  WebSystem? _storeSystem;
  GameEntry? _runningGame;
  String _runningSavePath = '';
  String? _launchError;
  PlatformSpec? _preparingCore;
  String? _librarySelectedId;
  ExonPlatform? _libraryPlatformFilter;
  SettingsSection _settingsSection = SettingsSection.general;
  bool _isOnline = true;
  UpdateCheckResult? _availableUpdate;
  String _clockText = _nowClock();
  Timer? _clockTimer;
  late final List<StartupTask> _startupTasks;

  static String _nowClock() {
    final DateTime d = DateTime.now();
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  List<_TabDef> _tabsFor(AppStrings s) => <_TabDef>[
        _TabDef(s.tabGames, 'house'),
        _TabDef(s.tabStore, 'shopping-bag'),
        _TabDef(s.tabLibrary, 'library'),
        _TabDef(s.tabPlatforms, 'cpu'),
        _TabDef(s.tabControllers, 'gamepad-2'),
        _TabDef(s.tabSettings, 'settings'),
      ];

  @override
  void initState() {
    super.initState();
    widget.downloadManager.addListener(_downloadChanged);
    _startupTasks = <StartupTask>[
      StartupTask(
        label: 'Ayarlar ve depolama dizinleri dogrulaniyor...',
        run: () async {
          await widget.paths.ensureBaseDirectories();
          await widget.paths.verifyWritePermission();
          await widget.settingsService.load();
          widget.onboardingMachine
              .setLanguage(widget.settingsService.settings.languageCode);
        },
      ),
      StartupTask(
        label: 'Emulator koprusu ve sistem cekirdekleri kontrol ediliyor...',
        run: () async {
          widget.ffiService.attachBridge();
          for (final PlatformSpec spec in PlatformCatalog.all) {
            await widget.coreManager.isCoreInstalled(spec.platform);
          }
        },
      ),
      StartupTask(
        label: 'Profiller ve kontrolcu yapilandirmalari yukleniyor...',
        run: () async {
          await widget.profileService.load();
          await widget.controllerService.load();
        },
      ),
      StartupTask(
        label: 'Kutuphane veritabani ve yerel ROM dosyalari taraniyor...',
        run: () async {
          await widget.catalogService.loadPersisted();
        },
      ),
      StartupTask(
        label: 'Ag baglantisi ve guncelleme durumu kontrol ediliyor...',
        run: () async {
          try {
            final List<InternetAddress> res = await InternetAddress.lookup(
              'api.github.com',
            ).timeout(const Duration(seconds: 3));
            _isOnline = res.isNotEmpty && res.first.rawAddress.isNotEmpty;
          } catch (_) {
            _isOnline = false;
          }
          if (_isOnline) {
            final UpdateCheckResult upd =
                await widget.updateService.checkForUpdates();
            if (upd.hasUpdate) _availableUpdate = upd;
          }
        },
      ),
    ];

    _clockTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      final String next = _nowClock();
      if (next != _clockText && mounted) setState(() => _clockText = next);
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    widget.downloadManager.removeListener(_downloadChanged);
    super.dispose();
  }

  void _cycleTab(int delta) {
    setState(() {
      _tabIndex = (_tabIndex + delta + 6) % 6;
    });
  }

  bool _launching = false;

  Future<void> _launchGame(GameEntry game) async {
    if (_launching || _stage != _ShellStage.home) return;
    _launching = true;
    try {
      await _prepareGame(game);
    } catch (error) {
      if (!mounted) return;
      widget.ffiService.stopSession();
      setState(() {
        _runningGame = game;
        _launchError = 'Oyun hazırlanamadı: $error';
        _stage = _ShellStage.inGame;
      });
    } finally {
      _launching = false;
      if (mounted && _preparingCore != null) {
        setState(() => _preparingCore = null);
      }
    }
  }

  Future<void> _prepareGame(GameEntry game) async {
    final PlatformSpec spec = PlatformCatalog.byPlatform(game.platform);
    final bool alreadyReady =
        await widget.coreManager.isCoreInstalled(game.platform);
    if (!mounted) return;
    if (!alreadyReady) {
      setState(() => _preparingCore = spec);
    }

    if (!alreadyReady && !widget.settingsService.settings.autoCoreDownload) {
      throw StateError(
          'Otomatik indirme kapalı. Ayarlar > Sistem Çekirdekleri bölümünden ${spec.name} çekirdeğini kurun.');
    }
    final File? coreFile =
        await widget.coreManager.ensureCoreReady(game.platform);
    if (!mounted) return;
    final String profileId =
        widget.profileService.activeProfileId ?? 'default_profile';
    final Directory saveDir =
        widget.paths.savesDirFor(profileId, game.platform, game.id);
    await saveDir.create(recursive: true);
    final Directory sysDir =
        Directory(p.join(widget.paths.coresRoot.path, 'system'));
    await sysDir.create(recursive: true);

    String? error;
    if (coreFile == null || !await coreFile.exists()) {
      error = widget.downloadManager
              .taskById('core_${game.platform.name}')
              ?.errorMessage ??
          '${spec.coreDisplayName} indirilemedi veya diskte bulunamadi. Internet baglantinizi kontrol edip Ayarlar > Sistem Cekirdekleri altindan tekrar deneyin.';
    } else if (game.localRomPath == null ||
        !await File(game.localRomPath!).exists()) {
      error =
          'Oyun ROM dosyasi diskte bulunamadi (${game.localRomPath ?? 'yol yok'}). Oyunu Magaza veya Kutuphane uzerinden yeniden indirin.';
    } else if (game.platform == ExonPlatform.arcade &&
        !game.localRomPath!.toLowerCase().endsWith('.zip') &&
        !game.localRomPath!.toLowerCase().endsWith('.7z')) {
      error =
          'Arcade (FBNeo) oyunlari acilmamis .zip romset biciminde ve orijinal kisa romset adiyla (orn. mslug.zip) olmalidir.';
    } else if (!widget.ffiService.attachBridge()) {
      error = widget.ffiService.lastError;
    } else {
      // FBNeo (Arcade) klon romset'leri icin eksik parent / BIOS on kontrolu
      if (game.platform == ExonPlatform.arcade) {
        final FbneoDependencyCheck dep = await FbneoParentResolver.inspect(
          romPath: game.localRomPath!,
          systemDir: sysDir,
        );
        if (!dep.isReady) {
          // Ekli katalog kaynaklarinda eksik parent/BIOS varsa otomatik indirmeyi dene
          for (final String reqFile in dep.missingRequiredFiles) {
            final GameEntry? match =
                widget.catalogService.allGames.cast<GameEntry?>().firstWhere(
                      (GameEntry? g) =>
                          g != null &&
                          g.fileName.toLowerCase() == reqFile.toLowerCase() &&
                          g.isDownloadable,
                      orElse: () => null,
                    );
            if (match != null) {
              await widget.downloadManager.enqueueGame(match);
              await widget.downloadManager.waitForCompletion(match.id);
            }
          }
          final FbneoDependencyCheck recheck =
              await FbneoParentResolver.inspect(
            romPath: game.localRomPath!,
            systemDir: sysDir,
          );
          if (!recheck.isReady && !recheck.isClone) {
            error =
                'Bu Arcade (FBNeo) oyunu için gerekli ana romset veya BIOS dosyası eksik: ${recheck.missingRequiredFiles.join(', ')}.\n\n'
                'Çözüm: Non-Merged (bağımsız) romset kullanın veya eksik dosyaları /roms/arcade/ ya da /cores/system/ klasörüne ekleyin.';
          }
        }
      }

      if (error == null) {
        widget.ffiService.setDirectories(
          systemDir: sysDir.path,
          saveDir: saveDir.path,
        );
        if (spec.isMame) {
          widget.ffiService.setMameMedia(spec.mediaSlot(game.localRomPath!));
        }
        final int coreRc = widget.ffiService.loadCore(coreFile.path);
        if (coreRc != 0) {
          error =
              'Çekirdek yüklenemedi (kod $coreRc): ${widget.ffiService.lastError}';
        } else {
          final int gameRc = widget.ffiService.loadGame(game.localRomPath!);
          if (gameRc != 0) {
            final String detail = widget.ffiService.lastError;
            widget.ffiService.stopSession();
            if (game.platform == ExonPlatform.arcade) {
              error =
                  'FBNeo bu romseti açamadı: $detail\n\nÖneri: Non-Merged FBNeo/MAME kısa romset (.zip) kullanın; NeoGeo oyunları için neogeo.zip dosyası /cores/system/ klasöründe bulunmalıdır.';
            } else {
              error = spec.isMame
                  ? '${spec.name} açılamadı. Disk, kaset veya kartuş biçimini ve sistem BIOS dosyalarını kontrol et. MAME BIOS dizini: ${p.join(sysDir.path, "mame", "bios")} (sürücü: ${spec.dirName}).\n$detail'
                  : 'Oyun açılamadı (kod $gameRc): $detail';
            }
          }
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _runningGame = game;
      _runningSavePath = p.join(saveDir.path, 'slot1.state');
      _launchError = error;
      _stage = _ShellStage.inGame;
    });
  }

  void _openDownloadDrawer(BuildContext context) {
    final bottom = !_uiTarget.enableTouchVirtualControls &&
            MediaQuery.sizeOf(context).width >= 900
        ? 40.0
        : 0.0;
    showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel:
            MaterialLocalizations.of(context).modalBarrierDismissLabel,
        barrierColor: Colors.transparent,
        transitionDuration: Duration(
            milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 350),
        pageBuilder: (ctx, _, __) => Padding(
            padding: EdgeInsets.only(bottom: bottom),
            child: Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(
                    top: false,
                    child: Material(
                        color: Colors.transparent,
                        child: DownloadDrawerSheet(
                            downloadManager: widget.downloadManager,
                            catalog: widget.catalogService))))),
        transitionBuilder: (ctx, a, _, child) => Stack(children: [
              Positioned.fill(
                  child: IgnorePointer(
                      child: ColoredBox(
                          color: Color.lerp(
                              Colors.transparent,
                              const Color(0x73000000),
                              const Interval(0, 300 / 350, curve: Curves.ease)
                                  .transform(a.value))!))),
              Transform.translate(
                  offset: Offset(
                      0,
                      ((MediaQuery.sizeOf(ctx).height * .62).clamp(0, 576) +
                              bottom) *
                          1.05 *
                          (1 - const Cubic(.2, .7, .2, 1).transform(a.value))),
                  child: child)
            ]));
  }

  void _openSettings(SettingsSection sec) {
    setState(() {
      _settingsSection = sec;
      _tabIndex = 5;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        widget.settingsService,
        widget.profileService,
      ]),
      builder: (BuildContext context, Widget? _) {
        final AppStrings strings =
            AppStrings(widget.settingsService.settings.languageCode);
        return MaterialApp(
          title: 'ExonCore',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: _messenger,
          theme: ExonTheme.build(
              scale: UiScaleMode.values.firstWhere(
                  (e) => e.name == widget.settingsService.settings.uiScale,
                  orElse: () => _uiTarget.scaleMode)),
          shortcuts: <ShortcutActivator, Intent>{
            ...WidgetsApp.defaultShortcuts,
            const SingleActivator(LogicalKeyboardKey.select):
                const ActivateIntent(),
            const SingleActivator(LogicalKeyboardKey.enter):
                const ActivateIntent(),
            const SingleActivator(LogicalKeyboardKey.numpadEnter):
                const ActivateIntent(),
            const SingleActivator(LogicalKeyboardKey.gameButtonA):
                const ActivateIntent(),
            const SingleActivator(LogicalKeyboardKey.goBack):
                const DismissIntent(),
          },
          home:
              Builder(builder: (BuildContext ctx) => _buildStage(ctx, strings)),
        );
      },
    );
  }

  Widget _buildStage(BuildContext context, AppStrings strings) {
    switch (_stage) {
      case _ShellStage.boot:
        return BootSplashScreen(
          tasks: _startupTasks,
          onFinished: () => setState(() => _stage = _ShellStage.profileSelect),
        );
      case _ShellStage.profileSelect:
        return ProfileSelectScreen(
          profileService: widget.profileService,
          strings: strings,
          onProfileChosen: () async {
            final String pid =
                widget.profileService.activeProfileId ?? 'default_profile';
            await widget.macroService.loadForProfile(pid);
            final bool doneBefore =
                widget.settingsService.settings.onboardingCompleted;
            if (mounted) {
              setState(() {
                _stage = doneBefore ? _ShellStage.home : _ShellStage.onboarding;
              });
            }
          },
        );
      case _ShellStage.onboarding:
        return OnboardingScreen(
          machine: widget.onboardingMachine,
          targetConfig: _uiTarget,
          storageRootPath: widget.paths.rootDir.path,
          onCompleted: () async {
            await widget.settingsService
                .setLanguage(widget.onboardingMachine.state.languageCode);
            await widget.settingsService.setOnboardingCompleted(true);
            final String url = widget.onboardingMachine.state.catalogUrl;
            if (url.isNotEmpty) {
              try {
                await widget.catalogService.importFromUrl(url);
              } catch (_) {}
            }
            if (mounted) setState(() => _stage = _ShellStage.home);
          },
        );
      case _ShellStage.inGame:
        return InGameOverlay(
          game: _runningGame!,
          profileId: widget.profileService.activeProfileId ?? 'default_profile',
          targetConfig: _uiTarget,
          ffiService: widget.ffiService,
          controllerService: widget.controllerService,
          macroService: widget.macroService,
          settingsService: widget.settingsService,
          strings: strings,
          saveStatePath: _runningSavePath,
          launchError: _launchError,
          onExit: (int elapsedSec) async {
            if (_launchError == null) {
              await widget.profileService.recordPlaySession(
                gameId: _runningGame!.id,
                elapsedSeconds: elapsedSec,
              );
            }
            if (mounted) {
              setState(() {
                _runningGame = null;
                _launchError = null;
                _stage = _ShellStage.home;
              });
            }
          },
        );
      case _ShellStage.home:
        final UserProfile? active = widget.profileService.activeProfile;
        final String lang = widget.settingsService.settings.languageCode;
        return ConsoleDpadScope(
          onPreviousTab: () => _cycleTab(-1),
          onNextTab: () => _cycleTab(1),
          onBack: () {
            if (_tabIndex != 0) setState(() => _tabIndex = 0);
          },
          child: Scaffold(
            backgroundColor: ExonColors.bg0,
            body: Stack(
              children: <Widget>[
                Column(
                  children: <Widget>[
                    SafeArea(
                        bottom: false,
                        child: _buildTopBar(context, active, strings)),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        switchInCurve: const Cubic(.2, .7, .2, 1),
                        child: KeyedSubtree(
                          key: ValueKey<int>(_tabIndex),
                          child: _buildTabBody(context, lang, strings),
                        ),
                      ),
                    ),
                    if (MediaQuery.sizeOf(context).width >= 900 &&
                        MediaQuery.sizeOf(context).height >= 500)
                      _buildLegendBar(strings),
                  ],
                ),
                if (_preparingCore != null)
                  Positioned.fill(
                      child: CorePreparationView(
                          spec: _preparingCore!,
                          downloads: widget.downloadManager)),
              ],
            ),
          ),
        );
    }
  }

  final _tabKeys = List.generate(6, (_) => GlobalKey());
  int? _revealed;
  Widget _tabStrip(List<_TabDef> tabs, {required bool narrow}) {
    if (narrow && _revealed != _tabIndex) {
      _revealed = _tabIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final selected = _tabKeys[_tabIndex].currentContext;
        if (mounted && selected != null) {
          Scrollable.ensureVisible(selected,
              alignment: .5,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic);
        }
      });
    }
    if (!narrow) _revealed = null;
    final tv = _uiTarget.target == ExonBuildTarget.tv;
    final row = Row(mainAxisSize: MainAxisSize.min, children: [
      if (!_uiTarget.enableTouchVirtualControls) ...[
        ExonKbdChip(label: tv ? 'LB' : 'Q', subtle: true),
        const SizedBox(width: 6)
      ],
      for (int i = 0; i < tabs.length; i++)
        KeyedSubtree(key: _tabKeys[i], child: _buildTabButton(i, tabs[i])),
      if (!_uiTarget.enableTouchVirtualControls) ...[
        const SizedBox(width: 6),
        ExonKbdChip(label: tv ? 'RB' : 'E', subtle: true)
      ],
    ]);
    return narrow
        ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: row)
        : FittedBox(
            fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: row);
  }

  Widget _buildTopBar(
    BuildContext context,
    UserProfile? active,
    AppStrings strings,
  ) {
    final List<_TabDef> tabs = _tabsFor(strings);
    final bool hasAvatarImg = active != null &&
        active.avatarImagePath != null &&
        active.avatarImagePath!.isNotEmpty &&
        File(active.avatarImagePath!).existsSync();

    final width = MediaQuery.sizeOf(context).width;
    final narrow = width < 1100;
    final small = width < 600;
    final short = MediaQuery.sizeOf(context).height < 430;
    final stacked = narrow && !short;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: narrow ? 10 : 24),
      decoration: const BoxDecoration(
          color: ExonColors.bg0,
          border: Border(bottom: BorderSide(color: ExonColors.line))),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
            height: narrow ? 48 : 64,
            child: Row(children: <Widget>[
              const ExonLogoMark(size: 28),
              if (!short && width >= 340) ...[
                const SizedBox(width: 10),
                RichText(
                  text: const TextSpan(
                    style: TextStyle(
                      fontSize: 16.5,
                      letterSpacing: 3.4,
                      fontWeight: FontWeight.w800,
                      color: ExonColors.textPrimary,
                    ),
                    children: <InlineSpan>[
                      TextSpan(text: 'EXON'),
                      TextSpan(
                        text: 'CORE',
                        style: TextStyle(
                          fontWeight: FontWeight.w300,
                          color: ExonColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              SizedBox(width: narrow ? 6 : 24),
              if (stacked)
                const Spacer()
              else
                Expanded(child: _tabStrip(tabs, narrow: narrow)),
              if (!narrow &&
                  _availableUpdate != null &&
                  _availableUpdate!.hasUpdate)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => _openSettings(SettingsSection.updates),
                    borderRadius: BorderRadius.circular(999),
                    child: ExonStatusPill(
                      label: 'Güncelleme ${_availableUpdate!.latestTag}',
                      tone: PillTone.ok,
                    ),
                  ),
                ),
              AnimatedBuilder(
                animation: widget.controllerService,
                builder: (BuildContext _, Widget? __) {
                  final int conn = widget.controllerService.slots
                      .where(widget.controllerService.connected)
                      .length;
                  return InkWell(
                    onTap: () => setState(() => _tabIndex = 4),
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      child: Row(
                        children: <Widget>[
                          const Icon(Icons.sports_esports_outlined,
                              size: 16, color: ExonColors.textSecondary),
                          const SizedBox(width: 5),
                          Text('$conn',
                              style: const TextStyle(
                                  fontSize: 13,
                                  color: ExonColors.textSecondary)),
                        ],
                      ),
                    ),
                  );
                },
              ),
              AnimatedBuilder(
                animation: widget.downloadManager,
                builder: (BuildContext _, Widget? __) {
                  final List<DownloadTask> activeList = widget
                      .downloadManager.queue
                      .where((DownloadTask t) =>
                          t.status != DownloadStatus.completed)
                      .toList();
                  final DownloadTask? first = activeList
                          .where((t) => t.status == DownloadStatus.downloading)
                          .firstOrNull ??
                      activeList.firstOrNull;
                  return InkWell(
                    onTap: () => _openDownloadDrawer(context),
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.download,
                            size: 16,
                            color: first != null
                                ? ExonColors.warn
                                : ExonColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          if (!small)
                            Text(
                              first != null
                                  ? first.status == DownloadStatus.failed
                                      ? 'Hata'
                                      : first.status ==
                                              DownloadStatus.waitingNetwork
                                          ? 'Ağ bekleniyor'
                                          : first.status ==
                                                  DownloadStatus.paused
                                              ? 'Duraklatıldı'
                                              : '%${(first.progress * 100).round()}'
                                  : strings.downloads,
                              style: TextStyle(
                                fontSize: 13,
                                fontFamily: first != null ? 'monospace' : null,
                                color: first != null
                                    ? ExonColors.warn
                                    : ExonColors.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              if (!small) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        _isOnline ? Icons.wifi : Icons.wifi_off,
                        size: 15,
                        color: _isOnline
                            ? ExonColors.textSecondary
                            : ExonColors.err,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _isOnline ? strings.online : strings.offline,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: _isOnline
                              ? ExonColors.textSecondary
                              : ExonColors.err,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 22, color: ExonColors.line),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    _clockText,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: ExonColors.textPrimary,
                    ),
                  ),
                ),
              ],
              if (active != null)
                InkWell(
                  onTap: () =>
                      setState(() => _stage = _ShellStage.profileSelect),
                  borderRadius: BorderRadius.circular(999),
                  child: Tooltip(
                    message: '${active.displayName} • ${strings.switchProfile}',
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(active.avatarColorHex),
                        border: Border.all(color: ExonColors.line2),
                      ),
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.center,
                      child: hasAvatarImg
                          ? Image.file(
                              File(active.avatarImagePath!),
                              fit: BoxFit.cover,
                              width: 34,
                              height: 34,
                            )
                          : Text(
                              active.initials,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                ),
            ])),
        if (stacked)
          Align(
              alignment: Alignment.centerLeft,
              child: _tabStrip(tabs, narrow: true)),
      ]),
    );
  }

  Widget _buildTabButton(int i, _TabDef t) {
    final bool active = i == _tabIndex;
    return InkWell(
      focusColor: ExonColors.accentSoft,
      onTap: () => setState(() => _tabIndex = i),
      borderRadius: BorderRadius.circular(6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? ExonColors.accent : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          children: <Widget>[
            SvgPicture.asset('assets/icons/${t.icon}.svg',
                width: 16,
                height: 16,
                colorFilter: ColorFilter.mode(
                    active ? ExonColors.textPrimary : ExonColors.textSecondary,
                    BlendMode.srcIn)),
            const SizedBox(width: 7),
            Text(
              t.label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color:
                    active ? ExonColors.textPrimary : ExonColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendBar(AppStrings strings) {
    final tv = _uiTarget.target == ExonBuildTarget.tv;
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: const BoxDecoration(
        color: ExonColors.bg0,
        border: Border(top: BorderSide(color: ExonColors.line)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    ExonKbdChip(label: strings.legendArrows),
                    const SizedBox(width: 6),
                    Text(strings.legendNavigate,
                        style: const TextStyle(
                            fontSize: 12, color: ExonColors.textSecondary)),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text('•',
                          style: TextStyle(color: ExonColors.textMuted)),
                    ),
                    ExonKbdChip(label: tv ? 'OK' : 'Enter'),
                    const SizedBox(width: 6),
                    Text(strings.legendSelect,
                        style: const TextStyle(
                            fontSize: 12, color: ExonColors.textSecondary)),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text('•',
                          style: TextStyle(color: ExonColors.textMuted)),
                    ),
                    ExonKbdChip(label: tv ? 'LB / RB' : 'Q / E'),
                    const SizedBox(width: 6),
                    Text(strings.legendTabs,
                        style: const TextStyle(
                            fontSize: 12, color: ExonColors.textSecondary)),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text('•',
                          style: TextStyle(color: ExonColors.textMuted)),
                    ),
                    ExonKbdChip(label: tv ? 'Geri' : 'Esc'),
                    const SizedBox(width: 6),
                    Text(strings.legendBack,
                        style: const TextStyle(
                            fontSize: 12, color: ExonColors.textSecondary)),
                  ]))),
          const SizedBox(width: 16),
          Text(
            'ExonCore v${widget.updateService.currentVersion} • ${_uiTarget.displayLabel}',
            style: const TextStyle(fontSize: 11.5, color: ExonColors.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBody(BuildContext context, String lang, AppStrings strings) {
    switch (_tabIndex) {
      case 0:
        return GamesHomeView(
          preferences: widget.settingsService.settings,
          onEditHome: () => _openSettings(SettingsSection.home),
          catalogService: widget.catalogService,
          profileService: widget.profileService,
          downloadManager: widget.downloadManager,
          coreManager: widget.coreManager,
          languageCode: lang,
          onLaunchGame: _launchGame,
          onOpenDownloads: () => _openDownloadDrawer(context),
          onOpenSourcesSettings: () => _openSettings(SettingsSection.sources),
          onOpenInLibrary: (String id) {
            setState(() {
              _librarySelectedId = id;
              _libraryPlatformFilter = null;
              _tabIndex = 2;
            });
          },
        );
      case 1:
        return StoreView(
          webCatalog: true,
          initialSystem: _storeSystem,
          catalogService: widget.catalogService,
          downloadManager: widget.downloadManager,
          profileService: widget.profileService,
          mediaService: widget.mediaService,
          languageCode: lang,
          onLaunchGame: _launchGame,
          onOpenDownloads: () => _openDownloadDrawer(context),
          onOpenSourcesSettings: () => _openSettings(SettingsSection.sources),
        );
      case 2:
        return LibraryView(
          catalogService: widget.catalogService,
          profileService: widget.profileService,
          downloadManager: widget.downloadManager,
          coreManager: widget.coreManager,
          languageCode: lang,
          onLaunchGame: _launchGame,
          onOpenDownloads: () => _openDownloadDrawer(context),
          initialSelectedGameId: _librarySelectedId,
          initialPlatformFilter: _libraryPlatformFilter,
        );
      case 3:
        return PlatformsView(
          onOpenStore: (system) {
            widget.catalogService.resetFilters();
            setState(() {
              _storeSystem = system;
              _tabIndex = 1;
            });
          },
          onLaunch: _launchGame,
          downloads: widget.downloadManager,
          coreManager: widget.coreManager,
          catalogService: widget.catalogService,
          onSelectPlatform: (ExonPlatform p) {
            setState(() {
              _libraryPlatformFilter = p;
              _librarySelectedId = null;
              _tabIndex = 2;
            });
          },
        );
      case 4:
        return ControllersView(controllerService: widget.controllerService);
      case 5:
      default:
        return SettingsView(
          targetConfig: widget.targetConfig,
          paths: widget.paths,
          settingsService: widget.settingsService,
          strings: strings,
          catalogService: widget.catalogService,
          coreManager: widget.coreManager,
          updateService: widget.updateService,
          initialSection: _settingsSection,
          onRelaunchOnboarding: () {
            widget.onboardingMachine.restart();
            setState(() => _stage = _ShellStage.onboarding);
          },
          onGoToStore: () => setState(() => _tabIndex = 1),
          onGoToControllers: () => setState(() => _tabIndex = 4),
        );
    }
  }
}

class CorePreparationView extends StatelessWidget {
  const CorePreparationView(
      {super.key, required this.spec, required this.downloads});
  final PlatformSpec spec;
  final DownloadManager downloads;
  @override
  Widget build(BuildContext context) {
    return ExonEntrance(
        from: Offset.zero,
        duration: const Duration(milliseconds: 200),
        child: ColoredBox(
            color: const Color(0xF008090B),
            child: Center(
                child: SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          ExonLoop(
                              duration: const Duration(milliseconds: 900),
                              builder: (value, child) => Transform.rotate(
                                  angle: value * 6.28318530718 - 0.7853981634,
                                  child: child),
                              child: const SizedBox.square(
                                  dimension: 51.2,
                                  child: CircularProgressIndicator(
                                      value: .25,
                                      backgroundColor: ExonColors.line,
                                      strokeWidth: 3,
                                      color: ExonColors.accent))),
                          const SizedBox(height: 24),
                          const Text('Sistem Çekirdeği Hazırlanıyor...',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 20.8,
                                  fontWeight: FontWeight.w700,
                                  color: ExonColors.textPrimary)),
                          const SizedBox(height: 8),
                          Text(
                              '${spec.name} için gerekli bileşen otomatik indiriliyor. Bu işlem yalnızca ilk açılışta yapılır.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 13.76,
                                  color: ExonColors.textSecondary)),
                          const SizedBox(height: 22),
                          AnimatedBuilder(
                              animation: downloads,
                              builder: (_, __) {
                                final task = downloads
                                    .taskById('core_${spec.platform.name}');
                                final step = switch (task?.status) {
                                  DownloadStatus.verifying ||
                                  DownloadStatus.extracting =>
                                    1,
                                  DownloadStatus.completed => 2,
                                  _ => 0
                                };
                                const labels = [
                                  '1. Bileşen indiriliyor',
                                  '2. Doğrulanıyor',
                                  '3. Başlatılıyor'
                                ];
                                final value = task?.progress ?? 0;
                                return Column(children: [
                                  DownloadStripes(
                                      progress: value,
                                      child: LinearProgressIndicator(
                                          value: task == null ||
                                                  task.totalBytes == 0
                                              ? null
                                              : value,
                                          minHeight: 4.8,
                                          color: ExonColors.accent,
                                          backgroundColor: ExonColors.line)),
                                  const SizedBox(height: 13),
                                  Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        for (int i = 0; i < labels.length; i++)
                                          Flexible(
                                              child: Text(labels[i],
                                                  style: TextStyle(
                                                      fontSize: 11.5,
                                                      color: i < step
                                                          ? ExonColors.ok
                                                          : i == step
                                                              ? ExonColors
                                                                  .textPrimary
                                                              : ExonColors
                                                                  .textMuted)))
                                      ])
                                ]);
                              })
                        ]))))));
  }
}
