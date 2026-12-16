import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/local/database.dart';
import '../../data/repositories/halaqoh_repository.dart';
import '../../providers/halaqoh_provider.dart';
import '../../providers/santri_provider.dart';
import '../../utils/app_motion.dart';
import '../../utils/app_snackbar.dart';
import '../../utils/app_theme.dart';
import '../../utils/timestamp.dart';
import '../../widgets/common/animated_list_item_removal.dart';
import '../../widgets/common/staggered_list_item.dart';

Widget _softSampahIcon(IconData icon, Color color, {double size = 20}) {
  return Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      shape: BoxShape.circle,
      boxShadow: AppSurfaces.compactRaisedShadows,
    ),
    child: Icon(icon, color: color, size: size),
  );
}

/// Halaman "Sampah" — gabungan halaqoh & santri yang sudah dipindah ke
/// Sampah (menggantikan tombol "Hapus Permanen" instan lama). Item di
/// sini bisa dipulihkan atau dihapus permanen manual kapan saja sebelum
/// masa tenggang 30 hari habis (lihat
/// [HalaqohRepository.masaTenggangSampahHari]); setelah itu auto-purge
/// (dipanggil saat app start, lihat main.dart) menghapusnya permanen.
///
/// Santri yang ikut ter-Sampah BERSAMA halaqohnya (satu paket) sengaja
/// tidak tampil sebagai baris sendiri di sini — sudah terwakili lewat
/// badge "(+N santri)" pada baris halaqoh (lihat
/// [SantriDao.streamSampahSantri] untuk query exclude-nya). Hanya santri
/// yang dihapus sendiri (independen, halaqohnya masih aktif) yang tampil
/// sebagai baris tersendiri.
class SampahScreen extends StatefulWidget {
  const SampahScreen({super.key});

  @override
  State<SampahScreen> createState() => _SampahScreenState();
}

class _SampahScreenState extends State<SampahScreen> {
  // Fase E5 — dulu "Sampah kosong" ditentukan LANGSUNG dari
  // `halaqohList.isEmpty && santriList.isEmpty` mentah di setiap
  // rebuild StreamBuilder, dan itu langsung mengganti seluruh
  // ListView (termasuk AnimatedListItemGroup di dalamnya) dengan
  // _EmptySampahState — memutus animasi keluar item TERAKHIR sebelum
  // sempat selesai kalau kebetulan itu item terakhir di kedua
  // section sekaligus. `_tampilkanKosong` di sini baru berubah true
  // SETELAH frame berikutnya (lihat _onStreamKosong), memberi waktu
  // AnimatedSize pada kedua grup untuk collapse dulu; ListView selalu
  // tetap ter-mount, _EmptySampahState datang sebagai fade-in di
  // ATAS-nya, bukan penggantian instan.
  bool _tampilkanKosong = false;

  // Snapshot terakhir yang sudah diproses _onStreamKosong — supaya
  // pemanggilan berulang dari build() dengan status yang sama
  // (rebuild karena sebab lain, bukan perubahan stream) tidak
  // menjadwalkan callback baru terus-menerus.
  bool? _kosongDiproses;

  void _onStreamKosong(bool kosong) {
    if (_kosongDiproses == kosong) return;
    _kosongDiproses = kosong;
    if (!kosong) {
      // Ada isi baru masuk lagi (jarang, tapi mungkin) — batalkan
      // status kosong seketika, tidak perlu delay untuk arah ini.
      if (_tampilkanKosong) setState(() => _tampilkanKosong = false);
      return;
    }
    // Beri satu frame supaya AnimatedListItemGroup (yang di-drive
    // dari state lokalnya sendiri, bukan langsung dari snapshot
    // stream) sempat memulai collapse-nya sebelum _EmptySampahState
    // muncul menimpa area yang sama.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _kosongDiproses == true) {
        setState(() => _tampilkanKosong = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final halaqohProvider = context.read<HalaqohProvider>();
    final santriProvider = context.read<SantriProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Sampah')),
      body: StreamBuilder<List<HalaqohData>>(
        stream: halaqohProvider.streamSampahHalaqoh(),
        builder: (context, halaqohSnapshot) {
          return StreamBuilder<List<SantriData>>(
            stream: santriProvider.streamSampahSantri(),
            builder: (context, santriSnapshot) {
              final loading =
                  halaqohSnapshot.connectionState ==
                      ConnectionState.waiting ||
                  santriSnapshot.connectionState == ConnectionState.waiting;
              if (loading) {
                return const _SampahListSkeleton();
              }

              final halaqohList =
                  halaqohSnapshot.data ?? const <HalaqohData>[];
              final santriList = santriSnapshot.data ?? const <SantriData>[];

              WidgetsBinding.instance.addPostFrameCallback((_) {
                _onStreamKosong(halaqohList.isEmpty && santriList.isEmpty);
              });

              return Stack(
                children: [
                  ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    children: [
                      const _SampahKeteranganCard(),
                      const SizedBox(height: 16),
                      // key stabil per-section supaya State (dan animasi
                      // yang sedang berjalan) tidak ke-reset walau kedua
                      // StreamBuilder rebuild bersamaan.
                      AnimatedListItemGroup<HalaqohData>(
                        key: const ValueKey('sampah-group-halaqoh'),
                        items: halaqohList,
                        keyOf: (h) => h.id,
                        header: const Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: _SampahSectionTitle('Halaqoh'),
                        ),
                        itemBuilder: (context, halaqoh, index) =>
                            StaggeredListItem(
                              index: index,
                              child: _SampahHalaqohTile(halaqoh: halaqoh),
                            ),
                      ),
                      const SizedBox(height: 8),
                      AnimatedListItemGroup<SantriData>(
                        key: const ValueKey('sampah-group-santri'),
                        items: santriList,
                        keyOf: (s) => s.id,
                        header: const Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: _SampahSectionTitle('Santri'),
                        ),
                        itemBuilder: (context, santri, index) =>
                            StaggeredListItem(
                              index: index,
                              child: _SampahSantriTile(santri: santri),
                            ),
                      ),
                    ],
                  ),
                  // Positioned.fill + background solid: overlay ini
                  // menutupi SELURUH area termasuk _SampahKeteranganCard
                  // di ListView belakangnya (dulu _EmptySampahState
                  // menggantikan seluruh ListView, jadi kartu keterangan
                  // otomatis ikut tidak tampil saat kosong — perilaku
                  // itu dipertahankan lewat overlay solid, bukan
                  // transparan).
                  Positioned.fill(
                    child: IgnorePointer(
                      ignoring: !_tampilkanKosong,
                      child: AnimatedSwitcher(
                        duration: AppMotion.normal,
                        child: _tampilkanKosong
                            ? const ColoredBox(
                                key: ValueKey('empty-sampah'),
                                color: AppColors.background,
                                child: _EmptySampahState(),
                              )
                            : const SizedBox.shrink(
                                key: ValueKey('not-empty-sampah'),
                              ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _SampahSectionTitle extends StatelessWidget {
  const _SampahSectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.titleSmall?.copyWith(color: AppColors.textSecondary),
      ),
    );
  }
}

class _SampahKeteranganCard extends StatelessWidget {
  const _SampahKeteranganCard();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
        boxShadow: AppSurfaces.raisedShadows,
      ),
      child: Card(
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _softSampahIcon(
                Icons.info_outline,
                AppColors.textSecondary,
                size: 18,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Item di sini dihapus permanen otomatis setelah '
                  '${HalaqohRepository.masaTenggangSampahHari} hari. '
                  'Sebelum itu, kamu masih bisa memulihkannya.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sisa hari sebelum auto-purge, dihitung dari [deletedAt] +
/// [HalaqohRepository.masaTenggangSampahHari] hari. Dibulatkan ke bawah
/// (bukan ke atas) supaya "0 hari lagi" berarti bisa ter-purge kapan
/// saja di hari yang sama, bukan menjanjikan waktu lebih dari yang
/// sesungguhnya tersisa.
int _sisaHari(int deletedAt) {
  final batasWaktu =
      deletedAt +
      (HalaqohRepository.masaTenggangSampahHari * 86400);
  final sisaDetik = batasWaktu - AppTimestamp.now();
  final sisaHari = sisaDetik ~/ 86400;
  return sisaHari < 0 ? 0 : sisaHari;
}

String _labelSisaHari(int deletedAt) {
  final sisa = _sisaHari(deletedAt);
  if (sisa <= 0) return 'Akan dihapus permanen hari ini';
  if (sisa == 1) return '1 hari lagi dihapus permanen';
  return '$sisa hari lagi dihapus permanen';
}

class _SampahHalaqohTile extends StatefulWidget {
  const _SampahHalaqohTile({required this.halaqoh});

  final HalaqohData halaqoh;

  @override
  State<_SampahHalaqohTile> createState() => _SampahHalaqohTileState();
}

// StatefulWidget (bukan FutureBuilder langsung di build()) supaya
// hitungSantriDiSampah() hanya dipanggil SEKALI per tile (initState),
// dan hasilnya bisa dipakai ulang tanpa fetch kedua saat tombol "Hapus
// Permanen" ditekan (butuh jumlah santri untuk teks konfirmasi) — sama
// seperti pola caching stream di _SantriAktifTabState/
// _HalaqohTerarsipItemState di layar lain.
class _SampahHalaqohTileState extends State<_SampahHalaqohTile> {
  late Future<int> _jumlahSantriFuture;

  HalaqohData get halaqoh => widget.halaqoh;

  @override
  void initState() {
    super.initState();
    _jumlahSantriFuture = context.read<HalaqohProvider>().hitungSantriDiSampah(
      halaqoh.id,
    );
  }

  Future<void> _konfirmasiPulihkan(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Pulihkan Halaqoh?'),
        content: Text(
          '"${halaqoh.nama}" beserta santri yang ikut ter-Sampah '
          'bersamanya akan muncul kembali seperti semula.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Pulihkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<HalaqohProvider>().pulihkanDariSampahHalaqoh(
        halaqoh.id,
      );
      if (!context.mounted) return;
      AppSnackBar.success(
        context,
        '"${halaqoh.nama}" dipulihkan.',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!context.mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  Future<void> _konfirmasiHapusPermanen(
    BuildContext context,
    int jumlahSantri,
  ) async {
    final pesanSantri = jumlahSantri > 0
        ? ' beserta $jumlahSantri santri di dalamnya dan seluruh riwayat '
              'setorannya'
        : '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Permanen?'),
        content: Text(
          '"${halaqoh.nama}"$pesanSantri akan dihapus permanen. '
          'Tindakan ini TIDAK BISA dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus Permanen'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<HalaqohProvider>().hapusPermanenDariSampah(
        halaqoh.id,
      );
      if (!context.mounted) return;
      AppSnackBar.success(
        context,
        '"${halaqoh.nama}" dihapus permanen.',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!context.mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
        boxShadow: AppSurfaces.raisedShadows,
      ),
      child: Card(
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            children: [
              _softSampahIcon(Icons.groups_outlined, AppColors.textSecondary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FutureBuilder<int>(
                      future: _jumlahSantriFuture,
                      builder: (context, snapshot) {
                        final jumlahSantri = snapshot.data ?? 0;
                        return Text(
                          jumlahSantri > 0
                              ? '${halaqoh.nama} (+$jumlahSantri santri)'
                              : halaqoh.nama,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _labelSisaHari(halaqoh.deletedAt ?? AppTimestamp.now()),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<void>(
                tooltip: 'Opsi Sampah',
                padding: EdgeInsets.zero,
                icon: SizedBox(
                  width: 32,
                  height: 32,
                  child: _softSampahIcon(
                    Icons.more_vert,
                    AppColors.textSecondary,
                  ),
                ),
                itemBuilder: (context) => [
                  PopupMenuItem<void>(
                    onTap: () => _konfirmasiPulihkan(context),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.restore_outlined,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        SizedBox(width: 10),
                        Text('Pulihkan'),
                      ],
                    ),
                  ),
                  PopupMenuItem<void>(
                    onTap: () async {
                      final jumlahSantri = await _jumlahSantriFuture;
                      if (!context.mounted) return;
                      await _konfirmasiHapusPermanen(context, jumlahSantri);
                    },
                    child: const Row(
                      children: [
                        Icon(
                          Icons.delete_forever_outlined,
                          size: 18,
                          color: Colors.red,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Hapus Permanen',
                          style: TextStyle(color: Colors.red),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SampahSantriTile extends StatelessWidget {
  const _SampahSantriTile({required this.santri});

  final SantriData santri;

  Future<void> _konfirmasiPulihkan(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Pulihkan Santri?'),
        content: Text('"${santri.nama}" akan muncul kembali seperti semula.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Pulihkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<SantriProvider>().pulihkanDariSampah(santri.id);
      if (!context.mounted) return;
      AppSnackBar.success(
        context,
        '"${santri.nama}" dipulihkan.',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!context.mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  Future<void> _konfirmasiHapusPermanen(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Permanen?'),
        content: Text(
          '"${santri.nama}" beserta seluruh riwayat setorannya akan '
          'dihapus permanen. Tindakan ini TIDAK BISA dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus Permanen'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<SantriProvider>().hapusPermanenDariSampah(
        santri.id,
      );
      if (!context.mounted) return;
      AppSnackBar.success(
        context,
        '"${santri.nama}" dihapus permanen.',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!context.mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
        boxShadow: AppSurfaces.raisedShadows,
      ),
      child: Card(
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            children: [
              _softSampahIcon(Icons.person_outline, AppColors.textSecondary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      santri.nama,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _labelSisaHari(santri.deletedAt ?? AppTimestamp.now()),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<void>(
                tooltip: 'Opsi Sampah',
                padding: EdgeInsets.zero,
                icon: SizedBox(
                  width: 32,
                  height: 32,
                  child: _softSampahIcon(
                    Icons.more_vert,
                    AppColors.textSecondary,
                  ),
                ),
                itemBuilder: (context) => [
                  PopupMenuItem<void>(
                    onTap: () => _konfirmasiPulihkan(context),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.restore_outlined,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        SizedBox(width: 10),
                        Text('Pulihkan'),
                      ],
                    ),
                  ),
                  PopupMenuItem<void>(
                    onTap: () => _konfirmasiHapusPermanen(context),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.delete_forever_outlined,
                          size: 18,
                          color: Colors.red,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Hapus Permanen',
                          style: TextStyle(color: Colors.red),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SampahListSkeleton extends StatelessWidget {
  const _SampahListSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      itemCount: 4,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
            boxShadow: AppSurfaces.raisedShadows,
          ),
          child: const Card(
            elevation: 0,
            child: ListTile(
              leading: SizedBox(width: 40, height: 40),
              title: SizedBox(height: 14),
              subtitle: SizedBox(height: 12),
            ),
          ),
        );
      },
    );
  }
}

class _EmptySampahState extends StatelessWidget {
  const _EmptySampahState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.textSecondary.withAlpha(18),
                shape: BoxShape.circle,
                boxShadow: AppSurfaces.raisedShadows,
              ),
              child: const Icon(
                Icons.delete_outline,
                color: AppColors.textSecondary,
                size: 34,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Sampah kosong',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Halaqoh atau santri yang dihapus akan muncul di sini.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
