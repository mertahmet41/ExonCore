import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../config/build_target.dart';
import '../input/dpad_navigation.dart';
import '../models/download_task.dart';
import '../models/game.dart';
import '../models/platform_core.dart';
import '../models/profile.dart';
import '../services/controller_service.dart';
import '../services/core_manager.dart';
import '../services/download_manager.dart';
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
  final IconData icon;
}

class ExonAppShell extends StatefulWidget {
  const ExonAppShell({
    super.key,
    required this.targetConfig,
    required this.paths,
    required this.profileService,
    required this.controllerService,
    required this.onboardingMachine,
    required this.catalogService,
    required this.mediaService,
    required this.downloadManager,
    required this.coreManager,
    required this.ffiService,
    required this.updateService,
  });

  final BuildTargetConfig targetConfig;
  final StoragePaths paths;
  final ProfileService profileService;
  final ControllerService controllerService;
  final OnboardingMachine onboardingMachine;
  final StoreCatalogService catalogService;
  final MediaMetadataService mediaService;
  final DownloadManager downloadManager;
  final CoreManager coreManager;
  final LibretroFfiService ffiService;
  final UpdateService updateService;

  @override
  State<ExonAppShell> createState() => _ExonAppShellState();
}

class _ExonAppShellState extends State<ExonAppShell> {
  static const List<_TabDef> _tabs = <_TabDef>[
    _TabDef('Oyunlar', Icons.home_outlined),
    _TabDef('Magaza', Icons.shopping_bag_outlined),
    _TabDef('Kutuphane', Icons.video_library_outlined),
    _TabDef('Platformlar', Icons.memory),
    _TabDef('Kontrolculer', Icons.sports_esports_outlined),
    _TabDef('Ayarlar', Icons.settings_outlined),
  ];

  _ShellStage _stage = _ShellStage.boot;
  int _tabIndex = 0;
  GameEntry? _runningGame;
  String _runningSavePath = '';
  String? _launchError;
  String? _preparingCoreLabel;
  String? _librarySelectedId;
  ExonPlatform? _libraryPlatformFilter;
  SettingsSection _settingsSection = SettingsSection.sources;
  bool _isOnline = true;
  String _clockText = _nowClock();
  Timer? _clockTimer;
  late final List<StartupTask> _startupTasks;

  static String _nowClock() {
    final DateTime d = DateTime.now();
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _startupTasks = <StartupTask>[
      StartupTask(
        label: 'Depolama dizinleri ve yazma yetkisi dogrulaniyor...',
        run: () async {
          await widget.paths.ensureBaseDirectories();
          await widget.paths.verifyWritePermission();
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
        label: 'Medya onbellegi ve ag baglantisi kontrol ediliyor...',
        run: () async {
          try {
            final List<InternetAddress> res = await InternetAddress.lookup(
              'archive.org',
            ).timeout(const Duration(seconds: 3));
            _isOnline = res.isNotEmpty && res.first.rawAddress.isNotEmpty;
          } catch (_) {
            _isOnline = false;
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
    super.dispose();
  }

  void _cycleTab(int delta) {
    setState(() {
      _tabIndex = (_tabIndex + delta + _tabs.length) % _tabs.length;
    });
  }

  Future<void> _launchGame(GameEntry game) async {
    final PlatformSpec spec = PlatformCatalog.byPlatform(game.platform);
    final bool alreadyReady =
        await widget.coreManager.isCoreInstalled(game.platform);
    if (!alreadyReady) {
      setState(() => _preparingCoreLabel = spec.coreDisplayName);
    }

    final File? coreFile =
        await widget.coreManager.ensureCoreReady(game.platform);
    if (mounted && _preparingCoreLabel != null) {
      setState(() => _preparingCoreLabel = null);
    }

    final String profileId =
        widget.profileService.activeProfileId ?? 'default_profile';
    final Directory saveDir =
        widget.paths.savesDirFor(profileId, game.platform, game.id);
    await saveDir.create(recursive: true);
    final Directory sysDir = Directory(p.join(widget.paths.coresRoot.path, 'system'));
    await sysDir.create(recursive: true);

    String? error;
    if (coreFile == null || !await coreFile.exists()) {
      error =
          '${spec.coreDisplayName} indirilemedi veya diskte bulunamadi. Internet baglantinizi kontrol edip Ayarlar > Sistem Cekirdekleri altindan tekrar deneyin.';
    } else if (game.localRomPath == null || !await File(game.localRomPath!).exists()) {
      error =
          'Oyun ROM dosyasi diskte bulunamadi (${game.localRomPath ?? 'yol yok'}). Oyunu Magaza veya Kutuphane uzerinden yeniden indirin.';
    } else if (!widget.ffiService.attachBridge()) {
      error = widget.ffiService.lastError;
    } else {
      widget.ffiService.setDirectories(
        systemDir: sysDir.path,
        saveDir: saveDir.path,
      );
      final int coreRc = widget.ffiService.loadCore(coreFile.path);
      if (coreRc != 0) {
        error = 'Cekirdek yuklenemedi (kod $coreRc): ${widget.ffiService.lastError}';
      } else {
        final int gameRc = widget.ffiService.loadGame(game.localRomPath!);
        if (gameRc != 0) {
          widget.ffiService.stopSession();
          error = 'Oyun acilamadi (kod $gameRc): ${widget.ffiService.lastError}';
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
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext _) =>
          DownloadDrawerSheet(downloadManager: widget.downloadManager),
    );
  }

  void _openSourcesSettings() {
    setState(() {
      _settingsSection = SettingsSection.sources;
      _tabIndex = 5;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ExonCore',
      debugShowCheckedModeBanner: false,
      theme: ExonTheme.build(scale: widget.targetConfig.scaleMode),
      home: Builder(builder: _buildStage),
    );
  }

  Widget _buildStage(BuildContext context) {
    switch (_stage) {
      case _ShellStage.boot:
        return BootSplashScreen(
          tasks: _startupTasks,
          onFinished: () => setState(() => _stage = _ShellStage.profileSelect),
        );
      case _ShellStage.profileSelect:
        return ProfileSelectScreen(
          profileService: widget.profileService,
          onProfileChosen: () {
            setState(() {
              _stage = widget.onboardingMachine.state.isCompleted
                  ? _ShellStage.home
                  : _ShellStage.onboarding;
            });
          },
        );
      case _ShellStage.onboarding:
        return OnboardingScreen(
          machine: widget.onboardingMachine,
          targetConfig: widget.targetConfig,
          storageRootPath: widget.paths.rootDir.path,
          onCompleted: () async {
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
          targetConfig: widget.targetConfig,
          ffiService: widget.ffiService,
          controllerService: widget.controllerService,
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
        final String lang = widget.onboardingMachine.state.languageCode;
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
                    _buildTopBar(context, active),
                    Expanded(child: _buildTabBody(context, lang)),
                    _buildLegendBar(),
                  ],
                ),
                if (_preparingCoreLabel != null)
                  Positioned.fill(
                    child: ColoredBox(
                      color: const Color(0xF008090B),
                      child: Center(
                        child: SizedBox(
                          width: 420,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const CircularProgressIndicator(
                                color: ExonColors.accent,
                              ),
                              const SizedBox(height: 24),
                              const Text(
                                'Sistem Cekirdegi Hazirlaniyor...',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: ExonColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '$_preparingCoreLabel indiriliyor ve kuruluyor. Bu islem yalnizca ilk acilista yapilir.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: ExonColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
    }
  }

  Widget _buildTopBar(BuildContext context, UserProfile? active) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: ExonColors.bg0,
        border: Border(bottom: BorderSide(color: ExonColors.line)),
      ),
      child: Row(
        children: <Widget>[
          const ExonLogoMark(size: 28),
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
          const SizedBox(width: 24),
          const ExonKbdChip(label: 'Q', subtle: true),
          const SizedBox(width: 6),
          for (int i = 0; i < _tabs.length; i++) _buildTabButton(i),
          const SizedBox(width: 6),
          const ExonKbdChip(label: 'E', subtle: true),
          const Spacer(),
          AnimatedBuilder(
            animation: widget.controllerService,
            builder: (BuildContext _, Widget? __) {
              final int conn = widget.controllerService.slots
                  .where((s) => s.status.name == 'connected')
                  .length;
              return InkWell(
                onTap: () => setState(() => _tabIndex = 4),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    children: <Widget>[
                      const Icon(Icons.sports_esports_outlined,
                          size: 16, color: ExonColors.textSecondary),
                      const SizedBox(width: 5),
                      Text('$conn',
                          style: const TextStyle(
                              fontSize: 13, color: ExonColors.textSecondary)),
                    ],
                  ),
                ),
              );
            },
          ),
          AnimatedBuilder(
            animation: widget.downloadManager,
            builder: (BuildContext _, Widget? __) {
              final List<DownloadTask> activeList = widget.downloadManager.queue
                  .where((DownloadTask t) => t.status != DownloadStatus.completed)
                  .toList();
              final DownloadTask? first =
                  activeList.isNotEmpty ? activeList.first : null;
              return InkWell(
                onTap: () => _openDownloadDrawer(context),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                      Text(
                        first != null
                            ? '%${(first.progress * 100).round()}'
                            : 'Indirmeler',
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: <Widget>[
                Icon(
                  _isOnline ? Icons.wifi : Icons.wifi_off,
                  size: 15,
                  color: _isOnline ? ExonColors.textSecondary : ExonColors.err,
                ),
                const SizedBox(width: 5),
                Text(
                  _isOnline ? 'Cevrimici' : 'Cevrimdisi',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: _isOnline ? ExonColors.textSecondary : ExonColors.err,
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
          if (active != null)
            InkWell(
              onTap: () => setState(() => _stage = _ShellStage.profileSelect),
              borderRadius: BorderRadius.circular(999),
              child: Tooltip(
                message: '${active.displayName} • Profil Degistir',
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ExonColors.surface2,
                    border: Border.all(color: ExonColors.line2),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    active.initials,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: ExonColors.accentText,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTabButton(int i) {
    final bool active = i == _tabIndex;
    final _TabDef t = _tabs[i];
    return InkWell(
      onTap: () => setState(() => _tabIndex = i),
      borderRadius: BorderRadius.circular(6),
      child: Container(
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
            Icon(
              t.icon,
              size: 16,
              color: active ? ExonColors.textPrimary : ExonColors.textSecondary,
            ),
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

  Widget _buildLegendBar() {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: const BoxDecoration(
        color: ExonColors.bg0,
        border: Border(top: BorderSide(color: ExonColors.line)),
      ),
      child: Row(
        children: <Widget>[
          const ExonKbdChip(label: 'Yon Tuslari'),
          const SizedBox(width: 6),
          const Text('Gezin',
              style: TextStyle(fontSize: 12, color: ExonColors.textSecondary)),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('•', style: TextStyle(color: ExonColors.textMuted)),
          ),
          const ExonKbdChip(label: 'Enter'),
          const SizedBox(width: 6),
          const Text('Sec / Baslat',
              style: TextStyle(fontSize: 12, color: ExonColors.textSecondary)),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('•', style: TextStyle(color: ExonColors.textMuted)),
          ),
          const ExonKbdChip(label: 'Q / E'),
          const SizedBox(width: 6),
          const Text('Sekme Degistir',
              style: TextStyle(fontSize: 12, color: ExonColors.textSecondary)),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('•', style: TextStyle(color: ExonColors.textMuted)),
          ),
          const ExonKbdChip(label: 'Esc'),
          const SizedBox(width: 6),
          const Text('Geri',
              style: TextStyle(fontSize: 12, color: ExonColors.textSecondary)),
          const Spacer(),
          Text(
            'ExonCore v${widget.updateService.currentVersion} • ${widget.targetConfig.displayLabel}',
            style: const TextStyle(fontSize: 11.5, color: ExonColors.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBody(BuildContext context, String lang) {
    switch (_tabIndex) {
      case 0:
        return GamesHomeView(
          catalogService: widget.catalogService,
          profileService: widget.profileService,
          downloadManager: widget.downloadManager,
          coreManager: widget.coreManager,
          languageCode: lang,
          onLaunchGame: _launchGame,
          onOpenDownloads: () => _openDownloadDrawer(context),
          onOpenSourcesSettings: _openSourcesSettings,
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
          catalogService: widget.catalogService,
          downloadManager: widget.downloadManager,
          profileService: widget.profileService,
          mediaService: widget.mediaService,
          languageCode: lang,
          onLaunchGame: _launchGame,
          onOpenDownloads: () => _openDownloadDrawer(context),
          onOpenSourcesSettings: _openSourcesSettings,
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
          catalogService: widget.catalogService,
          coreManager: widget.coreManager,
          updateService: widget.updateService,
          initialSection: _settingsSection,
          onRelaunchOnboarding: () {
            widget.onboardingMachine.restart();
            setState(() => _stage = _ShellStage.onboarding);
          },
          onGoToStore: () => setState(() => _tabIndex = 1),
        );
    }
  }
}
