import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/scanned_code.dart';

/// Panel "Input Kode Manual": ikon keyboard, judul, keterangan, kolom kode
/// (mono, bg-surface-container-low) + tombol "Cari".
///
/// [onSubmitted] menerima kode yang sudah valid & dinormalisasi.
class ManualCodePanel extends StatefulWidget {
  const ManualCodePanel({super.key, required this.onSubmitted});

  final ValueChanged<String> onSubmitted;

  @override
  State<ManualCodePanel> createState() => _ManualCodePanelState();
}

class _ManualCodePanelState extends State<ManualCodePanel> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final error = ManualCodeValidator.validate(_controller.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    widget.onSubmitted(ManualCodeValidator.normalize(_controller.text));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.md,
      children: [
        Row(
          spacing: AppSpacing.sm,
          children: [
            const IconTile.medium(icon: Symbols.keyboard),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Input Kode Manual', style: AppTypography.titleSm),
                  Text(
                    'Jika barcode rusak atau sulit dipindai',
                    style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
        Row(
          spacing: AppSpacing.sm,
          children: [
            Expanded(
              child: AppTextField(
                key: const Key('manual-code-field'),
                controller: _controller,
                hintText: 'Masukkan nomor barcode / SKU...',
                mono: true,
                background: AppColors.surfaceContainerLow,
                textInputAction: TextInputAction.search,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9-]')),
                  LengthLimitingTextInputFormatter(ManualCodeValidator.maxLength),
                ],
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _submit(),
              ),
            ),
            AppButton(label: 'Cari', size: AppButtonSize.medium, onPressed: _submit),
          ],
        ),
        if (_error != null) InlineMessage(message: _error!),
      ],
    );
  }
}
