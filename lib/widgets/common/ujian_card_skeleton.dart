import 'package:flutter/material.dart';

import 'app_skeleton.dart';

/// Skeleton loading untuk `_UjianCard` di Tab Pencapaian
/// `profil_santri_screen.dart` — meniru garis warna vertikal + judul
/// cakupan + badge hasil + baris tanggal. Lihat Audit Motion & UX
/// Fase C, Temuan 6.
class UjianCardSkeleton extends StatelessWidget {
  const UjianCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonCardSurface(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppSkeleton(width: 6, height: 44, borderRadius: 3),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  AppSkeleton(width: 130, height: 14),
                  SizedBox(height: 8),
                  AppSkeleton(width: 90, height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// List skeleton siap pakai untuk Tab Pencapaian — N kartu
/// [UjianCardSkeleton] terbungkus [ShimmerGroup]. Dipakai menggantikan
/// seluruh isi `ListView` (bukan cuma daftar ujian) karena tab ini
/// memuat lewat `ListView` biasa (bukan `.builder`), jadi bagian badge
/// "perlu perhatian" + judul "Riwayat Ujian" ikut disembunyikan
/// sementara skeleton tampil.
class PencapaianListSkeleton extends StatelessWidget {
  const PencapaianListSkeleton({this.itemCount = 4, super.key});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ShimmerGroup(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, _) => const UjianCardSkeleton(),
      ),
    );
  }
}
