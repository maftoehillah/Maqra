import 'package:flutter/material.dart';

import 'app_motion.dart';
import 'app_theme.dart';

/// Helper SnackBar terpusat untuk seluruh aplikasi Maqra.
///
/// Fase E1 — Quick Wins (lihat Audit Motion & UX, Temuan "SnackBar
/// feedback tidak dibedakan visual"): sebelum class ini ada, 134
/// pemanggilan `SnackBar` di codebase semuanya `SnackBar(content: Text(...))`
/// polos — sukses, error, dan info terlihat identik (abu-abu/gelap default
/// tema), pengguna harus membaca teksnya untuk tahu apakah aksi berhasil
/// atau gagal. Semua pemanggilan baru maupun migrasi lama WAJIB lewat
/// method di sini, bukan `ScaffoldMessenger.of(context).showSnackBar(SnackBar(...))`
/// langsung, supaya feedback sukses/error/info konsisten di seluruh app.
///
/// Warna dan ikon merujuk ke [AppColors] yang sudah ada (bukan warna baru):
/// - [success] pakai [AppColors.success] (hijau) + ikon centang.
/// - [error] pakai warna error dari [ColorScheme] tema aktif (merah/oranye
///   hangat sesuai `AppColors.warning` yang dipakai sebagai `scheme.error`)
///   + ikon peringatan.
/// - [info] pakai [AppColors.primary] (hijau tua khas Maqra) + ikon info.
///
/// Durasi merujuk [AppMotion.normal] untuk animasi masuk/keluar SnackBar
/// itu sendiri konsisten dengan sistem motion app — SnackBar Material
/// sendiri sudah punya animasi masuk/keluar bawaan, token di sini hanya
/// dipakai untuk elemen tambahan (mis. AnimatedSwitcher ikon) bila ada.
class AppSnackBar {
  const AppSnackBar._();

  /// Tampilkan SnackBar sukses (hijau, ikon centang).
  ///
  /// [messenger] opsional — beberapa pemanggil di codebase meng-capture
  /// `ScaffoldMessenger.of(context)` sebelum `Navigator.pop()` dipanggil
  /// (supaya SnackBar tetap tampil setelah pop, lihat pola di
  /// `form_setoran_screen.dart`). Kalau tidak diisi, diambil dari
  /// `context` seperti biasa.
  static void success(
    BuildContext context,
    String message, {
    ScaffoldMessengerState? messenger,
  }) {
    _show(
      context,
      message,
      icon: Icons.check_circle_rounded,
      color: AppColors.success,
      messenger: messenger,
    );
  }

  /// Tampilkan SnackBar error (merah/oranye tema, ikon peringatan).
  static void error(
    BuildContext context,
    String message, {
    ScaffoldMessengerState? messenger,
  }) {
    final scheme = Theme.of(context).colorScheme;
    _show(
      context,
      message,
      icon: Icons.error_rounded,
      color: scheme.error,
      messenger: messenger,
    );
  }

  /// Tampilkan SnackBar info netral (hijau tua primer, ikon info).
  ///
  /// Dipakai untuk pesan yang bukan hasil sukses/gagal suatu aksi —
  /// mis. validasi "pilih tanggal dulu" sebelum submit.
  static void info(
    BuildContext context,
    String message, {
    ScaffoldMessengerState? messenger,
  }) {
    _show(
      context,
      message,
      icon: Icons.info_rounded,
      color: AppColors.primary,
      messenger: messenger,
    );
  }

  static void _show(
    BuildContext context,
    String message, {
    required IconData icon,
    required Color color,
    ScaffoldMessengerState? messenger,
  }) {
    final snackBar = SnackBar(
      content: Row(
        children: [
          Icon(icon, color: Colors.white, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      duration: AppMotion.snackBarDuration,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
      ),
    );

    (messenger ?? ScaffoldMessenger.of(context)).showSnackBar(snackBar);
  }
}
