import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../../inventory/domain/inventory_filter.dart';
import '../../inventory/domain/inventory_item.dart';
import '../domain/cart.dart';
import '../domain/sale.dart';
import '../domain/sales_repository.dart';
import 'sales_labels.dart';
import 'widgets/cart_sheet.dart';
import 'widgets/cart_summary_bar.dart';
import 'widgets/sale_product_tile.dart';

/// Penjualan Baru — memilih barang dari inventaris, mengisi keranjang, checkout.
///
/// Mengikuti pola Inventaris (pencarian + chip kategori, muat ulang otomatis)
/// dan Detail Barang (layar penuh tanpa bottom nav, bar aksi bawah).
///
/// Keranjang selalu diselaraskan dengan data inventaris terbaru
/// ([Cart.syncWith]) setiap kali [inventory] berubah, sehingga harga dan total
/// yang terlihat sama dengan snapshot yang disimpan saat checkout. Keranjang
/// hanya hidup selama halaman terbuka.
class SalesPage extends StatefulWidget {
  const SalesPage({super.key, required this.inventory, required this.sales});

  final InventoryRepository inventory;
  final SalesRepository sales;

  @override
  State<SalesPage> createState() => _SalesPageState();
}

class _SalesPageState extends State<SalesPage> {
  static const String _allLabel = 'Semua';

  final _searchController = TextEditingController();
  final _cart = ValueNotifier<Cart>(const Cart());

  /// Penyesuaian keranjang terbaru, ditampilkan di sheet Keranjang.
  final _notice = ValueNotifier<String?>(null);

  List<InventoryItem>? _items;
  Object? _error;
  bool _loading = true;
  String _query = '';
  String? _category;

  /// Selama checkout, stok berkurang dan inventaris memberi sinyal; keranjang
  /// tidak diselaraskan agar tidak muncul penyesuaian palsu.
  bool _checkingOut = false;

  /// Keluar halaman sudah dikonfirmasi.
  bool _allowPop = false;

  @override
  void initState() {
    super.initState();
    widget.inventory.changes.addListener(_reloadSilently);
    _load();
  }

  @override
  void dispose() {
    widget.inventory.changes.removeListener(_reloadSilently);
    _searchController.dispose();
    _cart.dispose();
    _notice.dispose();
    super.dispose();
  }

  void _reloadSilently() => _load(showLoading: false);

  Future<void> _load({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final items = await widget.inventory.fetchItems();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
        _error = null;
        final category = _category;
        if (category != null && !InventoryFilter.categoriesOf(items).contains(category)) _category = null;
      });
      if (!_checkingOut) _syncCart(items);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  /// Menyelaraskan keranjang dengan [items]; memberi tahu bila ada penyesuaian.
  void _syncCart(List<InventoryItem> items, {bool announce = true}) {
    final result = _cart.value.syncWith(items);
    _cart.value = result.cart;
    if (result.adjustments.isEmpty) return;
    final message = SalesLabels.adjustments(result.adjustments);
    _notice.value = message;
    if (announce && mounted) showAppMessage(context, message, icon: Symbols.info);
  }

  void _add(InventoryItem item) {
    try {
      _cart.value = _cart.value.add(item);
      setState(() {});
    } on InsufficientStockException {
      showAppMessage(context, SalesLabels.stockLimit(item.name, item.stock, item.unit));
    } on ItemOutOfStockException catch (e) {
      showAppMessage(context, e.toString());
    }
  }

  void _setQuantity(String itemId, int quantity) {
    try {
      _cart.value = _cart.value.setQuantity(itemId, quantity);
      setState(() {});
    } on Exception {
      // Nilai stepper selalu dibatasi 1…stok; abaikan masukan yang tidak valid.
    }
  }

  void _remove(String itemId) {
    _cart.value = _cart.value.remove(itemId);
    setState(() {});
  }

  /// Dipanggil dari sheet. Gagal → muat ulang & selaraskan, lalu galat asli diteruskan.
  ///
  /// Umpan balik sukses ditampilkan di sini (bukan dari hasil sheet), memakai
  /// messenger yang diambil sebelum `await`, sehingga tetap tampil walau sheet
  /// atau halaman sudah tidak aktif saat transaksi selesai.
  Future<Sale> _checkout() async {
    final messenger = ScaffoldMessenger.of(context);
    _checkingOut = true;
    try {
      final sale = await widget.sales.checkout(_cart.value);
      if (mounted) {
        _cart.value = const Cart();
        _notice.value = null;
        setState(() {});
      }
      final messengerContext = messenger.context;
      if (messengerContext.mounted) {
        showAppMessage(messengerContext, SalesLabels.saved(sale), icon: Symbols.check_circle, messenger: messenger);
      }
      return sale;
    } catch (_) {
      _checkingOut = false;
      if (mounted) await _resyncAfterFailedCheckout();
      rethrow;
    } finally {
      _checkingOut = false;
    }
  }

  /// Memuat ulang inventaris & menyelaraskan keranjang setelah checkout gagal.
  ///
  /// Kegagalannya sendiri (mis. jaringan) diabaikan agar tidak menggantikan
  /// galat checkout asli yang lebih menjelaskan bagi pengguna.
  Future<void> _resyncAfterFailedCheckout() async {
    try {
      final items = await widget.inventory.fetchItems();
      if (!mounted) return;
      setState(() => _items = items);
      // Pesan galat checkout sudah menjelaskan; penyesuaian cukup tampil di sheet.
      _syncCart(items, announce: false);
    } catch (_) {
      // Keranjang dibiarkan; akan diselaraskan pada perubahan inventaris berikutnya.
    }
  }

  Future<void> _openCart() async {
    _notice.value = null;
    await showCartSheet(
      context,
      cart: _cart,
      notice: _notice,
      onQuantityChanged: _setQuantity,
      onRemove: _remove,
      onCheckout: _checkout,
    );
    if (mounted) setState(() {});
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.dashboard);
    }
  }

  Future<void> _back() async {
    if (_cart.value.isEmpty || _allowPop) {
      _close();
      return;
    }
    final discard = await showConfirmDialog(
      context,
      icon: Symbols.remove_shopping_cart,
      title: 'Kosongkan Keranjang?',
      message: 'Barang di keranjang akan dihapus dan transaksi tidak disimpan. Stok barang tidak berubah.',
      confirmLabel: 'Ya, Kosongkan',
      cancelLabel: 'Lanjut Belanja',
    );
    if (discard && mounted) {
      setState(() => _allowPop = true);
      _close();
    }
  }

  void _resetSearch() {
    _searchController.clear();
    setState(() {
      _query = '';
      _category = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = _items ?? const <InventoryItem>[];
    final categories = InventoryFilter.categoriesOf(items);
    final results = InventoryFilter.apply(items, query: _query, category: _category);
    final cart = _cart.value;

    return PopScope(
      canPop: cart.isEmpty || _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        bottomNavigationBar: ValueListenableBuilder<Cart>(
          valueListenable: _cart,
          builder: (context, cart, _) => CartSummaryBar(cart: cart, onOpenCart: _openCart),
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            // Tablet/desktop: konten di tengah (maks. 960) dan barang 2 kolom.
            final inset = ResponsiveContent.sideInset(constraints.maxWidth);
            final contentWidth = constraints.maxWidth - inset * 2 - AppSpacing.pageMargin * 2;
            final columns = contentWidth >= ResponsiveContent.wideMinWidth ? 2 : 1;
            return ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(inset, 0, inset, AppSpacing.xl),
              children: [
                SafeArea(
                  bottom: false,
                  child: AppTopBar(title: 'Penjualan Baru', onBack: _back),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.lg,
                    children: [
                      if (widget.sales.isDemo)
                        const InlineMessage(
                          key: Key('sales-demo-banner'),
                          tone: AppTone.warning,
                          icon: Symbols.info,
                          message:
                              'Data demo — transaksi hanya tersimpan di memori aplikasi dan mengurangi stok contoh.',
                        ),
                      AppSearchBar(
                        controller: _searchController,
                        showFilterButton: false,
                        onChanged: (v) => setState(() => _query = v),
                        onCleared: () => setState(() => _query = ''),
                      ),
                      FilterChipRow(
                        labels: [_allLabel, ...categories],
                        selectedIndex: _category == null ? 0 : categories.indexOf(_category!) + 1,
                        onSelected: (i) => setState(() => _category = i == 0 ? null : categories[i - 1]),
                      ),
                      ..._buildList(results, cart, columns),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildList(List<InventoryItem> results, Cart cart, int columns) {
    if (_loading) {
      return const [SkeletonListCard(), SkeletonListCard(titleWidthFactor: 2 / 3, subtitleWidthFactor: 1 / 3)];
    }
    if (_error != null) {
      return [
        const InlineMessage(message: 'Daftar barang gagal dimuat.'),
        Center(
          child: AppButton(
            label: 'Coba Lagi',
            onPressed: _load,
            variant: AppButtonVariant.soft,
            size: AppButtonSize.small,
          ),
        ),
      ];
    }
    if (results.isEmpty) {
      final noData = (_items ?? const []).isEmpty;
      return [
        EmptyState(
          icon: Symbols.inventory_2,
          title: noData ? 'Belum Ada Barang' : 'Barang Tidak Ditemukan',
          message: noData
              ? 'Belum ada barang di inventaris. Tambah barang di halaman Inventaris untuk mulai mencatat penjualan.'
              : 'Tidak ada barang yang cocok dengan pencarian Anda. Coba kata kunci atau kategori lain.',
          actionLabel: noData ? null : 'Reset Pencarian',
          onAction: noData ? null : _resetSearch,
        ),
      ];
    }
    Widget tile(InventoryItem item) {
      final inCart = cart.quantityOf(item.id);
      return SaleProductTile(
        key: ValueKey(item.id),
        item: item,
        quantityInCart: inCart,
        // Stok habis → nonaktif. Sudah sebesar stok → tetap aktif agar pengguna
        // mendapat pesan batas stok, bukan tombol mati tanpa penjelasan.
        onAdd: item.stock > 0 ? () => _add(item) : null,
      );
    }

    if (columns == 1) return [for (final item in results) tile(item)];
    return [
      for (var i = 0; i < results.length; i += 2)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              Expanded(child: tile(results[i])),
              Expanded(child: i + 1 < results.length ? tile(results[i + 1]) : const SizedBox.shrink()),
            ],
          ),
        ),
    ];
  }
}
