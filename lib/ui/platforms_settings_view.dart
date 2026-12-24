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

/// Mockup Platformlar (.plat-grid) ile birebir 4 sutunlu gorsel platform kartlari.
class PlatformsView extends StatefulWidget {
  const PlatformsView({
    super.key,
    required this.coreManager,
    required this.catalogService,
    required this.onSelectPlatform,
  });

  final CoreManager coreManager;
  final StoreCatalogService catalogService;
  final ValueChanged<ExonPlatform> onSelectPlatform;

  @override
  State<PlatformsView> createState() => _PlatformsViewState();
}

class _PlatformsViewState extends State<PlatformsView> {
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.catalogService,
      builder: (BuildContext context, Widget? _) {
        final List<GameEntry> all = widget.catalogService.allGames;
        return Padding(
          padding: const EdgeInsets.fromLTRB(48, 28, 48, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Platformlar',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: ExonColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Sistem çekirdekleri ihtiyaç anında indirilir. Bir platformdaki ilk oyununuzu açtığınızda gerekli bileşen otomatik hazırlanır.',
                style: TextStyle(color: ExonColors.textSecondary),
              ),
              const SizedBox(height: 22),
              Expanded(
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 340,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    mainAxisExtent: 348,
                  ),
                  itemCount: PlatformCatalog.all.length,
                  itemBuilder: (BuildContext context, int i) {
                    final PlatformSpec spec = PlatformCatalog.all[i];
                    final int count = all
                        .where((GameEntry g) => g.platform == spec.platform)
                        .length;
                    final int installedCount = all
                        .where((GameEntry g) =>
                            g.platform == spec.platform && g.isInstalled)
                        .length;
                    return FutureBuilder<bool>(
                      future: widget.coreManager.isCoreInstalled(spec.platform),
                      builder:
                          (BuildContext context, AsyncSnapshot<bool> snap) {
                        final bool coreReady = snap.data ?? false;
                        return InkWell(
                          onTap: () => widget.onSelectPlatform(spec.platform),
                          borderRadius: BorderRadius.circular(10),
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
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          spec.name,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            color: ExonColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        _pcRow(
                                          'Kütüphanede',
                                          '$count oyun • $installedCount yüklü',
                                        ),
                                        const SizedBox(height: 6),
                                        Wrap(
                                          alignment: WrapAlignment.spaceBetween,
                                          runSpacing: 4,
                                          children: <Widget>[
                                            const Text(
                                              'Sistem Çekirdeği',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: ExonColors.textSecondary,
                                              ),
                                            ),
                                            ExonStatusPill(
                                              label: coreReady
                                                  ? 'Çekirdek Hazır'
                                                  : 'Otomatik İner',
                                              tone: coreReady
                                                  ? PillTone.ok
                                                  : PillTone.warn,
                                            ),
                                          ],
                                        ),
                                        const Spacer(),
                                        _pcRow(
                                          'Bileşen Boyutu',
                                          '${spec.coreSizeMb.toStringAsFixed(1)} MB',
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
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      children: <Widget>[
        Text(k,
            style:
                const TextStyle(fontSize: 12, color: ExonColors.textSecondary)),
        Text(v,
            style:
                const TextStyle(fontSize: 12, color: ExonColors.textPrimary)),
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
      final int added = await widget.catalogService.importFromUrl(
        raw,
        forcedPlatform: _forcedPlatform,
      );
      setState(() {
        _statusErr = false;
        _statusMsg =
            '$added oyun başarıyla tarandı ve Mağaza aramasına eklendi.';
      });
    } catch (e) {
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
            widget.strings.settingsUpdates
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
              width: 268,
              decoration: const BoxDecoration(
                color: ExonColors.bg1,
                border: Border(right: BorderSide(color: ExonColors.line)),
              ),
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: <Widget>[
                  _menuItem(SettingsSection.general, Icons.tune,
                      widget.strings.settingsGeneral),
                  _menuItem(SettingsSection.display, Icons.desktop_windows,
                      widget.strings.settingsDisplay),
                  _menuItem(SettingsSection.sources, Icons.public,
                      widget.strings.settingsSources),
                  _menuItem(SettingsSection.cores, Icons.memory,
                      widget.strings.settingsCores),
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
          'ROM indirme sitesi / HTML dizin linki, Archive.org koleksiyon URL adresi veya JSON katalog linki girin. Eklenen tüm kaynaklar doğrudan Mağaza aramasında çıkar ve tek tıkla indirilir.',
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
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '${e.timestamp}   ${e.message}',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          color: c,
                        ),
                      ),
                    );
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
            Container(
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
                            Text(
                              src.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: ExonColors.textPrimary,
                              ),
                            ),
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
                  OutlinedButton(
                    onPressed: scanning ? null : () => _importUrl(src.url),
                    child: const Text('Yeniden Tara'),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Kaynağı Sil',
                    icon: const Icon(Icons.delete_outline,
                        color: ExonColors.textSecondary),
                    onPressed: () => widget.catalogService.removeSource(src.id),
                  ),
                ],
              ),
            ),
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
                                  '${spec.coreId} • ${spec.coreSizeMb.toStringAsFixed(1)} MB',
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
                                await widget.coreManager
                                    .ensureCoreReady(spec.platform);
                                if (mounted) setState(() {});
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
        Text(
          'Hedef: ${widget.targetConfig.displayLabel} — Tüm değişiklikler anında kaydedilir.',
          style: const TextStyle(color: ExonColors.textSecondary),
        ),
        const SizedBox(height: 22),
        _optRow(
          'Arayüz Dili / Interface Language',
          'Seçilen dil tüm sekmelerde, menülerde ve metadata çevirisinde anlık etki eder.',
          Wrap(
            spacing: 8,
            children: <Widget>[
              ChoiceChip(
                label: const Text('Türkçe'),
                selected: st.languageCode == 'tr',
                onSelected: (_) => widget.settingsService.setLanguage('tr'),
              ),
              ChoiceChip(
                label: const Text('English'),
                selected: st.languageCode == 'en',
                onSelected: (_) => widget.settingsService.setLanguage('en'),
              ),
            ],
          ),
        ),
        _optRow(
          'Oyundan Çıkarken Otomatik Kaydet',
          'Oturum kapatılırken Slot 1 üzerine otomatik hızlı kayıt alır.',
          Switch(
            value: st.autoSaveOnExit,
            onChanged: (bool v) =>
                widget.settingsService.update(st.copyWith(autoSaveOnExit: v)),
          ),
        ),
        _optRow(
          'İhtiyaç Anında Otomatik Çekirdek İndirme',
          'Yüklü olmayan bir platformun oyunu açıldığında ilgili libretro çekirdeğini indirir.',
          Switch(
            value: st.autoCoreDownload,
            onChanged: (bool v) =>
                widget.settingsService.update(st.copyWith(autoCoreDownload: v)),
          ),
        ),
        _optRow(
          'Kontrolcü ve Klavye Profilleri',
          'Gamepad, Atari Kolu ve PC Klavye tuş atamalarını düzenleyin.',
          OutlinedButton.icon(
            onPressed: widget.onGoToControllers,
            icon: const Icon(Icons.sports_esports_outlined, size: 18),
            label: Text(widget.strings.tabControllers),
          ),
        ),
        _optRow(
          'Hızlı Başlangıç Sihirbazı',
          'İlk açılış kurulum sihirbazını isteğe bağlı olarak yeniden çalıştırın.',
          OutlinedButton.icon(
            onPressed: widget.onRelaunchOnboarding,
            icon: const Icon(Icons.replay, size: 18),
            label: const Text('Kurulum Sihirbazını Tekrar Çalıştır'),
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
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: ExonColors.line)),
      ),
      child: Flex(
        direction: MediaQuery.sizeOf(context).width < 1200
            ? Axis.vertical
            : Axis.horizontal,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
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
                          ? 'İndiriliyor...'
                          : 'İndir ve Güncelle (${widget.targetConfig.releaseAssetName})',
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
