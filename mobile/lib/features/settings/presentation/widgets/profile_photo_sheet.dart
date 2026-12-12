import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../../inventory/data/product_photo_picker.dart';

/// Pilihan di sheet foto profil.
sealed class ProfilePhotoAction {
  const ProfilePhotoAction();
}

/// Ambil foto baru dari [source].
class PickProfilePhoto extends ProfilePhotoAction {
  const PickProfilePhoto(this.source);
  final PhotoSource source;
}

/// Hapus foto profil.
class RemoveProfilePhoto extends ProfilePhotoAction {
  const RemoveProfilePhoto();
}

/// Membuka sheet "Foto Profil": galeri, kamera, dan — bila [hasPhoto] —
/// hapus foto. Mengembalikan pilihan, atau `null` bila dibatalkan.
Future<ProfilePhotoAction?> showProfilePhotoSheet(BuildContext context, {required bool hasPhoto}) {
  return showModalBottomSheet<ProfilePhotoAction>(
    context: context,
    // Navigator utama: Pengaturan ada di tab shell; tanpa ini sheet tertutup
    // bottom navigation dan tidak menerima tinggi keyboard (viewInsets).
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    constraints: const BoxConstraints(maxWidth: ResponsiveContent.formMaxWidth),
    sheetAnimationStyle: const AnimationStyle(duration: AppMotion.surfaceEnter, reverseDuration: AppMotion.surfaceExit),
    builder: (_) => ProfilePhotoSheet(hasPhoto: hasPhoto),
  );
}

class ProfilePhotoSheet extends StatelessWidget {
  const ProfilePhotoSheet({super.key, required this.hasPhoto});

  final bool hasPhoto;

  static const String hint = 'PNG atau JPG, maksimal 5 MB.';

  @override
  Widget build(BuildContext context) {
    Widget option(Key key, ProfilePhotoAction action, IconData icon, String title, String subtitle) => AppListTile(
      key: key,
      leading: IconTile.medium(icon: icon),
      title: title,
      subtitle: subtitle,
      showChevron: true,
      onPressed: () => Navigator.of(context).pop(action),
    );

    return Padding(
      // Naik mengikuti keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: const BoxDecoration(color: AppColors.outlineVariant, borderRadius: AppRadius.fullAll),
              ),
            ),
            Text('Foto Profil', style: AppTypography.titleMd),
            Text(hint, style: AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant)),
            GroupedListCard(
              children: [
                option(
                  const Key('profile-photo-gallery'),
                  const PickProfilePhoto(PhotoSource.gallery),
                  Symbols.photo_library,
                  'Pilih dari Galeri',
                  'Gunakan foto yang sudah ada',
                ),
                option(
                  const Key('profile-photo-camera'),
                  const PickProfilePhoto(PhotoSource.camera),
                  Symbols.photo_camera,
                  'Ambil dengan Kamera',
                  'Potret foto baru',
                ),
                if (hasPhoto)
                  AppListTile(
                    key: const Key('profile-photo-remove'),
                    leading: const IconTile.medium(icon: Symbols.delete, tone: IconTileTone.danger),
                    title: 'Hapus Foto',
                    subtitle: 'Kembali ke ikon akun',
                    onPressed: () => Navigator.of(context).pop(const RemoveProfilePhoto()),
                  ),
              ],
            ),
            AppButton(
              label: 'Batal',
              variant: AppButtonVariant.neutral,
              onPressed: () => Navigator.of(context).pop(),
              expand: true,
            ),
          ],
        ),
      ),
    );
  }
}
