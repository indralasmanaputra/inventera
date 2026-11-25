// ==========================================================================
// DATA DEMO — BUKAN DARI DATABASE.
// Contoh barang dan riwayat stok untuk UMKM ritel agar Inventaris dan Beranda
// bisa ditinjau sebelum backend tersedia. Disimpan di memori selama aplikasi
// berjalan dan hilang saat aplikasi ditutup.
// ==========================================================================

import '../../../core/constants/app_images.dart';
import '../domain/inventory_item.dart';
import '../domain/stock_movement.dart';

const List<InventoryItem> demoInventoryItems = [
  InventoryItem(
    id: 'demo-001',
    name: 'Kertas Thermal 80x80mm',
    sku: 'SKU-KRT-080',
    category: 'Perlengkapan',
    stock: 120,
    unit: 'rol',
    minStock: 30,
    purchasePrice: 13000,
    unitPrice: 18500,
    barcode: '8997012345612',
    description: 'Kertas struk thermal 80x80mm, inti 12mm. Cocok untuk printer kasir 80mm.',
    imagePath: AppImages.productKertasThermal,
  ),
  InventoryItem(
    id: 'demo-002',
    name: 'Printer Kasir Thermal 80mm',
    sku: 'SKU-PRT-080',
    category: 'Perangkat',
    stock: 42,
    unit: 'unit',
    minStock: 10,
    purchasePrice: 1100000,
    unitPrice: 1450000,
    barcode: '8991234567890',
    description:
        'Printer struk thermal kecepatan tinggi 250mm/detik dengan koneksi Bluetooth dan USB. '
        'Cocok untuk kasir ritel, kafe, dan gudang pengiriman.',
    imagePath: AppImages.productPrinterThermal,
  ),
  InventoryItem(
    id: 'demo-003',
    name: 'Scanner Barcode Wireless 2D',
    sku: 'SKU-SCN-204',
    category: 'Perangkat',
    stock: 6,
    unit: 'unit',
    minStock: 10,
    purchasePrice: 650000,
    unitPrice: 890000,
    barcode: '8992040020422',
    description: 'Pemindai 1D/2D nirkabel 2.4 GHz, jangkauan hingga 30 m.',
    imagePath: AppImages.productScannerBarcode,
  ),
  InventoryItem(
    id: 'demo-004',
    name: 'Label Stiker Barcode 50x30',
    sku: 'SKU-LBL-050',
    category: 'Perlengkapan',
    stock: 4,
    unit: 'rol',
    minStock: 15,
    purchasePrice: 32000,
    unitPrice: 45000,
    barcode: '8990000500301',
    imagePath: AppImages.productLabelBarcode,
  ),
  InventoryItem(
    id: 'demo-005',
    name: 'Rak Besi Modular 5 Susun',
    sku: 'SKU-RAK-005',
    category: 'Gudang',
    stock: 0,
    unit: 'unit',
    minStock: 5,
    purchasePrice: 900000,
    unitPrice: 1250000,
    description: 'Rak besi siku 5 susun, beban hingga 150 kg per susun.',
    imagePath: AppImages.productRakBesi,
  ),
  InventoryItem(
    id: 'demo-006',
    name: 'Kabel USB Type-C 1 m',
    sku: 'SKU-KBL-USC',
    category: 'Aksesori',
    stock: 35,
    unit: 'pcs',
    minStock: 10,
    purchasePrice: 15000,
    unitPrice: 25000,
  ),
  InventoryItem(
    id: 'demo-007',
    name: 'Tinta Printer Hitam 100 ml',
    sku: 'SKU-TNT-100',
    category: 'Perlengkapan',
    stock: 8,
    unit: 'botol',
    minStock: 8,
    purchasePrice: 45000,
    unitPrice: 65000,
  ),
  InventoryItem(
    id: 'demo-008',
    name: 'Mesin Kasir Android 15"',
    sku: 'SKU-POS-015',
    category: 'Perangkat',
    stock: 3,
    unit: 'unit',
    minStock: 2,
    purchasePrice: 3800000,
    unitPrice: 4750000,
  ),
  InventoryItem(
    id: 'demo-009',
    name: 'Laci Uang Kasir 5 Sekat',
    sku: 'SKU-LCI-005',
    category: 'Aksesori',
    stock: 0,
    unit: 'unit',
    minStock: 3,
    purchasePrice: 450000,
    unitPrice: 620000,
  ),
  InventoryItem(
    id: 'demo-010',
    name: 'Hand Pallet 2 Ton',
    sku: 'SKU-HPL-002',
    category: 'Gudang',
    stock: 2,
    unit: 'unit',
    minStock: 1,
    purchasePrice: 3100000,
    unitPrice: 3900000,
  ),
];

/// Riwayat stok contoh, relatif terhadap [now] (DATA DEMO).
///
/// - Barang awal tercatat 40 hari lalu (bukan bulan ini).
/// - Scanner Barcode ditambahkan kemarin → "barang baru bulan ini".
/// - Masuk/keluar harian enam hari terakhir untuk grafik Beranda.
/// - Hari ini: Kertas Thermal masuk dan Printer Kasir keluar.
List<StockMovement> buildDemoMovements(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final byId = {for (final i in demoInventoryItems) i.id: i};
  var seq = 0;

  StockMovement mv(String itemId, StockMovementType type, int qty, DateTime time, [String? note]) {
    final item = byId[itemId]!;
    return StockMovement(
      id: 'demo-mv-${++seq}',
      itemId: itemId,
      itemName: item.name,
      unit: item.unit,
      type: type,
      quantity: qty,
      time: time,
      note: note,
    );
  }

  final initialDay = today.subtract(const Duration(days: 40)).add(const Duration(hours: 9));
  // (hari lalu, masuk ke, jumlah, keluar dari, jumlah)
  const week = [
    (6, 'demo-004', 14, 'demo-002', 10),
    (5, 'demo-006', 20, 'demo-001', 12),
    (4, 'demo-007', 12, 'demo-006', 16),
    (3, 'demo-001', 24, 'demo-001', 14),
    (2, 'demo-006', 16, 'demo-007', 11),
    (1, 'demo-004', 10, 'demo-006', 8),
  ];

  return [
    for (final item in demoInventoryItems)
      if (item.id != 'demo-003') mv(item.id, StockMovementType.created, item.stock, initialDay, 'Stok awal'),
    for (final (daysAgo, inId, inQty, outId, outQty) in week) ...[
      mv(
        inId,
        StockMovementType.inbound,
        inQty,
        today.subtract(Duration(days: daysAgo)).add(const Duration(hours: 4)),
        'Penerimaan pemasok',
      ),
      mv(
        outId,
        StockMovementType.outbound,
        outQty,
        today.subtract(Duration(days: daysAgo)).add(const Duration(hours: 4, minutes: 30)),
        'Penjualan toko',
      ),
    ],
    mv('demo-003', StockMovementType.created, 6, now.subtract(const Duration(days: 1, hours: 3)), 'Stok awal'),
    mv(
      'demo-002',
      StockMovementType.outbound,
      2,
      now.subtract(const Duration(hours: 2, minutes: 10)),
      'Pengiriman cabang barat',
    ),
    mv('demo-001', StockMovementType.inbound, 20, now.subtract(const Duration(minutes: 35)), 'PO-2026-114'),
  ];
}
