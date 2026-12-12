import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/category.dart';
import 'widgets/category_form_sheet.dart';

/// Kelola Kategori (khusus admin) — dibuka dari Pengaturan.
///
/// Daftar kategori dengan tombol Tambah, serta Ubah & Hapus per baris.
/// Memuat ulang otomatis saat [repository] berubah. Galat muat menampilkan
/// pesan + "Coba Lagi"; galat simpan/hapus tampil sebagai pesan tanpa
/// menutup halaman.
class CategoryPage extends StatefulWidget {
  const CategoryPage({super.key, required this.repository});

  final CategoryRepository repository;

  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage> {
  List<ProductCategory>? _categories;
  bool _loading = true;
  String? _loadError;

  /// Id kategori yang sedang dihapus (tombolnya dinonaktifkan).
  final Set<String> _deleting = {};

  @override
  void initState() {
    super.initState();
    widget.repository.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.repository.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final categories = await widget.repository.fetchCategories();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _loading = false;
        _loadError = null;
      });
    } catch (e) {
      // Data yang sudah tampil dibiarkan; galat hanya ditampilkan bila belum ada data.
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e.toString();
      });
    }
  }

  void _retry() {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    _load();
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.settings);
    }
  }

  Future<void> _add() async {
    final created = await showCategoryFormSheet(context, repository: widget.repository);
    if (created != null && mounted) {
      showAppMessage(context, 'Kategori ${created.name} ditambahkan.', icon: Symbols.check_circle);
    }
  }

  Future<void> _edit(ProductCategory category) async {
    final saved = await showCategoryFormSheet(context, repository: widget.repository, category: category);
    if (saved != null && mounted) {
      showAppMessage(context, 'Kategori diubah menjadi ${saved.name}.', icon: Symbols.check_circle);
    }
  }

  Future<void> _delete(ProductCategory category) async {
    final confirmed = await showConfirmDialog(
      context,
      icon: Symbols.delete_forever,
      title: 'Hapus Kategori Ini?',
      message: 'Kategori ${category.name} akan dihapus. Kategori yang masih dipakai barang tidak dapat dihapus.',
      confirmLabel: 'Ya, Hapus',
    );
    if (!confirmed || !mounted) return;

    setState(() => _deleting.add(category.id));
    try {
      await widget.repository.delete(category.id);
      if (mounted) showAppMessage(context, 'Kategori ${category.name} dihapus.', icon: Symbols.delete);
    } on CategoryNotFoundException {
      // Sudah dihapus di tempat lain — segarkan daftar.
      if (mounted) showAppMessage(context, 'Kategori ${category.name} sudah tidak ada.', icon: Symbols.info);
      _load();
    } catch (e) {
      // Masih dipakai barang, bukan admin (403), atau galat jaringan.
      if (mounted) showAppMessage(context, e.toString(), icon: Symbols.error);
    } finally {
      if (mounted) setState(() => _deleting.remove(category.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom + 96; // ruang untuk tombol Tambah
    return Scaffold(
      floatingActionButton: _categories == null
          ? null
          : AppExtendedFab(
              key: const Key('category-add'),
              icon: Symbols.add,
              label: 'Tambah Kategori',
              onPressed: _add,
            ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final inset = ResponsiveContent.sideInset(constraints.maxWidth, ResponsiveContent.formMaxWidth);
          return ListView(
            padding: EdgeInsets.fromLTRB(inset, 0, inset, bottom),
            children: [
              SafeArea(
                bottom: false,
                child: AppTopBar(title: 'Kelola Kategori', onBack: _back),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
                child: _buildBody(),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody() {
    final categories = _categories;
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.only(top: 48),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (categories == null) {
      return EmptyState(
        key: const Key('category-load-error'),
        icon: Symbols.cloud_off,
        title: 'Gagal Memuat Kategori',
        message: _loadError ?? 'Terjadi kesalahan.',
        actionLabel: 'Coba Lagi',
        onAction: _retry,
      );
    }
    if (categories.isEmpty) {
      return const EmptyState(
        icon: Symbols.category,
        title: 'Belum Ada Kategori',
        message: 'Tambahkan kategori agar barang dapat dikelompokkan.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xs,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Text(
            '${categories.length} kategori • nama tidak boleh sama',
            style: AppTypography.bodySm.tabular.copyWith(color: AppColors.onSurfaceVariant),
          ),
        ),
        GroupedListCard(
          children: [
            for (final category in categories)
              AppListTile(
                key: ValueKey('category-${category.id}'),
                title: category.name,
                leading: const IconTile.medium(icon: Symbols.category),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.xs,
                  children: [
                    IconCircleButton(
                      key: ValueKey('category-edit-${category.id}'),
                      icon: Symbols.edit,
                      semanticLabel: 'Ubah ${category.name}',
                      variant: IconCircleButtonVariant.subtle,
                      onPressed: _deleting.contains(category.id) ? null : () => _edit(category),
                    ),
                    IconCircleButton(
                      key: ValueKey('category-delete-${category.id}'),
                      icon: Symbols.delete,
                      semanticLabel: 'Hapus ${category.name}',
                      variant: IconCircleButtonVariant.danger,
                      onPressed: _deleting.contains(category.id) ? null : () => _delete(category),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
