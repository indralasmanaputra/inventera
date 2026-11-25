import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/theme.dart';
import 'icon_circle_button.dart';

/// Padding header halaman di referensi: `px-16 pt-24 pb-12`.
const EdgeInsets kAppHeaderPadding = EdgeInsets.fromLTRB(
  AppSpacing.pageMargin,
  AppSpacing.xl,
  AppSpacing.pageMargin,
  AppSpacing.md,
);

/// Header judul besar untuk halaman tab (Inventaris, Laporan, Pengaturan).
///
/// Judul `headline-lg`, subjudul `body-sm` on-surface-variant, aksi opsional di kanan.
class AppLargeHeader extends StatelessWidget {
  const AppLargeHeader({super.key, required this.title, this.subtitle, this.trailing, this.subtitleTabular = false});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  /// Untuk subjudul berisi angka, mis. "1.248 total barang tercatat".
  final bool subtitleTabular;

  @override
  Widget build(BuildContext context) {
    final subtitleStyle = AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant);
    return Padding(
      padding: kAppHeaderPadding,
      child: Row(
        spacing: AppSpacing.md,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: AppTypography.headlineLg),
                if (subtitle != null) Text(subtitle!, style: subtitleTabular ? subtitleStyle.tabular : subtitleStyle),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Header halaman turunan (Detail Barang, Tambah/Ubah Barang).
///
/// Tombol Kembali bulat 40px di kiri, judul `title-lg` di tengah, dan aksi
/// opsional di kanan. Bila [trailing] kosong, disisipkan ruang 40px
/// (`<span class="w-10 h-10">`) agar judul tetap di tengah.
class AppTopBar extends StatelessWidget {
  const AppTopBar({super.key, required this.title, required this.onBack, this.trailing});

  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: kAppHeaderPadding,
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          IconCircleButton(icon: Symbols.arrow_back, onPressed: onBack, semanticLabel: 'Kembali'),
          Expanded(
            child: Text(
              title,
              style: AppTypography.titleLg,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          trailing ?? const SizedBox(width: 40, height: 40),
        ],
      ),
    );
  }
}
