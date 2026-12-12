import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../../auth/domain/auth_repository.dart';
import '../../../auth/domain/password_change_validator.dart';

/// Membuka sheet "Ganti Kata Sandi". Mengembalikan `true` bila kata sandi
/// berhasil diganti, `null` bila dibatalkan.
Future<bool?> showChangePasswordSheet(BuildContext context, {required AccountRepository account}) {
  return showModalBottomSheet<bool>(
    context: context,
    // Navigator utama: Pengaturan ada di tab shell; tanpa ini sheet tertutup
    // bottom navigation dan tidak menerima tinggi keyboard (viewInsets).
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    constraints: const BoxConstraints(maxWidth: ResponsiveContent.formMaxWidth),
    sheetAnimationStyle: const AnimationStyle(duration: AppMotion.surfaceEnter, reverseDuration: AppMotion.surfaceExit),
    builder: (_) => ChangePasswordSheet(account: account),
  );
}

/// Form kata sandi lama + baru + konfirmasi.
///
/// Galat validasi & server tampil di dalam sheet (sheet tetap terbuka):
/// kata sandi lama salah, galat validasi server, atau galat jaringan — yang
/// terakhir mengubah tombol menjadi "Coba Lagi".
class ChangePasswordSheet extends StatefulWidget {
  const ChangePasswordSheet({super.key, required this.account});

  final AccountRepository account;

  @override
  State<ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<ChangePasswordSheet> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  String? _error;

  /// Galat terakhir adalah galat jaringan/server → tombol "Coba Lagi".
  bool _canRetry = false;

  @override
  void dispose() {
    for (final c in [_current, _new, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _clearError() {
    if (_error != null) {
      setState(() {
        _error = null;
        _canRetry = false;
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final errors = PasswordChangeValidator.validate(
      current: _current.text,
      newPassword: _new.text,
      confirm: _confirm.text,
    );
    if (errors.isNotEmpty) {
      setState(() {
        _error = errors.values.first;
        _canRetry = false;
      });
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.account.changePassword(currentPassword: _current.text, newPassword: _new.text);
      if (mounted) Navigator.of(context).pop(true);
    } on WrongPasswordException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _canRetry = false;
        });
      }
    } on ApiException catch (e) {
      // Mis. 422 dari server: rincian pertama sudah berbahasa Indonesia.
      if (mounted) {
        setState(() {
          _error = e.details.isNotEmpty ? e.details.first.message : e.message;
          _canRetry = e.statusCode >= 500;
        });
      }
    } catch (e) {
      // Galat jaringan / respons tidak dikenali.
      if (mounted) {
        setState(() {
          _error = e.toString();
          _canRetry = true;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget field(Key key, String label, TextEditingController controller, TextInputAction action) => AppTextField(
      key: key,
      label: label,
      controller: controller,
      obscureText: true,
      prefixIcon: Symbols.lock,
      enabled: !_saving,
      textInputAction: action,
      onChanged: (_) => _clearError(),
      onSubmitted: action == TextInputAction.done ? (_) => _save() : null,
    );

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
                const IconTile.medium(icon: Symbols.password),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Ganti Kata Sandi', style: AppTypography.titleMd),
                      Text(
                        'Perangkat lain yang masuk dengan akun ini akan diminta masuk ulang.',
                        style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            field(const Key('password-current'), 'Kata Sandi Lama', _current, TextInputAction.next),
            field(const Key('password-new'), 'Kata Sandi Baru', _new, TextInputAction.next),
            field(const Key('password-confirm'), 'Ulangi Kata Sandi Baru', _confirm, TextInputAction.done),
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
                    key: const Key('password-save'),
                    label: _canRetry ? 'Coba Lagi' : 'Simpan',
                    icon: _canRetry ? Symbols.refresh : Symbols.save,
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
