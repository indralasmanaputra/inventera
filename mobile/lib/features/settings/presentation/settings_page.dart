import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../../auth/domain/auth_repository.dart';
import 'widgets/account_status_card.dart';
import 'widgets/app_info_card.dart';

/// Pengaturan — mengikuti `design-reference/pengaturan_inventera/code.html`,
/// tetapi hanya memuat bagian yang benar-benar berfungsi:
///
/// - Status akun dari [auth] (mode demo: tanpa data akun tiruan; fitur akun
///   yang menunggu server dijelaskan, bukan ditampilkan sebagai tombol).
/// - Informasi aplikasi (nama, versi sesuai pubspec).
/// - Data Master → Kelola Kategori, hanya untuk admin dan hanya bila
///   [onOpenCategories] diberikan (mode server).
/// - Keluar dengan konfirmasi → [AuthRepository.signOut] → [onSignedOut].
///   Data inventaris tidak dihapus.
///
/// Bottom navigation disediakan oleh `MainShell`.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.auth, required this.onSignedOut, this.onOpenCategories});

  final AuthRepository auth;

  /// Membuka Kelola Kategori; `null` → menu tidak ditampilkan (mis. mode demo).
  final VoidCallback? onOpenCategories;

  /// Dipanggil setelah sesi diakhiri, mis. untuk membuka halaman Masuk.
  final VoidCallback onSignedOut;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _signingOut = false;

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
    final openCategories = widget.onOpenCategories;
    // Menu khusus admin; server tetap menolak staf (403) bila dipanggil langsung.
    final showDataMaster = openCategories != null && (widget.auth.currentUser?.isAdmin ?? false);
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
                      child: AccountStatusCard(user: widget.auth.currentUser),
                    ),
                    if (showDataMaster)
                      _Section(
                        title: 'Data Master',
                        child: GroupedListCard(
                          children: [
                            AppListTile(
                              key: const Key('settings-categories'),
                              title: 'Kelola Kategori',
                              subtitle: 'Tambah, ubah, dan hapus kategori barang',
                              leading: const IconTile.medium(icon: Symbols.category),
                              showChevron: true,
                              onPressed: openCategories,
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
