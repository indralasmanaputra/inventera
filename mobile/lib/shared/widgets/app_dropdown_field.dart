import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/theme.dart';
import 'app_icon.dart';
import 'app_text_field.dart';

/// Pilihan berlabel (padanan `<select>` Kategori / Satuan di form barang).
///
/// px-12 py-12, body-md, rounded-md, border outline-variant, chevron di kanan.
class AppDropdownField<T> extends StatelessWidget {
  const AppDropdownField({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    required this.itemLabel,
    this.label,
  });

  final String? label;
  final List<T> items;
  final T? value;
  final ValueChanged<T?>? onChanged;
  final String Function(T item) itemLabel;

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.bodyMd.copyWith(color: AppColors.onSurface);

    final shell = FieldShell(
      child: Padding(
        padding: const EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.sm),
        // py-12 + line-height 20 = 44; dengan border 1px → 46px, sama dengan
        // input body-md (terverifikasi lewat render).
        child: SizedBox(
          height: 44,
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isExpanded: true,
              isDense: true,
              style: style,
              dropdownColor: AppColors.surface,
              borderRadius: AppRadius.mdAll,
              icon: const AppIcon(Symbols.expand_more, size: AppIconSize.headlineMd, color: AppColors.onSurfaceVariant),
              onChanged: onChanged,
              selectedItemBuilder: (context) => [
                for (final item in items)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(itemLabel(item), style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
              ],
              items: [
                for (final item in items)
                  DropdownMenuItem<T>(
                    value: item,
                    child: Text(itemLabel(item), style: style),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    if (label == null) return shell;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: [FieldLabel(label!), shell],
    );
  }
}
