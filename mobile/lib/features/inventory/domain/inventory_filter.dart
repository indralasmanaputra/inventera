import 'inventory_item.dart';

/// Pencarian & filter daftar barang (fungsi murni; data sumber tidak diubah).
abstract final class InventoryFilter {
  /// Kategori unik sesuai urutan kemunculan pertama di [items].
  static List<String> categoriesOf(Iterable<InventoryItem> items) {
    final seen = <String>{};
    return [
      for (final item in items)
        if (seen.add(item.category)) item.category,
    ];
  }

  /// Barang yang cocok dengan [query] (nama, SKU, atau kategori; tanpa
  /// membedakan huruf besar/kecil) **dan** [category] (`null` = semua).
  static List<InventoryItem> apply(Iterable<InventoryItem> items, {String query = '', String? category}) {
    final q = query.trim().toLowerCase();
    return [
      for (final item in items)
        if ((category == null || item.category == category) &&
            (q.isEmpty ||
                item.name.toLowerCase().contains(q) ||
                item.sku.toLowerCase().contains(q) ||
                item.category.toLowerCase().contains(q)))
          item,
    ];
  }
}
