import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Dialog konfirmasi checkout (non-destruktif).
///
/// Tampilan dan animasi sama dengan [ConfirmDialog] (lebar maks. 330, rounded-lg,
/// p-24, [AppDialogRoute]), tetapi ikon primary-soft dan tombol utama primary.
/// Mengembalikan `true` bila pengguna memilih simpan.
Future<bool> showCheckoutConfirmDialog(BuildContext context, {required String message}) async {
  final result = await Navigator.of(context, rootNavigator: true).push<bool>(
    AppDialogRoute<bool>(
      barrierLabel: 'Periksa Lagi',
      builder: (context) => CheckoutConfirmDialog(
        message: message,
        onConfirm: () => Navigator.of(context).pop(true),
        onCancel: () => Navigator.of(context).pop(false),
      ),
    ),
  );
  return result ?? false;
}

class CheckoutConfirmDialog extends StatelessWidget {
  const CheckoutConfirmDialog({super.key, required this.message, required this.onConfirm, required this.onCancel});

  final String message;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 330),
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
                    const IconTile.circle(icon: Symbols.receipt_long, size: 44, iconSize: AppIconSize.headlineMd),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSpacing.xs,
                      children: [
                        Text('Simpan Transaksi?', style: AppTypography.titleLg),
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
                              label: 'Periksa Lagi',
                              onPressed: onCancel,
                              variant: AppButtonVariant.neutral,
                              size: AppButtonSize.medium,
                              expand: true,
                            ),
                          ),
                          Expanded(
                            child: AppButton(
                              label: 'Ya, Simpan',
                              onPressed: onConfirm,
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
