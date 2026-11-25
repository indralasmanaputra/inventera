import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/theme.dart';
import 'app_icon.dart';

/// Bingkai input bersama: rounded-md, border outline-variant 1px.
/// Saat fokus (`focus-within`): border primary + cincin primary/20 2px.
class FieldShell extends StatefulWidget {
  const FieldShell({super.key, required this.child, this.background = AppColors.surface, this.shadow});

  final Widget child;
  final Color background;

  /// Search bar memakai shadow-sm; input form tidak.
  final List<BoxShadow>? shadow;

  @override
  State<FieldShell> createState() => _FieldShellState();
}

class _FieldShellState extends State<FieldShell> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (value) => setState(() => _focused = value),
      child: AnimatedContainer(
        duration: AppMotion.stateChange,
        curve: AppMotion.stateChangeCurve,
        decoration: BoxDecoration(
          color: widget.background,
          borderRadius: AppRadius.mdAll,
          border: Border.all(color: _focused ? AppColors.primary : AppColors.outlineVariant),
          boxShadow: [
            if (_focused) BoxShadow(color: AppColors.focusRing, spreadRadius: 2),
            ...?widget.shadow,
          ],
        ),
        child: widget.child,
      ),
    );
  }
}

/// Label di atas input (`label-md`, on-surface, jarak 4px).
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: AppTypography.labelMd.copyWith(color: AppColors.onSurface));
  }
}

/// Input teks berlabel (`input-field-text`, `input-field-icon`, `input-field-password`).
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    this.label,
    this.controller,
    this.focusNode,
    this.hintText,
    this.prefixIcon,
    this.suffix,
    this.suffixPadding = const EdgeInsets.only(left: AppSpacing.sm, right: AppSpacing.md),
    this.obscureText = false,
    this.mono = false,
    this.tabular = false,
    this.compact = false,
    this.minLines,
    this.maxLines = 1,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.autofillHints,
    this.background = AppColors.surface,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
  });

  final String? label;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? hintText;

  /// Ikon 16px di kiri (left-12), teks bergeser ke pl-10 (40px).
  final IconData? prefixIcon;

  /// Widget di kanan, mis. tombol pindai barcode.
  final Widget? suffix;
  final EdgeInsetsGeometry suffixPadding;

  /// Kolom kata sandi: menyembunyikan teks dan menampilkan tombol mata.
  final bool obscureText;

  /// Gunakan JetBrains Mono (`mono-sm`) untuk SKU/barcode.
  final bool mono;

  /// `tabular-nums` untuk harga/angka.
  final bool tabular;

  /// px-12 (kolom dua-kolom) alih-alih px-16.
  final bool compact;
  final int? minLines;
  final int? maxLines;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;

  /// Pemindai memakai bg-surface-container-low.
  final Color background;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool _obscured = widget.obscureText;

  @override
  Widget build(BuildContext context) {
    final baseStyle = widget.mono ? AppTypography.monoSm : AppTypography.bodyMd;
    final textStyle = (widget.tabular ? baseStyle.tabular : baseStyle).copyWith(color: AppColors.onSurface);
    final hintStyle = baseStyle.copyWith(color: AppColors.onSurfaceVariant);
    final horizontal = (widget.compact || widget.mono) ? AppSpacing.md : AppSpacing.lg;

    final field = TextField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      obscureText: _obscured,
      enabled: widget.enabled,
      style: textStyle,
      minLines: widget.minLines,
      maxLines: widget.obscureText ? 1 : widget.maxLines,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      inputFormatters: widget.inputFormatters,
      autofillHints: widget.autofillHints,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      cursorColor: AppColors.primary,
      decoration: InputDecoration(
        isCollapsed: true,
        border: InputBorder.none,
        hintText: widget.hintText,
        hintStyle: hintStyle,
        contentPadding: EdgeInsets.only(
          left: widget.prefixIcon != null ? 0 : horizontal,
          right: (widget.suffix != null || widget.obscureText) ? 0 : horizontal,
          top: AppSpacing.md,
          bottom: AppSpacing.md,
        ),
      ),
    );

    Widget? trailing = widget.suffix;
    var trailingPadding = widget.suffixPadding;
    if (widget.obscureText) {
      trailing = _ObscureToggle(obscured: _obscured, onPressed: () => setState(() => _obscured = !_obscured));
      // `right-gutter-md` dengan `p-gutter-xs` pada tombol; teks berhenti di pr-11.
      trailingPadding = const EdgeInsets.only(left: AppSpacing.sm, right: AppSpacing.md);
    }

    final shell = FieldShell(
      background: widget.background,
      child: Row(
        crossAxisAlignment: widget.maxLines == 1 ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          if (widget.prefixIcon != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: AppIcon(widget.prefixIcon!, size: AppIconSize.titleMd, color: AppColors.onSurfaceVariant),
            ),
          Expanded(child: field),
          if (trailing != null) Padding(padding: trailingPadding, child: trailing),
        ],
      ),
    );

    if (widget.label == null) return shell;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: [FieldLabel(widget.label!), shell],
    );
  }
}

class _ObscureToggle extends StatelessWidget {
  const _ObscureToggle({required this.obscured, required this.onPressed});

  final bool obscured;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: obscured ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xs),
          child: AppIcon(
            obscured ? Symbols.visibility_off : Symbols.visibility,
            size: AppIconSize.titleMd,
            color: AppColors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
