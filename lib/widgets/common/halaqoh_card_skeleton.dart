import 'package:flutter/material.dart';

import 'app_skeleton.dart';

/// Skeleton loading untuk [HalaqohCard] — meniru bentuk kartu asli
/// (nama halaqoh, badge status, baris info santri/tanggal) supaya
/// transisi skeleton → konten asli tidak "melompat" ukurannya. Dipakai
/// di kedua tab (Aktif & Terarsip) pada `home_screen.dart` (lihat Audit
/// Motion & UX Fase C, Temuan 6).
class HalaqohCardSkeleton extends StatelessWidget {
  const HalaqohCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonCardSurface(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      AppSkeleton(width: 140, height: 16),
                      SizedBox(height: 8),
                      AppSkeleton(width: 90, height: 12),
                    ],
                  ),
                ),
                const AppSkeleton(width: 56, height: 22, borderRadius: 99),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: const [
                AppSkeleton(width: 70, height: 12),
                Spacer(),
                AppSkeleton(width: 90, height: 12),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// List skeleton siap pakai — N kartu [HalaqohCardSkeleton] terbungkus
/// [ShimmerGroup] dan padding yang sama dengan `ListView.separated` asli
/// di kedua tab pada `home_screen.dart`.
class HalaqohListSkeleton extends StatelessWidget {
  const HalaqohListSkeleton({this.itemCount = 4, super.key});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ShimmerGroup(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, _) => const HalaqohCardSkeleton(),
      ),
    );
  }
}
