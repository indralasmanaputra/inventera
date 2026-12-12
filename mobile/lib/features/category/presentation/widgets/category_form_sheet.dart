import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/category.dart';

/// Membuka bottom sheet tambah kategori, atau ubah nama bila [category]
/// diberikan. Mengembalikan kategori yang tersimpan, atau `null` bila dibatalkan.
Future<ProductCategory?> showCategoryFormSheet(
  BuildContext context, {
  required CategoryRepository repository,
  ProductCategory? category,
}) {
  return showModalBottomSheet<ProductCategory>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    constraints: const BoxConstraints(maxWidth: ResponsiveContent.formMaxWidth),
    sheetAnimationStyle: const AnimationStyle(duration: AppMotion.surfaceEnter, reverseDuration: AppMotion.surfaceExit),
    builder: (_) => CategoryFormSheet(repository: repository, category: category),
  );
}

/// Isi bottom sheet: satu kolom nama, galat inline (validasi, duplikat,
/// jaringan), tombol Batal & Simpan.
class CategoryFormSheet extends StatefulWidget {
  const CategoryFormSheet({super.key, required this.repository, this.category});

  final CategoryRepository repository;

  /// `null` → tambah kategori baru.
  final ProductCategory? category;

  @override
  State<CategoryFormSheet> createState() => _CategoryFormSheetState();
}

class _CategoryFormSheetState extends State<CategoryFormSheet> {
  late final TextEditingController _name = TextEditingController(text: widget.category?.name ?? '');
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.category != null;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final error = CategoryValidator.validateName(_name.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final category = widget.category;
      final saved = category == null
          ? await widget.repository.create(_name.text)
          : await widget.repository.rename(category.id, _name.text);
      if (mounted) Navigator.of(context).pop(saved);
    } catch (e) {
      // Duplikat, tidak ditemukan, 403, atau galat jaringan: pesannya siap tampil.
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Naik mengikuti keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.lg,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: const BoxDecoration(color: AppColors.outlineVariant, borderRadius: AppRadius.fullAll),
              ),
            ),
            Row(
              spacing: AppSpacing.sm,
              children: [
                const IconTile.medium(icon: Symbols.category),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_isEdit ? 'Ubah Kategori' : 'Tambah Kategori', style: AppTypography.titleMd),
                      Text(
                        _isEdit
                            ? 'Nama baru langsung berlaku untuk semua barang di kategori ini.'
                            : 'Kategori baru dapat dipilih saat menambah atau mengubah barang.',
                        style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            AppTextField(
              key: const Key('category-name-field'),
              label: 'Nama Kategori',
              controller: _name,
              hintText: 'Contoh: Elektronik',
              enabled: !_saving,
              textInputAction: TextInputAction.done,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _save(),
            ),
            if (_error != null) InlineMessage(message: _error!),
            Row(
              spacing: AppSpacing.sm,
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Batal',
                    variant: AppButtonVariant.neutral,
                    onPressed: _saving ? null : () => Navigator.of(context).pop(),
                    expand: true,
                  ),
                ),
                Expanded(
                  child: AppButton(
                    key: const Key('category-save'),
                    label: 'Simpan',
                    icon: Symbols.save,
                    onPressed: _save,
                    loading: _saving,
                    expand: true,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
