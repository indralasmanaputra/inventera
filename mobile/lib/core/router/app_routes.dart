/// Path route aplikasi.
abstract final class AppRoutes {
  static const String splash = '/';
  static const String login = '/masuk';

  /// Beranda — saat ini hanya terbuka lewat mode demo (belum ada autentikasi).
  static const String dashboard = '/beranda';

  /// Daftar Inventaris (branch kedua shell).
  static const String inventory = '/inventaris';

  /// Laporan Stok (branch ketiga shell).
  static const String reports = '/laporan';

  /// Pengaturan (branch keempat shell).
  static const String settings = '/pengaturan';

  /// Pindai Barcode (layar penuh, tanpa bottom nav).
  static const String scan = '/pindai';

  /// Penjualan Baru (layar penuh di atas shell, tanpa bottom nav).
  static const String sales = '/penjualan';

  /// Form tambah barang (tampil di atas shell, tanpa bottom nav).
  static const String inventoryNew = '/inventaris/tambah';

  /// Kelola Kategori — khusus admin, dibuka dari Pengaturan (layar penuh, tanpa bottom nav).
  static const String categories = '/kategori';

  /// Kelola Pengguna — khusus admin, dibuka dari Pengaturan (layar penuh, tanpa bottom nav).
  static const String users = '/pengguna';

  /// Riwayat Aktivitas — semua pergerakan stok, dibuka dari "Lihat Semua" di
  /// Beranda (layar penuh, tanpa bottom nav).
  static const String activities = '/aktivitas';

  /// Detail barang (tampil di atas shell, tanpa bottom nav).
  static String itemDetail(String id) => '/inventaris/$id';

  /// Detail transaksi penjualan (layar penuh, tanpa bottom nav).
  static String saleDetail(String id) => '/transaksi/$id';

  /// Form ubah barang.
  static String itemEdit(String id) => '/inventaris/$id/ubah';
}
