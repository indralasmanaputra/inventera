import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/managed_user.dart';
import 'widgets/reset_password_sheet.dart';
import 'widgets/user_form_sheet.dart';

/// Kelola Pengguna (khusus admin) — dibuka dari Pengaturan → Data Master.
///
/// Daftar pengguna (foto, nama, email, badge role & Nonaktif) dengan tombol
/// Tambah, serta Ubah & Reset Kata Sandi per baris. Akun sendiri ditandai
/// "Anda": role & statusnya dikunci, dan kata sandinya diganti lewat
/// Pengaturan → Ganti Kata Sandi (bukan reset). Memuat ulang otomatis saat
/// [repository] berubah; galat muat → pesan + "Coba Lagi".
class UserPage extends StatefulWidget {
  const UserPage({super.key, required this.repository, this.currentUserId});

  final UserRepository repository;

  /// Id akun yang sedang masuk; `null` bila tidak diketahui.
  final String? currentUserId;

  @override
  State<UserPage> createState() => _UserPageState();
}

class _UserPageState extends State<UserPage> {
  List<ManagedUser>? _users;
  bool _loading = true;
  String? _loadError;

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
      final users = await widget.repository.fetchUsers();
      if (!mounted) return;
      setState(() {
        _users = users;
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

  bool _isSelf(ManagedUser user) => user.id == widget.currentUserId;

  Future<void> _add() async {
    final created = await showUserFormSheet(context, repository: widget.repository);
    if (created != null && mounted) {
      showAppMessage(context, 'Pengguna ${created.name} ditambahkan.', icon: Symbols.check_circle);
    }
  }

  Future<void> _edit(ManagedUser user) async {
    final saved = await showUserFormSheet(context, repository: widget.repository, user: user, isSelf: _isSelf(user));
    if (saved == null || !mounted) return;
    final message = saved.isActive != user.isActive
        ? (saved.isActive ? 'Pengguna ${saved.name} diaktifkan.' : 'Pengguna ${saved.name} dinonaktifkan.')
        : 'Data ${saved.name} disimpan.';
    showAppMessage(context, message, icon: Symbols.check_circle);
  }

  Future<void> _resetPassword(ManagedUser user) async {
    final done = await showResetPasswordSheet(context, repository: widget.repository, user: user);
    if (done == true && mounted) {
      showAppMessage(context, 'Kata sandi ${user.name} direset.', icon: Symbols.lock_reset);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom + 96; // ruang untuk tombol Tambah
    return Scaffold(
      floatingActionButton: _users == null
          ? null
          : AppExtendedFab(
              key: const Key('user-add'),
              icon: Symbols.person_add,
              label: 'Tambah Pengguna',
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
                child: AppTopBar(title: 'Kelola Pengguna', onBack: _back),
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
    final users = _users;
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.only(top: 48),
        child: Center(child: CircularProgressIndicator(key: Key('user-loading'))),
      );
    }
    if (users == null) {
      return EmptyState(
        key: const Key('user-load-error'),
        icon: Symbols.cloud_off,
        title: 'Gagal Memuat Pengguna',
        message: _loadError ?? 'Terjadi kesalahan.',
        actionLabel: 'Coba Lagi',
        onAction: _retry,
      );
    }
    if (users.isEmpty) {
      return const EmptyState(
        key: Key('user-empty'),
        icon: Symbols.group,
        title: 'Belum Ada Pengguna',
        message: 'Tambahkan akun untuk tim gudang Anda.',
      );
    }
    final active = users.where((u) => u.isActive).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xs,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Text(
            '${users.length} pengguna • $active aktif',
            key: const Key('user-summary'),
            style: AppTypography.bodySm.tabular.copyWith(color: AppColors.onSurfaceVariant),
          ),
        ),
        GroupedListCard(
          children: [
            for (final user in users)
              _UserRow(
                key: ValueKey('user-${user.id}'),
                user: user,
                isSelf: _isSelf(user),
                onEdit: () => _edit(user),
                onResetPassword: () => _resetPassword(user),
              ),
          ],
        ),
      ],
    );
  }
}

/// Satu pengguna: foto 40px, nama (+ "Anda"), email, badge role & Nonaktif,
/// lalu tombol Ubah dan Reset Kata Sandi (tidak untuk akun sendiri).
class _UserRow extends StatelessWidget {
  const _UserRow({
    super.key,
    required this.user,
    required this.isSelf,
    required this.onEdit,
    required this.onResetPassword,
  });

  final ManagedUser user;
  final bool isSelf;
  final VoidCallback onEdit;
  final VoidCallback onResetPassword;

  /// Lebar baris di bawah ini → tombol ditumpuk vertikal agar nama & badge
  /// tetap punya ruang (mis. layar 320 px).
  static const double _stackActionsBelow = 340;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) => _row(stacked: constraints.maxWidth < _stackActionsBelow));
  }

  Widget _actions({bool stacked = false}) {
    final buttons = [
      IconCircleButton(
        key: ValueKey('user-edit-${user.id}'),
        icon: Symbols.edit,
        semanticLabel: 'Ubah ${user.name}',
        variant: IconCircleButtonVariant.subtle,
        onPressed: onEdit,
      ),
      if (!isSelf)
        IconCircleButton(
          key: ValueKey('user-reset-${user.id}'),
          icon: Symbols.lock_reset,
          semanticLabel: 'Reset kata sandi ${user.name}',
          variant: IconCircleButtonVariant.subtle,
          onPressed: onResetPassword,
        ),
    ];
    return stacked
        ? Column(mainAxisSize: MainAxisSize.min, spacing: AppSpacing.xs, children: buttons)
        : Row(mainAxisSize: MainAxisSize.min, spacing: AppSpacing.xs, children: buttons);
  }

  Widget _row({required bool stacked}) {
    final muted = AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant);
    return Opacity(
      // Nonaktif: tampil redup, tetapi tetap bisa diubah (mis. diaktifkan lagi).
      opacity: user.isActive ? 1 : 0.7,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          spacing: AppSpacing.md,
          children: [
            UserAvatar(
              photoUrl: user.photoUrl,
              size: 40,
              photoKey: ValueKey('user-photo-${user.id}'),
              fallbackKey: ValueKey('user-photo-fallback-${user.id}'),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 2,
                children: [
                  Text(
                    isSelf ? '${user.name} (Anda)' : user.name,
                    style: AppTypography.titleSm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(user.email, style: muted, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        StatusBadge(
                          key: ValueKey('user-role-badge-${user.id}'),
                          label: user.role.label,
                          tone: user.role == UserRole.admin ? AppTone.primary : AppTone.success,
                        ),
                        if (!user.isActive)
                          StatusBadge(
                            key: ValueKey('user-inactive-badge-${user.id}'),
                            label: 'Nonaktif',
                            tone: AppTone.danger,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _actions(stacked: stacked),
          ],
        ),
      ),
    );
  }
}
