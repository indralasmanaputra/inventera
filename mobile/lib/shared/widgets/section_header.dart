import 'package:flutter/widgets.dart';

import '../../core/theme/theme.dart';

/// Judul bagian (`title-md`) dengan subjudul dan tautan aksi opsional,
/// mis. "Aktivitas Terbaru — Lihat Semua", "Statistik Stok · 7 hari terakhir".
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.subtitle, this.actionLabel, this.onAction, this.trailing});

  final String title;
  final String? subtitle;

  /// Tautan teks `label-md` primary di kanan.
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Konten kanan khusus (mis. legenda grafik); mengganti [actionLabel].
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final right =
        trailing ??
        (actionLabel == null
            ? null
            : Semantics(
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onAction,
                  child: Text(actionLabel!, style: AppTypography.labelMd.copyWith(color: AppColors.primary)),
                ),
              ));

    return Row(
      spacing: AppSpacing.sm,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: AppTypography.titleMd),
              if (subtitle != null)
                Text(subtitle!, style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant)),
            ],
          ),
        ),
        ?right,
      ],
    );
  }
}
