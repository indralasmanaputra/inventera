import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/report_summary.dart';
import '../domain/sales_report_summary.dart';
import 'report_page.dart';
import 'sales_report_page.dart';
import 'widgets/report_tab_switcher.dart';

/// Halaman Laporan (branch ketiga shell) dengan dua tab: Stok dan Penjualan.
///
/// - Tab Stok = [ReportPage] yang sudah ada, tanpa perubahan.
/// - Tab Penjualan = [SalesReportPage], dibangun saat pertama kali dibuka.
/// - [IndexedStack] menjaga state & posisi gulir tiap tab. Shell juga menjaga
///   state halaman ini, jadi tab terpilih bertahan saat pindah menu bottom nav.
///
/// Pemilih tab tetap di atas; padding atas (area aman) sudah ditangani di sini,
/// sehingga padding atas MediaQuery untuk isi tab dihapus agar tidak ganda.
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key, required this.stockRepository, required this.salesRepository});

  final ReportRepository stockRepository;
  final SalesReportRepository salesRepository;

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  ReportTab _tab = ReportTab.stock;

  /// Tab Penjualan baru dibangun (dan memuat data) setelah pertama kali dibuka.
  bool _salesBuilt = false;

  void _select(ReportTab tab) {
    if (tab == _tab) return;
    setState(() {
      _tab = tab;
      if (tab == ReportTab.sales) _salesBuilt = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: ResponsiveContent(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.pageMargin, AppSpacing.md, AppSpacing.pageMargin, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    // Di tablet/desktop pil tidak melar selebar konten.
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: ReportTabSwitcher(selected: _tab, onSelected: _select),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: IndexedStack(
                index: _tab.index,
                children: [
                  ReportPage(repository: widget.stockRepository),
                  if (_salesBuilt) SalesReportPage(repository: widget.salesRepository) else const SizedBox.shrink(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
