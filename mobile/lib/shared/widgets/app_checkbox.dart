import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/theme.dart';
import 'app_icon.dart';

/// Checkbox bulat seperti di referensi (plugin Tailwind Forms + `rounded`).
///
/// Tercentang: bg-primary dengan centang putih. Kosong: bg-surface, border outline.
/// Ukuran 16px ("Ingat saya") atau 20px (Notifikasi Stok Menipis).
class AppCheckbox extends StatelessWidget {
  const AppCheckbox({super.key, required this.value, required this.onChanged, this.size = 16, this.semanticLabel});

  final bool value;
  final ValueChanged<bool>? onChanged;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: value,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: AnimatedContainer(
          duration: AppMotion.stateChange,
          curve: AppMotion.stateChangeCurve,
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: value ? AppColors.primary : AppColors.surface,
            border: value ? null : Border.all(color: AppColors.outline),
          ),
          child: value ? AppIcon(Symbols.check, size: size * 0.75, color: AppColors.onPrimary) : null,
        ),
      ),
    );
  }
}
