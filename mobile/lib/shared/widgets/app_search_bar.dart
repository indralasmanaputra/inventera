import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/theme.dart';
import 'app_icon.dart';
import 'app_text_field.dart';
import 'badge.dart';

/// Kolom pencarian (`searchbar-standard`) di halaman Inventaris.
///
/// Ikon cari 16px (pl-12), input px-8 py-12, tombol filter `tune` primary (pr-12),
/// shadow-sm dan cincin fokus seperti input lainnya.
class AppSearchBar extends StatelessWidget {
  const AppSearchBar({
    super.key,
    this.controller,
    this.focusNode,
    this.hintText = 'Cari nama barang, SKU, atau barcode...',
    this.onChanged,
    this.onSubmitted,
    this.onFilterPressed,
    this.onCleared,
    this.filterActive = false,
    this.showFilterButton = true,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onFilterPressed;

  /// Dipanggil setelah tombol hapus (×) mengosongkan [controller].
  /// Tombol × hanya tampil bila [controller] diisi dan teksnya tidak kosong,
  /// seperti tombol hapus bawaan `<input type="search">` di referensi.
  final VoidCallback? onCleared;

  /// Menampilkan titik [BadgeDot] di ikon filter saat ada filter lanjutan aktif
  /// (status/urutan) yang tidak terlihat langsung di halaman.
  final bool filterActive;

  /// `false` menyembunyikan tombol filter `tune` (halaman tanpa panel filter,
  /// mis. Penjualan). Bawaan `true` seperti di Inventaris.
  final bool showFilterButton;

  @override
  Widget build(BuildContext context) {
    return FieldShell(
      shadow: AppShadows.sm,
      child: Row(
        children: [
          const Padding(
            padding: EdgeInsets.only(left: AppSpacing.md),
            child: AppIcon(Symbols.search, size: AppIconSize.titleMd, color: AppColors.onSurfaceVariant),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              textInputAction: TextInputAction.search,
              style: AppTypography.bodyMd.copyWith(color: AppColors.onSurface),
              cursorColor: AppColors.primary,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: hintText,
                hintStyle: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.md),
              ),
            ),
          ),
          if (controller != null)
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller!,
              builder: (context, value, _) {
                if (value.text.isEmpty) return const SizedBox.shrink();
                return Semantics(
                  button: true,
                  label: 'Hapus pencarian',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      controller!.clear();
                      onCleared?.call();
                    },
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.md),
                      child: AppIcon(Symbols.close, size: AppIconSize.titleMd, color: AppColors.onSurfaceVariant),
                    ),
                  ),
                );
              },
            ),
          if (!showFilterButton)
            const SizedBox(width: AppSpacing.md)
          else
            Semantics(
              button: true,
              label: 'Filter lanjutan',
              value: filterActive ? 'aktif' : null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onFilterPressed,
                child: Padding(
                  padding: const EdgeInsets.only(
                    left: AppSpacing.xs,
                    right: AppSpacing.md,
                    top: AppSpacing.md,
                    bottom: AppSpacing.md,
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const AppIcon(Symbols.tune, size: AppIconSize.titleMd, color: AppColors.primary),
                      if (filterActive)
                        const Positioned(top: -4, right: -5, child: BadgeDot(key: Key('search-filter-active'))),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
