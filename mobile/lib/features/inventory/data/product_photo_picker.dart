import 'dart:typed_data';

/// Sumber foto produk.
enum PhotoSource {
  gallery('Galeri'),
  camera('Kamera');

  const PhotoSource(this.label);

  final String label;
}

/// Layanan pemilih foto untuk sumber [source] belum tersedia di perangkat/versi ini.
class PhotoPickerUnavailableException implements Exception {
  const PhotoPickerUnavailableException(this.source);
  final PhotoSource source;
  @override
  String toString() => '${source.label} belum tersedia di versi ini.';
}

/// Pemilih foto produk (galeri / kamera).
///
/// Form hanya bergantung pada antarmuka ini sehingga implementasi nyata
/// (mis. `image_picker`) dapat dipasang kemudian, dan pengujian memakai
/// versi palsu tanpa kamera atau galeri sungguhan.
abstract interface class ProductPhotoPicker {
  /// Bytes foto yang dipilih, atau `null` bila pengguna membatalkan.
  ///
  /// Melempar [PhotoPickerUnavailableException] bila [source] belum tersedia.
  Future<Uint8List?> pick(PhotoSource source);
}

/// Bawaan sebelum pemilih foto nyata dipasang: semua sumber belum tersedia.
///
/// Tidak berpura-pura mengambil gambar; form menampilkan pesan yang jujur.
class UnavailableProductPhotoPicker implements ProductPhotoPicker {
  const UnavailableProductPhotoPicker();

  @override
  Future<Uint8List?> pick(PhotoSource source) async => throw PhotoPickerUnavailableException(source);
}
