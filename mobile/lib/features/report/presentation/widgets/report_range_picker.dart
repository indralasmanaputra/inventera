import 'package:flutter/material.dart';

import '../../domain/report_date_range.dart';

/// Membuka pemilih rentang tanggal untuk "Pilih Tanggal" di Laporan.
///
/// - Tanggal terakhir yang bisa dipilih: hari ini ([now]); laporan tidak
///   memiliki data masa depan.
/// - Bawaan: [initial] (rentang yang sedang aktif) atau 7 hari terakhir.
/// - Tanggal mulai setelah tanggal sampai ditolak pemilih (input manual
///   menampilkan pesan galat) dan juga oleh [ReportDateRange].
///
/// Mengembalikan `null` bila dibatalkan. Nama bulan & hari di kalender
/// mengikuti bahasa bawaan Material (aplikasi belum memuat lokal `id`);
/// seluruh teks lain berbahasa Indonesia.
Future<ReportDateRange?> showReportDateRangePicker(
  BuildContext context, {
  ReportDateRange? initial,
  DateTime Function() clock = DateTime.now,
}) async {
  final now = clock();
  final today = DateTime(now.year, now.month, now.day);
  final fallback = DateTimeRange(start: DateTime(today.year, today.month, today.day - 6), end: today);
  final current = initial;
  final initialRange = current == null || current.end.isAfter(today)
      ? fallback
      : DateTimeRange(start: current.start, end: current.end);

  final picked = await showDateRangePicker(
    context: context,
    firstDate: firstSelectableDate,
    lastDate: today,
    currentDate: today,
    initialDateRange: initialRange,
    helpText: 'Pilih Rentang Tanggal',
    cancelText: 'Batal',
    confirmText: 'Pilih',
    saveText: 'Terapkan',
    errorFormatText: 'Format tanggal tidak valid.',
    errorInvalidText: 'Tanggal di luar rentang yang tersedia.',
    errorInvalidRangeText: 'Tanggal mulai tidak boleh setelah tanggal sampai.',
    fieldStartHintText: 'Tanggal mulai',
    fieldEndHintText: 'Tanggal sampai',
    fieldStartLabelText: 'Mulai',
    fieldEndLabelText: 'Sampai',
  );
  if (picked == null) return null;
  return ReportDateRange(start: picked.start, end: picked.end);
}

/// Tanggal paling awal yang bisa dipilih.
final DateTime firstSelectableDate = DateTime(2020);
