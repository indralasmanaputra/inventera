import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Foto barang dengan placeholder bila belum ada foto (unggah foto belum tersedia).
///
/// [width] `null` = selebar induk (foto besar di Detail dan form).
class ItemPhoto extends StatelessWidget {
  const ItemPhoto({super.key, required this.path, this.width, required this.height, this.iconSize});

  final String? path;
  final double? width;
  final double height;
  final double? iconSize;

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
    if (path == null) return ClipRRect(borderRadius: AppRadius.mdAll, child: placeholder);

    final dpr = MediaQuery.devicePixelRatioOf(context);

    // Decode selebar tampilan (BoxFit.cover memotong tinggi, jadi lebar yang
    // menentukan ketajaman). Foto 1024px tidak di-decode penuh di kartu kecil.
    Widget image(double displayWidth) => Image.asset(
      path!,
      width: width ?? double.infinity,
      height: height,
      cacheWidth: (displayWidth * dpr).round(),
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => placeholder,
    );

    return ClipRRect(
      borderRadius: AppRadius.mdAll,
      child: ColoredBox(
        color: AppColors.surfaceContainerLow,
        child: width != null ? image(width!) : LayoutBuilder(builder: (context, c) => image(c.maxWidth)),
      ),
    );
  }
}
