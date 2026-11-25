import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/dashboard/presentation/dashboard_labels.dart';

void main() {
  test('sapaan mengikuti jam', () {
    String g(int h) => DashboardLabels.greeting(DateTime(2026, 11, 24, h));
    expect(g(4), 'Selamat Pagi,');
    expect(g(10), 'Selamat Pagi,');
    expect(g(11), 'Selamat Siang,');
    expect(g(15), 'Selamat Sore,');
    expect(g(18), 'Selamat Malam,');
    expect(g(2), 'Selamat Malam,');
  });

  test('label waktu aktivitas', () {
    final now = DateTime(2026, 11, 24, 9);
    expect(DashboardLabels.activityTime(DateTime(2026, 11, 24, 8, 25), now), '08:25 WIB');
    expect(DashboardLabels.activityTime(DateTime(2026, 11, 23, 22), now), 'Kemarin');
    expect(DashboardLabels.activityTime(DateTime(2026, 11, 20, 10), now), '20 Nov 2026');
  });

  test('nama hari singkat', () {
    expect(DashboardLabels.weekdayShort(DateTime(2026, 11, 23)), 'Sen');
    expect(DashboardLabels.weekdayShort(DateTime(2026, 11, 29)), 'Min');
  });
}
