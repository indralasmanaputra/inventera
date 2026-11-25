import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/theme.dart';
import 'app_icon.dart';
import 'pressable.dart';

/// Tab utama di bottom navigation. Pindai bukan tab: ia membuka layar pemindai.
enum MainTab {
  beranda('Beranda', Symbols.home),
  inventaris('Inventaris', Symbols.inventory_2),
  laporan('Laporan', Symbols.bar_chart),
  pengaturan('Pengaturan', Symbols.settings);

  const MainTab(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Bottom navigation 5 item dengan tombol Pindai menonjol di tengah.
///
/// bg-surface, border atas outline-variant/70, px-8 py-8. Item: ikon 20 +
/// label `label-sm`, gap-4; aktif = primary + ikon terisi, lainnya on-surface-variant.
/// Pindai: lingkaran 48px bg-primary, shadow-md, cincin putih 4px, naik 20px (`-mt-5`).
///
/// Widget ini lebih tinggi [overhang] px dari batang putihnya agar tombol Pindai
/// yang menonjol tetap bisa disentuh. Gunakan bersama `Scaffold(extendBody: true)`
/// dan beri konten padding bawah [AppSpacing.bottomNavClearance].
class MainBottomNav extends StatelessWidget {
  const MainBottomNav({super.key, required this.currentTab, required this.onTabSelected, required this.onScanPressed});

  final MainTab currentTab;
  final ValueChanged<MainTab> onTabSelected;
  final VoidCallback onScanPressed;

  /// Tinggi bagian tombol Pindai yang menonjol di atas batang (12 + cincin 4).
  static const double overhang = 16;

  static const double _rowHeight = 46;

  /// Lebar maksimal deretan menu (di HP lebar layar lebih kecil, jadi tidak berpengaruh).
  static const double maxItemsWidth = 600;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    Widget tab(MainTab t) => Expanded(
      child: _NavItem(tab: t, active: t == currentTab, onPressed: () => onTabSelected(t)),
    );

    return SizedBox(
      height: overhang + AppSpacing.sm * 2 + _rowHeight + bottomInset,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            top: overhang,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.navBorder)),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.sm, AppSpacing.sm, AppSpacing.sm + bottomInset),
                // Di tablet/desktop menu dikumpulkan di tengah; latar tetap selebar layar.
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: maxItemsWidth),
                    child: Row(
                      children: [
                        tab(MainTab.beranda),
                        tab(MainTab.inventaris),
                        const Spacer(),
                        tab(MainTab.laporan),
                        tab(MainTab.pengaturan),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(child: _ScanButton(onPressed: onScanPressed)),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.tab, required this.active, required this.onPressed});

  final MainTab tab;
  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : AppColors.onSurfaceVariant;
    return Semantics(
      selected: active,
      child: Pressable(
        onPressed: onPressed,
        semanticLabel: tab.label,
        builder: (context, pressed) => SizedBox(
          height: MainBottomNav._rowHeight,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: AppSpacing.xs,
            children: [
              AppIcon(tab.icon, size: AppIconSize.headlineMd, color: color, filled: active),
              Text(
                tab.label,
                style: AppTypography.labelSm.copyWith(color: color),
                maxLines: 1,
                overflow: TextOverflow.visible,
                softWrap: false,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScanButton extends StatelessWidget {
  const _ScanButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPressed: onPressed,
      semanticLabel: 'Pindai Barcode',
      pressedScale: 0.95,
      builder: (context, pressed) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Cincin putih 4px (`ring-4 ring-surface`) + shadow-md.
          Container(
            width: 56,
            height: 56,
            padding: const EdgeInsets.all(4),
            decoration: const BoxDecoration(color: AppColors.surface, shape: BoxShape.circle, boxShadow: AppShadows.md),
            child: const DecoratedBox(
              decoration: BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
              child: Center(
                child: AppIcon(Symbols.qr_code_scanner, size: AppIconSize.headlineMd, color: AppColors.onPrimary),
              ),
            ),
          ),
          Text('Pindai', style: AppTypography.labelSm.copyWith(color: AppColors.primary)),
        ],
      ),
    );
  }
}
