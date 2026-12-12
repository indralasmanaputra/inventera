import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../../inventory/presentation/widgets/item_photo.dart';
import '../../domain/cart.dart';
import '../../domain/sale.dart';
import '../../domain/sales_repository.dart';
import '../sales_labels.dart';
import 'checkout_confirm_dialog.dart';

/// Membuka bottom sheet Keranjang. Mengembalikan transaksi yang tersimpan,
/// atau `null` bila ditutup tanpa checkout.
///
/// Keranjang dimiliki halaman Penjualan; sheet hanya menampilkan [cart]
/// (selalu ikut data inventaris terbaru) dan memanggil callback.
Future<Sale?> showCartSheet(
  BuildContext context, {
  required ValueListenable<Cart> cart,
  required ValueListenable<String?> notice,
  required void Function(String itemId, int quantity) onQuantityChanged,
  required ValueChanged<String> onRemove,
  required Future<Sale> Function() onCheckout,
}) {
  return showModalBottomSheet<Sale>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    constraints: const BoxConstraints(maxWidth: ResponsiveContent.formMaxWidth),
    sheetAnimationStyle: const AnimationStyle(duration: AppMotion.surfaceEnter, reverseDuration: AppMotion.surfaceExit),
    builder: (_) => CartSheet(
      cart: cart,
      notice: notice,
      onQuantityChanged: onQuantityChanged,
      onRemove: onRemove,
      onCheckout: onCheckout,
    ),
  );
}

/// Isi bottom sheet: daftar barang (jumlah dapat diubah/dihapus), total, checkout.
class CartSheet extends StatefulWidget {
  const CartSheet({
    super.key,
    required this.cart,
    required this.notice,
    required this.onQuantityChanged,
    required this.onRemove,
    required this.onCheckout,
  });

  final ValueListenable<Cart> cart;

  /// Pesan penyesuaian keranjang terbaru (harga berubah, stok berkurang, …).
  final ValueListenable<String?> notice;
  final void Function(String itemId, int quantity) onQuantityChanged;
  final ValueChanged<String> onRemove;

  /// Menyimpan transaksi; melempar galat bila gagal.
  final Future<Sale> Function() onCheckout;

  @override
  State<CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends State<CartSheet> {
  bool _saving = false;
  String? _error;

  Future<void> _checkout() async {
    if (_saving) return;
    final cart = widget.cart.value;
    if (cart.isEmpty) {
      setState(() => _error = SalesLabels.checkoutError(const EmptyCartException()));
      return;
    }
    final confirmed = await showCheckoutConfirmDialog(
      context,
      message: SalesLabels.confirmMessage(cart.totalQuantity, cart.total),
    );
    if (!confirmed || !mounted) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final sale = await widget.onCheckout();
      // Umpan balik sukses ditampilkan oleh halaman; sheet cukup ditutup.
      if (mounted) Navigator.of(context).pop(sale);
    } catch (e) {
      if (mounted) setState(() => _error = SalesLabels.checkoutError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Pesan galat lama tidak berlaku lagi setelah pengguna memperbaiki keranjang.
  ///
  /// Dipanggil dari aksi pengguna (ubah jumlah/hapus), bukan dari listener
  /// keranjang: sinkronisasi inventaris selalu membuat keranjang baru walau
  /// isinya sama, sehingga listener akan menghapus pesan tanpa perbaikan apa pun.
  void _clearError() {
    if (_error != null) setState(() => _error = null);
  }

  void _changeQuantity(String itemId, int quantity) {
    _clearError();
    widget.onQuantityChanged(itemId, quantity);
  }

  void _remove(String itemId) {
    _clearError();
    widget.onRemove(itemId);
  }

  @override
  Widget build(BuildContext context) {
    // Selama menyimpan, sheet tidak boleh ditutup:
    // - PopScope menahan tombol kembali dan ketukan di luar sheet (maybePop);
    // - geseran turun memanggil Navigator.pop langsung (melewati PopScope),
    //   jadi ditangkap oleh detektor geser yang hanya aktif selama menyimpan.
    //   Struktur widget tetap sama agar state stepper tidak dibuat ulang.
    void absorb(Object _) {}
    return PopScope(
      canPop: !_saving,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragStart: _saving ? absorb : null,
        onVerticalDragUpdate: _saving ? absorb : null,
        onVerticalDragEnd: _saving ? absorb : null,
        child: _buildContent(context),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    return Padding(
      // Naik mengikuti keyboard (kolom jumlah dapat diketik).
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ValueListenableBuilder<Cart>(
        valueListenable: widget.cart,
        builder: (context, cart, _) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.lg,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: const BoxDecoration(color: AppColors.outlineVariant, borderRadius: AppRadius.fullAll),
                ),
              ),
              Row(
                spacing: AppSpacing.sm,
                children: [
                  const IconTile.medium(icon: Symbols.shopping_cart),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Keranjang', style: AppTypography.titleMd),
                        Text(
                          cart.isEmpty
                              ? 'Belum ada barang'
                              : '${AppFormatters.number(cart.lineCount)} jenis • '
                                    '${AppFormatters.number(cart.totalQuantity)} barang',
                          style: AppTypography.bodySm.tabular.copyWith(color: AppColors.onSurfaceVariant),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              ValueListenableBuilder<String?>(
                valueListenable: widget.notice,
                builder: (context, notice, _) => notice == null
                    ? const SizedBox.shrink()
                    : InlineMessage(
                        key: const Key('cart-notice'),
                        message: notice,
                        tone: AppTone.warning,
                        icon: Symbols.info,
                      ),
              ),
              if (cart.isEmpty)
                EmptyState(
                  icon: Symbols.shopping_cart,
                  title: 'Keranjang Kosong',
                  message: 'Belum ada barang di keranjang. Pilih barang dari daftar untuk mulai mencatat penjualan.',
                  actionLabel: 'Pilih Barang',
                  onAction: _saving ? null : () => Navigator.of(context).pop(),
                )
              else
                DividedColumn(
                  children: [
                    for (final line in cart.lines)
                      _CartLineRow(
                        key: ValueKey(line.item.id),
                        line: line,
                        enabled: !_saving,
                        onQuantityChanged: (q) => _changeQuantity(line.item.id, q),
                        onRemove: () => _remove(line.item.id),
                      ),
                  ],
                ),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.divider)),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: Row(
                    spacing: AppSpacing.md,
                    children: [
                      Text('Total', style: AppTypography.titleMd),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            AppFormatters.rupiah(cart.total),
                            key: const Key('cart-total'),
                            style: AppTypography.headlineMd.tabular.copyWith(color: AppColors.primary),
                            maxLines: 1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_error != null) InlineMessage(key: const Key('cart-error'), message: _error!),
              Row(
                spacing: AppSpacing.sm,
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Lanjut Pilih',
                      variant: AppButtonVariant.neutral,
                      horizontalPadding: AppSpacing.sm,
                      onPressed: _saving ? null : () => Navigator.of(context).pop(),
                      expand: true,
                    ),
                  ),
                  Expanded(
                    child: AppButton(
                      label: 'Simpan Transaksi',
                      icon: Symbols.check,
                      iconGap: AppSpacing.xs,
                      horizontalPadding: AppSpacing.sm,
                      onPressed: cart.isEmpty ? null : _checkout,
                      loading: _saving,
                      expand: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Satu baris keranjang.
///
/// Baris 1: nama + tombol hapus. Baris 2: harga satuan & subtotal (kiri),
/// [QuantityStepper] 1…stok (kanan).
class _CartLineRow extends StatelessWidget {
  const _CartLineRow({
    super.key,
    required this.line,
    required this.enabled,
    required this.onQuantityChanged,
    required this.onRemove,
  });

  final CartLine line;
  final bool enabled;
  final ValueChanged<int> onQuantityChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final item = line.item;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          Row(
            spacing: AppSpacing.sm,
            children: [
              ItemPhoto(
                key: Key('cart-photo-${item.id}'),
                path: item.imagePath,
                photoBytes: item.photoBytes,
                photoUrl: item.photoUrl,
                width: ItemPhotoSize.compact,
                height: ItemPhotoSize.compact,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: AppTypography.titleSm, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(
                      '${item.sku} • stok ${AppFormatters.quantity(item.stock, item.unit)}',
                      style: AppTypography.bodySm.tabular.copyWith(color: AppColors.onSurfaceVariant),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconCircleButton(
                icon: Symbols.delete,
                semanticLabel: 'Hapus ${item.name} dari keranjang',
                variant: IconCircleButtonVariant.subtle,
                onPressed: enabled ? onRemove : null,
              ),
            ],
          ),
          Row(
            spacing: AppSpacing.sm,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${AppFormatters.rupiah(item.unitPrice)} / ${item.unit}',
                      style: AppTypography.bodySm.tabular.copyWith(color: AppColors.onSurfaceVariant),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        AppFormatters.rupiah(line.subtotal),
                        key: Key('cart-subtotal-${item.id}'),
                        style: AppTypography.labelLg.tabular,
                        maxLines: 1,
                      ),
                    ),
                  ],
                ),
              ),
              IgnorePointer(
                ignoring: !enabled,
                child: QuantityStepper(
                  value: line.quantity,
                  min: 1,
                  max: item.stock,
                  decrementLabel: 'Kurangi jumlah ${item.name}',
                  incrementLabel: 'Tambah jumlah ${item.name}',
                  onChanged: onQuantityChanged,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
