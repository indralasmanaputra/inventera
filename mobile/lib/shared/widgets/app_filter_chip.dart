import 'package:flutter/widgets.dart';

import '../../core/theme/theme.dart';
import 'pressable.dart';

/// Chip filter berbentuk pil — kategori di Inventaris dan periode di Laporan.
///
/// Terpilih: bg-primary, teks putih. Tidak terpilih: bg-surface, border
/// outline-variant, teks on-surface-variant. px-12 py-8, label-md.
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({super.key, required this.label, required this.selected, required this.onPressed});

  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: Pressable(
        onPressed: onPressed,
        builder: (context, pressed) => AnimatedContainer(
          duration: AppMotion.stateChange,
          curve: AppMotion.stateChangeCurve,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.surface,
            borderRadius: AppRadius.fullAll,
            // Border sewarna latar saat terpilih agar ukuran chip tidak melompat.
            border: Border.all(color: selected ? AppColors.primary : AppColors.outlineVariant),
          ),
          child: Text(
            label,
            style: AppTypography.labelMd.copyWith(color: selected ? AppColors.onPrimary : AppColors.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}

/// Deretan [AppFilterChip] yang dapat digeser horizontal (gap-8).
class FilterChipRow extends StatelessWidget {
  const FilterChipRow({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
    this.padding = EdgeInsets.zero,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Gunakan untuk memberi margin halaman sambil tetap bisa digeser sampai tepi.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          for (var i = 0; i < labels.length; i++)
            AppFilterChip(label: labels[i], selected: i == selectedIndex, onPressed: () => onSelected(i)),
        ],
      ),
    );
  }
}
