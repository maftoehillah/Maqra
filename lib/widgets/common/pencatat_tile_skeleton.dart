import 'package:flutter/material.dart';

import 'app_skeleton.dart';

/// Skeleton loading untuk baris pencatat (Card + ListTile) di
/// `kelola_pencatat_screen.dart` — meniru nama + badge peran (utama/
/// badal) + ikon hapus. Lihat Audit Motion & UX Fase C, Temuan 6.
class PencatatTileSkeleton extends StatelessWidget {
  const PencatatTileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonCardSurface(
      child: ListTile(
        title: const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: AppSkeleton(width: 110, height: 14),
        ),
        subtitle: const Align(
          alignment: Alignment.centerLeft,
          child: AppSkeleton(width: 50, height: 18, borderRadius: 99),
        ),
        trailing: const AppSkeleton(width: 24, height: 24, borderRadius: 12),
      ),
    );
  }
}

/// List skeleton siap pakai — N baris [PencatatTileSkeleton]
/// terbungkus [ShimmerGroup], padding & separator sama dengan
/// `ListView.separated` asli di `kelola_pencatat_screen.dart`.
class PencatatListSkeleton extends StatelessWidget {
  const PencatatListSkeleton({this.itemCount = 3, super.key});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ShimmerGroup(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, _) => const PencatatTileSkeleton(),
      ),
    );
  }
}
