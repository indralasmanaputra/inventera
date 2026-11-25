import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/theme.dart';
import 'app_icon.dart';

/// Snackbar mengambang bergaya design system: bg on-surface, rounded-md,
/// ikon 16 + `body-sm` putih. Snackbar sebelumnya diganti agar tidak menumpuk.
///
/// [messenger] dapat diberikan bila [context] sudah tidak aktif (mis. setelah
/// halaman ditutup).
void showAppMessage(
  BuildContext context,
  String message, {
  IconData icon = Symbols.info,
  ScaffoldMessengerState? messenger,
}) {
  (messenger ?? ScaffoldMessenger.of(context))
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.onSurface,
        elevation: 0,
        duration: const Duration(seconds: 2),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
        content: Row(
          spacing: AppSpacing.sm,
          children: [
            AppIcon(icon, size: AppIconSize.titleMd, color: AppColors.onPrimary),
            Expanded(
              child: Text(message, style: AppTypography.bodySm.copyWith(color: AppColors.onPrimary)),
            ),
          ],
        ),
      ),
    );
}

/// Memberi tahu bahwa [feature] belum tersedia, tanpa membuka halaman kosong.
void showFeatureUnavailable(BuildContext context, String feature) =>
    showAppMessage(context, '$feature belum tersedia di versi ini.');
