import 'package:intl/intl.dart';

/// Format angka, mata uang, dan tanggal sesuai pedoman konten referensi:
/// `1.248 unit`, `Rp 148.500.000`, `Rp 148,5 Jt`, `24 Nov 2026`.
abstract final class AppFormatters {
  static final NumberFormat _number = NumberFormat.decimalPattern('id_ID');
  static final NumberFormat _compact = NumberFormat('#,##0.##', 'id_ID');

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des', //
  ];

  /// `1248` → `1.248`
  static String number(num value) => _number.format(value);

  /// `148500000` → `Rp 148.500.000`
  static String rupiah(num value) => 'Rp ${_number.format(value.round())}';

  /// Rupiah ringkas untuk kartu metrik: `148500000` → `Rp 148,5 Jt`,
  /// `1450000` → `Rp 1,45 Jt`. Di bawah satu juta memakai [rupiah].
  static String rupiahCompact(num value) {
    final abs = value.abs();
    if (abs >= 1e12) return 'Rp ${_compact.format(value / 1e12)} T';
    if (abs >= 1e9) return 'Rp ${_compact.format(value / 1e9)} M';
    if (abs >= 1e6) return 'Rp ${_compact.format(value / 1e6)} Jt';
    return rupiah(value);
  }

  /// `DateTime(2026, 11, 24)` → `24 Nov 2026`
  static String date(DateTime value) => '${value.day} ${_months[value.month - 1]} ${value.year}';

  /// `11` → `Nov`
  static String monthShort(int month) => _months[month - 1];

  /// `DateTime(.., 10, 24)` → `10:24 WIB`
  static String timeWib(DateTime value) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(value.hour)}:${two(value.minute)} WIB';
  }

  /// Jumlah dengan satuan, opsional bertanda: `20, 'unit', signed: true` → `+20 unit`.
  static String quantity(num value, String unit, {bool signed = false}) {
    final sign = signed && value > 0 ? '+' : (value < 0 ? '-' : '');
    return '$sign${_number.format(value.abs())} $unit';
  }
}
