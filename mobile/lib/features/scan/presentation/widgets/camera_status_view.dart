import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../data/scan_camera.dart';

/// Pesan kamera bermasalah di atas latar gelap pemindai, dengan "Coba Lagi".
/// Input kode manual di panel bawah tetap dapat dipakai.
class CameraStatusView extends StatelessWidget {
  const CameraStatusView({super.key, required this.status, required this.onRetry, this.retrying = false})
    : assert(
        status == ScanCameraStatus.permissionDenied ||
            status == ScanCameraStatus.unsupported ||
            status == ScanCameraStatus.failed,
      );

  final ScanCameraStatus status;
  final VoidCallback onRetry;

  /// Kamera sedang dibuka ulang: tombol menampilkan indikator dan nonaktif.
  final bool retrying;

  static const String permissionTitle = 'Izin Kamera Ditolak';
  static const String permissionMessage =
      'Izinkan akses kamera untuk memindai barcode. Jika dialog izin tidak muncul lagi, '
      'aktifkan izin Kamera untuk Inventera di Pengaturan HP.';
  static const String unsupportedTitle = 'Kamera Tidak Tersedia';
  static const String unsupportedMessage = 'Perangkat atau browser ini tidak mendukung pemindaian dengan kamera.';
  static const String failedTitle = 'Kamera Gagal Dibuka';
  static const String failedMessage = 'Tutup aplikasi lain yang sedang memakai kamera, lalu coba lagi.';
  static const String manualHint = 'Anda tetap bisa memasukkan kode secara manual.';

  @override
  Widget build(BuildContext context) {
    final (IconData icon, IconTileTone tone, String title, String message) = switch (status) {
      ScanCameraStatus.permissionDenied => (
        Symbols.no_photography,
        IconTileTone.warning,
        permissionTitle,
        permissionMessage,
      ),
      ScanCameraStatus.unsupported => (
        Symbols.videocam_off,
        IconTileTone.warning,
        unsupportedTitle,
        unsupportedMessage,
      ),
      _ => (Symbols.error, IconTileTone.danger, failedTitle, failedMessage),
    };
    final light = AppColors.surface;
    return ConstrainedBox(
      key: Key('camera-status-${status.name}'),
      constraints: const BoxConstraints(maxWidth: 320),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.md,
        children: [
          IconTile.circle(icon: icon, tone: tone, size: 56),
          Column(
            spacing: AppSpacing.xs,
            children: [
              Text(
                title,
                style: AppTypography.titleMd.copyWith(color: light),
                textAlign: TextAlign.center,
              ),
              Text(
                '$message $manualHint',
                style: AppTypography.bodyMd.copyWith(color: light.withValues(alpha: 0.85)),
                textAlign: TextAlign.center,
              ),
            ],
          ),
          AppButton(
            label: 'Coba Lagi',
            icon: Symbols.refresh,
            variant: AppButtonVariant.soft,
            size: AppButtonSize.medium,
            loading: retrying,
            onPressed: retrying ? null : onRetry,
          ),
        ],
      ),
    );
  }
}
