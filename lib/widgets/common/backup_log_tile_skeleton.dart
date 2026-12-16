import 'package:flutter/material.dart';

import 'app_skeleton.dart';

/// Skeleton loading untuk baris riwayat backup (Card + ListTile) di
/// `_RiwayatBackupScreen` (`settings_screen.dart`) — meniru ikon
/// status + tanggal/jam + jumlah record. Lihat Audit Motion & UX
/// Fase C, Temuan 6.
class BackupLogTileSkeleton extends StatelessWidget {
  const BackupLogTileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonCardSurface(
      child: ListTile(
        leading: const AppSkeleton(width: 24, height: 24, borderRadius: 12),
        title: const Padding(
          padding: EdgeInsets.only(bottom: 6),
          child: AppSkeleton(width: 140, height: 14),
        ),
        subtitle: const AppSkeleton(width: 100, height: 12),
      ),
    );
  }
}

/// List skeleton siap pakai — N baris [BackupLogTileSkeleton]
/// terbungkus [ShimmerGroup], padding & separator sama dengan
/// `ListView.separated` asli di `_RiwayatBackupScreen`.
class BackupLogListSkeleton extends StatelessWidget {
  const BackupLogListSkeleton({this.itemCount = 4, super.key});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ShimmerGroup(
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, _) => const BackupLogTileSkeleton(),
      ),
    );
  }
}
