import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import 'product_photo_picker.dart';

/// [ProductPhotoPicker] nyata berbasis plugin `image_picker` (galeri & kamera).
///
/// - Foto diperkecil saat dipilih: sisi terpanjang maks. [maxDimension] px,
///   kualitas [imageQuality] — hemat memori karena foto disimpan sebagai bytes.
/// - Hasil diambil sebagai bytes lewat `XFile.readAsBytes()`; tidak ada path
///   lokal yang disimpan dan tidak memakai `dart:io`, jadi sama di Android & web.
/// - `null` hanya berarti pengguna membatalkan. Galat plugin (mis. izin kamera
///   ditolak, kamera tidak tersedia) diteruskan apa adanya ke form.
/// - Validasi format/ukuran dan uji decode tetap dilakukan oleh form.
class ImagePickerProductPhotoPicker implements ProductPhotoPicker {
  /// [picker] dapat diganti di pengujian; bawaan instance `ImagePicker` baru.
  ImagePickerProductPhotoPicker({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  static const double maxDimension = 1024;
  static const int imageQuality = 85;

  final ImagePicker _picker;

  @override
  Future<Uint8List?> pick(PhotoSource source) async {
    final file = await _picker.pickImage(
      source: switch (source) {
        PhotoSource.gallery => ImageSource.gallery,
        PhotoSource.camera => ImageSource.camera,
      },
      maxWidth: maxDimension,
      maxHeight: maxDimension,
      imageQuality: imageQuality,
      // Hanya bytes gambar yang dipakai; metadata lengkap (EXIF/lokasi) tidak perlu.
      requestFullMetadata: false,
    );
    if (file == null) return null;
    return file.readAsBytes();
  }
}
