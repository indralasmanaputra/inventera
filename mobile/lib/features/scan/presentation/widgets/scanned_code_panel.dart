import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../../inventory/domain/inventory_item.dart';
import '../../../inventory/presentation/widgets/item_photo.dart';
import '../../domain/scanned_code.dart';

/// Mencari barang berdasarkan barcode/SKU; `null` bila tidak ada.
typedef InventoryCodeLookup = Future<InventoryItem?> Function(String code);

/// Panel hasil: kode yang terbaca (mono) beserta asalnya, dan "Pindai Lagi".
///
/// - Dengan [lookup] (data server): barang yang cocok ditampilkan beserta
///   tombol "Lihat Detail" ([onOpenItem]); bila tidak ada, pesan "tidak ditemukan".
/// - Tanpa [lookup] (mode demo): pencocokan belum tersedia.
class ScannedCodePanel extends StatefulWidget {
  const ScannedCodePanel({super.key, required this.code, required this.onScanAgain, this.lookup, this.onOpenItem});

  final ScannedCode code;
  final VoidCallback onScanAgain;
  final InventoryCodeLookup? lookup;
  final ValueChanged<InventoryItem>? onOpenItem;

  static const String matchingUnavailable = 'Pencocokan dengan data inventaris belum tersedia di versi ini.';
  static const String notFound = 'Tidak ada barang dengan barcode/SKU ini di inventaris.';

  @override
  State<ScannedCodePanel> createState() => _ScannedCodePanelState();
}

class _ScannedCodePanelState extends State<ScannedCodePanel> {
  Future<InventoryItem?>? _match;

  @override
  void initState() {
    super.initState();
    _startLookup();
  }

  @override
  void didUpdateWidget(ScannedCodePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.code.value != widget.code.value || oldWidget.lookup != widget.lookup) _startLookup();
  }

  void _startLookup() => _match = widget.lookup?.call(widget.code.value);

  @override
  Widget build(BuildContext context) {
    final code = widget.code;
    final muted = AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.md,
      children: [
        Row(
          spacing: AppSpacing.sm,
          children: [
            const IconTile.medium(icon: Symbols.check_circle, tone: IconTileTone.success),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Kode Terbaca', style: AppTypography.titleSm),
                  Text(code.source == ScanSource.camera ? 'Dibaca dari kamera' : 'Dari input manual', style: muted),
                ],
              ),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLow,
            borderRadius: AppRadius.mdAll,
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: SelectableText(
            code.value,
            key: const Key('scanned-code-value'),
            style: AppTypography.monoSm.copyWith(color: AppColors.onSurface),
          ),
        ),
        if (_match == null) Text(ScannedCodePanel.matchingUnavailable, style: muted) else _buildMatch(muted),
        AppButton(label: 'Pindai Lagi', icon: Symbols.qr_code_scanner, onPressed: widget.onScanAgain, expand: true),
      ],
    );
  }

  Widget _buildMatch(TextStyle muted) {
    return FutureBuilder<InventoryItem?>(
      future: _match,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Row(
            key: const Key('scan-lookup-loading'),
            spacing: AppSpacing.sm,
            children: [
              const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              Text('Mencari barang...', style: muted),
            ],
          );
        }
        if (snapshot.hasError) return InlineMessage(message: snapshot.error.toString());
        final item = snapshot.data;
        if (item == null) {
          return const InlineMessage(
            key: Key('scan-lookup-not-found'),
            message: ScannedCodePanel.notFound,
            tone: AppTone.warning,
            icon: Symbols.info,
          );
        }
        return Column(
          key: const Key('scan-lookup-match'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: [
            Row(
              spacing: AppSpacing.md,
              children: [
                ItemPhoto(
                  key: const Key('scan-match-photo'),
                  path: item.imagePath,
                  photoBytes: item.photoBytes,
                  photoUrl: item.photoUrl,
                  width: ItemPhotoSize.card,
                  height: ItemPhotoSize.card,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.xs,
                    children: [
                      Text(item.name, style: AppTypography.titleSm, maxLines: 2, overflow: TextOverflow.ellipsis),
                      Text(
                        '${item.sku} • Stok ${AppFormatters.quantity(item.stock, item.unit)}',
                        style: AppTypography.bodySm.tabular.copyWith(color: AppColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (widget.onOpenItem != null)
              AppButton(
                label: 'Lihat Detail',
                icon: Symbols.inventory_2,
                variant: AppButtonVariant.secondary,
                onPressed: () => widget.onOpenItem!(item),
                expand: true,
              ),
          ],
        );
      },
    );
  }
}
