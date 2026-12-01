import 'package:flutter/foundation.dart';

import '../../inventory/domain/inventory_item.dart';
import '../domain/cart.dart';
import '../domain/sale.dart';
import '../domain/sales_repository.dart';

/// Repository penjualan di memori — DATA DEMO, riwayat awal kosong.
///
/// Stok dikurangi lewat [InventoryRepository] yang sama dengan Inventaris,
/// Beranda, dan Laporan, sehingga semuanya ikut ter-update. Setiap barang
/// dicatat sebagai pergerakan `outbound` dengan catatan `Penjualan <nomor>`.
///
/// Atomisitas (kontrak inventaris belum punya operasi batch):
/// 1. Semua barang divalidasi terhadap data terbaru sebelum stok diubah.
/// 2. Checkout dijalankan berurutan, tidak saling menyalip.
/// 3. Bila pengurangan stok tetap gagal di tengah jalan (data diubah dari
///    tempat lain di sela proses), stok yang sudah dikurangi dikembalikan
///    dengan pergerakan masuk `Pembatalan penjualan <nomor>`, lalu galat
///    diteruskan. Atomisitas penuh disediakan backend (transaksi database).
///
/// Tidak ada penyimpanan permanen; data hilang saat aplikasi ditutup.
class InMemorySalesRepository extends ChangeNotifier implements SalesRepository {
  InMemorySalesRepository({required this.inventory, this.clock = DateTime.now});

  /// Sumber stok — instance yang sama dengan Inventaris, Beranda, dan Laporan.
  final InventoryRepository inventory;
  final DateTime Function() clock;
  final List<Sale> _sales = [];
  int _nextId = 1;

  /// Ekor antrean checkout; selalu selesai tanpa galat.
  Future<void> _queue = Future.value();

  @override
  bool get isDemo => true;

  @override
  Listenable get changes => this;

  @override
  Future<List<Sale>> fetchSales() async {
    // Stabil: transaksi yang dicatat belakangan lebih dulu bila waktunya sama.
    final order = {for (var i = 0; i < _sales.length; i++) _sales[i].id: i};
    final list = List.of(_sales)
      ..sort((a, b) {
        final byTime = b.time.compareTo(a.time);
        return byTime != 0 ? byTime : order[b.id]!.compareTo(order[a.id]!);
      });
    return List.unmodifiable(list);
  }

  @override
  Future<Sale?> fetchSale(String id) async {
    for (final sale in _sales) {
      if (sale.id == id) return sale;
    }
    return null;
  }

  @override
  Future<Sale> checkout(Cart cart, {String? note}) {
    final result = _queue.then((_) => _checkout(cart, note));
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<Sale> _checkout(Cart cart, String? note) async {
    if (cart.isEmpty) throw const EmptyCartException();

    // 1. Validasi semua barang terhadap data terbaru — belum ada yang diubah.
    final lines = <SaleLine>[];
    for (final line in cart.lines) {
      final latest = await inventory.fetchItem(line.item.id);
      if (latest == null) throw SaleItemNotFoundException(itemId: line.item.id, itemName: line.item.name);
      if (line.quantity > latest.stock) {
        throw SaleInsufficientStockException(
          itemId: latest.id,
          itemName: latest.name,
          requested: line.quantity,
          available: latest.stock,
        );
      }
      lines.add(SaleLine.fromItem(latest, line.quantity));
    }

    final now = clock();
    final number = Sale.formatNumber(now, _sequenceFor(now));
    final movementNote = 'Penjualan $number';

    // 2. Kurangi stok; kembalikan bila gagal di tengah jalan.
    final applied = <SaleLine>[];
    try {
      for (final line in lines) {
        await inventory.adjustStock(
          line.itemId,
          type: StockAdjustment.outbound,
          quantity: line.quantity,
          note: movementNote,
        );
        applied.add(line);
      }
    } catch (_) {
      await _rollback(applied, number);
      rethrow;
    }

    final trimmed = note?.trim();
    final sale = Sale(
      id: 'sale-${now.microsecondsSinceEpoch}-${_nextId++}',
      number: number,
      time: now,
      lines: lines,
      note: (trimmed == null || trimmed.isEmpty) ? null : trimmed,
    );
    _sales.add(sale);
    notifyListeners();
    return sale;
  }

  Future<void> _rollback(List<SaleLine> applied, String number) async {
    for (final line in applied.reversed) {
      try {
        await inventory.adjustStock(
          line.itemId,
          type: StockAdjustment.inbound,
          quantity: line.quantity,
          note: 'Pembatalan penjualan $number',
        );
      } catch (_) {
        // Barang mungkin sudah dihapus; lanjutkan pengembalian barang lain.
      }
    }
  }

  /// Urutan berikutnya pada tanggal [time], mulai 1 setiap hari.
  int _sequenceFor(DateTime time) =>
      _sales.where((s) => s.time.year == time.year && s.time.month == time.month && s.time.day == time.day).length + 1;
}
