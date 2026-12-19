import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../config/build_target.dart';
import '../input/dpad_navigation.dart';
import '../models/game.dart';
import '../models/profile.dart';
import '../services/core_manager.dart';
import '../services/download_manager.dart';
import '../services/libretro_ffi_service.dart';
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

enum _ShellStage {
  boot,
  profileSelect,
  onboarding,
  home,
  inGame,
}

class ExonAppShell extends StatefulWidget {
  const ExonAppShell({
    super.key,
    required this.targetConfig,
    required this.paths,
    required this.profileService,
    required this.onboardingMachine,
    required this.catalogService,
    required this.downloadManager,
    required this.coreManager,
    required this.ffiService,
    required this.updateService,
  });

  final BuildTargetConfig targetConfig;
  final StoragePaths paths;
  final ProfileService profileService;
  final OnboardingMachine onboardingMachine;
  final StoreCatalogService catalogService;
  final DownloadManager downloadManager;
  final CoreManager coreManager;
  final LibretroFfiService ffiService;
  final UpdateService updateService;

  @override
  State<ExonAppShell> createState() => _ExonAppShellState();
}

class _ExonAppShellState extends State<ExonAppShell> {
  static const List<String> _tabs = <String>[
    'Oyunlar',
    'Magaza',
    'Kutuphane',
    'Platformlar',
    'Kontrolculer',
    'Ayarlar',
  ];

  _ShellStage _stage = _ShellStage.boot;
  int _tabIndex = 0;
  GameEntry? _runningGame;
  String _runningSavePath = '';

  void _cycleTab(int delta) {
    setState(() {
      _tabIndex = (_tabIndex + delta + _tabs.length) % _tabs.length;
    });
  }

  Future<void> _launchGame(GameEntry game) async {
    final File? coreFile = await widget.coreManager.ensureCoreReady(game.platform);
    if (coreFile != null && widget.ffiService.attachBridge()) {
      widget.ffiService.loadCore(coreFile.path);
      if (game.localRomPath != null) {
        widget.ffiService.loadGame(game.localRomPath!);
      }
    }
    final String profileId =
        widget.profileService.activeProfileId ?? 'default_profile';
    final Directory saveDir =
        widget.paths.savesDirFor(profileId, game.platform, game.id);
    await saveDir.create(recursive: true);

    setState(() {
      _runningGame = game;
      _runningSavePath = p.join(saveDir.path, 'slot1.state');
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
          onCompleted: () => setState(() => _stage = _ShellStage.home),
        );
      case _ShellStage.inGame:
        return InGameOverlay(
          game: _runningGame!,
          targetConfig: widget.targetConfig,
          ffiService: widget.ffiService,
          saveStatePath: _runningSavePath,
          onExit: (int elapsedSec) async {
            await widget.profileService.recordPlaySession(
              gameId: _runningGame!.id,
              elapsedSeconds: elapsedSec,
            );
            setState(() {
              _runningGame = null;
              _stage = _ShellStage.home;
            });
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
            body: Column(
              children: <Widget>[
                Container(
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  decoration: const BoxDecoration(
                    color: ExonColors.bg1,
                    border: Border(bottom: BorderSide(color: ExonColors.line)),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Text(
                        'EXONCORE',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          letterSpacing: 3.2,
                          color: ExonColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 20),
                      for (int i = 0; i < _tabs.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: TextButton(
                            onPressed: () => setState(() => _tabIndex = i),
                            style: TextButton.styleFrom(
                              foregroundColor: i == _tabIndex
                                  ? ExonColors.textPrimary
                                  : ExonColors.textSecondary,
                              backgroundColor: i == _tabIndex
                                  ? ExonColors.surface2
                                  : Colors.transparent,
                            ),
                            child: Text(_tabs[i]),
                          ),
                        ),
                      const Spacer(),
                      AnimatedBuilder(
                        animation: widget.downloadManager,
                        builder: (BuildContext _, Widget? __) {
                          final int cnt = widget.downloadManager.queue.length;
                          return OutlinedButton.icon(
                            onPressed: () => _openDownloadDrawer(context),
                            icon: const Icon(Icons.download, size: 16),
                            label: Text(cnt > 0 ? 'Indirmeler ($cnt)' : 'Indirmeler'),
                          );
                        },
                      ),
                      const SizedBox(width: 10),
                      if (active != null)
                        OutlinedButton(
                          onPressed: () => setState(
                            () => _stage = _ShellStage.profileSelect,
                          ),
                          child: Text(active.displayName),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: _buildTabBody(context, lang),
                ),
                Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  decoration: const BoxDecoration(
                    color: ExonColors.bg1,
                    border: Border(top: BorderSide(color: ExonColors.line)),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Text(
                        '[Yon Tuslari] Gezin   •   [Enter] Sec   •   [Q / E] Sekme Degistir   •   [Esc] Geri',
                        style: TextStyle(
                          fontSize: 12,
                          color: ExonColors.textSecondary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'ExonCore v${widget.updateService.currentVersion} • ${widget.targetConfig.displayLabel}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: ExonColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
    }
  }

  Widget _buildTabBody(BuildContext context, String lang) {
    switch (_tabIndex) {
      case 0:
        return GamesHomeView(
          catalogService: widget.catalogService,
          profileService: widget.profileService,
          downloadManager: widget.downloadManager,
          languageCode: lang,
          onLaunchGame: _launchGame,
          onOpenDownloads: () => _openDownloadDrawer(context),
        );
      case 1:
        return StoreView(
          catalogService: widget.catalogService,
          downloadManager: widget.downloadManager,
          profileService: widget.profileService,
          languageCode: lang,
        );
      case 2:
        return LibraryView(
          catalogService: widget.catalogService,
          profileService: widget.profileService,
          downloadManager: widget.downloadManager,
          languageCode: lang,
          onLaunchGame: _launchGame,
          onOpenDownloads: () => _openDownloadDrawer(context),
        );
      case 3:
        return PlatformsView(coreManager: widget.coreManager);
      case 4:
        return const ControllersView();
      case 5:
      default:
        return SettingsView(
          targetConfig: widget.targetConfig,
          catalogService: widget.catalogService,
          updateService: widget.updateService,
          onRelaunchOnboarding: () {
            widget.onboardingMachine.restart();
            setState(() => _stage = _ShellStage.onboarding);
          },
        );
    }
  }
}
