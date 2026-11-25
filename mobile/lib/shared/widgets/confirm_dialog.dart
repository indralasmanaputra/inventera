import 'package:flutter/material.dart';

import '../../core/theme/theme.dart';
import 'app_button.dart';
import 'app_icon.dart';
import 'icon_tile.dart';

/// Menampilkan dialog konfirmasi (mis. "Hapus Barang Ini?").
///
/// Mengembalikan `true` bila tombol konfirmasi ditekan.
/// Latar on-background/50, muncul 220ms (surface-enter) dan hilang 150ms
/// (surface-exit) dengan animasi opacity + skala saja.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Batal',
}) async {
  // Navigator utama: dari dalam tab shell, dialog dan latarnya tetap menutupi
  // bottom navigation (navigator tab hanya mencakup area konten).
  final result = await Navigator.of(context, rootNavigator: true).push<bool>(
    AppDialogRoute<bool>(
      barrierLabel: cancelLabel,
      builder: (context) => ConfirmDialog(
        icon: icon,
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        onConfirm: () => Navigator.of(context).pop(true),
        onCancel: () => Navigator.of(context).pop(false),
      ),
    ),
  );
  return result ?? false;
}

/// Route dialog dengan durasi masuk/keluar berbeda sesuai token gerak.
class AppDialogRoute<T> extends PopupRoute<T> {
  AppDialogRoute({required this.builder, this.barrierLabel});

  final WidgetBuilder builder;

  @override
  final String? barrierLabel;

  @override
  Color? get barrierColor => AppColors.scrim;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => AppMotion.surfaceEnter;

  @override
  Duration get reverseTransitionDuration => AppMotion.surfaceExit;

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) {
    return builder(context);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.surfaceEnterCurve,
      reverseCurve: AppMotion.surfaceExitCurve,
    );
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(scale: Tween<double>(begin: 0.95, end: 1).animate(curved), child: child),
    );
  }
}

/// Isi dialog konfirmasi destruktif.
///
/// Lebar maks. 330px, bg-surface, rounded-lg, p-24, shadow-lg, gap-12:
/// ikon bulat 44px danger, judul `title-lg`, pesan `body-md`, dua tombol sama lebar.
class ConfirmDialog extends StatelessWidget {
  const ConfirmDialog({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.onConfirm,
    required this.onCancel,
    this.cancelLabel = 'Batal',
  });

  final IconData icon;
  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 330),
          // Ukuran mengikuti isi; bila layar terlalu pendek (lanskap), isi dapat
          // digulir sehingga tombol tetap terjangkau tanpa overflow.
          child: SingleChildScrollView(
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.xl),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppRadius.lgAll,
                  boxShadow: AppShadows.lg,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.md,
                  children: [
                    IconTile.circle(icon: icon, tone: IconTileTone.danger, size: 44, iconSize: AppIconSize.headlineMd),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSpacing.xs,
                      children: [
                        Text(title, style: AppTypography.titleLg),
                        Text(message, style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant)),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.sm),
                      child: Row(
                        spacing: AppSpacing.sm,
                        children: [
                          Expanded(
                            child: AppButton(
                              label: cancelLabel,
                              onPressed: onCancel,
                              variant: AppButtonVariant.neutral,
                              size: AppButtonSize.medium,
                              expand: true,
                            ),
                          ),
                          Expanded(
                            child: AppButton(
                              label: confirmLabel,
                              onPressed: onConfirm,
                              variant: AppButtonVariant.destructive,
                              size: AppButtonSize.medium,
                              expand: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
