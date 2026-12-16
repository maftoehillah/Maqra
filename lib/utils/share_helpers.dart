import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Helper bersama untuk fitur share (Rekap Grup Wali, Rekap Kertas) —
/// status periode, warna status, dan format tanggal ringkas. Sebelumnya
/// juga memuat pembuatan pesan & kirim WhatsApp untuk kartu individual per
/// santri, tapi fitur itu sudah dihapus — digantikan tab Pencapaian
/// (ujian kenaikan) di profil_santri_screen.dart.
class ShareHelpers {
  const ShareHelpers._();

  /// "Baik" kalau ada setoran hampir tiap hari dalam periode, "Cukup"
  /// kalau ada tapi jarang, "Perlu Perhatian" kalau tidak ada sama sekali.
  static String statusPeriode({
    required int hariSetoran,
    required DateTime periodeDari,
    required DateTime periodeSampai,
  }) {
    if (hariSetoran == 0) return 'Perlu Perhatian';
    final totalHari = periodeSampai.difference(periodeDari).inDays + 1;
    final rasio = hariSetoran / totalHari;
    if (rasio >= 0.7) return 'Baik';
    return 'Cukup';
  }

  static Color statusColor(String status) {
    switch (status) {
      case 'Baik':
        return AppColors.success;
      case 'Cukup':
        return AppColors.accent;
      default:
        return AppColors.warning;
    }
  }

  static String formatTanggalRingkas(DateTime date) {
    const bulan = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${date.day} ${bulan[date.month - 1]} ${date.year}';
  }
}
