import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/theme.dart';
import 'app_icon.dart';
import 'pressable.dart';

/// Pengatur jumlah stok (form Tambah/Ubah Barang).
///
/// Wadah bg-surface-container-low, rounded-md, p-4, border outline-variant, gap-8.
/// Tombol kurang: 32px bg-surface + shadow-sm. Tombol tambah: 32px bg-primary.
/// Nilai di tengah: lebar 48px, `title-md` tabular, dapat diketik.
class QuantityStepper extends StatefulWidget {
  const QuantityStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max,
    this.decrementLabel = 'Kurangi stok',
    this.incrementLabel = 'Tambah stok',
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int? max;

  /// Label aksesibilitas tombol kurang/tambah (bawaan untuk form stok).
  final String decrementLabel;
  final String incrementLabel;

  @override
  State<QuantityStepper> createState() => _QuantityStepperState();
}

class _QuantityStepperState extends State<QuantityStepper> {
  late final TextEditingController _controller = TextEditingController(text: '${widget.value}');

  @override
  void didUpdateWidget(QuantityStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    final text = '${widget.value}';
    if (_controller.text != text && int.tryParse(_controller.text) != widget.value) {
      _controller.text = text;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int _clamp(int v) {
    var result = v < widget.min ? widget.min : v;
    if (widget.max != null && result > widget.max!) result = widget.max!;
    return result;
  }

  void _set(int v) {
    final next = _clamp(v);
    _controller.text = '$next';
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.sm,
        children: [
          _StepButton(
            icon: Symbols.remove,
            label: widget.decrementLabel,
            background: AppColors.surface,
            foreground: AppColors.onSurface,
            onPressed: widget.value > widget.min ? () => _set(widget.value - 1) : null,
          ),
          SizedBox(
            width: 48,
            child: TextField(
              controller: _controller,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: AppTypography.titleMd.tabular,
              cursorColor: AppColors.primary,
              decoration: const InputDecoration(isCollapsed: true, border: InputBorder.none),
              onChanged: (text) {
                final parsed = int.tryParse(text);
                if (parsed != null) widget.onChanged(_clamp(parsed));
              },
            ),
          ),
          _StepButton(
            icon: Symbols.add,
            label: widget.incrementLabel,
            background: AppColors.primary,
            foreground: AppColors.onPrimary,
            onPressed: (widget.max == null || widget.value < widget.max!) ? () => _set(widget.value + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPressed: onPressed,
      semanticLabel: label,
      pressedScale: 0.95,
      builder: (context, pressed) => Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: background, borderRadius: AppRadius.smAll, boxShadow: AppShadows.sm),
        child: AppIcon(icon, size: AppIconSize.titleMd, color: foreground),
      ),
    );
  }
}
