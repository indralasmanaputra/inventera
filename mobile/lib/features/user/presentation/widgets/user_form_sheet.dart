import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/managed_user.dart';

/// Membuka bottom sheet tambah pengguna, atau ubah bila [user] diberikan.
/// [isSelf] = [user] adalah akun yang sedang masuk (role & status dikunci).
/// Mengembalikan pengguna yang tersimpan, atau `null` bila dibatalkan.
Future<ManagedUser?> showUserFormSheet(
  BuildContext context, {
  required UserRepository repository,
  ManagedUser? user,
  bool isSelf = false,
}) {
  return showModalBottomSheet<ManagedUser>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    constraints: const BoxConstraints(maxWidth: ResponsiveContent.formMaxWidth),
    sheetAnimationStyle: const AnimationStyle(duration: AppMotion.surfaceEnter, reverseDuration: AppMotion.surfaceExit),
    builder: (_) => UserFormSheet(repository: repository, user: user, isSelf: isSelf),
  );
}

/// Isi bottom sheet.
///
/// - Tambah: nama, email, kata sandi awal, role.
/// - Ubah: nama, role, status aktif. Email tidak dapat diubah; kata sandi
///   lewat "Reset Kata Sandi". Untuk akun sendiri role & status dikunci
///   (server juga menolaknya: [SelfLockoutException]).
///
/// Galat validasi dan server (email duplikat, jaringan, …) tampil inline.
class UserFormSheet extends StatefulWidget {
  const UserFormSheet({super.key, required this.repository, this.user, this.isSelf = false});

  final UserRepository repository;

  /// `null` → tambah pengguna baru.
  final ManagedUser? user;
  final bool isSelf;

  static const String selfLockedNote = 'Role dan status akun Anda sendiri tidak dapat diubah.';
  static const String inactiveNote = 'Pengguna nonaktif tidak dapat masuk; sesinya berakhir dalam beberapa menit.';

  @override
  State<UserFormSheet> createState() => _UserFormSheetState();
}

class _UserFormSheetState extends State<UserFormSheet> {
  late final TextEditingController _name = TextEditingController(text: widget.user?.name ?? '');
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  late UserRole _role = widget.user?.role ?? UserRole.staff;
  late bool _active = widget.user?.isActive ?? true;
  bool _saving = false;
  List<String> _errors = const [];

  bool get _isEdit => widget.user != null;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _clearErrors() {
    if (_errors.isNotEmpty) setState(() => _errors = const []);
  }

  List<String> _validate() => [
    ?UserValidator.name(_name.text),
    if (!_isEdit) ...[?UserValidator.email(_email.text), ?UserValidator.password(_password.text)],
  ];

  Future<void> _save() async {
    if (_saving) return;
    final errors = _validate();
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }

    final user = widget.user;
    // Ubah tanpa perubahan apa pun → tutup tanpa permintaan ke server.
    final name = _name.text.trim();
    if (user != null && name == user.name && _role == user.role && _active == user.isActive) {
      Navigator.of(context).pop();
      return;
    }

    setState(() {
      _saving = true;
      _errors = const [];
    });
    try {
      final saved = user == null
          ? await widget.repository.create(
              NewUserInput(name: name, email: _email.text, password: _password.text, role: _role),
            )
          : await widget.repository.update(
              user.id,
              name: name == user.name ? null : name,
              role: _role == user.role ? null : _role,
              isActive: _active == user.isActive ? null : _active,
            );
      if (mounted) Navigator.of(context).pop(saved);
    } catch (e) {
      // Email duplikat, tidak ditemukan, akun sendiri, 403, atau galat jaringan: pesannya siap tampil.
      if (mounted) setState(() => _errors = [e.toString()]);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = _saving || widget.isSelf;
    final muted = AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant);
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
                IconTile.medium(icon: _isEdit ? Symbols.manage_accounts : Symbols.person_add),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_isEdit ? 'Ubah Pengguna' : 'Tambah Pengguna', style: AppTypography.titleMd),
                      Text(
                        _isEdit ? widget.user!.email : 'Pengguna masuk dengan email dan kata sandi awal ini.',
                        style: muted,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            AppTextField(
              key: const Key('user-name-field'),
              label: 'Nama',
              controller: _name,
              hintText: 'Contoh: Budi Santoso',
              prefixIcon: Symbols.person,
              enabled: !_saving,
              textInputAction: _isEdit ? TextInputAction.done : TextInputAction.next,
              onChanged: (_) => _clearErrors(),
              onSubmitted: _isEdit ? (_) => _save() : null,
            ),
            if (!_isEdit) ...[
              AppTextField(
                key: const Key('user-email-field'),
                label: 'Email',
                controller: _email,
                hintText: 'nama@perusahaan.co.id',
                prefixIcon: Symbols.mail,
                keyboardType: TextInputType.emailAddress,
                enabled: !_saving,
                textInputAction: TextInputAction.next,
                onChanged: (_) => _clearErrors(),
              ),
              AppTextField(
                key: const Key('user-password-field'),
                label: 'Kata Sandi Awal',
                controller: _password,
                hintText: 'Minimal ${UserValidator.passwordMin} karakter',
                prefixIcon: Symbols.lock,
                obscureText: true,
                enabled: !_saving,
                textInputAction: TextInputAction.done,
                onChanged: (_) => _clearErrors(),
                onSubmitted: (_) => _save(),
              ),
            ],
            _ChoiceGroup(
              label: 'Role',
              children: [
                for (final role in UserRole.values)
                  AppFilterChip(
                    key: Key('user-role-${role.value}'),
                    label: role.label,
                    selected: _role == role,
                    onPressed: locked ? null : () => setState(() => _role = role),
                  ),
              ],
            ),
            if (_isEdit)
              _ChoiceGroup(
                label: 'Status',
                children: [
                  for (final active in const [true, false])
                    AppFilterChip(
                      key: Key(active ? 'user-status-active' : 'user-status-inactive'),
                      label: active ? 'Aktif' : 'Nonaktif',
                      selected: _active == active,
                      onPressed: locked ? null : () => setState(() => _active = active),
                    ),
                ],
              ),
            if (widget.isSelf)
              Text(UserFormSheet.selfLockedNote, key: const Key('user-self-locked'), style: muted)
            else if (_isEdit && !_active)
              Text(UserFormSheet.inactiveNote, key: const Key('user-inactive-note'), style: muted),
            for (final error in _errors) InlineMessage(message: error),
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
                    key: const Key('user-save'),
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

/// Label `label-md` + deretan chip pilihan.
class _ChoiceGroup extends StatelessWidget {
  const _ChoiceGroup({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.sm,
      children: [
        Text(label, style: AppTypography.labelMd.copyWith(color: AppColors.onSurface)),
        Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: children),
      ],
    );
  }
}
