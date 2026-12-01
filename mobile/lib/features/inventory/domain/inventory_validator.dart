import 'inventory_item.dart';

/// Nilai mentah dari form Tambah/Ubah Barang.
class InventoryFormValues {
  const InventoryFormValues({
    required this.name,
    required this.sku,
    required this.barcode,
    required this.category,
    required this.unit,
    required this.stock,
    required this.minStock,
    required this.purchasePrice,
    required this.sellingPrice,
    required this.description,
  });

  final String name;
  final String sku;
  final String barcode;
  final String? category;
  final String? unit;
  final int stock;
  final int minStock;
  final String purchasePrice;
  final String sellingPrice;
  final String description;
}

/// Validasi lokal form barang.
///
/// Harga jual boleh lebih rendah dari harga beli (promo, cuci gudang).
abstract final class InventoryValidator {
  static const int nameMin = 3;
  static const int nameMax = 80;
  static const int skuMin = 3;
  static const int skuMax = 32;
  static const int descriptionMax = 500;
  static const int maxQuantity = 999999;
  static const int maxPrice = 999999999999;

  static final RegExp _sku = RegExp(r'^[A-Za-z0-9-]+$');
  static final RegExp _barcode = RegExp(r'^\d{8,14}$');
  static final RegExp _digits = RegExp(r'^\d+$');

  static const String nameRequired = 'Nama barang wajib diisi.';
  static const String nameLength = 'Nama barang harus $nameMin–$nameMax karakter.';
  static const String skuRequired = 'Kode SKU wajib diisi.';
  static const String skuFormat = 'Kode SKU hanya boleh berisi huruf, angka, dan tanda hubung (-).';
  static const String skuLength = 'Kode SKU harus $skuMin–$skuMax karakter.';
  static const String skuDuplicate = 'Kode SKU sudah digunakan barang lain.';
  static const String barcodeFormat = 'Barcode harus berupa 8–14 digit angka.';
  static const String categoryRequired = 'Pilih kategori barang.';
  static const String unitRequired = 'Pilih satuan barang.';
  static const String stockRange = 'Stok harus antara 0 dan 999.999.';
  static const String minStockRange = 'Batas minimum harus antara 0 dan 999.999.';
  static const String purchaseRequired = 'Harga beli wajib diisi.';
  static const String sellingRequired = 'Harga jual wajib diisi.';
  static const String priceFormat = 'Harga harus berupa angka bulat tanpa titik atau koma.';
  static const String descriptionLength = 'Deskripsi maksimal $descriptionMax karakter.';

  /// Semua pesan error berurutan sesuai field; kosong bila valid.
  /// [existingSkus] berisi SKU barang lain (tanpa barang yang sedang diubah).
  static List<String> validate(InventoryFormValues v, {Iterable<String> existingSkus = const []}) {
    final errors = <String>[];

    final name = v.name.trim();
    if (name.isEmpty) {
      errors.add(nameRequired);
    } else if (name.length < nameMin || name.length > nameMax) {
      errors.add(nameLength);
    }

    final sku = v.sku.trim();
    if (sku.isEmpty) {
      errors.add(skuRequired);
    } else if (!_sku.hasMatch(sku)) {
      errors.add(skuFormat);
    } else if (sku.length < skuMin || sku.length > skuMax) {
      errors.add(skuLength);
    } else if (existingSkus.any((s) => s.toLowerCase() == sku.toLowerCase())) {
      errors.add(skuDuplicate);
    }

    final barcode = v.barcode.trim();
    if (barcode.isNotEmpty && !_barcode.hasMatch(barcode)) errors.add(barcodeFormat);

    if (v.category == null || v.category!.trim().isEmpty) errors.add(categoryRequired);
    if (v.unit == null || v.unit!.trim().isEmpty) errors.add(unitRequired);

    if (v.stock < 0 || v.stock > maxQuantity) errors.add(stockRange);
    if (v.minStock < 0 || v.minStock > maxQuantity) errors.add(minStockRange);

    final purchase = v.purchasePrice.trim();
    if (purchase.isEmpty) {
      errors.add(purchaseRequired);
    } else if (!_isPrice(purchase)) {
      errors.add(priceFormat);
    }
    final selling = v.sellingPrice.trim();
    if (selling.isEmpty) {
      errors.add(sellingRequired);
    } else if (!_isPrice(selling) && !errors.contains(priceFormat)) {
      errors.add(priceFormat);
    }

    if (v.description.trim().length > descriptionMax) errors.add(descriptionLength);
    return errors;
  }

  static bool _isPrice(String value) => _digits.hasMatch(value) && value.length <= 12 && int.parse(value) <= maxPrice;

  /// Mengubah nilai form yang sudah valid menjadi input repository.
  /// SKU disimpan dalam huruf besar; teks opsional kosong menjadi `null`.
  /// [photo] bawaan Keep: foto lama tidak berubah bila form tidak mengubahnya.
  static InventoryItemInput toInput(InventoryFormValues v, {PhotoChange photo = const PhotoChange.keep()}) {
    String? optional(String s) => s.trim().isEmpty ? null : s.trim();
    return InventoryItemInput(
      name: v.name.trim(),
      sku: v.sku.trim().toUpperCase(),
      category: v.category!.trim(),
      unit: v.unit!.trim(),
      stock: v.stock,
      minStock: v.minStock,
      purchasePrice: int.parse(v.purchasePrice.trim()),
      unitPrice: int.parse(v.sellingPrice.trim()),
      barcode: optional(v.barcode),
      description: optional(v.description),
      photo: photo,
    );
  }
}
