import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/theme.dart';
import 'app_card.dart';
import 'app_icon.dart';

/// Kolom dengan garis pemisah di antara anak-anaknya (`divide-y divide-outline-variant/60`).
class DividedColumn extends StatelessWidget {
  const DividedColumn({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const Divider(), children[i]],
      ],
    );
  }
}

/// Kartu berisi daftar baris terpisah garis, dengan judul grup opsional.
///
/// Dipakai untuk "Aktivitas Terbaru" (Beranda) serta grup "Akun & Gudang" dan
/// "Preferensi" (Pengaturan). Judul grup: `label-md` on-surface-variant, px-4, gap-4.
class GroupedListCard extends StatelessWidget {
  const GroupedListCard({super.key, required this.children, this.title});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final card = AppCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: AppRadius.lgAll,
        child: DividedColumn(children: children),
      ),
    );
    if (title == null) return card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Text(title!, style: AppTypography.labelMd.copyWith(color: AppColors.onSurfaceVariant)),
        ),
        card,
      ],
    );
  }
}

/// Satu baris daftar: ikon/leading, judul `title-sm`, subjudul `body-sm`, trailing.
///
/// Bawaan p-12 gap-12 (baris di dalam [GroupedListCard]). Untuk riwayat di
/// dalam kartu berpadding, gunakan `padding: EdgeInsets.symmetric(vertical: 8)`.
class AppListTile extends StatelessWidget {
  const AppListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.subtitleMono = false,
    this.leading,
    this.trailing,
    this.showChevron = false,
    this.onPressed,
    this.padding = const EdgeInsets.all(AppSpacing.md),
  });

  final String title;
  final String? subtitle;

  /// Subjudul dengan JetBrains Mono (mis. "SKU-RAK-005 • Min. 5 unit").
  final bool subtitleMono;
  final Widget? leading;
  final Widget? trailing;

  /// Ikon `chevron_right` 24px on-surface-variant di kanan.
  final bool showChevron;
  final VoidCallback? onPressed;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final subtitleStyle = (subtitleMono ? AppTypography.monoSm : AppTypography.bodySm).copyWith(
      color: AppColors.onSurfaceVariant,
    );

    final content = Padding(
      padding: padding,
      child: Row(
        spacing: AppSpacing.md,
        children: [
          ?leading,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: AppTypography.titleSm, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (subtitle != null)
                  Text(subtitle!, style: subtitleStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          ?trailing,
          if (showChevron)
            const AppIcon(Symbols.chevron_right, size: AppIconSize.headlineLg, color: AppColors.onSurfaceVariant),
        ],
      ),
    );

    if (onPressed == null) return content;
    // `hover:bg-surface-container-low/50` → sorotan saat ditekan.
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onPressed,
        splashFactory: NoSplash.splashFactory,
        highlightColor: AppColors.surfaceContainerLow.withValues(alpha: 0.5),
        child: content,
      ),
    );
  }
}
