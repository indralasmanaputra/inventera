import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/constants/app_images.dart';
import '../../../core/constants/app_info.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/login_validator.dart';

/// Halaman Masuk — diterjemahkan dari `design-reference/masuk_inventera/code.html`.
///
/// - Dengan [onSignIn] (mode server): form yang valid dikirim ke server.
///   Berhasil → navigasi diserahkan ke pemanggil (penjaga router); gagal →
///   pesan galat dari server atau galat jaringan ditampilkan.
/// - Tanpa [onSignIn] (mode demo): tombol Masuk hanya memvalidasi form lalu
///   mensimulasikan proses. Form yang valid **tidak** dianggap berhasil masuk:
///   halaman menampilkan pemberitahuan bahwa autentikasi server belum tersedia.
class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    this.simulatedDelay = const Duration(milliseconds: 1200),
    this.onOpenDemo,
    this.onSignIn,
  });

  /// Lama simulasi proses masuk (mode demo).
  final Duration simulatedDelay;

  /// Masuk ke server. Lemparan galat ditampilkan sebagai pesan di form
  /// (`toString()` exception API sudah berupa pesan siap tampil).
  final Future<void> Function(String email, String password, bool rememberMe)? onSignIn;

  /// Membuka Beranda dalam mode demo. Tombolnya hanya muncul setelah form valid
  /// dikirim dan pemberitahuan "backend belum tersedia" tampil.
  final VoidCallback? onOpenDemo;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

enum _MessageKind { validation, backendUnavailable, signInFailed }

class _LoginPageState extends State<LoginPage> {
  static const String forgotPasswordMessage = 'Hubungi admin untuk reset kata sandi.';
  static const String contactAdminMessage = 'Hubungi admin gudang Anda untuk dibuatkan akun.';

  static const String backendUnavailableMessage =
      'Autentikasi server belum tersedia. Anda belum dapat masuk sampai backend terhubung.';

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();

  bool _rememberMe = true;
  bool _submitting = false;

  /// Setelah percobaan pertama yang gagal, validasi berjalan ulang saat mengetik.
  bool _showValidation = false;
  List<String> _errors = const [];
  _MessageKind? _messageKind;
  String _signInError = '';

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  List<String> _validate() => LoginValidator.validate(email: _emailController.text, password: _passwordController.text);

  void _onChanged(String _) {
    if (!_showValidation && _messageKind != _MessageKind.backendUnavailable) return;
    setState(() {
      _errors = _validate();
      _messageKind = _errors.isEmpty ? null : _MessageKind.validation;
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    FocusScope.of(context).unfocus();

    final errors = _validate();
    if (errors.isNotEmpty) {
      setState(() {
        _showValidation = true;
        _errors = errors;
        _messageKind = _MessageKind.validation;
      });
      return;
    }

    setState(() {
      _submitting = true;
      _errors = const [];
      _messageKind = null;
    });

    final onSignIn = widget.onSignIn;
    if (onSignIn != null) {
      try {
        await onSignIn(_emailController.text, _passwordController.text, _rememberMe);
        // Berhasil: penjaga router memindahkan halaman.
        if (mounted) setState(() => _submitting = false);
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _submitting = false;
          _signInError = e.toString();
          _messageKind = _MessageKind.signInFailed;
        });
      }
      return;
    }

    // Simulasi saja — tidak ada permintaan jaringan, token, atau penyimpanan.
    await Future<void>.delayed(widget.simulatedDelay);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _messageKind = _MessageKind.backendUnavailable;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Center(
              child: ConstrainedBox(
                // Tetap proporsional di tablet/lanskap; ponsel memakai lebar penuh.
                constraints: BoxConstraints(minHeight: constraints.maxHeight, maxWidth: 480),
                child: IntrinsicHeight(
                  child: Padding(
                    // `px-gutter-lg py-gutter-xl`
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _Header(),
                        // `my-auto py-gutter-lg`
                        const Spacer(),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: AppSpacing.lg,
                            children: [const _Illustration(), _buildFormCard()],
                          ),
                        ),
                        const Spacer(),
                        const _Footer(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFormCard() {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.lg,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.xs,
              children: [
                Text('Selamat Datang', style: AppTypography.headlineLg),
                Text(
                  'Masuk untuk memantau stok barang dan laporan gudang Anda.',
                  style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                AppTextField(
                  label: 'Alamat Email',
                  controller: _emailController,
                  prefixIcon: Symbols.mail,
                  hintText: 'nama@perusahaan.id',
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  onChanged: _onChanged,
                  onSubmitted: (_) => _passwordFocus.requestFocus(),
                ),
                AppTextField(
                  label: 'Kata Sandi',
                  controller: _passwordController,
                  focusNode: _passwordFocus,
                  prefixIcon: Symbols.lock,
                  obscureText: true,
                  hintText: 'Masukkan kata sandi',
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  onChanged: _onChanged,
                  onSubmitted: (_) => _submit(),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      _RememberMe(value: _rememberMe, onChanged: (v) => setState(() => _rememberMe = v)),
                      // Belum ada alur reset mandiri: kata sandi direset oleh admin.
                      _TextLink(
                        key: const Key('login-forgot-password'),
                        label: 'Lupa kata sandi?',
                        onPressed: () => showAppMessage(context, forgotPasswordMessage),
                      ),
                    ],
                  ),
                ),
                if (_messageKind == _MessageKind.validation && _errors.isNotEmpty)
                  InlineMessage(message: _errors.join('\n')),
                if (_messageKind == _MessageKind.backendUnavailable)
                  const InlineMessage(message: backendUnavailableMessage, tone: AppTone.warning, icon: Symbols.info),
                if (_messageKind == _MessageKind.signInFailed)
                  InlineMessage(key: const Key('login-error'), message: _signInError),
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: AppButton(label: 'Masuk ke Dasbor', onPressed: _submit, loading: _submitting, expand: true),
                ),
                if (widget.onOpenDemo != null)
                  if (_messageKind == _MessageKind.backendUnavailable)
                    AppButton(
                      label: 'Lihat Dasbor Demo',
                      icon: Symbols.visibility,
                      variant: AppButtonVariant.secondary,
                      onPressed: widget.onOpenDemo,
                      expand: true,
                    )
                  else
                    Center(child: _DemoLink(onPressed: widget.onOpenDemo!)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Logo dalam kotak biru + nama aplikasi (`title-lg`, tracking-tight).
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          const InventeraLogoBadge(),
          Text(AppInfo.name, style: AppTypography.titleLg.copyWith(letterSpacing: 18 * -0.025)),
        ],
      ),
    );
  }
}

/// Kartu ilustrasi `h-40 object-cover`.
class _Illustration extends StatelessWidget {
  const _Illustration();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: AppRadius.lgAll,
        child: Image.asset(
          AppImages.loginIllustration,
          height: 160,
          width: double.infinity,
          fit: BoxFit.cover,
          semanticLabel: 'Ilustrasi manajemen inventaris modern',
        ),
      ),
    );
  }
}

class _RememberMe extends StatelessWidget {
  const _RememberMe({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: [
            AppCheckbox(value: value, onChanged: onChanged),
            Text('Ingat saya', style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

/// Tautan teks kecil "Lihat Demo" (`label-md` primary, seperti "Lupa kata sandi?").
/// Membuka Beranda demo tanpa mengisi form dan tanpa membuat sesi.
class _DemoLink extends StatelessWidget {
  const _DemoLink({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        key: const Key('login-demo-link'),
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Padding(
          // Area sentuh lebih lega tanpa mengubah ukuran teks.
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
          child: Text('Lihat Demo', style: AppTypography.labelMd.copyWith(color: AppColors.primary)),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    // Belum ada kanal kontak yang ditetapkan: tautan memberi petunjuk saja.
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('Butuh akun tim gudang?', style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant)),
        _TextLink(
          key: const Key('login-contact-admin'),
          label: 'Hubungi Admin',
          onPressed: () => showAppMessage(context, _LoginPageState.contactAdminMessage),
        ),
      ],
    );
  }
}

/// Tautan teks kecil (`label-md` primary) dengan area sentuh lebih lega —
/// "Lupa kata sandi?" dan "Hubungi Admin".
class _TextLink extends StatelessWidget {
  const _TextLink({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xs),
          child: Text(label, style: AppTypography.labelMd.copyWith(color: AppColors.primary)),
        ),
      ),
    );
  }
}
