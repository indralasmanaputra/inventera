import 'dart:typed_data';

import 'package:mobile/features/inventory/data/product_photo_picker.dart';

/// Pemilih foto palsu untuk pengujian: mengembalikan hasil yang sudah disiapkan
/// per pemanggilan, tanpa kamera atau galeri sungguhan.
///
/// Setiap entri [results] dipakai sekali, berurutan:
/// - `Uint8List` → foto "dipilih";
/// - `null` → pengguna membatalkan;
/// - [Exception] → dilempar (mis. [PhotoPickerUnavailableException]).
class FakeProductPhotoPicker implements ProductPhotoPicker {
  FakeProductPhotoPicker([List<Object?> results = const []]) : _results = List.of(results);

  final List<Object?> _results;

  /// Sumber yang diminta, berurutan.
  final List<PhotoSource> requests = [];

  void enqueue(Object? result) => _results.add(result);

  @override
  Future<Uint8List?> pick(PhotoSource source) async {
    requests.add(source);
    if (_results.isEmpty) throw StateError('FakeProductPhotoPicker: tidak ada hasil yang disiapkan');
    final result = _results.removeAt(0);
    if (result is Exception) throw result;
    return result as Uint8List?;
  }
}
