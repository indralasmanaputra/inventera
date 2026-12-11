import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/inventory_item.dart';
import '../domain/stock_movement.dart';
import 'widgets/inventory_item_card.dart';
import 'widgets/item_photo.dart';
import 'widgets/stock_adjust_sheet.dart';

/// Detail Barang — diterjemahkan dari `design-reference/detail_barang_inventera/code.html`.
///
/// Memuat ulang otomatis saat repository berubah (mis. setelah diubah atau
/// stok disesuaikan). Hapus memakai dialog konfirmasi; riwayat stok tetap disimpan.
class ItemDetailPage extends StatefulWidget {
  const ItemDetailPage({super.key, required this.repository, required this.itemId});

  final InventoryRepository repository;
  final String itemId;

  @override
  State<ItemDetailPage> createState() => _ItemDetailPageState();
}

class _ItemDetailPageState extends State<ItemDetailPage> {
  static const int _historyLimit = 10;

  InventoryItem? _item;
  List<StockMovement> _history = const [];
  bool _loading = true;

  /// Setelah dihapus, halaman akan ditutup — jangan tampilkan "tidak ditemukan".
  bool _deleted = false;

  /// Pesan galat muat terakhir; hanya ditampilkan bila belum ada data.
  String? _loadError;

  @override
  void initState() {
    super.initState();
    widget.repository.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.repository.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    if (_deleted) return;
    try {
      final item = await widget.repository.fetchItem(widget.itemId);
      final history = await widget.repository.fetchMovements(itemId: widget.itemId);
      if (!mounted || _deleted) return;
      setState(() {
        _item = item;
        _history = history;
        _loading = false;
        _loadError = null;
      });
    } catch (e) {
      // Mis. server tidak terjangkau: data yang sudah tampil dibiarkan.
      if (!mounted || _deleted) return;
      setState(() {
        _loading = false;
        _loadError = e.toString();
      });
    }
  }

  void _retry() {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    _load();
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.inventory);
    }
  }

  Future<void> _adjustStock(InventoryItem item) async {
    final updated = await showStockAdjustSheet(context, item: item, repository: widget.repository);
    if (updated != null && mounted) {
      showAppMessage(
        context,
        'Stok diperbarui menjadi ${AppFormatters.quantity(updated.stock, updated.unit)}.',
        icon: Symbols.check_circle,
      );
    }
  }

  Future<void> _delete(InventoryItem item) async {
    final confirmed = await showConfirmDialog(
      context,
      icon: Symbols.delete_forever,
      title: 'Hapus Barang Ini?',
      message: 'Data ${item.name} akan dihapus dari inventaris. Riwayat pergerakan stoknya tetap disimpan.',
      confirmLabel: 'Ya, Hapus',
    );
    if (!confirmed || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    _deleted = true;
    try {
      await widget.repository.delete(item.id);
    } on InventoryItemNotFoundException {
      // Sudah terhapus — tetap kembali ke daftar.
    } catch (e) {
      // Mis. bukan admin (403) atau server tidak terjangkau: tetap di halaman ini.
      _deleted = false;
      if (mounted) showAppMessage(context, e.toString(), icon: Symbols.error);
      return;
    }
    if (!mounted) return;
    _back();
    showAppMessage(context, '${item.name} dihapus dari inventaris.', icon: Symbols.delete, messenger: messenger);
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (item == null && _loadError != null) {
      return _NotFoundView(
        onBack: _back,
        title: 'Gagal Memuat Barang',
        message: _loadError!,
        actionLabel: 'Coba Lagi',
        onAction: _retry,
      );
    }
    if (item == null) return _NotFoundView(onBack: _back);

    return Scaffold(
      bottomNavigationBar: _ActionBar(
        onEdit: () => context.push(AppRoutes.itemEdit(item.id)),
        onAdjust: () => _adjustStock(item),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final inset = ResponsiveContent.sideInset(constraints.maxWidth, ResponsiveContent.formMaxWidth);
          return ListView(
            padding: EdgeInsets.fromLTRB(inset, 0, inset, AppSpacing.xl),
            children: [
              SafeArea(
                bottom: false,
                child: AppTopBar(
                  title: 'Detail Barang',
                  onBack: _back,
                  trailing: IconCircleButton(
                    icon: Symbols.delete,
                    semanticLabel: 'Hapus Barang',
                    variant: IconCircleButtonVariant.danger,
                    onPressed: () => _delete(item),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.lg,
                  children: [
                    if (widget.repository.isDemo)
                      const InlineMessage(
                        tone: AppTone.warning,
                        icon: Symbols.info,
                        message: 'Data demo — perubahan hanya tersimpan di memori aplikasi.',
                      ),
                    _PhotoCard(item: item),
                    _InfoCard(item: item),
                    _DescriptionCard(description: item.description),
                    _HistoryCard(history: _history, limit: _historyLimit),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

String _capitalize(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// Foto 224px dengan badge status di pojok kanan atas.
class _PhotoCard extends StatelessWidget {
  const _PhotoCard({required this.item});

  final InventoryItem item;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Stack(
        children: [
          ItemPhoto(path: item.imagePath, photoBytes: item.photoBytes, photoUrl: item.photoUrl, height: 224),
          Positioned(
            top: AppSpacing.md,
            right: AppSpacing.md,
            child: StatusBadge(label: item.status.label, tone: item.status.tone, showDot: true),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.item});

  final InventoryItem item;

  @override
  Widget build(BuildContext context) {
    final stockColor = item.status == StockStatus.out ? AppColors.onDangerContainer : AppColors.onSurface;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.xs,
            children: [
              Text(item.category, style: AppTypography.labelSm.copyWith(color: AppColors.primary)),
              Text(item.name, style: AppTypography.headlineMd),
              Text(item.sku, style: AppTypography.monoSm.copyWith(color: AppColors.onSurfaceVariant)),
            ],
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.divider)),
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Column(
                spacing: AppSpacing.md,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.sm,
                    children: [
                      _Stat('Stok Saat Ini', AppFormatters.quantity(item.stock, item.unit), color: stockColor),
                      _Stat('Satuan', _capitalize(item.unit)),
                      _Stat('Harga Jual', AppFormatters.rupiahCompact(item.unitPrice), color: AppColors.primary),
                    ],
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.sm,
                    children: [
                      _Stat('Batas Minimum', AppFormatters.quantity(item.minStock, item.unit)),
                      _Stat('Harga Beli', AppFormatters.rupiahCompact(item.purchasePrice)),
                      _Stat('Nilai Stok', AppFormatters.rupiahCompact(item.stock * item.purchasePrice)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          _BarcodeBox(barcode: item.barcode),
        ],
      ),
    );
  }
}

/// Satu kolom angka: label `body-sm` + nilai `title-md` tabular.
class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, {this.color = AppColors.onSurface});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.xs,
        children: [
          Text(
            label,
            style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: AppTypography.titleMd.tabular.copyWith(color: color), maxLines: 1),
          ),
        ],
      ),
    );
  }
}

class _BarcodeBox extends StatelessWidget {
  const _BarcodeBox({required this.barcode});

  final String? barcode;

  String? get _format => switch (barcode?.length) {
    13 => 'EAN-13',
    8 => 'EAN-8',
    12 => 'UPC-A',
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          const AppIcon(Symbols.barcode, size: AppIconSize.headlineMd, color: AppColors.onSurface),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Kode Barcode', style: AppTypography.labelSm.copyWith(color: AppColors.onSurfaceVariant)),
                barcode == null
                    ? Text('Belum ada barcode', style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant))
                    : Text(barcode!, style: AppTypography.monoSm),
              ],
            ),
          ),
          if (_format != null) Text(_format!, style: AppTypography.labelSm.copyWith(color: AppColors.primary)),
        ],
      ),
    );
  }
}

class _DescriptionCard extends StatelessWidget {
  const _DescriptionCard({required this.description});

  final String? description;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          Text('Deskripsi Produk', style: AppTypography.titleSm),
          Text(
            description ?? 'Belum ada deskripsi.',
            style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.history, required this.limit});

  final List<StockMovement> history;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final shown = history.take(limit).toList();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Text('Riwayat Pergerakan Stok', style: AppTypography.titleSm),
          if (shown.isEmpty)
            Text('Belum ada pergerakan stok.', style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant))
          else
            DividedColumn(children: [for (final m in shown) _HistoryRow(movement: m)]),
          if (history.length > limit)
            Text(
              'Menampilkan $limit riwayat terbaru dari ${history.length}.',
              style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.movement});

  final StockMovement movement;

  @override
  Widget build(BuildContext context) {
    final m = movement;
    final (String title, Color color, bool negative) = switch (m.type) {
      StockMovementType.created => ('Barang Ditambahkan', AppColors.onSuccessContainer, false),
      StockMovementType.inbound => ('Stok Masuk', AppColors.onSuccessContainer, false),
      StockMovementType.outbound => ('Stok Keluar', AppColors.onDangerContainer, true),
      StockMovementType.removed => ('Barang Dihapus', AppColors.onSurfaceVariant, true),
    };
    final subtitle = ['${AppFormatters.date(m.time)} ${AppFormatters.timeWib(m.time)}', ?m.note].join(' • ');

    return AppListTile(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      title: title,
      subtitle: subtitle,
      trailing: Text(
        AppFormatters.quantity(negative ? -m.quantity : m.quantity, m.unit, signed: true),
        style: AppTypography.labelMd.tabular.copyWith(color: color),
      ),
    );
  }
}

/// Bar aksi bawah: Ubah Data (secondary) + Sesuaikan Stok (primary).
class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.onEdit, required this.onAdjust});

  final VoidCallback onEdit;
  final VoidCallback onAdjust;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.navBorder)),
      ),
      child: SafeArea(
        top: false,
        child: ResponsiveContent(
          maxWidth: ResponsiveContent.formMaxWidth,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin, vertical: AppSpacing.md),
            child: Row(
              spacing: AppSpacing.md,
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Ubah Data',
                    icon: Symbols.edit,
                    iconGap: AppSpacing.xs,
                    variant: AppButtonVariant.secondary,
                    horizontalPadding: AppSpacing.sm,
                    onPressed: onEdit,
                    expand: true,
                  ),
                ),
                Expanded(
                  child: AppButton(
                    label: 'Sesuaikan Stok',
                    icon: Symbols.add,
                    iconGap: AppSpacing.xs,
                    horizontalPadding: AppSpacing.sm,
                    onPressed: onAdjust,
                    expand: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotFoundView extends StatelessWidget {
  const _NotFoundView({
    required this.onBack,
    this.title = 'Barang Tidak Ditemukan',
    this.message = 'Barang ini tidak ada atau sudah dihapus dari inventaris.',
    this.actionLabel = 'Kembali ke Inventaris',
    this.onAction,
  });

  final VoidCallback onBack;
  final String title;
  final String message;
  final String actionLabel;

  /// Bawaan: [onBack].
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ResponsiveContent(
          maxWidth: ResponsiveContent.formMaxWidth,
          child: ListView(
            children: [
              AppTopBar(title: 'Detail Barang', onBack: onBack),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
                child: EmptyState(
                  icon: Symbols.inventory_2,
                  title: title,
                  message: message,
                  actionLabel: actionLabel,
                  onAction: onAction ?? onBack,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
