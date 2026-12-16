import 'package:flutter/material.dart';

import 'app_skeleton.dart';

/// Skeleton loading untuk `_KartuHari` (kartu riwayat harian, collapsed
/// state) di Tab Riwayat `profil_santri_screen.dart` — ini interaksi
/// paling sering disentuh pencatat (lihat Audit Motion & UX Temuan 3),
/// jadi bentuk collapsed-nya ditiru presisi (tanggal + ringkasan +
/// ikon chevron) supaya perceived performance-nya maksimal.
class KartuHariSkeleton extends StatelessWidget {
  const KartuHariSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonCardSurface(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  AppSkeleton(width: 110, height: 15),
                  SizedBox(height: 6),
                  AppSkeleton(width: 170, height: 12),
                ],
              ),
            ),
            const AppSkeleton(width: 24, height: 24, borderRadius: 12),
          ],
        ),
      ),
    );
  }
}

/// List skeleton siap pakai untuk Tab Riwayat — N kartu
/// [KartuHariSkeleton] terbungkus [ShimmerGroup], padding & separator
/// sama dengan `ListView.separated` asli di `_RiwayatGabunganTab`.
class RiwayatListSkeleton extends StatelessWidget {
  const RiwayatListSkeleton({this.itemCount = 5, super.key});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ShimmerGroup(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, _) => const KartuHariSkeleton(),
      ),
    );
  }
}
