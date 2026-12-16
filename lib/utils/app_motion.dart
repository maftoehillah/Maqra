import 'package:flutter/material.dart';

/// Motion tokens terpusat untuk seluruh aplikasi Maqra.
///
/// Fase A — Fondasi Motion (lihat Audit Motion & UX, Temuan 2 dan 13):
/// sebelum class ini ada, satu-satunya animasi di codebase
/// (`AnimatedContainer` di `_SegmentedToggle`,
/// `form_setoran_screen.dart`) meng-hardcode `Duration(milliseconds: 150)`
/// langsung di widget. Semua animasi baru maupun migrasi animasi lama
/// WAJIB merujuk ke token di sini, bukan menuliskan angka durasi/curve
/// sendiri — supaya motion terasa sebagai satu sistem yang konsisten,
/// bukan tambalan per-komponen dengan timing acak.
///
/// Panduan pemilihan durasi:
/// - [fast]   — perubahan state kecil & sering: toggle, badge, ikon,
///              warna label navigasi (mis. Temuan 4, 7, 11).
/// - [normal] — perubahan ukuran/konten menengah: expand/collapse card,
///              switch antar section form (mis. Temuan 3, 5).
/// - [large]  — perubahan besar yang melibatkan seluruh halaman/section:
///              transisi page, container transform (mis. Temuan 1).
///
/// Panduan pemilihan curve:
/// - [easeOut]    — elemen masuk/berubah lalu berhenti (default aman
///                  untuk hampir semua micro-interaction).
/// - [easeInOut]  — perubahan ukuran dua arah (expand DAN collapse),
///                  supaya keduanya terasa simetris.
/// - [emphasized] — transisi besar & bermakna (page transition, FAB
///                  morph) yang butuh kesan "sengaja", bukan sekadar
///                  linear fade.
class AppMotion {
  const AppMotion._();

  // --- Durasi ---

  /// ~150ms. Untuk toggle, badge, ikon, dan micro-feedback lain yang
  /// disentuh berulang kali. Sudah dipakai di `_SegmentedToggle` sebagai
  /// referensi awal — kini dirujuk lewat token ini, bukan angka hardcode.
  static const fast = Duration(milliseconds: 150);

  /// ~250ms. Untuk expand/collapse card dan transisi antar section
  /// dalam satu layar (mis. mode form, isi kartu riwayat).
  static const normal = Duration(milliseconds: 250);

  /// ~400ms. Untuk transisi page dan perubahan besar lain yang
  /// melibatkan seluruh layar — saat ini satu-satunya pemakai adalah
  /// Container Transform HalaqohCard → DaftarSantriScreen
  /// (home_screen.dart). Sebelumnya 350ms terasa terlalu cepat untuk
  /// transform sebesar kartu meluas jadi layar penuh — mata tidak
  /// sempat mengikuti gerakannya, jadi terkesan "patah" alih-alih
  /// mulus. 400ms masih dalam rentang wajar Material Motion untuk
  /// container transform besar (300-450ms).
  static const large = Duration(milliseconds: 400);

  /// ~2800ms. Durasi tampil `SnackBar` (lihat `AppSnackBar` di
  /// `app_snackbar.dart`, Fase E1 audit motion). Sedikit lebih lama dari
  /// default Material (~4000ms sebenarnya lebih panjang, tapi 4 detik
  /// terlalu lama untuk pesan singkat seperti "Setoran tersimpan!" —
  /// 2800ms cukup untuk terbaca tanpa terasa menahan perhatian pengguna).
  static const snackBarDuration = Duration(milliseconds: 2800);

  // --- Curve ---

  /// Curve default untuk animasi masuk/keluar yang halus dan netral.
  static const easeOut = Curves.easeOutCubic;

  /// Curve untuk animasi dua arah (expand & collapse) yang perlu terasa
  /// simetris di kedua arah.
  static const easeInOut = Curves.easeInOutCubic;

  /// Curve untuk transisi besar & bermakna (page transition, FAB morph).
  static const emphasized = Curves.fastOutSlowIn;
}
