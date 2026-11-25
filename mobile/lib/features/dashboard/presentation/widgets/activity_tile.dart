import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/dashboard_summary.dart';
import '../dashboard_labels.dart';

/// Baris "Aktivitas Terbaru": kotak ikon 36px, nama barang, jenis • waktu,
/// dan jumlah bertanda di kanan (`label-md` tabular).
class ActivityTile extends StatelessWidget {
  const ActivityTile({super.key, required this.activity, required this.now});

  final StockActivity activity;
  final DateTime now;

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

    return AppListTile(
      leading: IconTile.medium(icon: icon, tone: tone),
      title: activity.itemName,
      subtitle: '$kind • ${DashboardLabels.activityTime(activity.time, now)}',
      trailing: Text(
        // Penghapusan bukan pergerakan barang, jadi tanpa angka bertanda.
        removed
            ? 'Dihapus'
            : AppFormatters.quantity(negative ? -activity.quantity : activity.quantity, activity.unit, signed: true),
        style: AppTypography.labelMd.tabular.copyWith(color: amountColor),
      ),
    );
  }
}
