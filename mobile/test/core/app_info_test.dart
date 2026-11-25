import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/constants/app_info.dart';

void main() {
  test('AppInfo.version dan buildNumber sama dengan version di pubspec.yaml', () {
    // `flutter test` dijalankan dari root paket, tempat pubspec.yaml berada.
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$', multiLine: true).firstMatch(pubspec);

    expect(match, isNotNull, reason: 'pubspec.yaml harus memuat "version: x.y.z+n"');
    expect(AppInfo.version, match!.group(1), reason: 'Samakan AppInfo.version dengan pubspec.yaml');
    expect(AppInfo.buildNumber, int.parse(match.group(2)!), reason: 'Samakan AppInfo.buildNumber dengan pubspec.yaml');
  });

  test('versi pendek untuk badge Splash', () {
    expect(AppInfo.shortVersion, 'v1.0');
  });
}
