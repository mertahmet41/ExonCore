import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 2B D-Pad ve klavye/kumanda navigasyon sarmalayicisi.
/// - Yon tuslari, Enter, Esc ve Q/E sekme gecislerini yonetir.
/// - Bir TextField / EditableText odaktayken harf/yon tuslarini kilitlemez;
///   yalnizca Esc ile metin kutusundan cikarir.
class ConsoleDpadScope extends StatelessWidget {
  const ConsoleDpadScope({
    super.key,
    required this.child,
    this.onPreviousTab,
    this.onNextTab,
    this.onBack,
  });

  final Widget child;
  final VoidCallback? onPreviousTab;
  final VoidCallback? onNextTab;
  final VoidCallback? onBack;

  bool _isEditingText() {
    final FocusNode? primary = FocusManager.instance.primaryFocus;
    final BuildContext? ctx = primary?.context;
    if (ctx == null) return false;
    return ctx.widget is EditableText ||
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: false,
      onKeyEvent: (FocusNode node, KeyEvent event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;

        final LogicalKeyboardKey key = event.logicalKey;
        if (_isEditingText()) {
          if (key == LogicalKeyboardKey.escape ||
              key == LogicalKeyboardKey.goBack) {
            FocusManager.instance.primaryFocus?.unfocus();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        }

        if ((key == LogicalKeyboardKey.keyQ ||
                key == LogicalKeyboardKey.gameButtonLeft1) &&
            onPreviousTab != null) {
          onPreviousTab!();
          return KeyEventResult.handled;
        }
        if ((key == LogicalKeyboardKey.keyE ||
                key == LogicalKeyboardKey.gameButtonRight1) &&
            onNextTab != null) {
          onNextTab!();
          return KeyEventResult.handled;
        }
        if ((key == LogicalKeyboardKey.escape ||
                key == LogicalKeyboardKey.goBack) &&
            onBack != null) {
          onBack!();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: child,
    );
  }
}
