import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../../auth/domain/auth_repository.dart';

/// Kartu status akun di Pengaturan (`section` profil di referensi).
///
/// - Belum masuk ([user] `null`, mode demo): ikon akun generik, judul
///   "Mode Demo", dan penjelasan fitur akun yang menunggu server. Tidak ada
///   tombol dan tidak ada data akun tiruan.
/// - Sudah masuk: nama `title-md`, email `body-sm`, dan peran sebagai badge.
class AccountStatusCard extends StatelessWidget {
  const AccountStatusCard({super.key, required this.user});

  final AuthUser? user;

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
              const IconTile.circle(icon: Symbols.person, size: 56),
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
