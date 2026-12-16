import 'dart:io';

import 'package:flutter/material.dart';

import '../../utils/app_theme.dart';

/// Header identitas santri (foto + nama + nama wali) yang ditaruh di
/// atas tabel rekap kertas — baik untuk rekap satu santri maupun
/// sebagai blok berulang di rekap multi-santri (satu header per blok).
///
/// Tujuannya supaya orang tua/wali bisa langsung mengenali anaknya
/// saat rekap dicetak/dibagikan (banyak santri, wajib jelas milik
/// siapa), tanpa harus membaca ulang judul halaman.
///
/// Nama dan "Wali: ..." dibatasi `maxLines: 1` + ellipsis — widget
/// ini dibungkus [Expanded] SEJAJAR dengan label bulan (Text statis,
/// mis. "Agustus 2026") dalam satu [Row], baik untuk blok tunggal
/// ([rekap_kertas_santri_screen.dart]) maupun blok berulang
/// ([rekap_kertas_halaqoh_screen.dart],
/// [rekap_kertas_terpilih_screen.dart]) — sehingga ruang untuk
/// nama/wali lebih sempit dari lebar penuh sendirian, dan nama
/// santri yang panjang harus terpotong rapi, bukan wrap ke baris
/// kedua yang mendorong tinggi Row dan membuat avatar tidak lagi
/// sejajar vertikal dengan label bulan.
class HeaderIdentitasSantri extends StatelessWidget {
  const HeaderIdentitasSantri({
    required this.nama,
    this.namaWali,
    this.fotoPath,
    super.key,
  });

  final String nama;

  /// Null atau kosong kalau data wali belum diisi — baris wali
  /// disembunyikan sepenuhnya pada kasus itu, bukan ditampilkan kosong.
  final String? namaWali;

  /// Path file foto lokal (lihat PhotoStorageHelper). Null atau file
  /// tidak ada → jatuh ke avatar inisial, bukan crash.
  final String? fotoPath;

  bool get _adaFoto =>
      fotoPath != null && fotoPath!.isNotEmpty && File(fotoPath!).existsSync();

  bool get _adaNamaWali => namaWali != null && namaWali!.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final initial = nama.isNotEmpty ? nama[0].toUpperCase() : '?';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          DecoratedBox(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: AppSurfaces.compactRaisedShadows,
            ),
            child: CircleAvatar(
              radius: 24,
              backgroundColor: AppColors.primary.withValues(alpha: 0.15),
              backgroundImage: _adaFoto ? FileImage(File(fotoPath!)) : null,
              child: _adaFoto
                  ? null
                  : Text(
                      initial,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (_adaNamaWali) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Wali: $namaWali',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
