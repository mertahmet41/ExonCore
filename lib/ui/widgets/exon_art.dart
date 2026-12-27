import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/game.dart';
import '../../models/platform_core.dart';
import '../../theme/exon_theme.dart';

/// Mockup'taki altigen kobalt cerceveli ExonCore logosu.
class ExonLogoMark extends StatelessWidget {
  const ExonLogoMark({super.key, this.size = 28});
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _LogoPainter(),
    );
  }
}

class _LogoPainter extends CustomPainter {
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

    canvas.drawPath(
      hex,
      Paint()
        ..color = ExonColors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.065,
    );
    final Paint xPaint = Paint()
      ..color = ExonColors.textPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.085
      ..strokeCap = StrokeCap.square;
    canvas.drawLine(
        Offset(w * 0.33, h * 0.34), Offset(w * 0.67, h * 0.66), xPaint);
    canvas.drawLine(
        Offset(w * 0.67, h * 0.34), Offset(w * 0.33, h * 0.66), xPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

enum PillTone { neutral, ok, warn, err, accent }

/// Mockup `.pill` rozeti (noktali anlamsal durum gostergesi).
class ExonStatusPill extends StatelessWidget {
  const ExonStatusPill({
    super.key,
    required this.label,
    this.tone = PillTone.neutral,
    this.showDot = true,
  });

  final String label;
  final PillTone tone;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    late Color fg;
    late Color bg;
    late Color border;
    switch (tone) {
      case PillTone.ok:
        fg = ExonColors.ok;
        bg = const Color(0x1F10B981);
        border = const Color(0x4D10B981);
      case PillTone.warn:
        fg = ExonColors.warn;
        bg = const Color(0x1FF59E0B);
        border = const Color(0x4DF59E0B);
      case PillTone.err:
        fg = ExonColors.err;
        bg = const Color(0x1FEF4444);
        border = const Color(0x4DEF4444);
      case PillTone.accent:
        fg = ExonColors.accentText;
        bg = ExonColors.accentSoft;
        border = const Color(0x593B82F6);
      case PillTone.neutral:
        fg = ExonColors.textSecondary;
        bg = ExonColors.surface2;
        border = ExonColors.line2;
    }

    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (showDot) ...<Widget>[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(shape: BoxShape.circle, color: fg),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fg,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Mockup `.badge` ve `.badge.soft` rozeti — yalnizca kendi metni kadar genislik kaplar.
class ExonBadge extends StatelessWidget {
  const ExonBadge({super.key, required this.label, this.soft = false});
  final String label;
  final bool soft;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 25,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xB30D0F12),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: ExonColors.line2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            soft ? label : label.toUpperCase(),
            style: TextStyle(
              fontSize: 11,
              fontWeight: soft ? FontWeight.w500 : FontWeight.w700,
              letterSpacing: soft ? 0.1 : 1.1,
              color: soft ? ExonColors.textSecondary : ExonColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Mockup `<kbd>` / `.shoulder` tus etiketi.
class ExonKbdChip extends StatelessWidget {
  const ExonKbdChip({super.key, required this.label, this.subtle = false});
  final String label;
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: subtle ? Colors.transparent : ExonColors.surface2,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: ExonColors.line2),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: subtle ? ExonColors.textMuted : ExonColors.textPrimary,
        ),
      ),
    );
  }
}

double _hueForGame(String id, ExonPlatform platform) {
  const Map<ExonPlatform, double> base = <ExonPlatform, double>{
    ExonPlatform.atari: 24,
    ExonPlatform.c64: 222,
    ExonPlatform.nes: 6,
    ExonPlatform.snes: 205,
    ExonPlatform.gba: 150,
    ExonPlatform.genesis: 212,
    ExonPlatform.ps1: 200,
    ExonPlatform.psp: 190,
    ExonPlatform.arcade: 36,
  };
  int h = 2166136261;
  for (int i = 0; i < id.length; i++) {
    h ^= id.codeUnitAt(i);
    h = (h * 16777619) & 0xFFFFFFFF;
  }
  final double shift = ((h % 50) - 25).toDouble();
  return ((base[platform] ?? 205) + shift + 360) % 360;
}

int _patternIndex(String id) {
  int h = 0;
  for (int i = 0; i < id.length; i++) {
    h = (h * 31 + id.codeUnitAt(i)) & 0x7FFFFFFF;
  }
  return h % 6;
}

Color _hsl(double h, double s, double l, [double a = 1.0]) {
  return HSLColor.fromAHSL(a, h % 360, s.clamp(0.0, 1.0), l.clamp(0.0, 1.0))
      .toColor();
}

/// Mockup `data.js` cover() ile birebir estetikte 3:4 oyun kapagi.
class ExonGameCover extends StatelessWidget {
  const ExonGameCover({
    super.key,
    required this.game,
    this.compact = false,
  });

  final GameEntry game;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final image = [game.media.localCoverPath, game.media.localHeroPath]
        .whereType<String>()
        .where((path) => File(path).existsSync())
        .firstOrNull;
    if (image != null) {
      return Image.file(File(image),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) =>
              Center(child: Text(game.title, maxLines: 2)));
    }
    final PlatformSpec spec = PlatformCatalog.byPlatform(game.platform);
    final double hue = _hueForGame(game.id, game.platform);
    final int pat = _patternIndex(game.id);

    return ClipRRect(
      borderRadius: BorderRadius.circular(compact ? 3 : 6),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          CustomPaint(
            painter: _ArtPatternPainter(hue: hue, pattern: pat, isWide: false),
          ),
          // Alt okunabilirlik maskesi
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: <double>[0.38, 1.0],
                colors: <Color>[Color(0x000D0F12), Color(0xF00D0F12)],
              ),
            ),
          ),
          if (!compact) ...<Widget>[
            // Ust platform / yil seridi
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: Container(
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  color: const Color(0xC70D0F12),
                  border: Border(
                    bottom: BorderSide(color: _hsl(hue, 0.52, 0.55, 0.55)),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Text(
                      spec.shortLabel,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.8,
                        color: _hsl(hue, 0.42, 0.72),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${game.year}',
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        color: ExonColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Alt baslik ve tur
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 24,
                    height: 2.5,
                    color: _hsl(hue, 0.58, 0.58),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    game.title.toUpperCase(),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: ExonColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    game.genre.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.1,
                      color: ExonColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Mockup `data.js` hero() ve `#hero-bg::after` maskesi ile birebir 16:9 Hero arka plani.
class ExonHeroBackdrop extends StatelessWidget {
  const ExonHeroBackdrop({
    super.key,
    required this.game,
    this.showMask = true,
  });

  final GameEntry game;
  final bool showMask;

  @override
  Widget build(BuildContext context) {
    final double hue = _hueForGame(game.id, game.platform);
    final int pat = _patternIndex(game.id);
    final image = [game.media.localHeroPath, game.media.localCoverPath]
        .whereType<String>()
        .where((path) => File(path).existsSync())
        .firstOrNull;
    final String word = game.title
        .toUpperCase()
        .split(RegExp(r'\s+'))
        .first
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final String wm = word.length > 9 ? word.substring(0, 9) : word;

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (image != null)
          Image.file(File(image),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => CustomPaint(
                  painter:
                      _ArtPatternPainter(hue: hue, pattern: pat, isWide: true)))
        else ...<Widget>[
          CustomPaint(
            painter: _ArtPatternPainter(hue: hue, pattern: pat, isWide: true),
          ),
          Positioned(
            right: 28,
            bottom: 24,
            child: IgnorePointer(
              child: Text(
                wm,
                style: TextStyle(
                  fontSize: 112,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -4,
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = 2
                    ..color = _hsl(hue, 0.30, 0.80, 0.13),
                ),
              ),
            ),
          ),
        ],
        if (showMask) ...<Widget>[
          // Mockup'taki sol -> sag ve alt -> ust karartma maskeleri
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                stops: <double>[0.0, 0.32, 0.68, 1.0],
                colors: <Color>[
                  Color(0xF70D0F12),
                  Color(0xD10D0F12),
                  Color(0x400D0F12),
                  Color(0x800D0F12),
                ],
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                stops: <double>[0.0, 0.34, 0.64],
                colors: <Color>[
                  Color(0xFF0D0F12),
                  Color(0xE60D0F12),
                  Color(0x000D0F12),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Mockup `platformArt()` ile birebir 16:8 platform kart gorseli.
class ExonPlatformBanner extends StatelessWidget {
  const ExonPlatformBanner({super.key, required this.spec});
  final PlatformSpec spec;

  @override
  Widget build(BuildContext context) {
    if (const {'arcade', 'atari', 'gba', 'genesis', 'nes', 'ps1', 'psp', 'snes'}
        .contains(spec.dirName)) {
      return Image.asset('assets/platforms/${spec.dirName}.png',
          fit: BoxFit.cover, semanticLabel: spec.shortLabel);
    }
    final double hue = _hueForGame(spec.dirName, spec.platform);
    final int pat = spec.platform.index % 6;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        CustomPaint(
          painter: _ArtPatternPainter(hue: hue, pattern: pat, isWide: true),
        ),
        const ColoredBox(color: Color(0x400D0F12)),
        Positioned(
          left: 16,
          top: 12,
          child: Text(
            spec.coreDisplayName.split(' ').first.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.4,
              color: _hsl(hue, 0.42, 0.72),
            ),
          ),
        ),
        Positioned(
          left: 16,
          bottom: 12,
          child: Text(
            spec.shortLabel,
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.8,
              color: ExonColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _ArtPatternPainter extends CustomPainter {
  _ArtPatternPainter({
    required this.hue,
    required this.pattern,
    required this.isWide,
  });

  final double hue;
  final int pattern;
  final bool isWide;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);
    final Paint bg = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          _hsl(hue, 0.32, isWide ? 0.08 : 0.25),
          _hsl(hue, 0.34, isWide ? 0.22 : 0.09),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, bg);

    final Offset center =
        Offset(size.width * (isWide ? 0.72 : 0.62), size.height * 0.40);
    final Paint line1 = Paint()
      ..color = _hsl(hue, 0.42, 0.72, 0.08)
      ..strokeWidth = 1;
    final Paint line2 = Paint()
      ..color = _hsl(hue, 0.48, 0.64, 0.22)
      ..strokeWidth = isWide ? 1.5 : 1;
    final Paint accent = Paint()
      ..color = _hsl(hue, 0.56, 0.56, 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = isWide ? 2.2 : 1.5;

    switch (pattern) {
      case 0: // grid + ufuk cizgisi
        final double step = isWide ? 42 : 20;
        for (double x = 0; x < size.width; x += step) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), line1);
        }
        for (double y = 0; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), line1);
        }
        final double hy = size.height * 0.60;
        canvas.drawCircle(
          Offset(center.dx, hy - (isWide ? 46 : 24)),
          isWide ? 56 : 26,
          Paint()..color = _hsl(hue, 0.50, 0.52, 0.28),
        );
        canvas.drawLine(Offset(0, hy), Offset(size.width, hy), accent);
      case 1: // diagonal stripes
        final double w = isWide ? 52 : 24;
        final Paint fill = Paint()..color = _hsl(hue, 0.42, 0.72, 0.07);
        for (double x = -size.height;
            x < size.width + size.height;
            x += w * 2) {
          final Path p = Path()
            ..moveTo(x, 0)
            ..lineTo(x + w, 0)
            ..lineTo(x + w - size.height * 0.55, size.height)
            ..lineTo(x - size.height * 0.55, size.height)
            ..close();
          canvas.drawPath(p, fill);
        }
        final double bx = size.width * (isWide ? 0.62 : 0.48);
        final Path band = Path()
          ..moveTo(bx, 0)
          ..lineTo(bx + w * 1.1, 0)
          ..lineTo(bx + w * 1.1 - size.height * 0.55, size.height)
          ..lineTo(bx - size.height * 0.55, size.height)
          ..close();
        canvas.drawPath(band, Paint()..color = _hsl(hue, 0.54, 0.54, 0.36));
      case 2: // concentric rings
        for (int i = 1; i <= 10; i++) {
          canvas.drawCircle(
            center,
            i * (isWide ? 34 : 16),
            (i % 3 == 0 ? line2 : line1)..style = PaintingStyle.stroke,
          );
        }
        canvas.drawCircle(
          center,
          isWide ? 42 : 22,
          Paint()..color = _hsl(hue, 0.50, 0.50, 0.34),
        );
        canvas.drawCircle(center, isWide ? 68 : 34, accent);
      case 3: // rays + diamond
        final double maxLen = math.max(size.width, size.height) * 1.2;
        for (int i = 0; i < 24; i++) {
          final double a = (math.pi * 2 / 24) * i;
          canvas.drawLine(
            center,
            Offset(center.dx + math.cos(a) * maxLen,
                center.dy + math.sin(a) * maxLen),
            i % 3 == 0 ? line2 : line1,
          );
        }
        final double d = isWide ? 64 : 28;
        final Path diamond = Path()
          ..moveTo(center.dx, center.dy - d)
          ..lineTo(center.dx + d, center.dy)
          ..lineTo(center.dx, center.dy + d)
          ..lineTo(center.dx - d, center.dy)
          ..close();
        canvas.drawPath(diamond, Paint()..color = _hsl(hue, 0.50, 0.48, 0.30));
        canvas.drawPath(diamond, accent);
      case 4: // scan sun
        final double r = isWide ? 82 : 38;
        final Paint bar = Paint()..color = _hsl(hue, 0.56, 0.56, 0.45);
        for (double y = -r; y < r; y += (isWide ? 9 : 5)) {
          final double hw = math.sqrt(math.max(0, r * r - y * y));
          canvas.drawRect(
            Rect.fromLTWH(
                center.dx - hw, center.dy + y, hw * 2, isWide ? 4.5 : 2.5),
            bar,
          );
        }
      default: // blocks
        final double b = isWide ? 24 : 12;
        final Paint blk = Paint()..color = _hsl(hue, 0.44, 0.48, 0.16);
        for (double x = 0; x < size.width; x += b) {
          final int cols = ((x.toInt() ~/ b.toInt()) * 7 + 3) % 6 + 2;
          for (int j = 0; j < cols; j++) {
            canvas.drawRect(
              Rect.fromLTWH(x + 1, size.height - (j + 1) * b + 1, b - 2, b - 2),
              blk,
            );
          }
        }
        for (int k = 0; k < 5; k++) {
          canvas.drawRect(
            Rect.fromLTWH(
                center.dx - 40 + k * b, center.dy + (k % 2) * b, b - 2, b - 2),
            Paint()..color = _hsl(hue, 0.56, 0.56, 0.75),
          );
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ArtPatternPainter oldDelegate) {
    return oldDelegate.hue != hue ||
        oldDelegate.pattern != pattern ||
        oldDelegate.isWide != isWide;
  }
}
