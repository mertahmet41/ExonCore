import 'package:flutter/material.dart';

import '../config/build_target.dart';
import '../services/onboarding_machine.dart';
import '../theme/exon_theme.dart';

/// Ortam secimi olmayan 4 adimli, deterministik Kurulum Sihirbazi ekrani.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.machine,
    required this.targetConfig,
    required this.storageRootPath,
    required this.onCompleted,
  });

  final OnboardingMachine machine;
  final BuildTargetConfig targetConfig;
  final String storageRootPath;
  final VoidCallback onCompleted;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final TextEditingController _urlController = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.machine.addListener(_onMachineChanged);
  }

  void _onMachineChanged() {
    if (widget.machine.state.isCompleted) {
      widget.onCompleted();
    }
  }

  @override
  void dispose() {
    widget.machine.removeListener(_onMachineChanged);
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.machine,
      builder: (BuildContext context, Widget? _) {
        final OnboardingState st = widget.machine.state;
        return Scaffold(
          backgroundColor: ExonColors.bg0,
          body: SafeArea(
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
                  child: Row(
                    children: <Widget>[
                      Text(
                        'EXONCORE KURULUM • ${widget.targetConfig.displayLabel.toUpperCase()}',
                        style: const TextStyle(
                          letterSpacing: 2.2,
                          fontWeight: FontWeight.w800,
                          color: ExonColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        child: LinearProgressIndicator(
                          value: (st.stepIndex + 1) / st.totalSteps,
                          minHeight: 3,
                          backgroundColor: ExonColors.line,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            ExonColors.accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 24),
                      TextButton(
                        onPressed: st.isBusy ? null : widget.machine.skip,
                        child: const Text('Kurulumu Atla'),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: _buildStepBody(st),
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
                  child: Row(
                    children: <Widget>[
                      if (st.canGoBack)
                        OutlinedButton(
                          onPressed: widget.machine.back,
                          child: const Text('Geri'),
                        ),
                      const Spacer(),
                      if (st.errorMessage != null)
                        Padding(
                          padding: const EdgeInsets.only(right: 16),
                          child: Text(
                            st.errorMessage!,
                            style: const TextStyle(
                              color: ExonColors.err,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ElevatedButton(
                        onPressed: st.isBusy ? null : () => widget.machine.next(),
                        child: Text(
                          st.step == OnboardingStep.catalogSource
                              ? 'Kurulumu Tamamla'
                              : 'Devam Et',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStepBody(OnboardingState st) {
    switch (st.step) {
      case OnboardingStep.welcomeLanguage:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('ADIM 1 / 4',
                style: TextStyle(color: ExonColors.accentText, fontSize: 12)),
            const SizedBox(height: 8),
            Text('Hos Geldiniz ve Dil Secimi',
                style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 10),
            Text(
              'Bu paket ${widget.targetConfig.displayLabel} icin yapilandirildi. Arayuz dilini secin; oyun aciklamalari Turkce seciliyse otomatik cevrilir.',
              style: const TextStyle(color: ExonColors.textSecondary),
            ),
            const SizedBox(height: 22),
            Wrap(
              spacing: 12,
              children: <Widget>[
                ChoiceChip(
                  label: const Text('Turkce'),
                  selected: st.languageCode == 'tr',
                  onSelected: (_) => widget.machine.setLanguage('tr'),
                ),
                ChoiceChip(
                  label: const Text('English'),
                  selected: st.languageCode == 'en',
                  onSelected: (_) => widget.machine.setLanguage('en'),
                ),
              ],
            ),
          ],
        );
      case OnboardingStep.storagePermission:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('ADIM 2 / 4',
                style: TextStyle(color: ExonColors.accentText, fontSize: 12)),
            const SizedBox(height: 8),
            Text('Dizin ve Yazma Yetkisi Kontrolu',
                style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 12),
            Text(
              'ROM, cekirdek, medya onbellegi ve hesap bazli kayit dizini:\n${widget.storageRootPath}',
              style: const TextStyle(color: ExonColors.textSecondary),
            ),
            const SizedBox(height: 20),
            Row(
              children: <Widget>[
                Icon(
                  st.storageVerified ? Icons.check_circle : Icons.error_outline,
                  color: st.storageVerified ? ExonColors.ok : ExonColors.warn,
                ),
                const SizedBox(width: 10),
                Text(
                  st.storageVerified
                      ? 'Yazma ve okuma yetkisi dogrulandi.'
                      : 'Dizin yetkisi dogrulanamadi.',
                  style: const TextStyle(color: ExonColors.textPrimary),
                ),
                const SizedBox(width: 16),
                OutlinedButton(
                  onPressed:
                      st.isBusy ? null : widget.machine.checkStoragePermission,
                  child: const Text('Tekrar Kontrol Et'),
                ),
              ],
            ),
          ],
        );
      case OnboardingStep.controllerCheck:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('ADIM 3 / 4',
                style: TextStyle(color: ExonColors.accentText, fontSize: 12)),
            const SizedBox(height: 8),
            Text('Kontrolcu ve Giris Hazirligi',
                style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 12),
            Text(
              widget.targetConfig.enableTouchVirtualControls
                  ? 'Dokunmatik oyun ici sanal kontrolcu katmani etkin. Ayrica 5 Bluetooth/USB oyun koluna kadar Kontrolculer sekmesinden esleme yapabilirsiniz.'
                  : '5 Gamepad + 2 TV Kumandasi slotu hazir. Bagli kollar otomatik algilanir; Kontrolculer sekmesinden canli tus atamasi yapabilirsiniz.',
              style: const TextStyle(color: ExonColors.textSecondary),
            ),
          ],
        );
      case OnboardingStep.catalogSource:
      case OnboardingStep.completed:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('ADIM 4 / 4',
                style: TextStyle(color: ExonColors.accentText, fontSize: 12)),
            const SizedBox(height: 8),
            Text('Ilk ROM Kaynagi / Katalog URL (Opsiyonel)',
                style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 16),
            TextField(
              controller: _urlController,
              onChanged: widget.machine.setCatalogUrl,
              decoration: const InputDecoration(
                hintText:
                    'https://archive.org/details/... veya https://.../catalog.json',
                prefixIcon: Icon(Icons.link),
              ),
            ),
          ],
        );
    }
  }
}
