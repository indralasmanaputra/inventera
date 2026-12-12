import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Ukuran baku foto barang di daftar (persegi, px logis).
///
/// Foto besar (Detail Barang, pratinjau form) selebar layar dan tidak memakai
/// konstanta ini.
abstract final class ItemPhotoSize {
  /// Kartu: kartu Inventaris, hasil pindai.
  static const double card = 64;

  /// Baris daftar: daftar barang Penjualan.
  static const double list = 48;

  /// Baris kecil di dalam kartu/sheet: keranjang, Stok Menipis.
  static const double compact = 40;
}

/// Foto barang dengan placeholder bila belum ada foto.
///
/// Prioritas sumber: [photoBytes] (foto unggahan, bila tidak kosong) →
/// [photoUrl] (foto di server) → [path] (aset barang demo) → placeholder.
/// Foto yang gagal dibaca/diunduh juga menampilkan placeholder. Tidak memakai
/// file lokal, jadi sama di web dan Android.
///
/// [width] `null` = selebar induk (foto besar di Detail dan form).
class ItemPhoto extends StatelessWidget {
  const ItemPhoto({
    super.key,
    required this.path,
    this.width,
    required this.height,
    this.iconSize,
    this.photoBytes,
    this.photoUrl,
  });

  /// Path aset (barang demo).
  final String? path;
  final double? width;
  final double height;
  final double? iconSize;

  /// Foto unggahan di memori; diutamakan di atas [path].
  final Uint8List? photoBytes;

  /// URL foto di server (`Image.network`); di bawah [photoBytes], di atas [path].
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      key: const Key('item-photo-placeholder'),
      width: width,
      height: height,
      alignment: Alignment.center,
      color: AppColors.surfaceContainer,
      child: AppIcon(
        Symbols.inventory_2,
        size: iconSize ?? (height >= 120 ? 48 : AppIconSize.headlineLg),
        color: AppColors.primary,
      ),
    );
    final bytes = photoBytes;
    final hasBytes = bytes != null && bytes.isNotEmpty;
    final url = photoUrl;
    final asset = path;
    if (!hasBytes && url == null && asset == null) return ClipRRect(borderRadius: AppRadius.mdAll, child: placeholder);

    final dpr = MediaQuery.devicePixelRatioOf(context);

    // Decode selebar tampilan (BoxFit.cover memotong tinggi, jadi lebar yang
    // menentukan ketajaman). Foto 1024px tidak di-decode penuh di kartu kecil.
    // Ukuran, fit, dan penanganan galat sama untuk foto unggahan maupun aset.
    Widget image(double displayWidth) {
      final cacheWidth = (displayWidth * dpr).round();
      if (hasBytes) {
        return Image.memory(
          bytes,
          key: const Key('item-photo-bytes'),
          width: width ?? double.infinity,
          height: height,
          cacheWidth: cacheWidth,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          // Data rusak/bukan gambar → placeholder, bukan crash.
          errorBuilder: (_, _, _) => placeholder,
        );
      }
      if (url != null) {
        return Image.network(
          url,
          key: const Key('item-photo-network'),
          width: width ?? double.infinity,
          height: height,
          cacheWidth: cacheWidth,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          // Server tidak terjangkau / file hilang → placeholder.
          errorBuilder: (_, _, _) => placeholder,
        );
      }
      return Image.asset(
        asset!,
        key: const Key('item-photo-asset'),
        width: width ?? double.infinity,
        height: height,
        cacheWidth: cacheWidth,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => placeholder,
      );
    }

    return ClipRRect(
      borderRadius: AppRadius.mdAll,
      child: ColoredBox(
        color: AppColors.surfaceContainerLow,
        child: width != null ? image(width!) : LayoutBuilder(builder: (context, c) => image(c.maxWidth)),
      ),
    );
  }
}
