import 'package:flutter/widgets.dart';

import '../../core/theme/app_motion.dart';

/// Pembungkus sentuhan bersama untuk tombol, kartu, dan chip.
///
/// Padanan Android untuk `hover:` / `active:scale-*` di HTML: saat ditekan,
/// [builder] menerima `pressed = true` (untuk ganti warna) dan widget
/// diskalakan ke [pressedScale] selama `state-change` (120ms ease-out).
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onPressed,
    required this.builder,
    this.pressedScale = 1,
    this.semanticLabel,
  });

  final VoidCallback? onPressed;
  final Widget Function(BuildContext context, bool pressed) builder;
  final double pressedScale;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        onTapDown: enabled ? (_) => _setPressed(true) : null,
        onTapUp: enabled ? (_) => _setPressed(false) : null,
        onTapCancel: enabled ? () => _setPressed(false) : null,
        child: AnimatedScale(
          scale: _pressed ? widget.pressedScale : 1,
          duration: AppMotion.stateChange,
          curve: AppMotion.stateChangeCurve,
          child: widget.builder(context, _pressed),
        ),
      ),
    );
  }
}
