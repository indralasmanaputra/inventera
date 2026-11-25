import 'package:flutter/widgets.dart';

import '../../core/theme/theme.dart';
import 'app_icon.dart';

/// Pasangan warna latar/ikon untuk [IconTile], sesuai kombinasi di HTML.
enum IconTileTone {
  /// bg-primary-soft, text-primary.
  primarySoft(AppColors.primarySoft, AppColors.primary),

  /// bg-surface-container, text-primary.
  surfaceContainer(AppColors.surfaceContainer, AppColors.primary),

  /// bg-success-container, text-on-success-container.
  success(AppColors.successContainer, AppColors.onSuccessContainer),

  /// bg-warning-container, text-on-warning-container.
  warning(AppColors.warningContainer, AppColors.onWarningContainer),

  /// bg-danger-container, text-on-danger-container.
  danger(AppColors.dangerContainer, AppColors.onDangerContainer),

  /// bg-on-primary/15, text-on-primary — di atas kartu biru.
  onPrimary(Color(0x26FFFFFF), AppColors.onPrimary);

  const IconTileTone(this.background, this.foreground);

  final Color background;
  final Color foreground;
}

/// Kotak ikon berwarna.
///
/// Ukuran yang dipakai di referensi:
/// - [IconTile.small]  32px, rounded-sm, ikon 16 — kartu KPI Beranda.
/// - [IconTile.medium] 36px, rounded-md, ikon 16 — baris aktivitas & pengaturan.
/// - [IconTile.large]  40px, rounded-md, ikon 18 — Aksi Cepat.
/// - [IconTile.circle] bulat dengan ukuran bebas — unggah foto (48/20),
///   dialog hapus (44/20), status kosong (56/24).
class IconTile extends StatelessWidget {
  const IconTile({
    super.key,
    required this.icon,
    this.tone = IconTileTone.primarySoft,
    this.size = 36,
    this.iconSize = AppIconSize.titleMd,
    this.borderRadius = AppRadius.mdAll,
  });

  const IconTile.small({super.key, required this.icon, this.tone = IconTileTone.primarySoft})
    : size = 32,
      iconSize = AppIconSize.titleMd,
      borderRadius = AppRadius.smAll;

  const IconTile.medium({super.key, required this.icon, this.tone = IconTileTone.primarySoft})
    : size = 36,
      iconSize = AppIconSize.titleMd,
      borderRadius = AppRadius.mdAll;

  const IconTile.large({super.key, required this.icon, this.tone = IconTileTone.primarySoft})
    : size = 40,
      iconSize = AppIconSize.titleLg,
      borderRadius = AppRadius.mdAll;

  const IconTile.circle({
    super.key,
    required this.icon,
    this.tone = IconTileTone.primarySoft,
    this.size = 48,
    this.iconSize = AppIconSize.headlineMd,
  }) : borderRadius = AppRadius.fullAll;

  final IconData icon;
  final IconTileTone tone;
  final double size;
  final double iconSize;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tone.background, borderRadius: borderRadius),
      child: AppIcon(icon, size: iconSize, color: tone.foreground),
    );
  }
}
