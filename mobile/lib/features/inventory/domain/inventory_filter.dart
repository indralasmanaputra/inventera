import 'inventory_item.dart';

/// Filter status stok di daftar Inventaris.
enum StockFilter {
  /// Semua barang.
  all,

  /// Stok di atas batas minimum.
  available,

  /// Stok > 0 tetapi ≤ batas minimum.
  low,

  /// Stok 0.
  out,

  /// Menipis + Habis — definisi yang sama dengan "Stok Menipis" di Beranda
  /// dan "Laporan Stok Menipis".
  needsRestock;

  bool matches(InventoryItem item) => switch (this) {
    StockFilter.all => true,
    StockFilter.available => item.status == StockStatus.available,
    StockFilter.low => item.status == StockStatus.low,
    StockFilter.out => item.status == StockStatus.out,
    StockFilter.needsRestock => item.status != StockStatus.available,
  };
}

/// Urutan daftar Inventaris. Nilai yang sama mempertahankan urutan tercatat.
enum InventorySort {
  /// Urutan dari repository (bawaan).
  recorded,

  /// Nama A–Z (tanpa beda huruf besar/kecil).
  nameAsc,

  /// Nama Z–A.
  nameDesc,

  /// Stok terendah lebih dulu.
  stockAsc,

  /// Stok tertinggi lebih dulu.
  stockDesc,
}

/// Kriteria daftar Inventaris dalam satu objek.
///
/// Saat ini diproses di perangkat oleh [InventoryFilter]; nantinya dapat
/// dipetakan langsung ke query API (`?q=&category=&status=&sort=`).
class InventoryQuery {
  const InventoryQuery({
    this.text = '',
    this.category,
    this.stock = StockFilter.all,
    this.sort = InventorySort.recorded,
  });

  /// Teks pencarian mentah (dipotong & dipecah per kata saat diterapkan).
  final String text;

  /// `null` = semua kategori.
  final String? category;
  final StockFilter stock;
  final InventorySort sort;

  static const Object _unset = Object();

  /// [category] dapat diisi `null` untuk kembali ke semua kategori.
  InventoryQuery copyWith({String? text, Object? category = _unset, StockFilter? stock, InventorySort? sort}) =>
      InventoryQuery(
        text: text ?? this.text,
        category: identical(category, _unset) ? this.category : category as String?,
        stock: stock ?? this.stock,
        sort: sort ?? this.sort,
      );

  /// Ada kriteria yang mengurangi jumlah barang (urutan tidak termasuk).
  bool get narrowsResults => text.trim().isNotEmpty || category != null || stock != StockFilter.all;

  /// Status atau urutan bukan bawaan — kriteria dari panel filter, yang tidak
  /// terlihat langsung di halaman (teks & kategori sudah terlihat).
  bool get hasAdvancedFilters => stock != StockFilter.all || sort != InventorySort.recorded;

  bool get isDefault => !narrowsResults && sort == InventorySort.recorded;

  @override
  bool operator ==(Object other) =>
      other is InventoryQuery &&
      other.text == text &&
      other.category == category &&
      other.stock == stock &&
      other.sort == sort;

  @override
  int get hashCode => Object.hash(text, category, stock, sort);
}

/// Pencarian, filter, dan pengurutan daftar barang (fungsi murni; data sumber tidak diubah).
abstract final class InventoryFilter {
  static final RegExp _whitespace = RegExp(r'\s+');

  /// Kategori unik sesuai urutan kemunculan pertama di [items].
  static List<String> categoriesOf(Iterable<InventoryItem> items) {
    final seen = <String>{};
    return [
      for (final item in items)
        if (seen.add(item.category)) item.category,
    ];
  }

  /// Barang yang cocok dengan semua kriteria, lalu diurutkan sesuai [sort].
  ///
  /// - [query]: dipecah per kata; **setiap** kata harus ditemukan di nama, SKU,
  ///   barcode, atau kategori (tanpa beda huruf besar/kecil, urutan kata bebas).
  /// - [category]: `null` = semua.
  /// - [stock]: filter status stok.
  static List<InventoryItem> apply(
    Iterable<InventoryItem> items, {
    String query = '',
    String? category,
    StockFilter stock = StockFilter.all,
    InventorySort sort = InventorySort.recorded,
  }) {
    final words = query.trim().toLowerCase().split(_whitespace).where((w) => w.isNotEmpty).toList();
    final matched = [
      for (final item in items)
        if ((category == null || item.category == category) && stock.matches(item) && _matchesWords(item, words)) item,
    ];
    return _sorted(matched, sort);
  }

  /// Sama dengan [apply], memakai [InventoryQuery].
  static List<InventoryItem> applyQuery(Iterable<InventoryItem> items, InventoryQuery query) =>
      apply(items, query: query.text, category: query.category, stock: query.stock, sort: query.sort);

  static bool _matchesWords(InventoryItem item, List<String> words) {
    if (words.isEmpty) return true;
    final fields = [item.name.toLowerCase(), item.sku.toLowerCase(), item.category.toLowerCase(), ?item.barcode];
    return words.every((w) => fields.any((f) => f.contains(w)));
  }

  /// Urutan stabil: nilai yang sama mempertahankan urutan tercatat.
  static List<InventoryItem> _sorted(List<InventoryItem> items, InventorySort sort) {
    if (sort == InventorySort.recorded) return items;
    int compare(InventoryItem a, InventoryItem b) => switch (sort) {
      InventorySort.recorded => 0,
      InventorySort.nameAsc => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      InventorySort.nameDesc => b.name.toLowerCase().compareTo(a.name.toLowerCase()),
      InventorySort.stockAsc => a.stock.compareTo(b.stock),
      InventorySort.stockDesc => b.stock.compareTo(a.stock),
    };
    final indexed = [for (var i = 0; i < items.length; i++) (i, items[i])];
    indexed.sort((a, b) {
      final byValue = compare(a.$2, b.$2);
      return byValue != 0 ? byValue : a.$1.compareTo(b.$1);
    });
    return [for (final (_, item) in indexed) item];
  }
}
