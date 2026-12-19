import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/exon_theme.dart';

/// Sade ve kisa (2.4 sn), atlanabilir konsol acilis animasyonu.
/// Ucuz neon/parilti olmadan vektor logo + ince zamanlama cizgisi kullanir.
class BootSplashScreen extends StatefulWidget {
  const BootSplashScreen({
    super.key,
    required this.onFinished,
  });

  final VoidCallback onFinished;

  @override
  State<BootSplashScreen> createState() => _BootSplashScreenState();
}

class _BootSplashScreenState extends State<BootSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..addStatusListener((AnimationStatus status) {
        if (status == AnimationStatus.completed) {
          _finish();
        }
      });
    _controller.forward();
  }

  void _finish() {
    if (_completed) return;
    _completed = true;
    widget.onFinished();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: (FocusNode _, KeyEvent event) {
        if (event is KeyDownEvent) {
          _finish();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _finish,
        child: Scaffold(
          backgroundColor: ExonColors.bg0,
          body: Center(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (BuildContext context, Widget? child) {
                final double fade =
                    Curves.easeOut.transform((_controller.value * 2.4).clamp(0, 1));
                return Opacity(
                  opacity: fade,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const _ExonLogoMark(size: 56),
                      const SizedBox(height: 20),
                      const Text(
                        'EXONCORE',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 6.5,
                          color: ExonColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 28),
                      SizedBox(
                        width: 220,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            value: _controller.value,
                            minHeight: 2.5,
                            backgroundColor: ExonColors.line,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              ExonColors.accent,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Atlamak icin herhangi bir tusa basin',
                        style: TextStyle(
                          fontSize: 12,
                          color: ExonColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ExonLogoMark extends StatelessWidget {
  const _ExonLogoMark({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _ExonLogoPainter(),
    );
  }
}

class _ExonLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Path hex = Path()
      ..moveTo(w * 0.5, h * 0.08)
      ..lineTo(w * 0.89, h * 0.30)
      ..lineTo(w * 0.89, h * 0.70)
      ..lineTo(w * 0.5, h * 0.92)
      ..lineTo(w * 0.11, h * 0.70)
      ..lineTo(w * 0.11, h * 0.30)
      ..close();

    final Paint framePaint = Paint()
      ..color = ExonColors.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;
    canvas.drawPath(hex, framePaint);

    final Paint crossPaint = Paint()
      ..color = ExonColors.textPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.square;
    canvas.drawLine(Offset(w * 0.33, h * 0.34), Offset(w * 0.67, h * 0.66), crossPaint);
    canvas.drawLine(Offset(w * 0.67, h * 0.34), Offset(w * 0.33, h * 0.66), crossPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
