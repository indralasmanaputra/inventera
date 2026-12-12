import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../../auth/domain/auth_repository.dart';

/// Kartu status akun di Pengaturan (`section` profil di referensi).
///
/// - Belum masuk ([user] `null`, mode demo): ikon akun generik, judul
///   "Mode Demo", dan penjelasan fitur akun yang menunggu server. Tidak ada
///   tombol dan tidak ada data akun tiruan.
/// - Sudah masuk: foto profil (atau ikon bila belum ada/gagal dimuat), nama
///   `title-md`, email `body-sm`, dan peran sebagai badge.
/// - [onAvatarTap] diberikan → avatar dapat diketuk untuk mengganti foto
///   (lencana kamera); [photoBusy] menampilkan indikator unggah.
class AccountStatusCard extends StatelessWidget {
  const AccountStatusCard({super.key, required this.user, this.onAvatarTap, this.photoBusy = false});

  final AuthUser? user;
  final VoidCallback? onAvatarTap;
  final bool photoBusy;

  static const double avatarSize = 56;

  static const String demoTitle = 'Mode Demo';
  static const String demoSubtitle = 'Anda belum masuk dengan akun.';
  static const String demoLimitation =
      'Informasi akun, keamanan & kata sandi, gudang aktif, tampilan, dan '
      'notifikasi stok menipis tersedia setelah server autentikasi terhubung.';

  @override
  Widget build(BuildContext context) {
    final user = this.user;
    final muted = AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Row(
            spacing: AppSpacing.md,
            children: [
              _Avatar(photoUrl: user?.photoUrl, onTap: onAvatarTap, busy: photoBusy),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.name ?? demoTitle,
                      style: AppTypography.titleMd,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(user?.email ?? demoSubtitle, style: muted, maxLines: 2, overflow: TextOverflow.ellipsis),
                    if (user == null || user.role != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: user == null
                            ? const StatusBadge(label: 'Demo', tone: AppTone.warning)
                            : StatusBadge(label: user.role!, tone: AppTone.primary),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (user == null)
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.divider)),
              ),
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.sm,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: AppIcon(Symbols.info, size: AppIconSize.titleSm, color: AppColors.onSurfaceVariant),
                    ),
                    Expanded(
                      child: Text(demoLimitation, key: const Key('account-limitation'), style: muted),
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

/// Avatar bulat 56px: foto dari [photoUrl] (`Image.network`) dengan fallback
/// ikon akun bila kosong atau gagal dimuat.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.photoUrl, required this.onTap, required this.busy});

  final String? photoUrl;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    const size = AccountStatusCard.avatarSize;
    Widget avatar = UserAvatar(
      photoUrl: photoUrl,
      size: size,
      photoKey: const Key('account-avatar-photo'),
      fallbackKey: const Key('account-avatar-fallback'),
    );

    if (busy) {
      avatar = Stack(
        alignment: Alignment.center,
        children: [
          avatar,
          SizedBox.square(
            dimension: size,
            child: DecoratedBox(
              decoration: BoxDecoration(color: AppColors.scrim, shape: BoxShape.circle),
              child: const Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: CircularProgressIndicator(
                  key: Key('account-avatar-busy'),
                  strokeWidth: 2.5,
                  color: AppColors.onPrimary,
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (onTap == null) return SizedBox.square(dimension: size, child: avatar);
    return Pressable(
      key: const Key('account-avatar'),
      semanticLabel: 'Ubah foto profil',
      onPressed: busy ? null : onTap,
      builder: (context, pressed) => SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            avatar,
            const Positioned(
              right: -2,
              bottom: -2,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  border: Border.fromBorderSide(BorderSide(color: AppColors.surface, width: 2)),
                ),
                child: Padding(
                  padding: EdgeInsets.all(4),
                  child: AppIcon(Symbols.photo_camera, size: 12, color: AppColors.onPrimary),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
