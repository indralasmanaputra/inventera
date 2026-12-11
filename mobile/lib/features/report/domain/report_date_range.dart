/// Rentang tanggal laporan pilihan pengguna ("Pilih Tanggal").
///
/// Hanya tanggal kalender (tanpa jam). Batas waktunya dihitung dalam waktu
/// lokal perangkat, sama dengan empat periode tetap ([ReportPeriod]) dan label
/// jam "WIB" di aplikasi: mulai pukul 00.00 tanggal [start], sampai akhir hari
/// tanggal [end] (23.59.59,999).
class ReportDateRange {
  /// Melempar [ArgumentError] bila [start] setelah [end].
  ReportDateRange({required DateTime start, required DateTime end})
    : start = DateTime(start.year, start.month, start.day),
      end = DateTime(end.year, end.month, end.day) {
    if (this.start.isAfter(this.end)) {
      throw ArgumentError('Tanggal mulai tidak boleh setelah tanggal sampai.');
    }
  }

  /// Tanggal mulai (pukul 00.00).
  final DateTime start;

  /// Tanggal sampai (pukul 00.00; batas akhirnya lihat [endBound]).
  final DateTime end;

  /// Batas awal: pukul 00.00 tanggal [start].
  DateTime get startBound => start;

  /// Batas akhir inklusif: 23.59.59,999 tanggal [end].
  DateTime get endBound => DateTime(end.year, end.month, end.day + 1).subtract(const Duration(milliseconds: 1));

  /// Banyaknya hari kalender, termasuk kedua ujung (`1–10 Des` → 10).
  ///
  /// Dihitung lewat UTC agar tidak terpengaruh pergantian jam musim panas.
  int get dayCount =>
      DateTime.utc(end.year, end.month, end.day).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
      1;

  /// `true` bila [time] berada di dalam rentang (kedua batas ikut dihitung).
  bool contains(DateTime time) => !time.isBefore(startBound) && !time.isAfter(endBound);

  @override
  bool operator ==(Object other) => other is ReportDateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'ReportDateRange($start – $end)';
}
