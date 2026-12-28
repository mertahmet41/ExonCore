import '../services/roms_games.dart';
import 'package:flutter/material.dart';

import '../config/build_target.dart';
import '../i18n/app_strings.dart';
import '../models/game.dart';
import '../models/platform_core.dart';
import '../services/app_settings_service.dart';
import '../services/core_manager.dart';
import '../services/storage_paths.dart';
import '../services/store_catalog_service.dart';
import '../services/update_service.dart';
import '../theme/exon_theme.dart';
import 'widgets/exon_art.dart';
import 'roms_games_view.dart';
import '../services/download_manager.dart';

/// Mockup Platformlar (.plat-grid) ile birebir 4 sutunlu gorsel platform kartlari.
class PlatformsView extends StatefulWidget {
  const PlatformsView({
    super.key,
    required this.coreManager,
    required this.catalogService,
    required this.onSelectPlatform,
    this.downloads,
    this.onLaunch,
  });

  final CoreManager coreManager;
  final StoreCatalogService catalogService;
  final ValueChanged<ExonPlatform> onSelectPlatform;
  final DownloadManager? downloads;
  final ValueChanged<GameEntry>? onLaunch;

  @override
  State<PlatformsView> createState() => _PlatformsViewState();
}

class _PlatformsViewState extends State<PlatformsView> {
  static const _periods = {
    ExonPlatform.atari: '1977 – 1992',
    ExonPlatform.nes: '1983 – 1995',
    ExonPlatform.snes: '1990 – 1998',
    ExonPlatform.gba: '1989 – 2008',
    ExonPlatform.genesis: '1988 – 1997',
    ExonPlatform.ps1: '1994 – 2006',
    ExonPlatform.psp: '2004 – 2014',
    ExonPlatform.arcade: '1978 – 2000',
    ExonPlatform.c64: '1982 – 1994',
  };

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.catalogService,
      builder: (BuildContext context, Widget? _) {
        final List<GameEntry> all = widget.catalogService.allGames;
        final platforms = [
          ...PlatformCatalog.all.where((s) => s.platform != ExonPlatform.c64),
          PlatformCatalog.byPlatform(ExonPlatform.c64),
        ];
        final available = MediaQuery.sizeOf(context).width - 96;
        final columns = available >= 980
            ? 4
            : available >= 740
                ? 3
                : available >= 500
                    ? 2
                    : 1;
        final cardWidth = (available - 18 * (columns - 1)) / columns;
        final checks = platforms
            .map((s) => widget.coreManager.isCoreInstalled(s.platform))
            .toList();
        return Padding(
          padding: const EdgeInsets.fromLTRB(48, 28, 48, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(children: [
                const Expanded(
                    child: FittedBox(
                        alignment: Alignment.centerLeft,
                        fit: BoxFit.scaleDown,
                        child: Text('Platformlar',
                            style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: ExonColors.textPrimary)))),
                if (widget.downloads != null)
                  OutlinedButton.icon(
                      onPressed: () => RomsGamesView.open(
                          context,
                          widget.catalogService,
                          widget.downloads!,
                          '',
                          null,
                          widget.onLaunch),
                      icon: const Icon(Icons.public, size: 18),
                      label: const Text('RomsGames'))
              ]),
              const SizedBox(height: 6),
              Row(children: [
                const Expanded(
                    child: Text(
                  'Sistem çekirdekleri ihtiyaç anında indirilir. Bir platformdaki ilk oyununuzu açtığınızda gerekli bileşen otomatik hazırlanır.',
                  style: TextStyle(color: ExonColors.textSecondary),
                )),
                FutureBuilder<List<bool>>(
                  future: Future.wait(checks),
                  builder: (_, snapshot) => snapshot.hasData
                      ? ExonStatusPill(
                          label:
                              '${snapshot.data!.where((ready) => ready).length} / ${checks.length} çekirdek hazır',
                          tone: PillTone.ok)
                      : const SizedBox.shrink(),
                ),
              ]),
              const SizedBox(height: 18),
              Expanded(
                child: GridView.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: 18,
                    crossAxisSpacing: 18,
                    mainAxisExtent: cardWidth / 2 + 164,
                  ),
                  itemCount: platforms.length +
                      (widget.downloads == null
                          ? 0
                          : RomsGames.packaged.length),
                  itemBuilder: (BuildContext context, int i) {
                    if (i >= platforms.length) {
                      final sys = RomsGames.packaged[i - platforms.length];
                      return Material(
                          color: ExonColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                              onTap: () => RomsGamesView.open(
                                  context,
                                  widget.catalogService,
                                  widget.downloads!,
                                  '',
                                  sys,
                                  widget.onLaunch),
                              child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text('ROMSGAMES',
                                            style: TextStyle(
                                                letterSpacing: 2,
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: ExonColors.accentText)),
                                        Expanded(
                                            child: Center(
                                                child: Icon(
                                                    sys.platform == null
                                                        ? Icons.public
                                                        : Icons
                                                            .sports_esports_outlined,
                                                    size: 54,
                                                    color: ExonColors
                                                        .textSecondary))),
                                        Text(sys.name,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 6),
                                        Text(
                                            sys.platform == null
                                                ? 'Arşive indir'
                                                : 'İndir ve kur',
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color:
                                                    ExonColors.textSecondary)),
                                        const SizedBox(height: 10),
                                        const Row(children: [
                                          Text('Oyunları göster',
                                              style: TextStyle(
                                                  fontSize: 13,
                                                  color:
                                                      ExonColors.accentText)),
                                          Icon(Icons.chevron_right,
                                              size: 18,
                                              color: ExonColors.accentText)
                                        ])
                                      ]))));
                    }
                    final PlatformSpec spec = platforms[i];
                    final int count = all
                        .where((GameEntry g) => g.platform == spec.platform)
                        .length;
                    final int installedCount = all
                        .where((GameEntry g) =>
                            g.platform == spec.platform && g.isInstalled)
                        .length;
                    return FutureBuilder<bool>(
                      future: checks[i],
                      builder:
                          (BuildContext context, AsyncSnapshot<bool> snap) {
                        final bool coreReady = snap.data ?? false;
                        return _PlatformFocus(
                          onTap: () => widget.onSelectPlatform(spec.platform),
                          child: Container(
                            decoration: BoxDecoration(
                              color: ExonColors.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: ExonColors.line),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                AspectRatio(
                                  aspectRatio: 16 / 8,
                                  child: ExonPlatformBanner(spec: spec),
                                ),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 18, vertical: 14),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: <Widget>[
                                        FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              spec.name,
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w700,
                                                color: ExonColors.textPrimary,
                                              ),
                                            )),
                                        const SizedBox(height: 8),
                                        _pcRow(
                                            _periods.containsKey(spec.platform)
                                                ? 'Dönem'
                                                : 'Çekirdek',
                                            _periods[spec.platform] ??
                                                spec.coreId.replaceAll(
                                                    '_libretro', '')),
                                        const SizedBox(height: 6),
                                        _pcRow(
                                          'Kütüphanede',
                                          '$count oyun • $installedCount yüklü',
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          spacing: 6,
                                          children: <Widget>[
                                            const Flexible(
                                                child: FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    child: Text(
                                                      'Sistem Çekirdeği',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: ExonColors
                                                            .textSecondary,
                                                      ),
                                                    ))),
                                            Flexible(
                                                child: FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    child: ExonStatusPill(
                                                      label: coreReady
                                                          ? 'Çekirdek Hazır'
                                                          : 'Otomatik İner',
                                                      tone: coreReady
                                                          ? PillTone.ok
                                                          : PillTone.warn,
                                                    ))),
                                          ],
                                        ),
                                        const Spacer(),
                                        _pcRow(
                                          'Bileşen Boyutu',
                                          spec.coreSizeMb > 0
                                              ? '${spec.coreSizeMb.toStringAsFixed(1)} MB'
                                              : 'İsteğe bağlı',
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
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

  Widget _pcRow(String k, String v) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: 6,
      children: <Widget>[
        Flexible(
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(k,
                    style: const TextStyle(
                        fontSize: 12, color: ExonColors.textSecondary)))),
        Flexible(
            flex: 2,
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(v,
                    style: const TextStyle(
                        fontSize: 12, color: ExonColors.textPrimary)))),
      ],
    );
  }
}

enum SettingsSection {
  general,
  display,
  sources,
  cores,
  storage,
  updates,
  home,
}

/// Mockup Ayarlar (.set) ile birebir sol menulu 6 bolumlu kapsamli Ayarlar ekrani.
class SettingsView extends StatefulWidget {
  const SettingsView({
    super.key,
    required this.targetConfig,
    required this.paths,
    required this.settingsService,
    required this.strings,
    required this.catalogService,
    required this.coreManager,
    required this.updateService,
    required this.onRelaunchOnboarding,
    required this.onGoToStore,
    required this.onGoToControllers,
    this.initialSection = SettingsSection.general,
  });

  final BuildTargetConfig targetConfig;
  final StoragePaths paths;
  final AppSettingsService settingsService;
  final AppStrings strings;
  final StoreCatalogService catalogService;
  final CoreManager coreManager;
  final UpdateService updateService;
  final VoidCallback onRelaunchOnboarding;
  final VoidCallback onGoToStore;
  final VoidCallback onGoToControllers;
  final SettingsSection initialSection;

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  late SettingsSection _section;
  final TextEditingController _urlCtrl = TextEditingController();
  ExonPlatform? _forcedPlatform;
  String? _statusMsg;
  bool _statusErr = false;
  UpdateCheckResult? _updateResult;
  bool _checkingUpdate = false;
  bool _installingUpdate = false;
  double _updateProgress = 0;
  String? _updateProgressText;

  @override
  void initState() {
    super.initState();
    _section = widget.initialSection;
  }

  @override
  void didUpdateWidget(covariant SettingsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSection != oldWidget.initialSection) {
      _section = widget.initialSection;
    }
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _importUrl([String? overrideUrl]) async {
    final String raw = (overrideUrl ?? _urlCtrl.text).trim();
    if (raw.isEmpty) return;
    setState(() {
      _statusMsg = null;
      _statusErr = false;
    });
    try {
      final previous =
          widget.catalogService.sources.where((s) => s.url == raw).firstOrNull;
      final int added = await widget.catalogService.importFromUrl(
        raw,
        forcedPlatform: overrideUrl == null
            ? _forcedPlatform ?? previous?.platform
            : previous?.platform,
      );
      if (!mounted) return;
      setState(() {
        _statusErr = false;
        _statusMsg =
            '$added oyun başarıyla tarandı ve Mağaza aramasına eklendi.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusErr = true;
        _statusMsg = 'Tarama hatasi: $e';
      });
    }
  }

  Future<void> _checkUpdates() async {
    setState(() => _checkingUpdate = true);
    final UpdateCheckResult res = await widget.updateService.checkForUpdates();
    setState(() {
      _updateResult = res;
      _updateProgressText = null;
      _checkingUpdate = false;
    });
  }

  Future<void> _installUpdate() async {
    if (_updateResult == null || !_updateResult!.hasUpdate) return;
    setState(() {
      _installingUpdate = true;
      _updateProgress = 0;
      _updateProgressText = 'İndirme başlatılıyor...';
    });
    try {
      await widget.updateService.downloadAndInstall(
        _updateResult!,
        onProgress: (double p, String text) {
          if (mounted) {
            setState(() {
              _updateProgress = p;
              _updateProgressText = text;
            });
          }
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() => _updateProgressText = 'Güncelleme hatası: $e');
      }
    } finally {
      if (mounted) setState(() => _installingUpdate = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        widget.catalogService,
        widget.settingsService,
      ]),
      builder: (BuildContext context, Widget? _) {
        if (MediaQuery.sizeOf(context).width < 800) {
          final labels = [
            widget.strings.settingsGeneral,
            widget.strings.settingsDisplay,
            widget.strings.settingsSources,
            widget.strings.settingsCores,
            widget.strings.settingsStorage,
            widget.strings.settingsUpdates,
            'Ana Sayfa'
          ];
          return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(children: [
                DropdownButton<SettingsSection>(
                    value: _section,
                    isExpanded: true,
                    items: [
                      for (final sec in SettingsSection.values)
                        DropdownMenuItem(
                            value: sec, child: Text(labels[sec.index]))
                    ],
                    onChanged: (sec) {
                      if (sec != null) setState(() => _section = sec);
                    }),
                Expanded(child: SingleChildScrollView(child: _buildSection())),
              ]));
        }
        return Row(
          children: <Widget>[
            Container(
              width: 272,
              decoration: const BoxDecoration(
                color: ExonColors.bg1,
                border: Border(right: BorderSide(color: ExonColors.line)),
              ),
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: <Widget>[
                  _menuItem(SettingsSection.general, Icons.tune,
                      widget.strings.settingsGeneral),
                  _menuItem(
                      SettingsSection.home, Icons.home_outlined, 'Ana Sayfa'),
                  _menuItem(SettingsSection.sources, Icons.public,
                      widget.strings.settingsSources),
                  _menuItem(SettingsSection.cores, Icons.memory,
                      widget.strings.settingsCores),
                  _menuItem(SettingsSection.display, Icons.desktop_windows,
                      widget.strings.settingsDisplay),
                  _menuItem(SettingsSection.storage, Icons.storage,
                      widget.strings.settingsStorage),
                  _menuItem(SettingsSection.updates, Icons.system_update_alt,
                      widget.strings.settingsUpdates),
                ],
              ),
            ),
            // Sag Icerik
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(40, 28, 40, 48),
                child: _buildSection(),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _menuItem(SettingsSection sec, IconData ic, String label) {
    final bool active = _section == sec;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        onTap: () => setState(() => _section = sec),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: active ? ExonColors.surface2 : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                ic,
                size: 18,
                color:
                    active ? ExonColors.accentText : ExonColors.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                    color: active
                        ? ExonColors.textPrimary
                        : ExonColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSection() {
    switch (_section) {
      case SettingsSection.home:
        return _homeEditor();
      case SettingsSection.display:
        return _buildDisplaySection();
      case SettingsSection.sources:
        return _buildSourcesSection();
      case SettingsSection.cores:
        return _buildCoresSection();
      case SettingsSection.storage:
        return _buildStorageSection();
      case SettingsSection.updates:
        return _buildUpdatesSection();
      case SettingsSection.general:
        return _buildGeneralSection();
    }
  }

  Widget _homeEditor() {
    final st = widget.settingsService.settings;
    final rows = st.homeRows;
    void move(int index, int delta) {
      final next = rows.toList();
      next.insert(index + delta, next.removeAt(index));
      widget.settingsService.update(st.copyWith(homeRows: next));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Ana Sayfa',
          style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: ExonColors.textPrimary)),
      const SizedBox(height: 8),
      const Text(
          'Üstteki bölüm önceliklidir. Her oyun yalnızca bir kez görünür. Tüm oyunlara Kütüphane’den ulaşabilirsin.'),
      _optRow(
          'Satır başına oyun',
          'Her koleksiyonda gösterilecek en fazla oyun sayısı.',
          _segments(st.homeLimit, {4: '4', 8: '8', 12: '12', 20: '20'},
              (n) => widget.settingsService.update(st.copyWith(homeLimit: n)))),
      for (final key in [
        ...rows,
        ...homeLabels.keys.where((k) => !rows.contains(k))
      ])
        Row(children: [
          Checkbox(
              value: rows.contains(key),
              onChanged: (v) => widget.settingsService.update(st.copyWith(
                  homeRows: v == true
                      ? [...rows, key]
                      : rows.where((k) => k != key).toList()))),
          Expanded(child: Text(homeLabels[key]!)),
          if (rows.contains(key)) ...[
            IconButton(
                tooltip: 'Yukarı taşı',
                icon: const Icon(Icons.arrow_upward),
                onPressed: rows.first == key
                    ? null
                    : () => move(rows.indexOf(key), -1)),
            IconButton(
                tooltip: 'Aşağı taşı',
                icon: const Icon(Icons.arrow_downward),
                onPressed:
                    rows.last == key ? null : () => move(rows.indexOf(key), 1)),
          ]
        ]),
      TextButton(
          onPressed: () => widget.settingsService.update(st.copyWith(
              homeRows: const AppSettings().homeRows, homeLimit: 8)),
          child: const Text('Varsayılana sıfırla'))
    ]);
  }

  Widget _buildSourcesSection() {
    final bool scanning = widget.catalogService.isScanning;
    final List<CatalogSource> sources = widget.catalogService.sources;
    final List<ScanLogEntry> logs = widget.catalogService.scanLogs;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text(
          'ROM Kaynakları ve Katalog URL Sistemi',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: ExonColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Doğrudan oyun dosyası, HTML dizini, JSON kataloğu veya Archive.org koleksiyonu ekle. ZIP için platform seç. Giriş veya tarayıcı doğrulaması isteyen siteler desteklenmez.',
          style: TextStyle(color: ExonColors.textSecondary, height: 1.5),
        ),
        const SizedBox(height: 22),
        const Text(
          'YENİ KAYNAK EKLE',
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 1.6,
            fontWeight: FontWeight.w700,
            color: ExonColors.textMuted,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            SizedBox(
              width: 350,
              child: TextField(
                controller: _urlCtrl,
                onSubmitted: (_) => _importUrl(),
                decoration: const InputDecoration(
                  hintText:
                      'https://archive.org/details/... veya ROM dizin sitesi / JSON URL',
                  prefixIcon: Icon(Icons.link, size: 18),
                ),
              ),
            ),
            DropdownButtonHideUnderline(
              child: Container(
                height: 46,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: ExonColors.bg1,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: ExonColors.line2),
                ),
                child: DropdownButton<ExonPlatform?>(
                  value: _forcedPlatform,
                  dropdownColor: ExonColors.surface,
                  style: const TextStyle(
                    fontSize: 13,
                    color: ExonColors.textPrimary,
                  ),
                  items: <DropdownMenuItem<ExonPlatform?>>[
                    const DropdownMenuItem<ExonPlatform?>(
                      value: null,
                      child: Text('Platform: Otomatik'),
                    ),
                    for (final PlatformSpec p in PlatformCatalog.all)
                      DropdownMenuItem<ExonPlatform?>(
                        value: p.platform,
                        child: Text(p.shortLabel),
                      ),
                  ],
                  onChanged: (ExonPlatform? v) =>
                      setState(() => _forcedPlatform = v),
                ),
              ),
            ),
            ElevatedButton.icon(
              onPressed: scanning ? null : () => _importUrl(),
              icon: Icon(scanning ? Icons.hourglass_top : Icons.add, size: 18),
              label: Text(scanning ? 'Taranıyor...' : 'Ekle ve Tara'),
            ),
          ],
        ),
        if (_statusMsg != null) ...<Widget>[
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _statusMsg!,
                  style: TextStyle(
                    fontSize: 13,
                    color: _statusErr ? ExonColors.err : ExonColors.ok,
                  ),
                ),
              ),
              if (!_statusErr)
                OutlinedButton.icon(
                  onPressed: widget.onGoToStore,
                  icon: const Icon(Icons.search, size: 16),
                  label: const Text('Mağazada Ara'),
                ),
            ],
          ),
        ],
        const SizedBox(height: 22),
        const Text(
          'TARAMA GÜNLÜĞÜ',
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 1.6,
            fontWeight: FontWeight.w700,
            color: ExonColors.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 170,
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF0A0C0F),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: ExonColors.line),
          ),
          child: logs.isEmpty
              ? const Text(
                  'Bir ROM kaynağı URL adresi girip "Ekle ve Tara" butonuna basın. Desteklenen biçimler: HTML dizin listeleri, Archive.org koleksiyonları ve JSON kataloglar.',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: ExonColors.textMuted,
                  ),
                )
              : ListView.builder(
                  itemCount: logs.length,
                  itemBuilder: (BuildContext _, int i) {
                    final ScanLogEntry e = logs[i];
                    Color c = ExonColors.textSecondary;
                    if (e.level == 'ok') c = ExonColors.ok;
                    if (e.level == 'warn') c = ExonColors.warn;
                    if (e.level == 'err') c = ExonColors.err;
                    if (e.level == 'acc') c = ExonColors.accentText;
                    return ExonEntrance(
                        key: ObjectKey(e),
                        from: Offset.zero,
                        duration: const Duration(milliseconds: 200),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            '${e.timestamp}   ${e.message}',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              color: c,
                            ),
                          ),
                        ));
                  },
                ),
        ),
        const SizedBox(height: 24),
        Text(
          'KAYITLI ROM KAYNAKLARI (${sources.length})',
          style: const TextStyle(
            fontSize: 11,
            letterSpacing: 1.6,
            fontWeight: FontWeight.w700,
            color: ExonColors.textMuted,
          ),
        ),
        const SizedBox(height: 10),
        if (sources.isEmpty)
          const Text(
            'Henüz kayıtlı kaynak yok.',
            style: TextStyle(color: ExonColors.textMuted),
          )
        else
          for (final CatalogSource src in sources)
            ExonEntrance(
                key: ValueKey(src.id),
                from: Offset.zero,
                duration: const Duration(milliseconds: 250),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: ExonColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: ExonColors.line),
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: ExonColors.bg1,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: ExonColors.line2),
                        ),
                        child: const Icon(Icons.dns_outlined,
                            size: 18, color: ExonColors.textSecondary),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Flexible(
                                    child: Text(
                                  src.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: ExonColors.textPrimary,
                                  ),
                                )),
                                const SizedBox(width: 8),
                                ExonStatusPill(
                                  label: src.kind.toUpperCase(),
                                  tone: PillTone.ok,
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              src.url,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11.5,
                                color: ExonColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${src.gameCount} oyun eşleştirildi',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: ExonColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (MediaQuery.sizeOf(context).width < 680)
                        IconButton(
                            tooltip: 'Yeniden Tara',
                            icon: const Icon(Icons.refresh),
                            onPressed:
                                scanning ? null : () => _importUrl(src.url))
                      else
                        OutlinedButton(
                          onPressed:
                              scanning ? null : () => _importUrl(src.url),
                          child: const Text('Yeniden Tara'),
                        ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Kaynağı Sil',
                        icon: const Icon(Icons.delete_outline,
                            color: ExonColors.textSecondary),
                        onPressed: () =>
                            widget.catalogService.removeSource(src.id),
                      ),
                    ],
                  ),
                )),
      ],
    );
  }

  Widget _buildCoresSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text(
          'Sistem Çekirdekleri',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: ExonColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Çekirdekler ihtiyaç anında indirilir; isterseniz buradan önceden indirip kaldırabilirsiniz.',
          style: TextStyle(color: ExonColors.textSecondary),
        ),
        const SizedBox(height: 20),
        Container(
          decoration: BoxDecoration(
            color: ExonColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: ExonColors.line),
          ),
          child: Column(
            children: <Widget>[
              for (final PlatformSpec spec in PlatformCatalog.all)
                FutureBuilder<bool>(
                  future: widget.coreManager.isCoreInstalled(spec.platform),
                  builder: (BuildContext _, AsyncSnapshot<bool> snap) {
                    final bool ready = snap.data ?? false;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: ExonColors.line),
                        ),
                      ),
                      child: Flex(
                        direction: MediaQuery.sizeOf(context).width < 960
                            ? Axis.vertical
                            : Axis.horizontal,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(Icons.memory,
                              size: 20, color: ExonColors.accentText),
                          const SizedBox(width: 14),
                          Flexible(
                            fit: FlexFit.loose,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  spec.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: ExonColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  spec.coreSizeMb > 0
                                      ? '${spec.coreId} • ${spec.coreSizeMb.toStringAsFixed(1)} MB'
                                      : spec.coreId,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: ExonColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ExonStatusPill(
                            label: ready ? 'Çekirdek Hazır' : 'Otomatik İner',
                            tone: ready ? PillTone.ok : PillTone.warn,
                          ),
                          const SizedBox(width: 12),
                          if (ready)
                            TextButton(
                              onPressed: () async {
                                await widget.coreManager
                                    .removeCore(spec.platform);
                                setState(() {});
                              },
                              child: const Text('Kaldır'),
                            )
                          else
                            OutlinedButton(
                              onPressed: () async {
                                final result = await widget.coreManager
                                    .ensureCoreReady(spec.platform);
                                if (!mounted) return;
                                setState(() {});
                                if (result == null && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: Text(
                                              'Çekirdek kurulamadı. Ayrıntılar için İndirmeler bölümünü açın.')));
                                }
                              },
                              child: const Text('İndir'),
                            ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _segments<T>(
      T value, Map<T, String> options, ValueChanged<T> onChange) {
    return Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
            color: ExonColors.bg1,
            border: Border.all(color: ExonColors.line),
            borderRadius: BorderRadius.circular(6)),
        child: Row(mainAxisSize: MainAxisSize.min, spacing: 3, children: [
          for (final option in options.entries)
            Semantics(
                selected: value == option.key,
                button: true,
                child: InkWell(
                    onTap: () => onChange(option.key),
                    child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        height: 34,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                            color: value == option.key
                                ? ExonColors.surface2
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                                color: value == option.key
                                    ? ExonColors.line2
                                    : Colors.transparent)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (value == option.key)
                            const Padding(
                                padding: EdgeInsets.only(right: 7),
                                child: Icon(Icons.circle,
                                    size: 6, color: ExonColors.accent)),
                          Text(option.value,
                              style: TextStyle(
                                  fontSize: 12.8,
                                  fontWeight: FontWeight.w600,
                                  color: value == option.key
                                      ? ExonColors.textPrimary
                                      : ExonColors.textSecondary))
                        ]))))
        ]));
  }

  Widget _buildGeneralSection() {
    final AppSettings st = widget.settingsService.settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          widget.strings.settingsGeneral,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: ExonColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        const Text('Konsol kabuğu ölçeği, dil ve ilk kurulum tercihleri.',
            style: TextStyle(color: ExonColors.textSecondary)),
        const SizedBox(height: 24),
        _optRow(
            'Arayüz Ölçeği',
            'Koltuktan TV mesafesi için 10-Foot TV ölçeğini veya PC ekranı için Standart Masaüstü ölçeğini seçin.',
            _segments(
                st.uiScale.isEmpty
                    ? widget.targetConfig.scaleMode.name
                    : st.uiScale,
                {
                  'desktop': 'Standart Masaüstü',
                  'tvTenFoot': '10-Foot TV Ölçeği'
                },
                (v) => widget.settingsService.update(st.copyWith(uiScale: v)))),
        _optRow(
            'Cihaz Profili',
            'Kontrol ipuçları ve varsayılan etkileşim düzeni cihaza göre uyarlanır.',
            _segments(
                st.uiProfile.isEmpty
                    ? widget.targetConfig.target.name
                    : st.uiProfile,
                {
                  'windows': 'Windows PC',
                  'tv': 'Android TV / Box',
                  'mobile': 'Telefon / Tablet'
                },
                (v) => widget.settingsService.update(st.copyWith(
                    uiProfile: v,
                    uiScale: v == 'tv' ? 'tvTenFoot' : 'desktop')))),
        _optRow(
            'Arayüz Dili',
            'Menüler ve bildirimler için görüntüleme dili.',
            _segments(st.languageCode, {'tr': 'Türkçe', 'en': 'English'},
                widget.settingsService.setLanguage)),
        _optRow(
            'Sistem Bildirimleri',
            'İndirme tamamlandığında bildirim göster.',
            _segments(
                st.notificationsEnabled,
                {true: 'Açık', false: 'Kapalı'},
                (v) => widget.settingsService
                    .update(st.copyWith(notificationsEnabled: v)))),
        _optRow(
            'Otomatik Hızlı Kayıt',
            'Oyundan çıkarken son durumu otomatik kaydet.',
            _segments(
                st.autoSaveOnExit,
                {true: 'Açık', false: 'Kapalı'},
                (v) => widget.settingsService
                    .update(st.copyWith(autoSaveOnExit: v)))),
        _optRow(
            'İlk Kurulum Sihirbazı',
            'Dil, cihaz profili, kontrolcü testi ve ilk katalog bağlantısı adımlarını yeniden açın.',
            OutlinedButton.icon(
                onPressed: widget.onRelaunchOnboarding,
                icon: const Icon(Icons.replay, size: 18),
                label: const Text('Kurulum Sihirbazını Tekrar Çalıştır'))),
        _optRow(
            'İhtiyaç Anında Otomatik Çekirdek İndirme',
            'Bir oyun açıldığında gerekli bileşeni indir.',
            _segments(
                st.autoCoreDownload,
                {true: 'Açık', false: 'Kapalı'},
                (v) => widget.settingsService
                    .update(st.copyWith(autoCoreDownload: v)))),
        _optRow(
          'Kontrolcü ve Klavye Profilleri',
          'Gamepad, Atari Kolu ve PC Klavye tuş atamalarını düzenleyin.',
          OutlinedButton.icon(
            onPressed: widget.onGoToControllers,
            icon: const Icon(Icons.sports_esports_outlined, size: 18),
            label: Text(widget.strings.tabControllers),
          ),
        ),
      ],
    );
  }

  Widget _buildDisplaySection() {
    final AppSettings st = widget.settingsService.settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          widget.strings.settingsDisplay,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: ExonColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Oyun başlatma boyutu, en-boy oranı ve görüntü filtreleri doğrudan oyun ekranına uygulanır.',
          style: TextStyle(color: ExonColors.textSecondary),
        ),
        const SizedBox(height: 22),
        _optRow(
          'Ekran Modu',
          'Oyunun açılış pencere davranışı.',
          Wrap(
            spacing: 8,
            children: <Widget>[
              ChoiceChip(
                label: const Text('Tam Ekran'),
                selected: st.displayMode == GameDisplayMode.fullscreen,
                onSelected: (_) => widget.settingsService
                    .setDisplayMode(GameDisplayMode.fullscreen),
              ),
              ChoiceChip(
                label: const Text('Çerçevesiz'),
                selected: st.displayMode == GameDisplayMode.borderless,
                onSelected: (_) => widget.settingsService
                    .setDisplayMode(GameDisplayMode.borderless),
              ),
              ChoiceChip(
                label: const Text('Pencere'),
                selected: st.displayMode == GameDisplayMode.windowed,
                onSelected: (_) => widget.settingsService
                    .setDisplayMode(GameDisplayMode.windowed),
              ),
            ],
          ),
        ),
        _optRow(
          'En-Boy Oranı',
          'Klasik 4:3, geniş 16:9 veya tüm ekrana sığdırma.',
          Wrap(
            spacing: 8,
            children: <Widget>[
              ChoiceChip(
                label: const Text('Orijinal 4:3'),
                selected: st.aspectRatio == GameAspectRatio.original4x3,
                onSelected: (_) => widget.settingsService
                    .setAspectRatio(GameAspectRatio.original4x3),
              ),
              ChoiceChip(
                label: const Text('Geniş 16:9'),
                selected: st.aspectRatio == GameAspectRatio.wide16x9,
                onSelected: (_) => widget.settingsService
                    .setAspectRatio(GameAspectRatio.wide16x9),
              ),
              ChoiceChip(
                label: const Text('Ekrana Sığdır'),
                selected: st.aspectRatio == GameAspectRatio.fillScreen,
                onSelected: (_) => widget.settingsService
                    .setAspectRatio(GameAspectRatio.fillScreen),
              ),
            ],
          ),
        ),
        _optRow(
          'Görüntü Ölçekleme / Filtre',
          'Piksel sanatı için keskin veya klasik CRT tarama çizgileri.',
          Wrap(
            spacing: 8,
            children: <Widget>[
              ChoiceChip(
                label: const Text('Keskin Piksel'),
                selected: st.videoFilter == GameVideoFilter.sharpPixel,
                onSelected: (_) => widget.settingsService
                    .setVideoFilter(GameVideoFilter.sharpPixel),
              ),
              ChoiceChip(
                label: const Text('Yumuşatılmış'),
                selected: st.videoFilter == GameVideoFilter.smoothBilinear,
                onSelected: (_) => widget.settingsService
                    .setVideoFilter(GameVideoFilter.smoothBilinear),
              ),
              ChoiceChip(
                label: const Text('Klasik CRT'),
                selected: st.videoFilter == GameVideoFilter.crtScanlines,
                onSelected: (_) => widget.settingsService
                    .setVideoFilter(GameVideoFilter.crtScanlines),
              ),
            ],
          ),
        ),
        _optRow(
          'Pencere Çözünürlüğü',
          'Pencere modunda tercih edilen varsayılan boyut.',
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final String r in const <String>[
                '1280x720',
                '1600x900',
                '1920x1080'
              ])
                ChoiceChip(
                  label: Text(r),
                  selected: st.windowResolution == r,
                  onSelected: (_) =>
                      widget.settingsService.setWindowResolution(r),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _optRow(String title, String subtitle, Widget control) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: ExonColors.line)),
      ),
      child: Flex(
        direction: MediaQuery.sizeOf(context).width < 1200
            ? Axis.vertical
            : Axis.horizontal,
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: MediaQuery.sizeOf(context).width < 1200
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: <Widget>[
          Flexible(
            fit: FlexFit.loose,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: ExonColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: ExonColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 24, height: 12),
          SingleChildScrollView(
              scrollDirection: Axis.horizontal, child: control),
        ],
      ),
    );
  }

  Widget _buildStorageSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text(
          'Depolama ve Dizin Yapısı',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: ExonColors.textPrimary,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: ExonColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: ExonColors.line),
          ),
          child: Text(
            'Kök Dizin: ${widget.paths.rootDir.path}\n'
            'ROM Dizini: ${widget.paths.romsRoot.path}\n'
            'Çekirdekler: ${widget.paths.coresRoot.path}\n'
            'Medya Önbelleği: ${widget.paths.mediaRoot.path}\n'
            'Kayıtlar: ${widget.paths.savesRoot.path}',
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12.5,
              height: 1.8,
              color: ExonColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUpdatesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text(
          'Sistem ve Güncelleme',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: ExonColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Mevcut Sürüm: v${widget.updateService.currentVersion} • Hedef: ${widget.targetConfig.displayLabel} (${widget.targetConfig.releaseAssetName})',
          style: const TextStyle(color: ExonColors.textSecondary),
        ),
        const SizedBox(height: 20),
        ElevatedButton.icon(
          onPressed: _checkingUpdate ? null : _checkUpdates,
          icon: const Icon(Icons.system_update_alt, size: 18),
          label: Text(_checkingUpdate
              ? 'Kontrol Ediliyor...'
              : 'GitHub Releases Güncelleme Kontrol Et'),
        ),
        if (_updateResult != null) ...<Widget>[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: ExonColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color:
                    _updateResult!.hasUpdate ? ExonColors.ok : ExonColors.line,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _updateResult!.error != null
                      ? 'Bağlantı / Kontrol Hatası: ${_updateResult!.error}'
                      : _updateResult!.hasUpdate
                          ? 'Yeni Sürüm Mevcut: ${_updateResult!.latestTag}'
                          : 'Uygulamanız güncel (v${widget.updateService.currentVersion}).',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _updateResult!.hasUpdate
                        ? ExonColors.ok
                        : _updateResult!.error != null
                            ? ExonColors.err
                            : ExonColors.textPrimary,
                  ),
                ),
                if (_updateResult!.hasUpdate &&
                    (_updateResult!.releaseNotes ?? '').isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    _updateResult!.releaseNotes!,
                    maxLines: 8,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: ExonColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                ],
                if (_updateProgressText != null) ...<Widget>[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: _updateProgress > 0 ? _updateProgress : null,
                    minHeight: 4,
                    backgroundColor: ExonColors.line,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(ExonColors.accent),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _updateProgressText!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: ExonColors.accentText,
                    ),
                  ),
                ],
                if (_updateResult!.hasUpdate) ...<Widget>[
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _installingUpdate ? null : _installUpdate,
                    icon: const Icon(Icons.download, size: 18),
                    label: Text(
                      _installingUpdate
                          ? (_updateProgress >= 1
                              ? 'Kurulum hazırlanıyor…'
                              : 'İndiriliyor…')
                          : 'İndir ve Güncelle',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _PlatformFocus extends StatefulWidget {
  const _PlatformFocus({required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;
  @override
  State<_PlatformFocus> createState() => _PlatformFocusState();
}

class _PlatformFocusState extends State<_PlatformFocus> {
  bool hovered = false, focused = false;
  @override
  Widget build(BuildContext context) {
    final active = hovered || focused;
    return InkWell(
        onTap: widget.onTap,
        onFocusChange: (v) => setState(() => focused = v),
        onHover: (v) => setState(() => hovered = v),
        child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: const Cubic(.2, .7, .2, 1),
            transform: Matrix4.translationValues(0, active ? -3 : 0, 0),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                boxShadow: active
                    ? const [
                        BoxShadow(color: ExonColors.accent, spreadRadius: 2),
                        BoxShadow(color: ExonColors.accentRing, spreadRadius: 7)
                      ]
                    : null),
            child: widget.child));
  }
}
