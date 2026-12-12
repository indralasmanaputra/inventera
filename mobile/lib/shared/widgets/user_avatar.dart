import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'icon_tile.dart';

/// Avatar bulat pengguna yang sedang masuk (Beranda, Pengaturan).
///
/// [photoUrl] ada → `Image.network`; kosong atau gagal dimuat → ikon akun
/// (primary-soft). Tidak ada foto contoh/placeholder bawaan desain.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.photoUrl,
    required this.size,
    this.photoKey = const Key('user-avatar-photo'),
    this.fallbackKey = const Key('user-avatar-fallback'),
  });

  final String? photoUrl;
  final double size;

  /// Key untuk foto / ikon pengganti — dapat diganti agar tiap tempat mudah diuji.
  final Key photoKey;
  final Key fallbackKey;

  @override
  Widget build(BuildContext context) {
    final fallback = IconTile.circle(key: fallbackKey, icon: Symbols.person, size: size);
    final url = photoUrl;
    if (url == null || url.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(
        url,
        key: photoKey,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
        semanticLabel: 'Foto profil',
        errorBuilder: (context, error, stackTrace) => fallback,
      ),
    );
  }
}
