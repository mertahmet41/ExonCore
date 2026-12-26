import 'package:flutter/material.dart';

class ExonLoop extends StatefulWidget {
  const ExonLoop(
      {super.key, required this.duration, required this.builder, this.child});
  final Duration duration;
  final Widget Function(double, Widget?) builder;
  final Widget? child;
  @override
  State<ExonLoop> createState() => _ExonLoopState();
}

class _ExonLoopState extends State<ExonLoop>
    with SingleTickerProviderStateMixin {
  late final _clock =
      AnimationController(vsync: this, duration: widget.duration);
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.stop();
      _clock.value = 0;
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: _clock,
      child: widget.child,
      builder: (_, child) => widget.builder(_clock.value, child));
}

class DownloadStripes extends StatelessWidget {
  const DownloadStripes(
      {super.key, required this.progress, required this.child});
  final double progress;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (progress <= 0 || progress >= 1) return child;
    return Stack(children: [
      child,
      Positioned.fill(
          child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                  widthFactor: progress,
                  heightFactor: 1,
                  child: ClipRect(
                      child: ExonLoop(
                          duration: const Duration(milliseconds: 800),
                          builder: (phase, _) =>
                              CustomPaint(painter: _StripePainter(phase)))))))
    ]);
  }
}

class _StripePainter extends CustomPainter {
  const _StripePainter(this.phase);
  final double phase;
  @override
  void paint(Canvas canvas, Size size) {
    final brush = Paint()
      ..strokeWidth = 4.95
      ..color = const Color(0x24ffffff);
    for (double x = 14 * phase - size.height - 14;
        x < size.width + 14;
        x += 14) {
      canvas.drawLine(
          Offset(x, 0), Offset(x + size.height, size.height), brush);
    }
  }

  @override
  bool shouldRepaint(_StripePainter old) => old.phase != phase;
}
