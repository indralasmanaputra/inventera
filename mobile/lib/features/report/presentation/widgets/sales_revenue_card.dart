import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Kartu unggulan "Total Omzet" — gaya sama dengan kartu "Nilai Aset" di Beranda:
/// bg-primary tanpa border, label `label-md`, kotak ikon on-primary/15,
/// nilai `headline-lg` tabular putih, keterangan `body-sm` putih.
class SalesRevenueCard extends StatelessWidget {
  const SalesRevenueCard({super.key, required this.value, required this.caption});

  /// Omzet yang sudah diformat, mis. `Rp 1.580.500`.
  final String value;

  /// Mis. `Rata-rata Rp 526.833 per transaksi`.
  final String caption;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: AppColors.primary,
      showBorder: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.sm,
        children: [
          Row(
            spacing: AppSpacing.xs,
            children: [
              Expanded(
                child: Text(
                  'Total Omzet',
                  style: AppTypography.labelMd.copyWith(color: AppColors.onPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const IconTile.small(icon: Symbols.payments, tone: IconTileTone.onPrimary),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.xs,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  key: const Key('sales-report-revenue'),
                  style: AppTypography.headlineLg.tabular.copyWith(color: AppColors.onPrimary),
                  maxLines: 1,
                ),
              ),
              Text(
                caption,
                key: const Key('sales-report-average'),
                style: AppTypography.bodySm.tabular.copyWith(color: AppColors.onPrimary),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
