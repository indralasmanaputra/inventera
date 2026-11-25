import '../../../core/utils/formatters.dart';

/// Teks turunan untuk Beranda (fungsi murni agar mudah diuji).
abstract final class DashboardLabels {
  static const List<String> _weekdays = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

  /// Sapaan sesuai jam: Pagi (04–10), Siang (11–14), Sore (15–17), Malam.
  static String greeting(DateTime now) {
    final h = now.hour;
    final part = h >= 4 && h < 11
        ? 'Pagi'
        : h >= 11 && h < 15
        ? 'Siang'
        : h >= 15 && h < 18
        ? 'Sore'
        : 'Malam';
    return 'Selamat $part,';
  }

  /// `Sen` … `Min`
  static String weekdayShort(DateTime date) => _weekdays[date.weekday - 1];

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  /// Hari ini → `10:24 WIB`, kemarin → `Kemarin`, selain itu → `24 Nov 2026`.
  static String activityTime(DateTime time, DateTime now) {
    if (_sameDay(time, now)) return AppFormatters.timeWib(time);
    if (_sameDay(time, now.subtract(const Duration(days: 1)))) return 'Kemarin';
    return AppFormatters.date(time);
  }

  /// `Update hari ini` atau `Update 24 Nov 2026`.
  static String updatedAt(DateTime time, DateTime now) =>
      _sameDay(time, now) ? 'Update hari ini' : 'Update ${AppFormatters.date(time)}';
}
