import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/cart.dart';

/// Bar ringkasan keranjang di bawah halaman Penjualan.
///
/// Gaya sama dengan bar aksi Detail Barang: bg-surface, border atas
/// outline-variant/70, px-16 py-12. Kiri: jumlah barang + total (primary);
/// kanan: tombol "Lihat Keranjang" (nonaktif bila keranjang kosong).
class CartSummaryBar extends StatelessWidget {
  const CartSummaryBar({super.key, required this.cart, required this.onOpenCart});

  final Cart cart;
  final VoidCallback onOpenCart;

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
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin, vertical: AppSpacing.md),
            child: Row(
              spacing: AppSpacing.md,
              children: [
                Expanded(
                  child: Column(
                    key: const Key('cart-summary'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        cart.isEmpty ? 'Keranjang kosong' : '${AppFormatters.number(cart.totalQuantity)} barang',
                        style: AppTypography.bodySm.tabular.copyWith(color: AppColors.onSurfaceVariant),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          AppFormatters.rupiah(cart.total),
                          key: const Key('cart-summary-total'),
                          style: AppTypography.titleLg.tabular.copyWith(color: AppColors.primary),
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                ),
                AppButton(
                  label: 'Lihat Keranjang',
                  icon: Symbols.shopping_cart,
                  size: AppButtonSize.medium,
                  onPressed: cart.isEmpty ? null : onOpenCart,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
