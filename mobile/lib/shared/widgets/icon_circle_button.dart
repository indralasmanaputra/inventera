import 'package:flutter/widgets.dart';

import '../../core/theme/theme.dart';
import 'app_icon.dart';
import 'badge.dart';
import 'pressable.dart';

enum IconCircleButtonVariant {
  /// `button-icon` — 40px, bg-surface, border outline-variant, shadow-sm
  /// (Kembali, Notifikasi).
  outlined,

  /// 40px, bg-danger-container (Hapus Barang).
  danger,

  /// 36px, bg-surface-container-low (Ubah Profil di Pengaturan).
  subtle,

  /// 40px, bg-surface/20 di atas latar gelap (Tutup / Lampu Kilat pemindai).
  /// Saat [IconCircleButton.active] = true: bg-primary.
  overlay,
}

/// Tombol ikon bulat untuk header dan aksi ringkas.
class IconCircleButton extends StatelessWidget {
  const IconCircleButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
    this.variant = IconCircleButtonVariant.outlined,
    this.showBadge = false,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;

  /// Padanan `aria-label` di HTML.
  final String semanticLabel;
  final IconCircleButtonVariant variant;

  /// Titik merah notifikasi (`badge-dot`).
  final bool showBadge;

  /// Status aktif untuk varian [IconCircleButtonVariant.overlay].
  final bool active;

  @override
  Widget build(BuildContext context) {
    final isSubtle = variant == IconCircleButtonVariant.subtle;
    final double size = isSubtle ? 36 : 40;
    final iconSize = isSubtle ? AppIconSize.titleMd : AppIconSize.titleLg;

    final (Color bg, Color fg, Border? border, List<BoxShadow>? shadow) = switch (variant) {
      IconCircleButtonVariant.outlined => (
        AppColors.surface,
        AppColors.onSurface,
        Border.all(color: AppColors.outlineVariant),
        AppShadows.sm,
      ),
      IconCircleButtonVariant.danger => (AppColors.dangerContainer, AppColors.onDangerContainer, null, null),
      IconCircleButtonVariant.subtle => (AppColors.surfaceContainerLow, AppColors.onSurface, null, null),
      IconCircleButtonVariant.overlay => (
        active ? AppColors.primary : AppColors.surface.withValues(alpha: 0.2),
        AppColors.surface,
        null,
        null,
      ),
    };

    return Pressable(
      onPressed: onPressed,
      semanticLabel: semanticLabel,
      pressedScale: 0.95,
      builder: (context, pressed) => AnimatedContainer(
        duration: AppMotion.stateChange,
        curve: AppMotion.stateChangeCurve,
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: bg, border: border, boxShadow: shadow),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            AppIcon(icon, size: iconSize, color: fg),
            // Titik di `top-2 right-2.5` (8, 10); BadgeDot menyertakan cincin 2px.
            if (showBadge) const Positioned(top: 6, right: 8, child: BadgeDot()),
          ],
        ),
      ),
    );
  }
}
