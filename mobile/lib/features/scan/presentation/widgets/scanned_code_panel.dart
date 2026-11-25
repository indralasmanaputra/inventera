import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/scanned_code.dart';

/// Panel hasil: kode yang terbaca (mono) beserta asalnya, dan "Pindai Lagi".
///
/// Pencocokan kode dengan data Inventaris belum dilakukan di versi ini.
class ScannedCodePanel extends StatelessWidget {
  const ScannedCodePanel({super.key, required this.code, required this.onScanAgain});

  final ScannedCode code;
  final VoidCallback onScanAgain;

  static const String matchingUnavailable = 'Pencocokan dengan data inventaris belum tersedia di versi ini.';

  @override
  Widget build(BuildContext context) {
    final muted = AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.md,
      children: [
        Row(
          spacing: AppSpacing.sm,
          children: [
            const IconTile.medium(icon: Symbols.check_circle, tone: IconTileTone.success),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Kode Terbaca', style: AppTypography.titleSm),
                  Text(code.source == ScanSource.camera ? 'Dibaca dari kamera' : 'Dari input manual', style: muted),
                ],
              ),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLow,
            borderRadius: AppRadius.mdAll,
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: SelectableText(
            code.value,
            key: const Key('scanned-code-value'),
            style: AppTypography.monoSm.copyWith(color: AppColors.onSurface),
          ),
        ),
        Text(matchingUnavailable, style: muted),
        AppButton(label: 'Pindai Lagi', icon: Symbols.qr_code_scanner, onPressed: onScanAgain, expand: true),
      ],
    );
  }
}
