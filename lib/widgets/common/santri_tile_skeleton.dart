import 'package:flutter/material.dart';

import 'app_skeleton.dart';

/// Skeleton loading untuk baris `ListTile` santri di
/// `daftar_santri_screen.dart` (tab Aktif & Terarsip) — meniru bentuk
/// avatar bulat + nama + subjudul (kelas/wali). Lihat Audit Motion & UX
/// Fase C, Temuan 6.
class SantriTileSkeleton extends StatelessWidget {
  const SantriTileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const ListTile(
      contentPadding: EdgeInsets.zero,
      leading: AppSkeleton(width: 40, height: 40, borderRadius: 20),
      title: Padding(
        padding: EdgeInsets.only(bottom: 6),
        child: AppSkeleton(width: 120, height: 14),
      ),
      subtitle: AppSkeleton(width: 160, height: 12),
    );
  }
}

/// List skeleton siap pakai — N baris [SantriTileSkeleton] terbungkus
/// [ShimmerGroup] dengan padding dan separator yang sama dengan
/// `ListView.separated` asli di `daftar_santri_screen.dart`.
class SantriListSkeleton extends StatelessWidget {
  const SantriListSkeleton({this.itemCount = 6, super.key});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ShimmerGroup(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (_, _) => const SantriTileSkeleton(),
      ),
    );
  }
}
