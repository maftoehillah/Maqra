import 'package:flutter/material.dart';

import '../../data/repositories/rekap_kertas.dart';
import '../../utils/app_theme.dart';

/// Bottom sheet pilih jenis rekap kertas (Ziyadah / Murojaah / Semua),
/// dipakai dari dua tempat: FAB Rekap di Home (sesudah user memilih
/// halaqoh lewat [RekapHalaqohPilihSheet]) dan FAB Rekap di Daftar
/// Santri (langsung, karena halaqoh sudah diketahui dari konteks
/// halaman). Disatukan di sini supaya kedua alur selalu menampilkan
/// opsi & penjelasan yang identik, tidak ada duplikasi teks/ikon.
///
/// Mengembalikan [ModeRekapKertas] yang dipilih, atau `null` kalau
/// sheet ditutup tanpa memilih (swipe-down / tap di luar).
Future<ModeRekapKertas?> showRekapPilihanSheet(BuildContext context) {
  return showModalBottomSheet<ModeRekapKertas>(
    context: context,
    builder: (sheetContext) => const _RekapPilihanSheetContent(),
  );
}

class _RekapPilihanSheetContent extends StatelessWidget {
  const _RekapPilihanSheetContent();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Rekap Kertas', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            const Text(
              'Pilih jenis setoran yang ingin direkap.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            _RekapPilihanTile(
              icon: Icons.menu_book_outlined,
              title: 'Rekap Ziyadah',
              subtitle: 'Hanya catatan hafalan baru (ziyadah).',
              onTap: () =>
                  Navigator.of(context).pop(ModeRekapKertas.hanyaZiyadah),
            ),
            const SizedBox(height: 8),
            _RekapPilihanTile(
              icon: Icons.replay_outlined,
              title: 'Rekap Murojaah',
              subtitle: 'Hanya catatan pengulangan hafalan (murojaah).',
              onTap: () =>
                  Navigator.of(context).pop(ModeRekapKertas.hanyaMurojaah),
            ),
            const SizedBox(height: 8),
            _RekapPilihanTile(
              icon: Icons.library_books_outlined,
              title: 'Rekap Semua',
              subtitle: 'Ziyadah dan murojaah digabung dalam satu tabel.',
              onTap: () => Navigator.of(context).pop(ModeRekapKertas.keduanya),
            ),
          ],
        ),
      ),
    );
  }
}

class _RekapPilihanTile extends StatelessWidget {
  const _RekapPilihanTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
          boxShadow: AppSurfaces.compactRaisedShadows,
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.primary.withAlpha(18),
                shape: BoxShape.circle,
                boxShadow: AppSurfaces.compactRaisedShadows,
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: AppColors.primary, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              color: AppColors.textSecondary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
