import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/widgets/widgets.dart';

/// Kerangka halaman utama: konten branch aktif + [MainBottomNav].
///
/// Beranda, Inventaris, Laporan, dan Pengaturan punya branch. Pindai belum
/// tersedia, jadi hanya memberi pemberitahuan.
///
/// Tombol kembali: dari tab selain Beranda → ke Beranda; dari Beranda →
/// [onExit] (keluar dari mode demo ke halaman Masuk).
class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.navigationShell, required this.onExit});

  final StatefulNavigationShell navigationShell;
  final VoidCallback onExit;

  /// Urutan tab sesuai urutan branch di router.
  static const List<MainTab> branchTabs = [MainTab.beranda, MainTab.inventaris, MainTab.laporan, MainTab.pengaturan];

  void _onTabSelected(BuildContext context, MainTab tab) {
    final index = branchTabs.indexOf(tab);
    if (index < 0) {
      showFeatureUnavailable(context, 'Menu ${tab.label}');
      return;
    }
    // Mengetuk tab yang sedang aktif mengembalikannya ke halaman awal branch.
    navigationShell.goBranch(index, initialLocation: index == navigationShell.currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (navigationShell.currentIndex != 0) {
          navigationShell.goBranch(0);
        } else {
          onExit();
        }
      },
      child: Scaffold(
        extendBody: true,
        body: navigationShell,
        bottomNavigationBar: MainBottomNav(
          currentTab: branchTabs[navigationShell.currentIndex],
          onTabSelected: (tab) => _onTabSelected(context, tab),
          onScanPressed: () => showFeatureUnavailable(context, 'Pemindai barcode'),
        ),
      ),
    );
  }
}
