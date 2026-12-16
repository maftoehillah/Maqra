import 'package:flutter/material.dart';

import 'app_skeleton.dart';

/// Skeleton loading untuk baris libur (Card + ListTile + ikon bulat) di
/// `kelola_libur_screen.dart`. Fase E2 audit motion (Temuan "loading-state
/// inconsistency") — sebelumnya layar ini pakai bare `CircularProgressIndicator`
/// untuk load list utama, padahal pola skeleton (Card raised + ikon bulat +
/// dua baris teks) sudah jadi standar app untuk list serupa (lihat
/// [SantriTileSkeleton], [HalaqohCardSkeleton]). Bentuk di sini sengaja
/// meniru struktur `Card` + `ListTile` asli di layar tersebut (leading ikon
/// bulat 32px, title + subtitle, dua trailing icon-button) supaya transisi
/// skeleton → konten asli tidak "melompat" ukurannya.
class LiburTileSkeleton extends StatelessWidget {
  const LiburTileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonCardSurface(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            const AppSkeleton(width: 32, height: 32, borderRadius: 16),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  AppSkeleton(width: 130, height: 14),
                  SizedBox(height: 8),
                  AppSkeleton(width: 170, height: 12),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const AppSkeleton(width: 24, height: 24, borderRadius: 12),
            const SizedBox(width: 8),
            const AppSkeleton(width: 24, height: 24, borderRadius: 12),
          ],
        ),
      ),
    );
  }
}

/// List skeleton siap pakai — N baris [LiburTileSkeleton] terbungkus
/// [ShimmerGroup] dengan padding dan separator yang sama dengan
/// `ListView.separated` asli di `kelola_libur_screen.dart`.
class LiburListSkeleton extends StatelessWidget {
  const LiburListSkeleton({this.itemCount = 5, super.key});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ShimmerGroup(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, _) => const LiburTileSkeleton(),
      ),
    );
  }
}
