import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/theme.dart';
import 'app_icon.dart';

/// Pesan status di dalam form (`role="alert"` / `role="status"`).
///
/// p-12, rounded-md, ikon 16 + `body-sm`, gap-8. Contoh: "Mohon isi alamat email
/// dan kata sandi dengan benar." (danger) atau "Barang berhasil disimpan…" (success).
class InlineMessage extends StatelessWidget {
  const InlineMessage({super.key, required this.message, this.tone = AppTone.danger, this.icon});

  final String message;
  final AppTone tone;

  /// Bawaan: `error` untuk danger, `check_circle` untuk lainnya.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(color: tone.container, borderRadius: AppRadius.mdAll),
        child: Row(
          spacing: AppSpacing.sm,
          children: [
            AppIcon(
              icon ?? (tone == AppTone.danger ? Symbols.error : Symbols.check_circle),
              size: AppIconSize.titleMd,
              color: tone.onContainer,
            ),
            Expanded(
              child: Text(message, style: AppTypography.bodySm.copyWith(color: tone.onContainer)),
            ),
          ],
        ),
      ),
    );
  }
}
