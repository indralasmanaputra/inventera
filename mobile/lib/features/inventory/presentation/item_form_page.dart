import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/product_photo_decoder.dart';
import '../data/product_photo_picker.dart';
import '../domain/inventory_item.dart';
import '../domain/inventory_validator.dart';
import '../domain/product_photo_validator.dart';
import 'widgets/item_photo.dart';

/// Form Tambah/Ubah Barang — diterjemahkan dari
/// `design-reference/tambah_ubah_barang_inventera/code.html`.
///
/// [itemId] `null` = tambah barang baru. Validasi lokal lewat
/// [InventoryValidator]; SKU kembar juga ditolak oleh repository.
///
/// Foto produk dipilih lewat [photoPicker] (galeri/kamera), divalidasi
/// ([ProductPhotoValidator]) sebelum diterapkan, lalu disimpan sebagai
/// [PhotoChange]: Keep (tidak diubah), Replace (foto baru), atau Remove.
class ItemFormPage extends StatefulWidget {
  const ItemFormPage({
    super.key,
    required this.repository,
    this.itemId,
    this.photoPicker = const UnavailableProductPhotoPicker(),
  });

  final InventoryRepository repository;
  final String? itemId;

  /// Bawaan: belum ada pemilih foto nyata, form menampilkan pesan "belum tersedia".
  final ProductPhotoPicker photoPicker;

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

  /// Foto baru yang sudah lolos validasi (Replace); `null` = belum memilih.
  Uint8List? _pickedPhoto;

  /// Pengguna menghapus foto (Remove). Direset bila kemudian memilih foto baru.
  bool _photoRemoved = false;

  /// Galat pemilih/validasi foto; tidak memengaruhi galat field lain.
  String? _photoError;
  bool _pickingPhoto = false;

  /// Foto yang tampil di pratinjau: foto baru → (kecuali dihapus) foto tersimpan.
  Uint8List? get _shownPhotoBytes => _pickedPhoto ?? (_photoRemoved ? null : _original?.photoBytes);
  String? get _shownPhotoAsset => (_pickedPhoto != null || _photoRemoved) ? null : _original?.imagePath;
  String? get _shownPhotoUrl => (_pickedPhoto != null || _photoRemoved) ? null : _original?.photoUrl;

  /// Galat saat memuat data form (mis. server tidak terjangkau).
  String? _loadError;

  /// Perubahan foto yang dikirim ke repository (kontrak F1).
  PhotoChange get _photoChange {
    final picked = _pickedPhoto;
    if (picked != null) return PhotoChange.replace(picked);
    if (_photoRemoved) return const PhotoChange.remove();
    return const PhotoChange.keep();
  }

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
    final repository = widget.repository;
    List<InventoryItem> items;
    List<String>? serverCategories;
    InventoryItem? item;
    try {
      items = await repository.fetchItems();
      // Server: kategori resmi dari GET /categories (nama lain akan ditolak server).
      if (repository is InventoryCatalog) {
        serverCategories = await (repository as InventoryCatalog).fetchCategories();
      }
      if (widget.isEdit) item = await repository.fetchItem(widget.itemId!);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString();
        _loading = false;
      });
      return;
    }
    if (!mounted) return;

    List<String> merge(List<String> base, Iterable<String> extra) => [
      ...base,
      for (final e in extra.toSet())
        if (!base.contains(e)) e,
    ];
    final useServerCategories = serverCategories != null && serverCategories.isNotEmpty;
    setState(() {
      _categories = useServerCategories
          ? merge(serverCategories!, [?item?.category])
          : merge(_defaultCategories, items.map((i) => i.category));
      if (!widget.isEdit && !_categories.contains(_category)) _category = _categories.first;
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
    // Selama foto diproses (pilih + validasi + decode), simpan ditolak agar
    // foto yang sedang diproses tidak hilang karena form keburu ditutup.
    if (_saving || _pickingPhoto) return;
    FocusScope.of(context).unfocus();
    List<InventoryItem> items;
    try {
      items = await widget.repository.fetchItems();
    } catch (_) {
      // Cek SKU lokal dilewati; server tetap menolak SKU kembar.
      items = const [];
    }
    if (!mounted) return;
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
      final input = _withExpectedStock(InventoryValidator.toInput(_values, photo: _photoChange));
      final saved = widget.isEdit
          ? await widget.repository.update(widget.itemId!, input)
          : await widget.repository.create(input);
      if (!mounted) return;
      _closeWithMessage(
        widget.isEdit ? 'Perubahan ${saved.name} disimpan.' : '${saved.name} ditambahkan ke inventaris.',
        Symbols.check_circle,
      );
    } on PhotoSaveFailedException catch (e) {
      // Data sudah tersimpan: form ditutup agar tidak dikirim ulang (SKU kembar).
      if (mounted) _closeWithMessage(e.toString(), Symbols.warning);
    } on DuplicateSkuException {
      if (mounted) _showErrors([InventoryValidator.skuDuplicate]);
    } on InventoryItemNotFoundException {
      if (mounted) _showErrors(['Barang ini sudah dihapus dan tidak bisa diubah.']);
    } catch (e) {
      // Barcode kembar, stok berubah (STOCK_CONFLICT), galat validasi/jaringan server.
      if (mounted) _showErrors([e.toString()]);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Ubah barang: sertakan stok saat form dibuka agar server menolak bila stok
  /// sudah diubah pihak lain (repository memori mengabaikannya).
  InventoryItemInput _withExpectedStock(InventoryItemInput input) {
    final original = _original;
    if (!widget.isEdit || original == null) return input;
    return InventoryItemInput(
      name: input.name,
      sku: input.sku,
      category: input.category,
      unit: input.unit,
      stock: input.stock,
      minStock: input.minStock,
      purchasePrice: input.purchasePrice,
      unitPrice: input.unitPrice,
      barcode: input.barcode,
      description: input.description,
      photo: input.photo,
      expectedStock: original.stock,
    );
  }

  void _closeWithMessage(String message, IconData icon) {
    final messenger = ScaffoldMessenger.of(context);
    _allowPop = true;
    _close();
    showAppMessage(context, message, icon: icon, messenger: messenger);
  }

  void _retryLoad() {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    _init();
  }

  /// Pilih sumber → ambil foto → validasi struktur & ukuran → uji decode → terapkan.
  ///
  /// Dibatalkan, belum tersedia, tidak valid, atau tidak dapat dibuka: foto
  /// yang tampil tidak berubah dan form tidak dianggap berubah; field lain
  /// tidak tersentuh. Yang disimpan ke state hanya bytes (bukan objek decode).
  Future<void> _pickPhoto() async {
    if (_pickingPhoto || _saving) return;
    final source = await _choosePhotoSource();
    if (source == null || !mounted) return;
    setState(() => _pickingPhoto = true);
    try {
      final bytes = await widget.photoPicker.pick(source);
      if (!mounted || bytes == null) return; // dibatalkan pengguna
      final error = ProductPhotoValidator.validate(bytes);
      if (error != null) {
        setState(() => _photoError = error);
        return;
      }
      // Salinan dibuat sebelum decode agar yang diuji sama persis dengan yang diterapkan.
      final candidate = Uint8List.fromList(bytes);
      final readable = await ProductPhotoDecoder.canDecode(candidate);
      if (!mounted) return;
      if (!readable) {
        setState(() => _photoError = ProductPhotoDecoder.unreadable);
        return;
      }
      setState(() {
        // Salinan: perubahan array milik pemilih tidak mengubah pratinjau.
        _pickedPhoto = candidate;
        _photoRemoved = false;
        _photoError = null;
        _dirty = true;
      });
    } on PhotoPickerUnavailableException catch (e) {
      if (mounted) setState(() => _photoError = e.toString());
    } catch (_) {
      if (mounted) setState(() => _photoError = 'Foto gagal diambil. Coba lagi.');
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  void _removePhoto() {
    if (_saving) return;
    setState(() {
      _pickedPhoto = null;
      _photoRemoved = true;
      _photoError = null;
      _dirty = true;
    });
  }

  Future<PhotoSource?> _choosePhotoSource() {
    return showModalBottomSheet<PhotoSource>(
      context: context,
      // Setinggi isi (bukan maks. 9/16 layar) dan bisa naik di atas keyboard.
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      constraints: const BoxConstraints(maxWidth: ResponsiveContent.formMaxWidth),
      sheetAnimationStyle: const AnimationStyle(
        duration: AppMotion.surfaceEnter,
        reverseDuration: AppMotion.surfaceExit,
      ),
      builder: (context) => const _PhotoSourceSheet(),
    );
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
            if (_loadError != null) {
              return ListView(
                padding: EdgeInsets.symmetric(horizontal: inset),
                children: [
                  header,
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
                    child: EmptyState(
                      icon: Symbols.cloud_off,
                      title: 'Gagal Memuat Data',
                      message: _loadError!,
                      actionLabel: 'Coba Lagi',
                      onAction: _retryLoad,
                    ),
                  ),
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
                      _PhotoSection(
                        photoBytes: _shownPhotoBytes,
                        imagePath: _shownPhotoAsset,
                        photoUrl: _shownPhotoUrl,
                        error: _photoError,
                        busy: _pickingPhoto || _saving,
                        onPick: _pickPhoto,
                        onRemove: _removePhoto,
                      ),
                      _buildIdentityCard(),
                      _buildStockCard(),
                      if (_errors.isNotEmpty) InlineMessage(key: _errorKey, message: _errors.join('\n')),
                      AppButton(
                        label: widget.isEdit ? 'Simpan Perubahan' : 'Simpan Barang',
                        icon: Symbols.save,
                        // Nonaktif selama foto diproses; saat menyimpan tetap tampil loading.
                        onPressed: (_saving || _pickingPhoto) ? null : _save,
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

/// Area foto (`section` Foto Produk di referensi).
///
/// - Belum ada foto: kotak bergaris putus (`border-2 border-dashed`,
///   `bg-surface-container-low`, ikon `add_a_photo` primary-soft, "Unggah Foto
///   Produk" primary, "PNG atau JPG, maks. 5 MB"); mengetuknya membuka pilihan sumber.
/// - Ada foto (unggahan atau aset demo): pratinjau 160px + tombol Ganti/Hapus.
class _PhotoSection extends StatelessWidget {
  const _PhotoSection({
    required this.photoBytes,
    required this.imagePath,
    this.photoUrl,
    required this.error,
    required this.busy,
    required this.onPick,
    required this.onRemove,
  });

  final Uint8List? photoBytes;
  final String? imagePath;
  final String? photoUrl;
  final String? error;

  /// Sedang memilih foto atau menyimpan: aksi foto dinonaktifkan.
  final bool busy;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  static const String hint = 'PNG atau JPG, maks. 5 MB';

  @override
  Widget build(BuildContext context) {
    final hasPhoto = (photoBytes?.isNotEmpty ?? false) || photoUrl != null || imagePath != null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          const FieldLabel('Foto Produk'),
          if (hasPhoto) ...[
            ItemPhoto(
              key: const Key('form-photo-preview'),
              path: imagePath,
              photoBytes: photoBytes,
              photoUrl: photoUrl,
              height: 160,
            ),
            Row(
              spacing: AppSpacing.sm,
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Ganti Foto',
                    icon: Symbols.add_a_photo,
                    iconGap: AppSpacing.xs,
                    variant: AppButtonVariant.secondary,
                    size: AppButtonSize.small,
                    horizontalPadding: AppSpacing.sm,
                    onPressed: busy ? null : onPick,
                    expand: true,
                  ),
                ),
                Expanded(
                  child: AppButton(
                    label: 'Hapus Foto',
                    icon: Symbols.delete,
                    iconGap: AppSpacing.xs,
                    variant: AppButtonVariant.destructive,
                    size: AppButtonSize.small,
                    horizontalPadding: AppSpacing.sm,
                    onPressed: busy ? null : onRemove,
                    expand: true,
                  ),
                ),
              ],
            ),
          ] else
            Pressable(
              key: const Key('form-photo-upload'),
              onPressed: busy ? null : onPick,
              semanticLabel: 'Unggah Foto Produk. $hint',
              builder: (context, pressed) => CustomPaint(
                // Di atas latar kotak agar garis putus-putus tidak tertutup.
                foregroundPainter: _DashedBorderPainter(color: pressed ? AppColors.primary : AppColors.outline),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  decoration: const BoxDecoration(color: AppColors.surfaceContainerLow, borderRadius: AppRadius.mdAll),
                  child: ExcludeSemantics(
                    child: Column(
                      spacing: AppSpacing.sm,
                      children: [
                        const IconTile.circle(icon: Symbols.add_a_photo),
                        Text(
                          'Unggah Foto Produk',
                          style: AppTypography.labelMd.copyWith(color: AppColors.primary),
                          textAlign: TextAlign.center,
                        ),
                        Text(
                          hint,
                          style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (error != null) InlineMessage(key: const Key('form-photo-error'), message: error!),
        ],
      ),
    );
  }
}

/// Bottom sheet pilihan sumber foto; mengembalikan [PhotoSource] atau `null` (batal).
class _PhotoSourceSheet extends StatelessWidget {
  const _PhotoSourceSheet();

  @override
  Widget build(BuildContext context) {
    Widget option(PhotoSource source, IconData icon, String title, String subtitle) => AppListTile(
      key: Key('photo-source-${source.name}'),
      leading: IconTile.medium(icon: icon),
      title: title,
      subtitle: subtitle,
      showChevron: true,
      onPressed: () => Navigator.of(context).pop(source),
    );

    return Padding(
      // Naik mengikuti keyboard (kolom form mungkin masih fokus).
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: const BoxDecoration(color: AppColors.outlineVariant, borderRadius: AppRadius.fullAll),
              ),
            ),
            Text('Pilih Sumber Foto', style: AppTypography.titleMd),
            Text(_PhotoSection.hint, style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant)),
            GroupedListCard(
              children: [
                option(PhotoSource.gallery, Symbols.photo_library, 'Pilih dari Galeri', 'Gunakan foto yang sudah ada'),
                option(
                  PhotoSource.camera,
                  Symbols.photo_camera,
                  'Ambil dengan Kamera',
                  'Potret barang secara langsung',
                ),
              ],
            ),
            AppButton(
              label: 'Batal',
              variant: AppButtonVariant.neutral,
              onPressed: () => Navigator.of(context).pop(),
              expand: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({this.color = AppColors.outline});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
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
  bool shouldRepaint(_DashedBorderPainter oldDelegate) => oldDelegate.color != color;
}
