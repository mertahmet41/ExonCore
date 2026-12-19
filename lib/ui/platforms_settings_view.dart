import 'package:flutter/material.dart';

import '../config/build_target.dart';
import '../models/platform_core.dart';
import '../services/core_manager.dart';
import '../services/store_catalog_service.dart';
import '../services/update_service.dart';
import '../theme/exon_theme.dart';

/// Platformlar sekmesi: 8 sistem ve On-Demand cekirdek durumu.
class PlatformsView extends StatelessWidget {
  const PlatformsView({
    super.key,
    required this.coreManager,
  });

  final CoreManager coreManager;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(32),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 310,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 1.55,
      ),
      itemCount: PlatformCatalog.all.length,
      itemBuilder: (BuildContext context, int i) {
        final PlatformSpec spec = PlatformCatalog.all[i];
        return FutureBuilder<bool>(
          future: coreManager.isCoreInstalled(spec.platform),
          builder: (BuildContext context, AsyncSnapshot<bool> snap) {
            final bool installed = snap.data ?? false;
            return Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: ExonColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: ExonColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    spec.shortLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: ExonColors.accentText,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    spec.name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: ExonColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: <Widget>[
                      Text(
                        installed ? 'Cekirdek Hazir' : 'Ihtiyac Aninda Iner',
                        style: TextStyle(
                          fontSize: 12,
                          color: installed ? ExonColors.ok : ExonColors.warn,
                        ),
                      ),
                      const Spacer(),
                      if (!installed)
                        OutlinedButton(
                          onPressed: () =>
                              coreManager.ensureCoreReady(spec.platform),
                          child: const Text('Indir'),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Ayarlar sekmesi: ROM URL katalog ekleme, GitHub Releases uygulama ici
/// guncelleme kontrolu ve Kurulum Sihirbazini tekrar calistirma.
class SettingsView extends StatefulWidget {
  const SettingsView({
    super.key,
    required this.targetConfig,
    required this.catalogService,
    required this.updateService,
    required this.onRelaunchOnboarding,
  });

  final BuildTargetConfig targetConfig;
  final StoreCatalogService catalogService;
  final UpdateService updateService;
  final VoidCallback onRelaunchOnboarding;

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  final TextEditingController _urlCtrl = TextEditingController();
  String? _catalogMsg;
  UpdateCheckResult? _updateResult;
  bool _busy = false;

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _importUrl() async {
    if (_urlCtrl.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _catalogMsg = null;
    });
    try {
      final int added = await widget.catalogService.importFromUrl(_urlCtrl.text);
      setState(() => _catalogMsg = '$added yeni oyun kataloga eklendi.');
    } catch (e) {
      setState(() => _catalogMsg = 'Hata: $e');
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _checkUpdates() async {
    setState(() => _busy = true);
    final UpdateCheckResult res = await widget.updateService.checkForUpdates();
    setState(() {
      _updateResult = res;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(32),
      children: <Widget>[
        Text('Ayarlar ve Sistem',
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 6),
        Text(
          'Hedef paket: ${widget.targetConfig.displayLabel}  •  Surum: v${widget.updateService.currentVersion}',
          style: const TextStyle(color: ExonColors.textSecondary),
        ),
        const SizedBox(height: 24),
        // ROM Katalog URL
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: ExonColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: ExonColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'ROM Kaynagi / Katalog URL Ekle (Archive.org veya JSON)',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: ExonColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _urlCtrl,
                      decoration: const InputDecoration(
                        hintText:
                            'https://archive.org/details/... veya https://.../catalog.json',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _busy ? null : _importUrl,
                    child: const Text('Ekle ve Tara'),
                  ),
                ],
              ),
              if (_catalogMsg != null) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  _catalogMsg!,
                  style: const TextStyle(
                    fontSize: 13,
                    color: ExonColors.accentText,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        // GitHub Releases Uygulama Ici Guncelleme
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: ExonColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: ExonColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Uygulama Guncellemeleri (GitHub Releases)',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: ExonColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Hedef pakete uygun en son surumu kontrol eder, SHA-256 dogrular ve kurulumu baslatir.',
                          style: TextStyle(
                            fontSize: 12,
                            color: ExonColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: _busy ? null : _checkUpdates,
                    child: const Text('Guncellemeleri Kontrol Et'),
                  ),
                ],
              ),
              if (_updateResult != null) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  _updateResult!.error != null
                      ? 'Kontrol basarisiz: ${_updateResult!.error}'
                      : _updateResult!.hasUpdate
                          ? 'Yeni surum hazir: ${_updateResult!.latestTag} (${widget.targetConfig.releaseAssetName})'
                          : 'Uygulamaniz guncel (v${widget.updateService.currentVersion}).',
                  style: TextStyle(
                    color: _updateResult!.hasUpdate
                        ? ExonColors.ok
                        : ExonColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: widget.onRelaunchOnboarding,
            child: const Text('Kurulum Sihirbazini Tekrar Calistir'),
          ),
        ),
      ],
    );
  }
}
