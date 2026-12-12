import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/managed_user.dart';

/// Membuka bottom sheet reset kata sandi [user] oleh admin.
/// Mengembalikan `true` bila berhasil, `null` bila dibatalkan.
Future<bool?> showResetPasswordSheet(
  BuildContext context, {
  required UserRepository repository,
  required ManagedUser user,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    constraints: const BoxConstraints(maxWidth: ResponsiveContent.formMaxWidth),
    sheetAnimationStyle: const AnimationStyle(duration: AppMotion.surfaceEnter, reverseDuration: AppMotion.surfaceExit),
    builder: (_) => ResetPasswordSheet(repository: repository, user: user),
  );
}

/// Isi bottom sheet: kata sandi baru + konfirmasi, galat inline.
class ResetPasswordSheet extends StatefulWidget {
  const ResetPasswordSheet({super.key, required this.repository, required this.user});

  final UserRepository repository;
  final ManagedUser user;

  @override
  State<ResetPasswordSheet> createState() => _ResetPasswordSheetState();
}

class _ResetPasswordSheetState extends State<ResetPasswordSheet> {
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  bool _saving = false;
  List<String> _errors = const [];

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _clearErrors() {
    if (_errors.isNotEmpty) setState(() => _errors = const []);
  }

  Future<void> _save() async {
    if (_saving) return;
    final passwordError = UserValidator.password(_password.text);
    final errors = [passwordError ?? UserValidator.confirm(_password.text, _confirm.text)].nonNulls.toList();
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }

    setState(() {
      _saving = true;
      _errors = const [];
    });
    try {
      await widget.repository.resetPassword(widget.user.id, _password.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _errors = [e.toString()]);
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
      onChanged: (_) => _clearErrors(),
      onSubmitted: action == TextInputAction.done ? (_) => _save() : null,
    );

    return Padding(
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
                const IconTile.medium(icon: Symbols.lock_reset),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Reset Kata Sandi', style: AppTypography.titleMd),
                      Text(
                        '${widget.user.name} harus masuk ulang dengan kata sandi baru ini di semua perangkat.',
                        style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            field(const Key('reset-password-new'), 'Kata Sandi Baru', _password, TextInputAction.next),
            field(const Key('reset-password-confirm'), 'Ulangi Kata Sandi Baru', _confirm, TextInputAction.done),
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
                    key: const Key('reset-password-save'),
                    label: 'Reset',
                    icon: Symbols.lock_reset,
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
