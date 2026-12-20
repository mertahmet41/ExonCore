import 'package:flutter/material.dart';

import '../theme/exon_theme.dart';
import 'widgets/exon_art.dart';

class StartupTask {
  const StartupTask({
    required this.label,
    required this.run,
  });

  final String label;
  final Future<void> Function() run;
}

/// Gercek arka plan baslatma islemlerini yuruten animasyonlu yuklenme ekrani.
/// Sahte bekleme veya "Atlamak icin tiklayin" yoktur; gercek islemler bitince
/// otomatik ve akici olarak bir sonraki ekrana gecer.
class BootSplashScreen extends StatefulWidget {
  const BootSplashScreen({
    super.key,
    required this.tasks,
    required this.onFinished,
  });

  final List<StartupTask> tasks;
  final VoidCallback onFinished;

  @override
  State<BootSplashScreen> createState() => _BootSplashScreenState();
}

class _BootSplashScreenState extends State<BootSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  double _progress = 0.0;
  String _statusText = 'Sistem baslatiliyor...';
  String? _errorText;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _runAllTasks();
  }

  Future<void> _runAllTasks() async {
    final int total = widget.tasks.length;
    if (total == 0) {
      if (mounted) widget.onFinished();
      return;
    }

    for (int i = 0; i < total; i++) {
      if (!mounted) return;
      final StartupTask task = widget.tasks[i];
      setState(() {
        _statusText = task.label;
        _progress = i / total;
      });
      try {
        await task.run();
      } catch (e) {
        if (!mounted) return;
        setState(() => _errorText = 'Baslatma uyarisi (${task.label}): $e');
      }
      if (!mounted) return;
      setState(() => _progress = (i + 1) / total);
    }

    if (!mounted || _done) return;
    setState(() {
      _statusText = 'Hazir';
      _progress = 1.0;
      _done = true;
    });
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (mounted) widget.onFinished();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ExonColors.bg0,
      body: Center(
        child: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AnimatedBuilder(
                animation: _pulseCtrl,
                builder: (BuildContext _, Widget? child) {
                  final double scale = 0.96 + (_pulseCtrl.value * 0.06);
                  return Transform.scale(scale: scale, child: child);
                },
                child: const ExonLogoMark(size: 60),
              ),
              const SizedBox(height: 22),
              RichText(
                text: const TextSpan(
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 6.0,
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
              const SizedBox(height: 30),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: _progress),
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  builder: (BuildContext _, double val, Widget? __) {
                    return LinearProgressIndicator(
                      value: val,
                      minHeight: 3.5,
                      backgroundColor: ExonColors.line,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        ExonColors.accent,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      _statusText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: ExonColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '%${(_progress * 100).round()}',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: ExonColors.accentText,
                    ),
                  ),
                ],
              ),
              if (_errorText != null) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  _errorText!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11.5, color: ExonColors.warn),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
