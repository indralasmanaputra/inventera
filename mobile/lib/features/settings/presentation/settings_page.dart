import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../../auth/domain/auth_repository.dart';
import '../../inventory/data/product_photo_decoder.dart';
import '../../inventory/data/product_photo_picker.dart';
import '../../inventory/domain/product_photo_validator.dart';
import 'widgets/account_status_card.dart';
import 'widgets/app_info_card.dart';
import 'widgets/change_password_sheet.dart';
import 'widgets/profile_photo_sheet.dart';

/// Pengaturan — mengikuti `design-reference/pengaturan_inventera/code.html`,
/// tetapi hanya memuat bagian yang benar-benar berfungsi:
///
/// - Status akun dari [auth] (mode demo: tanpa data akun tiruan; fitur akun
///   yang menunggu server dijelaskan, bukan ditampilkan sebagai tombol).
/// - Edit Profil (mode server, [auth] berupa [AccountRepository]): ketuk
///   avatar → ganti foto (galeri/kamera lewat [photoPicker], aturan sama
///   dengan foto produk) atau hapus foto; Ganti Kata Sandi lewat sheet.
///   Galat foto tampil di bawah kartu akun dengan tombol "Coba Lagi".
/// - Informasi aplikasi (nama, versi sesuai pubspec).
/// - Data Master → Kelola Kategori & Kelola Pengguna, hanya untuk admin dan
///   hanya bila [onOpenCategories] / [onOpenUsers] diberikan (mode server).
/// - Keluar dengan konfirmasi → [AuthRepository.signOut] → [onSignedOut].
///   Data inventaris tidak dihapus.
///
/// Bottom navigation disediakan oleh `MainShell`.
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.auth,
    required this.onSignedOut,
    this.onOpenCategories,
    this.onOpenUsers,
    this.photoPicker = const UnavailableProductPhotoPicker(),
  });

  final AuthRepository auth;

  /// Pemilih foto profil (galeri/kamera) — sama dengan foto produk.
  final ProductPhotoPicker photoPicker;

  /// Membuka Kelola Kategori; `null` → menu tidak ditampilkan (mis. mode demo).
  final VoidCallback? onOpenCategories;

  /// Membuka Kelola Pengguna; `null` → menu tidak ditampilkan (mis. mode demo).
  final VoidCallback? onOpenUsers;

  /// Dipanggil setelah sesi diakhiri, mis. untuk membuka halaman Masuk.
  final VoidCallback onSignedOut;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _signingOut = false;

  /// Mengunggah/menghapus foto profil, atau memilih foto.
  bool _photoBusy = false;

  /// Galat foto terakhir; [_photoRetry] mengulang operasi server yang gagal
  /// (`null` untuk galat lokal seperti format tidak didukung).
  String? _photoError;
  Future<AuthUser> Function()? _photoRetry;

  @override
  void initState() {
    super.initState();
    _sessionChanges?.addListener(_onSessionChanged);
  }

  @override
  void didUpdateWidget(SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.auth != widget.auth) {
      _changesOf(oldWidget.auth)?.removeListener(_onSessionChanged);
      _sessionChanges?.addListener(_onSessionChanged);
    }
  }

  @override
  void dispose() {
    _sessionChanges?.removeListener(_onSessionChanged);
    super.dispose();
  }

  static Listenable? _changesOf(AuthRepository auth) => auth is SessionAuthRepository ? auth.changes : null;

  Listenable? get _sessionChanges => _changesOf(widget.auth);

  /// Profil (nama, foto) berubah → tampilkan ulang.
  void _onSessionChanged() {
    if (mounted) setState(() {});
  }

  /// Akun yang bisa diedit: mode server dan sudah masuk.
  AccountRepository? get _account {
    final auth = widget.auth;
    return auth is AccountRepository && auth.currentUser != null ? auth : null;
  }

  // ------------------------------------------------------------- Foto profil

  Future<void> _changePhoto(AccountRepository account) async {
    if (_photoBusy) return;
    final action = await showProfilePhotoSheet(context, hasPhoto: account.currentUser?.photoUrl != null);
    if (action == null || !mounted) return;
    switch (action) {
      case RemoveProfilePhoto():
        await _runPhoto(account.removePhoto, success: 'Foto profil dihapus.');
      case PickProfilePhoto(:final source):
        final bytes = await _pickPhoto(source);
        if (bytes == null || !mounted) return;
        await _runPhoto(() => account.updatePhoto(bytes), success: 'Foto profil diperbarui.');
    }
  }

  /// Bytes foto yang valid, atau `null` (dibatalkan / galat sudah ditampilkan).
  Future<Uint8List?> _pickPhoto(PhotoSource source) async {
    setState(() {
      _photoBusy = true;
      _photoError = null;
      _photoRetry = null;
    });
    String? error;
    Uint8List? result;
    try {
      final bytes = await widget.photoPicker.pick(source);
      if (bytes != null) {
        error = ProductPhotoValidator.validate(bytes);
        if (error == null) {
          final candidate = Uint8List.fromList(bytes);
          if (await ProductPhotoDecoder.canDecode(candidate)) {
            result = candidate;
          } else {
            error = ProductPhotoDecoder.unreadable;
          }
        }
      }
    } on PhotoPickerUnavailableException catch (e) {
      error = e.toString();
    } catch (_) {
      error = 'Foto gagal diambil. Coba lagi.';
    }
    if (mounted) {
      setState(() {
        _photoBusy = false;
        _photoError = error;
      });
    }
    return result;
  }

  /// Menjalankan [operation] ke server; gagal → pesan + "Coba Lagi".
  Future<void> _runPhoto(Future<AuthUser> Function() operation, {required String success}) async {
    setState(() {
      _photoBusy = true;
      _photoError = null;
      _photoRetry = null;
    });
    try {
      await operation();
      if (mounted) showAppMessage(context, success, icon: Symbols.check_circle);
    } on SessionExpiredException {
      // Router sudah mengarahkan ke halaman Masuk.
    } catch (e) {
      if (mounted) {
        setState(() {
          _photoError = 'Foto profil gagal disimpan. ${e.toString()}';
          _photoRetry = operation;
        });
      }
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  void _retryPhoto() {
    final retry = _photoRetry;
    if (retry == null || _photoBusy) return;
    _runPhoto(retry, success: 'Foto profil diperbarui.');
  }

  // ------------------------------------------------------------ Kata sandi

  Future<void> _changePassword(AccountRepository account) async {
    final changed = await showChangePasswordSheet(context, account: account);
    if (changed == true && mounted) {
      showAppMessage(context, 'Kata sandi berhasil diganti.', icon: Symbols.check_circle);
    }
  }

  Future<void> _signOut() async {
    if (_signingOut) return;
    final demo = widget.auth.isDemo;
    final confirmed = await showConfirmDialog(
      context,
      icon: Symbols.logout,
      title: demo ? 'Keluar dari Mode Demo?' : 'Keluar dari Akun?',
      message: demo
          ? 'Anda akan kembali ke halaman Masuk. Data inventaris demo tidak dihapus dan tetap tersedia selama aplikasi terbuka.'
          : 'Anda akan kembali ke halaman Masuk. Data inventaris tidak dihapus.',
      confirmLabel: 'Ya, Keluar',
    );
    if (!confirmed || !mounted) return;

    setState(() => _signingOut = true);
    try {
      await widget.auth.signOut();
      if (!mounted) return;
      widget.onSignedOut();
    } catch (_) {
      if (mounted) showAppMessage(context, 'Gagal keluar. Coba lagi.', icon: Symbols.error);
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Shell memakai `extendBody`, jadi padding bawah MediaQuery sudah mencakup tinggi bottom nav.
    final bottom = MediaQuery.paddingOf(context).bottom + AppSpacing.xl;
    // Menu khusus admin; server tetap menolak staf (403) bila dipanggil langsung.
    final isAdmin = widget.auth.currentUser?.isAdmin ?? false;
    final openCategories = isAdmin ? widget.onOpenCategories : null;
    final openUsers = isAdmin ? widget.onOpenUsers : null;
    final showDataMaster = openCategories != null || openUsers != null;
    final account = _account;
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Daftar pengaturan dibatasi selebar form (maks. 640) agar tidak terlalu renggang.
          final inset = ResponsiveContent.sideInset(constraints.maxWidth, ResponsiveContent.formMaxWidth);
          return ListView(
            padding: EdgeInsets.fromLTRB(inset, 0, inset, bottom),
            children: [
              const SafeArea(bottom: false, child: AppLargeHeader(title: 'Pengaturan')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.lg,
                  children: [
                    _Section(
                      title: 'Akun',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: AppSpacing.sm,
                        children: [
                          AccountStatusCard(
                            user: widget.auth.currentUser,
                            onAvatarTap: account == null ? null : () => _changePhoto(account),
                            photoBusy: _photoBusy,
                          ),
                          if (_photoError != null) ...[
                            InlineMessage(key: const Key('profile-photo-error'), message: _photoError!),
                            if (_photoRetry != null)
                              Center(
                                child: AppButton(
                                  key: const Key('profile-photo-retry'),
                                  label: 'Coba Lagi',
                                  icon: Symbols.refresh,
                                  onPressed: _retryPhoto,
                                  variant: AppButtonVariant.soft,
                                  size: AppButtonSize.small,
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                    if (account != null)
                      _Section(
                        title: 'Edit Profil',
                        child: GroupedListCard(
                          children: [
                            AppListTile(
                              key: const Key('settings-profile-photo'),
                              title: 'Foto Profil',
                              subtitle: 'Ganti atau hapus foto akun',
                              leading: const IconTile.medium(icon: Symbols.account_circle),
                              showChevron: true,
                              onPressed: _photoBusy ? null : () => _changePhoto(account),
                            ),
                            AppListTile(
                              key: const Key('settings-change-password'),
                              title: 'Ganti Kata Sandi',
                              subtitle: 'Perangkat lain akan diminta masuk ulang',
                              leading: const IconTile.medium(icon: Symbols.password),
                              showChevron: true,
                              onPressed: () => _changePassword(account),
                            ),
                          ],
                        ),
                      ),
                    if (showDataMaster)
                      _Section(
                        title: 'Data Master',
                        child: GroupedListCard(
                          children: [
                            if (openCategories != null)
                              AppListTile(
                                key: const Key('settings-categories'),
                                title: 'Kelola Kategori',
                                subtitle: 'Tambah, ubah, dan hapus kategori barang',
                                leading: const IconTile.medium(icon: Symbols.category),
                                showChevron: true,
                                onPressed: openCategories,
                              ),
                            if (openUsers != null)
                              AppListTile(
                                key: const Key('settings-users'),
                                title: 'Kelola Pengguna',
                                subtitle: 'Tambah staf, ubah role, nonaktifkan, reset kata sandi',
                                leading: const IconTile.medium(icon: Symbols.group),
                                showChevron: true,
                                onPressed: openUsers,
                              ),
                          ],
                        ),
                      ),
                    const _Section(title: 'Tentang Aplikasi', child: AppInfoCard()),
                    AppButton(
                      key: const Key('settings-sign-out'),
                      label: 'Keluar',
                      icon: Symbols.logout,
                      variant: AppButtonVariant.destructive,
                      onPressed: _signOut,
                      loading: _signingOut,
                      expand: true,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Judul grup (`label-md` on-surface-variant, px-4) + isi, gap-4.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xs,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Semantics(
            header: true,
            child: Text(title, style: AppTypography.labelMd.copyWith(color: AppColors.onSurfaceVariant)),
          ),
        ),
        child,
      ],
    );
  }
}
