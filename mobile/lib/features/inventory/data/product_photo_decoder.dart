import 'dart:typed_data';
import 'dart:ui' as ui;

/// Pemeriksaan bahwa foto produk benar-benar dapat dibuka (didekode) oleh Flutter.
///
/// Melengkapi `ProductPhotoValidator`, yang hanya memeriksa struktur berkas &
/// ukuran secara sinkron. Berkas bisa lolos pemeriksaan struktur (mis. PNG
/// dengan data piksel rusak, JPEG dengan penanda awal/akhir benar tetapi isi
/// rusak) namun gagal dibuka — tanpa pemeriksaan ini fotonya diterima lalu
/// tampil sebagai placeholder di mana-mana.
abstract final class ProductPhotoDecoder {
  static const String unreadable = 'Foto rusak atau tidak dapat dibaca.';

  /// Lebar maksimum hasil decode uji. Kecil agar hemat memori; berkas tetap
  /// harus dibaca utuh untuk menghasilkan frame.
  static const int _probeWidth = 64;

  /// `true` bila [bytes] menghasilkan minimal satu frame gambar yang valid.
  ///
  /// Asinkron: decode dikerjakan oleh mesin Flutter, tidak memblokir thread UI.
  /// Semua sumber daya dibersihkan di setiap jalur (berhasil maupun gagal):
  /// `instantiateImageCodec` membuang buffer-nya sendiri; [ui.Codec] dan
  /// [ui.Image] frame dibuang di sini. Tidak ada objek decode yang dikembalikan.
  static Future<bool> canDecode(Uint8List bytes) async {
    if (bytes.isEmpty) return false;
    ui.Codec? codec;
    ui.Image? image;
    try {
      codec = await ui.instantiateImageCodec(bytes, targetWidth: _probeWidth, allowUpscaling: false);
      final frame = await codec.getNextFrame();
      image = frame.image;
      return image.width > 0 && image.height > 0;
    } catch (_) {
      return false;
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }
}
