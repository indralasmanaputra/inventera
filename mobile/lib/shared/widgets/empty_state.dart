import 'package:flutter/widgets.dart';

import '../../core/theme/theme.dart';
import 'app_button.dart';
import 'app_card.dart';
import 'app_icon.dart';
import 'icon_tile.dart';

/// Status kosong, mis. "Barang Tidak Ditemukan" di Inventaris.
///
/// Kartu tanpa bayangan, py-48 px-16, isi rata tengah gap-12: ikon bulat 56px
/// (primary-soft, ikon 24), judul `title-md`, pesan `body-md`, tombol soft kecil.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      showShadow: false,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.md,
        children: [
          IconTile.circle(icon: icon, size: 56, iconSize: AppIconSize.headlineLg),
          Column(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.xs,
            children: [
              Text(title, style: AppTypography.titleMd, textAlign: TextAlign.center),
              Text(
                message,
                style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ],
          ),
          if (actionLabel != null)
            AppButton(
              label: actionLabel!,
              onPressed: onAction,
              variant: AppButtonVariant.soft,
              size: AppButtonSize.small,
            ),
        ],
      ),
    );
  }
}
