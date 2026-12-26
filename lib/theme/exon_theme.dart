import 'package:flutter/material.dart';

/// ExonCore konsol kabugu tasarim belirtecleri.
/// Onaylanmis prototipteki (`mockup/styles.css`) renk paleti ve tipografi ile birebir uyumludur.
abstract final class ExonColors {
  static const Color bg0 = Color(0xFF0D0F12);
  static const Color bg1 = Color(0xFF14171C);
  static const Color surface = Color(0xFF1C2026);
  static const Color surface2 = Color(0xFF232830);
  static const Color surface3 = Color(0xFF2A303A);
  static const Color line = Color(0xFF2A303A);
  static const Color line2 = Color(0xFF363D49);

  static const Color accent = Color(0xFF3B82F6);
  static const Color accentRing = Color(0x593B82F6); // rgba(59, 130, 246, 0.35)
  static const Color accentSoft = Color(0x1F3B82F6);
  static const Color accentText = Color(0xFF93B8F8);

  static const Color ok = Color(0xFF10B981);
  static const Color warn = Color(0xFFF59E0B);
  static const Color err = Color(0xFFEF4444);

  static const Color textPrimary = Color(0xFFF3F4F6);
  static const Color textSecondary = Color(0xFF9CA3AF);
  static const Color textMuted = Color(0xFF6B7280);
}

enum UiScaleMode {
  desktop,
  tvTenFoot,
}

enum DeviceProfile {
  windowsPc,
  androidTv,
  mobileTouch,
}

abstract final class ExonTheme {
  static ThemeData build({UiScaleMode scale = UiScaleMode.desktop}) {
    final bool isTv = scale == UiScaleMode.tvTenFoot;
    final double factor = isTv ? 1.2 : 1.0;

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: ExonColors.bg0,
      canvasColor: ExonColors.bg1,
      cardColor: ExonColors.surface,
      dividerColor: ExonColors.line,
      colorScheme: const ColorScheme.dark(
        primary: ExonColors.accent,
        onPrimary: Colors.white,
        secondary: ExonColors.accentText,
        surface: ExonColors.surface,
        onSurface: ExonColors.textPrimary,
        error: ExonColors.err,
        onError: Colors.white,
      ),
      textTheme: TextTheme(
        displaySmall: TextStyle(
          fontSize: 34 * factor,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
          color: ExonColors.textPrimary,
        ),
        headlineMedium: TextStyle(
          fontSize: 24 * factor,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
          color: ExonColors.textPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 16 * factor,
          fontWeight: FontWeight.w600,
          color: ExonColors.textPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: 14 * factor,
          color: ExonColors.textSecondary,
          height: 1.5,
        ),
        bodySmall: TextStyle(
          fontSize: 12 * factor,
          color: ExonColors.textMuted,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ExonColors.bg1,
        hintStyle: const TextStyle(color: ExonColors.textMuted),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: ExonColors.line2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: ExonColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: ExonColors.accent, width: 2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ExonColors.accent,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: EdgeInsets.symmetric(
            horizontal: 20 * factor,
            vertical: 14 * factor,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          textStyle: TextStyle(
            fontSize: 14 * factor,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ExonColors.textPrimary,
          side: const BorderSide(color: ExonColors.line2),
          padding: EdgeInsets.symmetric(
            horizontal: 16 * factor,
            vertical: 12 * factor,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
      ),
    );
  }
}

class ExonEntrance extends StatelessWidget {
  const ExonEntrance(
      {super.key,
      required this.child,
      required this.duration,
      this.from = const Offset(0, 10)});
  final Widget child;
  final Duration duration;
  final Offset from;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration:
          MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration,
      curve: const Cubic(.2, .7, .2, 1),
      child: child,
      builder: (_, value, content) => Opacity(
        opacity: value,
        child: Transform.translate(offset: from * (1 - value), child: content),
      ),
    );
  }
}

Future<T?> showExonDialog<T>(
    {required BuildContext context, required WidgetBuilder builder}) {
  return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierColor: const Color(0x99000000),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      transitionDuration: Duration(
          milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 250),
      pageBuilder: (ctx, _, __) => SafeArea(child: Builder(builder: builder)),
      transitionBuilder: (ctx, anim, _, child) {
        final t = const Cubic(.2, .7, .2, 1).transform(anim.value);
        return Opacity(
            opacity: const Interval(0, .8).transform(anim.value),
            child: Transform.scale(scale: .96 + .04 * t, child: child));
      });
}

String lastPlayedLabel(DateTime? date) {
  if (date == null) return 'Henüz oynanmadı';
  final elapsed = DateTime.now().difference(date);
  if (elapsed.inMinutes < 1) return 'Az önce';
  if (elapsed.inMinutes < 60) return '${elapsed.inMinutes} dk önce';
  if (elapsed.inHours < 24) return '${elapsed.inHours} saat önce';
  if (elapsed.inDays == 1) return 'Dün';
  return '${elapsed.inDays} gün önce';
}
