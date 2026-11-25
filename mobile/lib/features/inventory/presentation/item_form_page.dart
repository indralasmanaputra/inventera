import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/inventory_item.dart';
import '../domain/inventory_validator.dart';
import 'widgets/item_photo.dart';

/// Form Tambah/Ubah Barang — diterjemahkan dari
/// `design-reference/tambah_ubah_barang_inventera/code.html`.
///
/// [itemId] `null` = tambah barang baru. Validasi lokal lewat
/// [InventoryValidator]; SKU kembar juga ditolak oleh repository.
/// Unggah foto belum tersedia (tanpa dependensi baru) — barang baru memakai placeholder.
class ItemFormPage extends StatefulWidget {
  const ItemFormPage({super.key, required this.repository, this.itemId});

  final InventoryRepository repository;
  final String? itemId;

  bool get isEdit => itemId != null;

  @override
  State<ItemFormPage> createState() => _ItemFormPageState();
}

class _ItemFormPageState extends State<ItemFormPage> {
  static const List<String> _defaultCategories = ['Perlengkapan', 'Perangkat', 'Aksesori', 'Gudang', 'Kemasan'];
  static const List<String> _defaultUnits = ['unit', 'pcs', 'rol', 'botol', 'dus', 'pak', 'kg'];

  final _name = TextEditingController();
  final _sku = TextEditingController();
  final _barcode = TextEditingController();
  final _purchase = TextEditingController();
  final _selling = TextEditingController();
  final _description = TextEditingController();
  final _errorKey = GlobalKey();

  InventoryItem? _original;
  List<String> _categories = _defaultCategories;
  List<String> _units = _defaultUnits;
  // Seperti `<select>` di referensi: opsi pertama terpilih secara bawaan.
  String? _category = _defaultCategories.first;
  String? _unit = 'unit';
  int _stock = 0;
  int _minStock = 0;

  bool _loading = true;
  bool _notFound = false;
  bool _saving = false;
  bool _dirty = false;
  bool _allowPop = false;
  List<String> _errors = const [];

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _sku, _barcode, _purchase, _selling, _description]) {
      c.addListener(_markDirty);
    }
    _init();
  }

  @override
  void dispose() {
    for (final c in [_name, _sku, _barcode, _purchase, _selling, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  void _markDirty() {
    if (!_dirty && !_loading) setState(() => _dirty = true);
  }

  Future<void> _init() async {
    final items = await widget.repository.fetchItems();
    InventoryItem? item;
    if (widget.isEdit) item = await widget.repository.fetchItem(widget.itemId!);
    if (!mounted) return;

    List<String> merge(List<String> base, Iterable<String> extra) => [
      ...base,
      for (final e in extra.toSet())
        if (!base.contains(e)) e,
    ];
    setState(() {
      _categories = merge(_defaultCategories, items.map((i) => i.category));
      _units = merge(_defaultUnits, items.map((i) => i.unit));
      if (widget.isEdit) {
        if (item == null) {
          _notFound = true;
        } else {
          _original = item;
          _name.text = item.name;
          _sku.text = item.sku;
          _barcode.text = item.barcode ?? '';
          _purchase.text = '${item.purchasePrice}';
          _selling.text = '${item.unitPrice}';
          _description.text = item.description ?? '';
          _category = item.category;
          _unit = item.unit;
          _stock = item.stock;
          _minStock = item.minStock;
        }
      }
      _loading = false;
    });
  }

  InventoryFormValues get _values => InventoryFormValues(
    name: _name.text,
    sku: _sku.text,
    barcode: _barcode.text,
    category: _category,
    unit: _unit,
    stock: _stock,
    minStock: _minStock,
    purchasePrice: _purchase.text,
    sellingPrice: _selling.text,
    description: _description.text,
  );

  void _showErrors(List<String> errors) {
    setState(() => _errors = errors);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _errorKey.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, duration: AppMotion.surfaceEnter, alignment: 0.5);
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final items = await widget.repository.fetchItems();
    final otherSkus = [
      for (final i in items)
        if (i.id != widget.itemId) i.sku,
    ];
    final errors = InventoryValidator.validate(_values, existingSkus: otherSkus);
    if (errors.isNotEmpty) {
      _showErrors(errors);
      return;
    }

    setState(() {
      _saving = true;
      _errors = const [];
    });
    try {
      final input = InventoryValidator.toInput(_values);
      final saved = widget.isEdit
          ? await widget.repository.update(widget.itemId!, input)
          : await widget.repository.create(input);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      _allowPop = true;
      _close();
      showAppMessage(
        context,
        widget.isEdit ? 'Perubahan ${saved.name} disimpan.' : '${saved.name} ditambahkan ke inventaris.',
        icon: Symbols.check_circle,
        messenger: messenger,
      );
    } on DuplicateSkuException {
      if (mounted) _showErrors([InventoryValidator.skuDuplicate]);
    } on InventoryItemNotFoundException {
      if (mounted) _showErrors(['Barang ini sudah dihapus dan tidak bisa diubah.']);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.inventory);
    }
  }

  Future<void> _confirmDiscard() async {
    final discard = await showConfirmDialog(
      context,
      icon: Symbols.edit_off,
      title: 'Buang Perubahan?',
      message: 'Data yang sudah diisi pada form ini akan hilang.',
      confirmLabel: 'Ya, Buang',
      cancelLabel: 'Lanjut Mengisi',
    );
    if (discard && mounted) {
      setState(() => _allowPop = true);
      _close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isEdit ? 'Ubah Barang' : 'Tambah Barang';

    return PopScope(
      canPop: !_dirty || _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, constraints) {
            final inset = ResponsiveContent.sideInset(constraints.maxWidth, ResponsiveContent.formMaxWidth);
            final header = SafeArea(
              bottom: false,
              child: AppTopBar(title: title, onBack: () => Navigator.of(context).maybePop()),
            );
            if (_loading) {
              return Column(
                children: [
                  header,
                  const Expanded(child: Center(child: CircularProgressIndicator())),
                ],
              );
            }
            if (_notFound) {
              return ListView(
                padding: EdgeInsets.symmetric(horizontal: inset),
                children: [
                  header,
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
                    child: EmptyState(
                      icon: Symbols.inventory_2,
                      title: 'Barang Tidak Ditemukan',
                      message: 'Barang ini tidak ada atau sudah dihapus dari inventaris.',
                      actionLabel: 'Kembali ke Inventaris',
                      onAction: () => context.go(AppRoutes.inventory),
                    ),
                  ),
                ],
              );
            }

            return ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(inset, 0, inset, AppSpacing.xl + MediaQuery.paddingOf(context).bottom),
              children: [
                header,
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.lg,
                    children: [
                      _PhotoSection(imagePath: _original?.imagePath),
                      _buildIdentityCard(),
                      _buildStockCard(),
                      if (_errors.isNotEmpty) InlineMessage(key: _errorKey, message: _errors.join('\n')),
                      AppButton(
                        label: widget.isEdit ? 'Simpan Perubahan' : 'Simpan Barang',
                        icon: Symbols.save,
                        onPressed: _save,
                        loading: _saving,
                        expand: true,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildIdentityCard() {
    String unitLabel(String u) => u.isEmpty ? u : '${u[0].toUpperCase()}${u.substring(1)}';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          AppTextField(
            label: 'Nama Barang *',
            controller: _name,
            hintText: 'Contoh: Timbangan Paket Digital 40kg',
            textInputAction: TextInputAction.next,
          ),
          _PairRow(
            left: AppTextField(
              label: 'Kode SKU *',
              controller: _sku,
              mono: true,
              hintText: 'SKU-TMB-040',
              textInputAction: TextInputAction.next,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9-]'))],
            ),
            right: AppTextField(
              label: 'Barcode',
              controller: _barcode,
              mono: true,
              hintText: '8997012345612',
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(14)],
            ),
          ),
          _PairRow(
            left: AppDropdownField<String>(
              label: 'Kategori *',
              items: _categories,
              value: _category,
              itemLabel: (c) => c,
              onChanged: (v) => setState(() {
                _category = v;
                _dirty = true;
              }),
            ),
            right: AppDropdownField<String>(
              label: 'Satuan *',
              items: _units,
              value: _unit,
              itemLabel: unitLabel,
              onChanged: (v) => setState(() {
                _unit = v;
                _dirty = true;
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStockCard() {
    final unit = _unit ?? 'unit';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          _StepperRow(
            title: widget.isEdit ? 'Stok Saat Ini' : 'Stok Awal',
            subtitle: widget.isEdit ? 'Perubahan dicatat di riwayat stok' : 'Jumlah $unit tersedia',
            value: _stock,
            onChanged: (v) => setState(() {
              _stock = v;
              _dirty = true;
            }),
          ),
          _StepperRow(
            title: 'Batas Minimum',
            subtitle: 'Stok di bawah ini dianggap menipis',
            value: _minStock,
            onChanged: (v) => setState(() {
              _minStock = v;
              _dirty = true;
            }),
          ),
          _PairRow(
            left: AppTextField(
              label: 'Harga Beli (Rp) *',
              controller: _purchase,
              compact: true,
              tabular: true,
              hintText: '320000',
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(12)],
            ),
            right: AppTextField(
              label: 'Harga Jual (Rp) *',
              controller: _selling,
              compact: true,
              tabular: true,
              hintText: '450000',
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(12)],
            ),
          ),
          AppTextField(
            label: 'Deskripsi Barang',
            controller: _description,
            compact: true,
            minLines: 3,
            maxLines: 5,
            hintText: 'Catatan spesifikasi, lokasi rak, atau pemasok...',
            keyboardType: TextInputType.multiline,
          ),
        ],
      ),
    );
  }
}

/// Dua field berdampingan (`grid-cols-2 gap-12`); bertumpuk bila terlalu sempit.
class _PairRow extends StatelessWidget {
  const _PairRow({required this.left, required this.right});

  final Widget left;
  final Widget right;

  static const double _stackBelow = 300;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _stackBelow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [left, right],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.md,
          children: [
            Expanded(child: left),
            Expanded(child: right),
          ],
        );
      },
    );
  }
}

/// Baris judul + keterangan dengan [QuantityStepper] di kanan.
class _StepperRow extends StatelessWidget {
  const _StepperRow({required this.title, required this.subtitle, required this.value, required this.onChanged});

  final String title;
  final String subtitle;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: AppSpacing.md,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FieldLabel(title),
              Text(subtitle, style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant)),
            ],
          ),
        ),
        QuantityStepper(key: ValueKey(title), value: value, max: InventoryValidator.maxQuantity, onChanged: onChanged),
      ],
    );
  }
}

/// Area foto: kotak bergaris putus (`border-2 border-dashed`), nonaktif karena
/// unggah foto belum tersedia. Saat mengubah barang yang punya foto, foto ditampilkan.
class _PhotoSection extends StatelessWidget {
  const _PhotoSection({required this.imagePath});

  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    const note = 'Unggah foto belum tersedia — barang baru memakai gambar placeholder.';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          const FieldLabel('Foto Produk'),
          if (imagePath != null) ...[
            ItemPhoto(path: imagePath, height: 160),
            Text(note, style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant)),
          ] else
            CustomPaint(
              // Di atas latar kotak agar garis putus-putus tidak tertutup.
              foregroundPainter: _DashedBorderPainter(),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.xl),
                decoration: const BoxDecoration(color: AppColors.surfaceContainerLow, borderRadius: AppRadius.mdAll),
                child: Column(
                  spacing: AppSpacing.sm,
                  children: [
                    const IconTile.circle(icon: Symbols.add_a_photo),
                    Text(
                      'Unggah Foto Produk',
                      style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      note,
                      style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()..addRRect(AppRadius.mdAll.toRRect(Offset.zero & size).deflate(1));
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) => false;
}
