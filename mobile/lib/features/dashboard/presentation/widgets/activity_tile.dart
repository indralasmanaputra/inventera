import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/dashboard_summary.dart';
import '../dashboard_labels.dart';

/// Baris "Aktivitas Terbaru": kotak ikon 36px, nama barang, jenis • waktu,
/// dan jumlah bertanda di kanan (`label-md` tabular).
///
/// [showDetails] (Riwayat Aktivitas): waktu lengkap `24 Nov 2026 • 10:24 WIB`,
/// lalu catatan dan stok akhir bila ada.
class ActivityTile extends StatelessWidget {
  const ActivityTile({super.key, required this.activity, required this.now, this.showDetails = false});

  final StockActivity activity;
  final DateTime now;
  final bool showDetails;

  /// `24 Nov 2026 • 10:24 WIB`
  static String fullTime(DateTime time) => '${AppFormatters.date(time)} • ${AppFormatters.timeWib(time)}';

  /// `Stok akhir 12 pcs`
  static String stockAfterLabel(int stock, String unit) => 'Stok akhir ${AppFormatters.quantity(stock, unit)}';

  @override
  Widget build(BuildContext context) {
    final (IconData icon, IconTileTone tone, String kind, Color amountColor, bool negative) = switch (activity.type) {
      StockActivityType.inbound => (
        Symbols.south_west,
        IconTileTone.success,
        'Stok masuk',
        AppColors.onSuccessContainer,
        false,
      ),
      StockActivityType.outbound => (
        Symbols.north_east,
        IconTileTone.danger,
        'Stok keluar',
        AppColors.onDangerContainer,
        true,
      ),
      StockActivityType.newItem => (Symbols.add_box, IconTileTone.primarySoft, 'Barang baru', AppColors.primary, false),
      StockActivityType.removed => (
        Symbols.delete,
        IconTileTone.surfaceContainer,
        'Barang dihapus',
        AppColors.onSurfaceVariant,
        true,
      ),
    };
    final removed = activity.type == StockActivityType.removed;
    final leading = IconTile.medium(icon: icon, tone: tone);
    final trailing = Text(
      // Penghapusan bukan pergerakan barang, jadi tanpa angka bertanda.
      removed
          ? 'Dihapus'
          : AppFormatters.quantity(negative ? -activity.quantity : activity.quantity, activity.unit, signed: true),
      style: AppTypography.labelMd.tabular.copyWith(color: amountColor),
    );

    if (!showDetails) {
      return AppListTile(
        leading: leading,
        title: activity.itemName,
        subtitle: '$kind • ${DashboardLabels.activityTime(activity.time, now)}',
        trailing: trailing,
      );
    }

    // Gaya sama dengan [AppListTile] (p-12 gap-12), tetapi subjudul boleh
    // beberapa baris: waktu lengkap, catatan, stok akhir.
    final muted = AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant);
    final note = activity.note;
    final stockAfter = activity.stockAfter;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.md,
        children: [
          leading,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(activity.itemName, style: AppTypography.titleSm, maxLines: 2, overflow: TextOverflow.ellipsis),
                Text('$kind • ${fullTime(activity.time)}', style: muted.tabular),
                if (note != null)
                  Text(
                    note,
                    key: const Key('activity-note'),
                    style: muted,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                if (stockAfter != null)
                  Text(
                    stockAfterLabel(stockAfter, activity.unit),
                    key: const Key('activity-stock-after'),
                    style: AppTypography.labelSm.tabular.copyWith(color: AppColors.onSurface),
                  ),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}
