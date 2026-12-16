import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../data/local/database.dart';
import '../../data/repositories/kehadiran_repository.dart';
import '../../data/repositories/rekap_kertas.dart';
import '../../data/repositories/repository_exceptions.dart';
import '../../data/repositories/ujian_kenaikan_repository.dart';
import '../../providers/halaqoh_provider.dart';
import '../../providers/kehadiran_provider.dart';
import '../../providers/libur_provider.dart';
import '../../providers/pencatat_provider.dart';
import '../../providers/santri_provider.dart';
import '../../providers/setoran_provider.dart';
import '../../providers/ujian_kenaikan_provider.dart';
import '../../services/quran_mapping_service.dart';
import '../../utils/app_motion.dart';
import '../../utils/app_snackbar.dart';
import '../../utils/app_theme.dart';
import '../../utils/mushaf_constants.dart';
import '../../utils/photo_storage_helper.dart';
import '../../utils/timestamp.dart';
import '../../widgets/common/app_skeleton.dart';
import '../../widgets/common/empty_state_action_hint.dart';
import '../../widgets/common/kartu_hari_skeleton.dart';
import '../../widgets/common/libur_tile_skeleton.dart';
import '../../widgets/common/segmented_toggle.dart';
import '../../widgets/common/staggered_list_item.dart';
import '../../widgets/common/ujian_card_skeleton.dart';
import '../../widgets/rekap/rekap_pilihan_sheet.dart';
import '../rekap/rekap_kertas_santri_screen.dart';
import '../setoran/form_setoran_screen.dart';

/// Profil & Riwayat Santri — header info santri + 3 tab (Riwayat,
/// Pencapaian, Rekap).
/// Tab Riwayat menggabungkan setoran (ziyadah & murojaah) dan kehadiran
/// dalam satu daftar yang dikelompokkan per tanggal (lihat
/// [_RiwayatGabunganTab]) — sebelumnya 4 tab terpisah (Ziyadah, Murojaah,
/// Rekap, Kehadiran), digabung supaya riwayat harian satu santri bisa
/// dibaca sebagai satu alur, bukan tersebar di tab yang berbeda-beda.
///
/// Tab Rekap (lihat [_RekapTab]) dikembalikan sebagai tab tersendiri di
/// posisi paling kanan — beda dari Riwayat yang menampilkan tiap entri
/// apa adanya, Rekap menjumlahkan ziyadah/murojaah per bulan kalender
/// (total ayat & total halaman, TIDAK dikonversi/digabung satu sama
/// lain — lihat [_kelompokkanSetoranPerBulan] untuk alasan desainnya)
/// supaya ustadz bisa melihat progres bulanan tanpa menghitung manual
/// dari daftar entri mentah.
///
/// Semua tab diimplementasikan di file ini juga (bukan file terpisah)
/// karena secara UI menempel sebagai salah satu tab, bukan halaman
/// berdiri sendiri — sesuai wireframe.
class _ProfileSoftCard extends StatelessWidget {
  const _ProfileSoftCard({required this.child, this.clipBehavior = Clip.none});

  final Widget child;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
        boxShadow: AppSurfaces.raisedShadows,
      ),
      child: Card(elevation: 0, clipBehavior: clipBehavior, child: child),
    );
  }
}

Widget _softProfileFieldIcon(IconData icon) {
  return SizedBox(
    width: 48,
    height: 48,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.primary.withAlpha(18),
          shape: BoxShape.circle,
          boxShadow: AppSurfaces.compactRaisedShadows,
        ),
        child: Icon(icon, color: AppColors.primary, size: 20),
      ),
    ),
  );
}

Widget _softProfileActionIcon(
  IconData icon, {
  Color color = AppColors.textSecondary,
}) {
  return Container(
    width: 32,
    height: 32,
    decoration: BoxDecoration(
      color: color.withAlpha(18),
      shape: BoxShape.circle,
      boxShadow: AppSurfaces.compactRaisedShadows,
    ),
    child: Icon(icon, color: color, size: 18),
  );
}

Widget _softProfileHeaderIcon(IconData icon) {
  return Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.16),
      shape: BoxShape.circle,
      boxShadow: const [
        BoxShadow(
          color: Color(0x26000000),
          offset: Offset(2, 3),
          blurRadius: 8,
          spreadRadius: -2,
        ),
      ],
    ),
    child: Icon(icon, color: Colors.white, size: 20),
  );
}

class ProfilSantriScreen extends StatefulWidget {
  const ProfilSantriScreen({
    super.key,
    required this.santri,
    required this.halaqohNama,
    required this.halaqohId,
  });

  final SantriData santri;

  /// Nama halaqoh, dipakai sebagai konteks tampilan (mis. di kartu share
  /// nanti) — diteruskan dari layar sebelumnya supaya tidak perlu query
  /// ulang.
  final String halaqohNama;

  /// Dipakai untuk lookup nama pencatat (lihat [_RiwayatGabunganTab]) —
  /// supaya kartu riwayat setoran menampilkan "oleh: (nama pencatat)"
  /// bukan id mentah.
  final String halaqohId;

  @override
  State<ProfilSantriScreen> createState() => _ProfilSantriScreenState();
}

class _ProfilSantriScreenState extends State<ProfilSantriScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // Header (avatar, nama, kelas, no WA) ikut stream ini, bukan cuma
  // pakai widget.santri statis — supaya setelah Edit Profil tersimpan,
  // header langsung menampilkan data terbaru tanpa perlu keluar-masuk
  // layar. widget.santri tetap dipakai sebagai data awal (sebelum
  // stream pertama kali emit) dan untuk field yang tidak berubah (id).
  late Stream<SantriData?> _santriStream;

  @override
  void initState() {
    super.initState();
    // length: 3 — Riwayat, Pencapaian, Rekap (lihat TabBar/TabBarView di
    // build()). Harus selalu sinkron dengan jumlah Tab() di TabBar dan
    // jumlah children di TabBarView, kalau tidak TabController melempar
    // assertion error saat animasi swipe mengakses index tab yang tidak
    // ada.
    _tabController = TabController(length: 3, vsync: this);
    _santriStream = context.read<SantriProvider>().streamById(widget.santri.id);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _bukaFormTambahSetoran() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FormSetoranScreen(
          santri: widget.santri,
          halaqohNama: widget.halaqohNama,
        ),
      ),
    );
  }

  void _bukaFormCatatUjian() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FormCatatUjianSheet(
        santri: widget.santri,
        halaqohId: widget.halaqohId,
      ),
    );
  }

  /// Tanya jenis rekap dulu lewat [showRekapPilihanSheet] (Ziyadah /
  /// Murojaah / Semua) — sama pola dengan FAB Rekap di Home dan
  /// Daftar Santri, supaya alur "rekap 1 santri" dari Profil Santri
  /// tidak lagi berbeda sendiri (sebelumnya langsung membuka rekap
  /// gabungan tanpa pilihan). Sheet ditutup tanpa memilih (swipe-down
  /// / tap luar) → `null` → batal, tidak membuka layar rekap.
  Future<void> _bukaRekapKertas() async {
    final mode = await showRekapPilihanSheet(context);
    if (mode == null || !mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RekapKertasSantriScreen(
          santri: widget.santri,
          halaqohNama: widget.halaqohNama,
          mode: mode,
        ),
      ),
    );
  }

  void _bukaEditProfilSheet(SantriData santriTerkini) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EditProfilSantriSheet(santri: santriTerkini),
    );
  }

  void _bukaLiburPersonalSheet(SantriData santriTerkini) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _LiburPersonalSheet(
        santri: santriTerkini,
        halaqohId: widget.halaqohId,
      ),
    );
  }

  Future<void> _konfirmasiArsipkanSantri(SantriData santri) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Arsipkan Santri?'),
        content: Text(
          '"${santri.nama}" akan disembunyikan dari daftar (mis. karena '
          'lulus/pindah). Riwayat setoran tetap tersimpan dan tidak hilang.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Arsipkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<SantriProvider>().arsipkanSantri(santri.id);
      if (!mounted) return;
      // Santri yang baru diarsipkan tidak lagi relevan ditampilkan di
      // sini (profil ini dibuka dari daftar santri AKTIF) — kembali ke
      // daftar, sama seperti pola arsip di DaftarSantriScreen tapi
      // ditambah keluar dari profil karena profil ini sekarang basi.
      navigator.pop();
      AppSnackBar.success(
        context,
        '"${santri.nama}" diarsipkan.',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  /// Hapus santri dari Profil Santri — TIDAK mensyaratkan santri
  /// diarsipkan dulu (beda dari alur tab Terarsip di DaftarSantriScreen).
  /// Sejak fitur Sampah: ini BUKAN hapus permanen instan lagi — santri
  /// dipindah ke Sampah dan bisa dipulihkan dalam 30 hari sebelum
  /// auto-purge. Riwayat setoran TIDAK ikut terhapus di sini (baru ikut
  /// CASCADE saat purge sungguhan — lihat
  /// [SantriRepository.pindahkanKeSampah]). Foto profil juga SENGAJA
  /// tidak dihapus di sini — [PhotoStorageHelper.hapusFotoSantri] baru
  /// dipanggil saat purge sungguhan, supaya foto masih ada kalau santri
  /// dipulihkan dari Sampah.
  Future<void> _konfirmasiHapusSantri(SantriData santri) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Santri?'),
        content: Text(
          '"${santri.nama}" akan dipindah ke Sampah dan dihapus permanen '
          'dalam 30 hari. Sebelum itu, kamu masih bisa memulihkannya '
          'lewat halaman Sampah di Pengaturan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<SantriProvider>().pindahkanKeSampah(santri.id);
      if (!mounted) return;
      // Profil ini sekarang basi (santrinya sudah masuk Sampah) — keluar
      // dulu, sama seperti pola arsip di atas.
      navigator.pop();
      AppSnackBar.success(
        context,
        '"${santri.nama}" dipindah ke Sampah.',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  Future<void> _showPindahHalaqohDialog(SantriData santri) async {
    final halaqohProvider = context.read<HalaqohProvider>();
    final halaqohTujuan = await showDialog<HalaqohData>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Pindahkan "${santri.nama}"'),
        content: SizedBox(
          width: double.maxFinite,
          child: StreamBuilder<List<HalaqohData>>(
            stream: halaqohProvider.streamActiveHalaqoh(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SizedBox(
                  height: 80,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final pilihan = (snapshot.data ?? const <HalaqohData>[])
                  .where((h) => h.id != widget.halaqohId)
                  .toList();
              if (pilihan.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Tidak ada halaqoh aktif lain untuk dipilih sebagai '
                    'tujuan.',
                  ),
                );
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < pilihan.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        pilihan[i].nama,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: (pilihan[i].pondok ?? '').isNotEmpty
                          ? Text(
                              pilihan[i].pondok!,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            )
                          : null,
                      onTap: () => Navigator.of(dialogContext).pop(pilihan[i]),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
        ],
      ),
    );
    if (halaqohTujuan == null || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Pindah'),
        content: Text(
          '"${santri.nama}" akan dipindahkan ke "${halaqohTujuan.nama}". '
          'Seluruh riwayat setoran ikut pindah, sehingga rekap grup di '
          'halaqoh baru akan mencakup riwayat lama santri ini juga.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Pindahkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<SantriProvider>().pindahkanSantri(
        santriId: santri.id,
        halaqohIdBaru: halaqohTujuan.id,
      );
      if (!mounted) return;
      // Sama seperti arsip: profil ini dibuka dalam konteks halaqoh
      // lama, jadi begitu santri pindah, konteksnya sudah tidak valid
      // lagi — kembali ke daftar santri halaqoh lama.
      navigator.pop();
      AppSnackBar.success(
        context,
        '"${santri.nama}" dipindahkan ke "${halaqohTujuan.nama}".',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            SliverAppBar(
              pinned: true,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              expandedHeight: 176,
              // Back button dipindah jadi bagian layout manual di
              // flexibleSpace (lihat IconButton "Kembali" di bawah),
              // BUKAN dibiarkan auto-generated Flutter — auto-generated
              // diposisikan dalam ruang kToolbarHeight standar (56px)
              // sehingga tidak sejajar dengan avatar+nama yang
              // ditata manual dengan padding sendiri, membuatnya
              // terlihat "melayang" terpisah dari konten header.
              automaticallyImplyLeading: false,
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  color: AppColors.primary,
                  // SafeArea (bukan padding-top angka tetap) supaya
                  // konten header tidak ketimpa status bar/notch —
                  // tinggi status bar beda-beda tiap device, angka
                  // tetap sebelumnya pas di sebagian device tapi
                  // kepotong di device dengan status bar lebih tinggi.
                  // bottom: false karena TabBar (bottom SliverAppBar)
                  // sudah di luar Container ini, tidak butuh inset
                  // bawah di sini.
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: _softProfileHeaderIcon(Icons.arrow_back),
                            tooltip: 'Kembali',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Padding(
                            padding: const EdgeInsets.only(left: 4),
                            // StreamBuilder di sini (bukan cuma pakai
                            // widget.santri statis) — supaya begitu Edit
                            // Profil tersimpan, nama/kelas/WA/foto di
                            // header ini langsung ter-update tanpa perlu
                            // keluar-masuk layar. widget.santri dipakai
                            // sebagai initialData (tampilan sebelum
                            // stream pertama kali emit) supaya header
                            // tidak sempat kosong.
                            child: StreamBuilder<SantriData?>(
                              stream: _santriStream,
                              initialData: widget.santri,
                              builder: (context, snapshot) {
                                final santri = snapshot.data ?? widget.santri;
                                final initialHuruf = santri.nama.isNotEmpty
                                    ? santri.nama[0].toUpperCase()
                                    : '?';
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    // Fase D (Audit Motion & UX): Hero
                                    // dengan tag yang sama persis dengan
                                    // avatar di list tile
                                    // DaftarSantriScreen (kedua tab,
                                    // aktif & terarsip) — supaya
                                    // foto/inisial santri terlihat
                                    // "terbang" dari list ke header
                                    // profil ini alih-alih muncul instan
                                    // di lokasi baru. Tag dikunci ke
                                    // santri.id (bukan index list)
                                    // supaya tetap valid dan stabil
                                    // meski daftar difilter/di-reorder
                                    // oleh pencarian.
                                    Hero(
                                      tag: 'santri-foto-${santri.id}',
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(
                                                alpha: 0.18,
                                              ),
                                              offset: const Offset(2, 5),
                                              blurRadius: 12,
                                            ),
                                            BoxShadow(
                                              color: Colors.white.withValues(
                                                alpha: 0.12,
                                              ),
                                              offset: const Offset(-1, -1),
                                              blurRadius: 4,
                                            ),
                                          ],
                                        ),
                                        child: CircleAvatar(
                                          radius: 28,
                                          backgroundColor: Colors.white24,
                                          // Foto santri adalah file di
                                          // filesystem device (disalin ke
                                          // folder aplikasi sendiri saat
                                          // dipilih — lihat
                                          // PhotoStorageHelper), bukan
                                          // asset bundel aplikasi, jadi
                                          // harus FileImage, bukan
                                          // AssetImage. Pengecekan
                                          // existsSync sengaja dilakukan
                                          // (bukan asumsi file selalu ada)
                                          // supaya kalau file hilang
                                          // karena alasan apa pun,
                                          // tampilan jatuh ke inisial
                                          // alih-alih crash.
                                          backgroundImage:
                                              santri.fotoPath != null &&
                                                  File(
                                                    santri.fotoPath!,
                                                  ).existsSync()
                                              ? FileImage(
                                                  File(santri.fotoPath!),
                                                )
                                              : null,
                                          child:
                                              santri.fotoPath == null ||
                                                  !File(
                                                    santri.fotoPath!,
                                                  ).existsSync()
                                              ? Text(
                                                  initialHuruf,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 20,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                )
                                              : null,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            santri.nama,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            (santri.kelas ?? '').trim().isEmpty
                                                ? widget.halaqohNama
                                                : '${santri.kelas} · ${widget.halaqohNama}',
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 13,
                                            ),
                                          ),
                                          if ((santri.noWaWali ?? '')
                                              .trim()
                                              .isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                const Icon(
                                                  Icons.phone_iphone,
                                                  size: 14,
                                                  color: Colors.white70,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  santri.noWaWali!,
                                                  style: const TextStyle(
                                                    color: Colors.white70,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    // Rekap Kertas + menu titik-tiga
                                    // (Edit Profil, Pindah Halaqoh,
                                    // Arsip) diturunkan ke sini —
                                    // sejajar dengan avatar+nama, bukan
                                    // di actions SliverAppBar (yang
                                    // posisinya terpisah jauh dari
                                    // identitas santri yang sedang
                                    // dilihat). Row induk memakai
                                    // crossAxisAlignment.center supaya
                                    // kedua ikon ini rata tengah
                                    // terhadap avatar 56px, bukan rata
                                    // atas seperti kolom nama.
                                    IconButton(
                                      onPressed: _bukaRekapKertas,
                                      icon: _softProfileHeaderIcon(
                                        Icons.description_outlined,
                                      ),
                                      tooltip: 'Rekap Kertas',
                                    ),
                                    PopupMenuButton<void>(
                                      tooltip: 'Opsi santri',
                                      icon: _softProfileHeaderIcon(
                                        Icons.more_vert,
                                      ),
                                      itemBuilder: (context) => [
                                        PopupMenuItem<void>(
                                          onTap: () =>
                                              _bukaEditProfilSheet(santri),
                                          child: const Row(
                                            children: [
                                              Icon(
                                                Icons.edit_outlined,
                                                size: 18,
                                                color: AppColors.primary,
                                              ),
                                              SizedBox(width: 10),
                                              Text('Edit Profil'),
                                            ],
                                          ),
                                        ),
                                        PopupMenuItem<void>(
                                          onTap: () =>
                                              _bukaLiburPersonalSheet(santri),
                                          child: const Row(
                                            children: [
                                              Icon(
                                                Icons.event_busy_outlined,
                                                size: 18,
                                                color: AppColors.primary,
                                              ),
                                              SizedBox(width: 10),
                                              Text('Libur Santri'),
                                            ],
                                          ),
                                        ),
                                        PopupMenuItem<void>(
                                          onTap: () =>
                                              _showPindahHalaqohDialog(santri),
                                          child: const Row(
                                            children: [
                                              Icon(
                                                Icons.move_down_outlined,
                                                size: 18,
                                                color: AppColors.primary,
                                              ),
                                              SizedBox(width: 10),
                                              Text('Pindah Halaqoh'),
                                            ],
                                          ),
                                        ),
                                        PopupMenuItem<void>(
                                          onTap: () =>
                                              _konfirmasiArsipkanSantri(santri),
                                          child: const Row(
                                            children: [
                                              Icon(
                                                Icons.archive_outlined,
                                                size: 18,
                                                color: AppColors.textSecondary,
                                              ),
                                              SizedBox(width: 10),
                                              Text('Arsip'),
                                            ],
                                          ),
                                        ),
                                        PopupMenuItem<void>(
                                          onTap: () =>
                                              _konfirmasiHapusSantri(
                                                santri,
                                              ),
                                          child: const Row(
                                            children: [
                                              Icon(
                                                Icons.delete_outline,
                                                size: 18,
                                                color: Colors.red,
                                              ),
                                              SizedBox(width: 10),
                                              Text(
                                                'Hapus',
                                                style: TextStyle(
                                                  color: Colors.red,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              bottom: TabBar(
                controller: _tabController,
                indicatorColor: AppColors.accent,
                indicatorWeight: 3,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white60,
                tabs: const [
                  Tab(text: 'Riwayat'),
                  Tab(text: 'Pencapaian'),
                  Tab(text: 'Rekap'),
                ],
              ),
            ),
          ];
        },
        body: TabBarView(
          controller: _tabController,
          children: [
            _RiwayatGabunganTab(
              santriId: widget.santri.id,
              halaqohId: widget.halaqohId,
            ),
            _PencapaianTab(
              santri: widget.santri,
              halaqohId: widget.halaqohId,
              halaqohNama: widget.halaqohNama,
            ),
            _RekapTab(santriId: widget.santri.id),
          ],
        ),
      ),
      floatingActionButton: AnimatedBuilder(
        animation: _tabController.animation!,
        builder: (context, _) {
          // .animation!.value bergerak kontinu mengikuti posisi jari saat
          // swipe (mis. 0.35 di tengah gesture) — beda dari .index yang
          // cuma melompat 0/1 setelah swipe selesai. round() di sini
          // membuat FAB berganti bentuk tepat di titik tengah swipe,
          // sinkron dengan momen TabBarView menyeberang ke halaman
          // berikutnya, bukan menunggu gesture benar-benar berhenti.
          // Index tab: 0 = Riwayat, 1 = Pencapaian, 2 = Rekap. Rekap
          // tidak menampilkan FAB sama sekali — tab ini murni ringkasan
          // baca (agregat bulanan), tidak punya alur input sendiri,
          // jadi tidak ada aksi utama yang masuk akal untuk di-FAB-kan
          // di sini. Untuk menambah setoran/ujian, pencatat berpindah
          // ke tab Riwayat atau Pencapaian terlebih dahulu.
          final indexTab = _tabController.animation!.value.round();
          if (indexTab == 2) return const SizedBox.shrink();
          final tabPencapaian = indexTab == 1;
          return tabPencapaian
              ? FloatingActionButton(
                  key: const ValueKey('fab-catat-ujian'),
                  onPressed: _bukaFormCatatUjian,
                  tooltip: 'Catat Ujian',
                  child: const Icon(Icons.add_task_outlined),
                )
              : FloatingActionButton(
                  key: const ValueKey('fab-tambah-setoran'),
                  onPressed: _bukaFormTambahSetoran,
                  child: const Icon(Icons.add),
                );
        },
      ),
    );
  }
}

/// Satu kelompok aktivitas dalam satu hari — gabungan entri setoran
/// (ziyadah dan/atau murojaah) dan catatan kehadiran pada tanggal yang
/// sama, dipakai [_KartuHari] untuk menampilkan satu kartu per tanggal
/// alih-alih satu kartu per entri (lihat [_RiwayatGabunganTab]).
class _ItemHari {
  _ItemHari({required this.tanggal}) : setoran = [], kehadiran = [];

  /// Awal hari (00:00) dalam Unix timestamp detik — dipakai sebagai
  /// key pengelompokan, bukan timestamp asli tiap entri, supaya entri
  /// dengan jam berbeda di hari yang sama tetap masuk grup yang sama.
  final int tanggal;
  final List<SetoranEntryData> setoran;
  final List<KehadiranData> kehadiran;

  int get jumlahZiyadah => setoran.where((e) => e.jenis == 'ziyadah').length;
  int get jumlahMurojaah => setoran.where((e) => e.jenis == 'murojaah').length;

  /// Ringkasan singkat untuk header kartu collapsed, mis.
  /// "Ziyadah 2 • Murojaah 1" atau "Izin" kalau cuma ada kehadiran.
  String get ringkasan {
    final bagian = <String>[];
    if (jumlahZiyadah > 0) bagian.add('Ziyadah $jumlahZiyadah');
    if (jumlahMurojaah > 0) bagian.add('Murojaah $jumlahMurojaah');
    if (kehadiran.isNotEmpty) {
      // Biasanya cuma satu catatan kehadiran per santri per hari,
      // tapi kalau lebih (mis. dikoreksi ulang), tampilkan labelnya
      // semua supaya tidak menyembunyikan info.
      bagian.addAll(
        kehadiran.map((k) => statusKehadiranFromValue(k.status).label),
      );
    }
    return bagian.join(' • ');
  }
}

/// Kelompokkan entri setoran dan kehadiran jadi satu list [_ItemHari]
/// per tanggal, terbaru dulu — dipakai [_RiwayatGabunganTab] setelah
/// kedua stream (setoran & kehadiran) sama-sama termuat.
List<_ItemHari> _kelompokkanPerHari(
  List<SetoranEntryData> setoran,
  List<KehadiranData> kehadiran,
) {
  final map = <int, _ItemHari>{};

  // Pakai AppTimestamp.awalHari (basis kalender jam LOKAL), BUKAN
  // pembagian mentah (tanggal ~/ 86400) * 86400 — pembagian mentah
  // itu membagi berdasarkan epoch UTC, padahal timestamp yang
  // tersimpan dihitung dari tengah malam waktu LOKAL (lihat
  // AppTimestamp.fromDateTime). Untuk device di zona UTC+ (mis. WIB,
  // UTC+7), tengah malam lokal sebenarnya beberapa jam SEBELUM tengah
  // malam UTC hari yang sama, sehingga pembagian mentah membulatkan
  // ke hari sebelumnya — entri yang dicatat untuk tanggal 23 malah
  // masuk grup 22. Lihat juga bug yang sama harus dihindari di
  // tempat lain yang mengelompokkan/membandingkan tanggal kalender.
  for (final entry in setoran) {
    final awalHari = AppTimestamp.awalHari(
      AppTimestamp.toDateTime(entry.tanggal),
    );
    map
        .putIfAbsent(awalHari, () => _ItemHari(tanggal: awalHari))
        .setoran
        .add(entry);
  }
  for (final entry in kehadiran) {
    final awalHari = AppTimestamp.awalHari(
      AppTimestamp.toDateTime(entry.tanggal),
    );
    map
        .putIfAbsent(awalHari, () => _ItemHari(tanggal: awalHari))
        .kehadiran
        .add(entry);
  }

  final hasil = map.values.toList()
    ..sort((a, b) => b.tanggal.compareTo(a.tanggal));
  return hasil;
}

/// Satu bulan kalender dalam tab Riwayat — sekumpulan [_ItemHari] yang
/// jatuh di bulan yang sama, plus ringkasan hadir/absen/libur bulan itu
/// (ditampilkan di [_HeaderBulan]). [jumlahLibur] sengaja mutable (bukan
/// dihitung dari [hariList] seperti [jumlahHadir]/[jumlahAbsen]) karena
/// bersumber dari tabel Libur yang di-query terpisah setelah bulan
/// dikelompokkan — lihat [_RiwayatGabunganTabState._mutakhirkanJumlahLibur].
class _ItemBulan {
  _ItemBulan({
    required this.tahun,
    required this.bulan,
    required this.hariList,
  });

  final int tahun;
  final int bulan;
  final List<_ItemHari> hariList;

  /// Diisi 0 sampai stream libur untuk bulan ini selesai dimuat —
  /// lihat [_RiwayatGabunganTabState].
  int jumlahLibur = 0;

  /// Hari dengan minimal satu entri setoran (ziyadah dan/atau murojaah).
  int get jumlahHadir => hariList.where((h) => h.setoran.isNotEmpty).length;

  /// Hari dengan minimal satu entri kehadiran (izin/sakit/alpa —
  /// digabung jadi satu angka, tidak dipecah per status).
  int get jumlahAbsen => hariList.where((h) => h.kehadiran.isNotEmpty).length;

  /// Key unik bulan (tahun*12+bulan) — dipakai sebagai identitas
  /// pengelompokan, query rentang libur, dan ValueKey widget supaya
  /// stabil dipakai ulang antar rebuild (sama alasan dengan
  /// ValueKey(item.tanggal) di [_KartuHari]).
  int get key => tahun * 12 + bulan;

  DateTime get awalBulan => DateTime(tahun, bulan);
  DateTime get akhirBulan => DateTime(tahun, bulan + 1, 0);
}

/// Kelompokkan [_ItemHari] (sudah terurut desc tanggal dari
/// [_kelompokkanPerHari]) jadi [_ItemBulan] per bulan kalender,
/// mempertahankan urutan desc (bulan terbaru dulu, dan di dalam
/// tiap bulan hari-nya juga tetap terbaru dulu).
List<_ItemBulan> _kelompokkanPerBulan(List<_ItemHari> hariList) {
  final map = <int, _ItemBulan>{};
  final urutanKey = <int>[];

  for (final hari in hariList) {
    final date = AppTimestamp.toDateTime(hari.tanggal);
    final key = date.year * 12 + date.month;
    final bulanExisting = map[key];
    if (bulanExisting == null) {
      map[key] = _ItemBulan(
        tahun: date.year,
        bulan: date.month,
        hariList: [hari],
      );
      urutanKey.add(key);
    } else {
      bulanExisting.hariList.add(hari);
    }
  }

  return [for (final key in urutanKey) map[key]!];
}

/// Riwayat gabungan satu santri — satu kartu per tanggal (bukan per
/// entri), collapsed by default. Ketuk kartu untuk melihat rincian
/// setoran (ziyadah/murojaah) dan/atau kehadiran hari itu. Hari tanpa
/// aktivitas sama sekali tidak ditampilkan (bukan dihitung mundur dari
/// kalender).
class _RiwayatGabunganTab extends StatefulWidget {
  const _RiwayatGabunganTab({required this.santriId, required this.halaqohId});

  final String santriId;
  final String halaqohId;

  @override
  State<_RiwayatGabunganTab> createState() => _RiwayatGabunganTabState();
}

class _RiwayatGabunganTabState extends State<_RiwayatGabunganTab> {
  // Di-cache di initState (bukan dibuat inline di build) — lihat catatan
  // di DaftarSantriScreen soal StreamBuilder yang kedip di dalam
  // TabBarView. Widget ini juga ada di dalam TabBarView (ProfilSantriScreen)
  // dan bisa di-rebuild oleh AnimatedBuilder FAB saat swipe tab, jadi
  // stream harus stabil identitasnya antar rebuild.
  late Stream<List<PencatatData>> _pencatatStream;
  late Stream<List<SetoranEntryData>> _setoranStream;
  late Stream<List<KehadiranData>> _kehadiranStream;

  // Libur (global + personal santri lain) di-stream per HALAQOH (bukan
  // per santri — tidak ada varian Stream yang scoped-santri, cuma
  // Future, lihat LiburRepository.getBySantriDalamRentang), difilter ke
  // global + personal SANTRI INI saja di memori lewat [_liburRelevan].
  // Dipakai untuk ringkasan "N libur" di [_HeaderBulan] — lihat diskusi
  // desain: libur personal + global digabung, dedupe per tanggal.
  late Stream<List<LiburData>> _liburStream;

  /// Bulan mana saja yang sedang expanded — key dari [_ItemBulan.key].
  /// Diisi ulang tiap kali daftar bulan berubah (lihat [_terapkanDefaultExpand]),
  /// bukan disimpan permanen — direset tiap kali tab ini dibuat ulang,
  /// sesuai keputusan desain (state collapse tidak persisten antar
  /// buka-tutup tab).
  final Set<int> _bulanTerbuka = {};
  bool _defaultExpandSudahDiterapkan = false;

  @override
  void initState() {
    super.initState();
    _subscribeStreams();
  }

  @override
  void didUpdateWidget(covariant _RiwayatGabunganTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.santriId != widget.santriId ||
        oldWidget.halaqohId != widget.halaqohId) {
      _subscribeStreams();
      _bulanTerbuka.clear();
      _defaultExpandSudahDiterapkan = false;
    }
  }

  void _subscribeStreams() {
    _pencatatStream = context.read<PencatatProvider>().streamByHalaqoh(
      widget.halaqohId,
    );
    _setoranStream = context.read<SetoranProvider>().streamBySantri(
      widget.santriId,
    );
    _kehadiranStream = context.read<KehadiranProvider>().streamBySantri(
      widget.santriId,
    );
    // Rentang lebar (1970 s.d. 10 tahun ke depan) supaya satu stream
    // saja sudah mencakup seluruh riwayat santri, tidak perlu
    // re-subscribe tiap kali rentang bulan yang perlu ditampilkan
    // bertambah panjang.
    _liburStream = context.read<LiburProvider>().streamByHalaqohDalamRentang(
      halaqohId: widget.halaqohId,
      dari: DateTime(1970),
      sampai: DateTime.now().add(const Duration(days: 3650)),
    );
  }

  /// Libur yang relevan untuk santri ini: global (santriId null) atau
  /// personal milik santri ini — sama seperti definisi
  /// LiburDao.getBySantriDalamRentang, cuma dihitung di memori di sini
  /// karena sumbernya Stream per-halaqoh (lihat komentar _liburStream).
  List<LiburData> _liburRelevan(List<LiburData> semuaLiburHalaqoh) {
    return semuaLiburHalaqoh
        .where((l) => l.santriId == null || l.santriId == widget.santriId)
        .toList();
  }

  /// Jumlah HARI unik (bukan jumlah baris Libur) dalam [awalBulan]..[akhirBulan]
  /// yang tercakup rentang libur mana pun di [liburRelevan]. Dedupe per
  /// hari diperlukan karena satu tanggal bisa tercakup lebih dari satu
  /// baris Libur (mis. libur global "Libur Jumat" bertumpuk dengan libur
  /// personal "Pulang kampung" di tanggal yang sama) — lihat keputusan
  /// desain: dedupe per tanggal, jangan dijumlah dobel.
  ///
  /// Menangani tipe=0 (rentang eksplisit) maupun tipe=1 (mingguan,
  /// termasuk personal — lihat _FormLiburPersonalInline yang sekarang
  /// juga bisa membuat libur mingguan per-santri). Untuk tipe=1, hanya
  /// tanggal yang weekday-nya cocok [LiburData.hariDalamMinggu] yang
  /// dihitung — sama prinsipnya dengan ekspansi di
  /// rekap_kertas.dart:_liburByTanggal, hanya di sini dihitung
  /// jumlahnya saja (bukan dibentuk jadi Map label).
  int _hitungHariLibur(
    List<LiburData> liburRelevan,
    DateTime awalBulan,
    DateTime akhirBulan,
  ) {
    final hariLibur = <int>{};
    final awalBulanTs = AppTimestamp.awalHari(awalBulan);
    final akhirBulanTs = AppTimestamp.awalHari(akhirBulan);

    for (final libur in liburRelevan) {
      if (libur.tipe == 1) {
        // Mingguan: tanggalSelesai null berarti tanpa batas akhir —
        // batasi ke akhirBulanTs supaya loop di bawah tetap terbatas.
        final selesaiMingguanRaw = libur.tanggalSelesai ?? akhirBulanTs;
        if (libur.tanggalMulai > akhirBulanTs ||
            selesaiMingguanRaw < awalBulanTs) {
          continue;
        }
        final mulaiEfektif = libur.tanggalMulai < awalBulanTs
            ? awalBulanTs
            : libur.tanggalMulai;
        final selesaiEfektif = selesaiMingguanRaw > akhirBulanTs
            ? akhirBulanTs
            : selesaiMingguanRaw;
        for (
          var ts = mulaiEfektif;
          ts <= selesaiEfektif;
          ts += const Duration(days: 1).inSeconds
        ) {
          if (AppTimestamp.toDateTime(ts).weekday != libur.hariDalamMinggu) {
            continue;
          }
          hariLibur.add(ts);
        }
        continue;
      }

      // tipe=0: rentang eksplisit, tanggalSelesai selalu terisi
      // (dijaga LiburRepository).
      final tanggalSelesaiRentang = libur.tanggalSelesai!;
      if (libur.tanggalMulai > akhirBulanTs ||
          tanggalSelesaiRentang < awalBulanTs) {
        continue; // Tidak overlap bulan ini sama sekali.
      }
      final mulaiEfektif = libur.tanggalMulai < awalBulanTs
          ? awalBulanTs
          : libur.tanggalMulai;
      final selesaiEfektif = tanggalSelesaiRentang > akhirBulanTs
          ? akhirBulanTs
          : tanggalSelesaiRentang;

      // Increment tetap 86400 detik (bukan lewat DateTime.add lalu
      // dikonversi ulang) aman di sini karena Indonesia tidak menganut
      // daylight saving time — setiap zona (WIB/WITA/WIT) punya offset
      // UTC tetap sepanjang tahun, jadi "tengah malam lokal + 1 hari"
      // selalu persis +86400 detik, tidak pernah bergeser 23/25 jam
      // seperti di negara ber-DST.
      for (
        var ts = mulaiEfektif;
        ts <= selesaiEfektif;
        ts += const Duration(days: 1).inSeconds
      ) {
        hariLibur.add(ts);
      }
    }
    return hariLibur.length;
  }

  /// Terapkan default expand (hanya bulan berjalan) SEKALI saat daftar
  /// bulan pertama kali termuat — dipanggil dari build, bukan initState,
  /// karena daftar bulan baru diketahui setelah stream Setoran/Kehadiran
  /// emit data pertama kali.
  void _terapkanDefaultExpand(List<_ItemBulan> bulanList) {
    if (_defaultExpandSudahDiterapkan) return;
    final now = DateTime.now();
    final keyBulanIni = now.year * 12 + now.month;
    if (bulanList.any((b) => b.key == keyBulanIni)) {
      _bulanTerbuka.add(keyBulanIni);
    } else if (bulanList.isNotEmpty) {
      // Santri tidak ada aktivitas bulan ini — buka bulan teratas
      // (paling baru) supaya tab tidak terlihat kosong total saat
      // pertama dibuka.
      _bulanTerbuka.add(bulanList.first.key);
    }
    _defaultExpandSudahDiterapkan = true;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<PencatatData>>(
      stream: _pencatatStream,
      builder: (context, pencatatSnapshot) {
        final namaPencatat = <String, String>{
          for (final p in pencatatSnapshot.data ?? const <PencatatData>[])
            p.id: p.nama,
        };

        return StreamBuilder<List<SetoranEntryData>>(
          stream: _setoranStream,
          builder: (context, setoranSnapshot) {
            return StreamBuilder<List<KehadiranData>>(
              stream: _kehadiranStream,
              builder: (context, kehadiranSnapshot) {
                final sedangMemuat =
                    setoranSnapshot.connectionState ==
                        ConnectionState.waiting ||
                    kehadiranSnapshot.connectionState ==
                        ConnectionState.waiting;
                if (sedangMemuat) {
                  return const RiwayatListSkeleton();
                }

                final hariList = _kelompokkanPerHari(
                  setoranSnapshot.data ?? const [],
                  kehadiranSnapshot.data ?? const [],
                );

                if (hariList.isEmpty) {
                  return const _EmptyRiwayat();
                }

                final bulanList = _kelompokkanPerBulan(hariList);
                _terapkanDefaultExpand(bulanList);

                // Stream libur dibungkus StreamBuilder terpisah di
                // lapisan paling dalam — data hadir/absen (dari Setoran
                // & Kehadiran) sudah cukup untuk merender list, jadi
                // libur yang masih memuat tidak perlu memblokir seluruh
                // tab dengan skeleton (cukup tampilkan "0 libur"
                // sesaat sebelum stream ini emit).
                return StreamBuilder<List<LiburData>>(
                  stream: _liburStream,
                  builder: (context, liburSnapshot) {
                    final liburRelevan = _liburRelevan(
                      liburSnapshot.data ?? const [],
                    );
                    for (final bulan in bulanList) {
                      bulan.jumlahLibur = _hitungHariLibur(
                        liburRelevan,
                        bulan.awalBulan,
                        bulan.akhirBulan,
                      );
                    }

                    return CustomScrollView(
                      slivers: [
                        const SliverPadding(padding: EdgeInsets.only(top: 16)),
                        for (
                          var indexBulan = 0;
                          indexBulan < bulanList.length;
                          indexBulan++
                        )
                          // Dibungkus SliverMainAxisGroup (bukan sliver
                          // lepas langsung di CustomScrollView) — tanpa
                          // ini, SETIAP SliverPersistentHeader(pinned:
                          // true) di seluruh list akan menumpuk
                          // permanen di atas begitu terlewati scroll
                          // (perilaku default banyak pinned header
                          // dalam satu sliver list yang sama), sehingga
                          // makin ke bawah makin banyak header bulan
                          // lama menumpuk. SliverMainAxisGroup membuat
                          // header hanya pinned SELAMA grup bulan itu
                          // (header+isinya) masih dalam jangkauan
                          // viewport — begitu grup itu lewat sepenuhnya,
                          // header-nya ikut discroll keluar dan
                          // digantikan header bulan berikutnya.
                          SliverMainAxisGroup(
                            slivers: _buildSliverBulan(
                              bulan: bulanList[indexBulan],
                              namaPencatat: namaPencatat,
                            ),
                          ),
                        const SliverPadding(
                          padding: EdgeInsets.only(bottom: 96),
                        ),
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  /// Bangun sepasang sliver untuk satu bulan: header sticky
  /// ([_HeaderBulan], selalu terlihat) diikuti daftar [_KartuHari]
  /// bulan itu (hanya dirender kalau bulan sedang terbuka — lihat
  /// [_bulanTerbuka]).
  List<Widget> _buildSliverBulan({
    required _ItemBulan bulan,
    required Map<String, String> namaPencatat,
  }) {
    final terbuka = _bulanTerbuka.contains(bulan.key);

    return [
      SliverPersistentHeader(
        pinned: true,
        delegate: _HeaderBulanDelegate(
          bulan: bulan,
          terbuka: terbuka,
          onTap: () => setState(() {
            if (terbuka) {
              _bulanTerbuka.remove(bulan.key);
            } else {
              _bulanTerbuka.add(bulan.key);
            }
          }),
        ),
      ),
      if (terbuka)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          sliver: SliverList.separated(
            itemCount: bulan.hariList.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, indexHari) {
              final item = bulan.hariList[indexHari];
              return StaggeredListItem(
                // Fase E — QA Motion: tanpa key, saat stream emit ulang
                // dengan urutan tanggal bergeser (entri baru menyisip
                // di tengah), Flutter mencocokkan widget berdasarkan
                // posisi index, bukan identitas tanggal — State
                // _terbuka milik kartu tanggal X bisa tertukar ke
                // kartu tanggal Y yang menempati index sama, dan
                // animasi entrance StaggeredListItem ikut terpicu
                // ulang untuk kartu-kartu di bawah titik penyisipan.
                // ValueKey berbasis tanggal (unik per hari) memastikan
                // Flutter mengaitkan State ke kartu tanggal yang benar,
                // apa pun posisinya di list. `index: indexHari` sengaja
                // dimulai ulang dari 0 tiap bulan (bukan index global
                // gabungan semua bulan) — SliverList bulan ini baru
                // dirender saat bulan di-tap terbuka, jadi stagger
                // entrance yang mulai dari awal lagi terasa wajar
                // (pengguna baru saja memicu munculnya blok ini).
                key: ValueKey(item.tanggal),
                index: indexHari,
                child: _KartuHari(item: item, namaPencatat: namaPencatat),
              );
            },
          ),
        )
      else
        // Bulan collapsed: tanpa SliverPadding vertikal di atas (tidak
        // ada isi), tetap beri jarak kecil ke header bulan berikutnya
        // supaya deretan header collapsed tidak terlihat menyatu jadi
        // satu blok tanpa batas.
        const SliverPadding(padding: EdgeInsets.only(bottom: 8)),
    ];
  }
}

/// Label bulan dalam Bahasa Indonesia, mis. "Juli 2026" — dipakai
/// [_HeaderBulan].
String _labelBulan(int tahun, int bulan) {
  const namaBulan = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  return '${namaBulan[bulan - 1]} $tahun';
}

/// SliverPersistentHeader delegate untuk header bulan sticky —
/// tinggi tetap (tidak ikut AnimatedSize seperti [_KartuHari], karena
/// sliver header perlu tinggi yang bisa dihitung dari awal oleh
/// CustomScrollView; expand/collapse ISI bulan ditangani lewat
/// SliverList yang muncul/hilang di bawahnya, bukan lewat animasi
/// tinggi header itu sendiri).
class _HeaderBulanDelegate extends SliverPersistentHeaderDelegate {
  _HeaderBulanDelegate({
    required this.bulan,
    required this.terbuka,
    required this.onTap,
  });

  final _ItemBulan bulan;
  final bool terbuka;
  final VoidCallback onTap;

  static const _tinggi = 56.0;

  @override
  double get minExtent => _tinggi;

  @override
  double get maxExtent => _tinggi;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return _HeaderBulan(bulan: bulan, terbuka: terbuka, onTap: onTap);
  }

  @override
  bool shouldRebuild(covariant _HeaderBulanDelegate oldDelegate) {
    return oldDelegate.bulan.jumlahHadir != bulan.jumlahHadir ||
        oldDelegate.bulan.jumlahAbsen != bulan.jumlahAbsen ||
        oldDelegate.bulan.jumlahLibur != bulan.jumlahLibur ||
        oldDelegate.terbuka != terbuka;
  }
}

/// Tampilan header bulan: label bulan + ringkasan hadir/absen/libur +
/// chevron collapse — gaya visual konsisten dengan [_KartuHari]
/// (Card + InkWell + AnimatedRotation), supaya terasa satu sistem.
class _HeaderBulan extends StatelessWidget {
  const _HeaderBulan({
    required this.bulan,
    required this.terbuka,
    required this.onTap,
  });

  final _ItemBulan bulan;
  final bool terbuka;
  final VoidCallback onTap;

  String get _ringkasan {
    final bagian = <String>[
      '${bulan.jumlahHadir} hadir',
      '${bulan.jumlahAbsen} absen',
    ];
    if (bulan.jumlahLibur > 0) {
      bagian.add('${bulan.jumlahLibur} libur');
    }
    return bagian.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: Material(
        color: AppColors.background,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              // Latar hijau primary sangat samar (bukan putih polos
              // seperti _KartuHari) + border kiri tebal warna primary —
              // dua aksen minimal ini cukup membuat header terasa
              // "level berbeda" dari kartu hari di bawahnya tanpa
              // menambah elemen baru (ikon, dsb) atau memakai warna
              // solid penuh yang terlalu berat/mencolok.
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
              boxShadow: AppSurfaces.compactRaisedShadows,
              border: const Border(
                left: BorderSide(color: AppColors.primary, width: 3),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Text(
                        _labelBulan(bulan.tahun, bulan.bulan),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: AppColors.primary,
                        ),
                      ),
                      const Text(
                        ' · ',
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          _ringkasan,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: terbuka ? 0.5 : 0,
                  duration: AppMotion.fast,
                  curve: AppMotion.easeOut,
                  child: const Icon(
                    Icons.expand_more,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Kartu satu tanggal, collapsed by default — ketuk untuk melihat
/// rincian setoran dan/atau kehadiran hari itu tanpa berpindah layar.
class _KartuHari extends StatefulWidget {
  const _KartuHari({required this.item, required this.namaPencatat});

  final _ItemHari item;
  final Map<String, String> namaPencatat;

  @override
  State<_KartuHari> createState() => _KartuHariState();
}

class _KartuHariState extends State<_KartuHari> {
  bool _terbuka = false;

  Future<void> _konfirmasiHapusSetoran(
    BuildContext context,
    SetoranEntryData entry,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Setoran?'),
        content: const Text(
          'Catatan setoran ini akan dihapus permanen dan tidak bisa '
          'dikembalikan. Gunakan ini kalau ada kesalahan input.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.warning),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<SetoranProvider>().hapusSetoran(entry.id);
      if (!context.mounted) return;
      AppSnackBar.success(context, 'Setoran dihapus.', messenger: messenger);
    } on Exception catch (error) {
      if (!context.mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  Future<void> _konfirmasiHapusKehadiran(
    BuildContext context,
    KehadiranData entry,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Kehadiran?'),
        content: const Text(
          'Catatan kehadiran ini akan dihapus permanen dan tidak bisa '
          'dikembalikan. Gunakan ini kalau ada kesalahan input.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.warning),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<KehadiranProvider>().hapusKehadiran(entry.id);
      if (!context.mounted) return;
      AppSnackBar.success(context, 'Kehadiran dihapus.', messenger: messenger);
    } on Exception catch (error) {
      if (!context.mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  Future<void> _bukaEditKehadiranSheet(
    BuildContext context,
    KehadiranData entry,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _EditKehadiranSheet(entry: entry),
    );
  }

  String get _tanggalFormatted {
    final date = AppTimestamp.toDateTime(widget.item.tanggal);
    const bulan = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${date.day} ${bulan[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;

    return _ProfileSoftCard(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _terbuka = !_terbuka),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _tanggalFormatted,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.ringkasan,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Fase D — Temuan 3 (Critical): sebelumnya ikon
                  // expand_more/expand_less ditukar instan lewat
                  // ternary tanpa transisi. AnimatedRotation membuat
                  // chevron berputar 180° mengikuti _terbuka — satu
                  // ikon yang diputar, bukan dua ikon yang saling
                  // tukar seketika.
                  AnimatedRotation(
                    turns: _terbuka ? 0.5 : 0,
                    duration: AppMotion.fast,
                    curve: AppMotion.easeOut,
                    child: const Icon(
                      Icons.expand_more,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Fase D — Temuan 3 (Critical): sebelumnya "if (_terbuka)
          // Padding(...)" langsung di Column membuat rincian
          // setoran/kehadiran muncul-hilang dalam satu frame begitu
          // _terbuka berubah — ini interaksi paling sering disentuh
          // pencatat (buka riwayat tiap santri, tiap hari), jadi
          // potongan instan terasa paling "patah" dibanding bagian
          // lain aplikasi. AnimatedSize membuat Card berubah tinggi
          // secara mulus; child tetap ternary (bukan selalu dirender
          // dengan Visibility) supaya konten yang collapsed tidak ikut
          // membangun widget tree-nya sia-sia.
          AnimatedSize(
            duration: AppMotion.normal,
            curve: AppMotion.easeInOut,
            alignment: Alignment.topCenter,
            child: _terbuka
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(
                      children: [
                        for (final entry in item.setoran) ...[
                          _SetoranEntryCard(
                            entry: entry,
                            namaPencatat: widget
                                .namaPencatat[entry.dicatatOlehPencatatId],
                            tampilkanTanggal: false,
                            onHapus: () =>
                                _konfirmasiHapusSetoran(context, entry),
                          ),
                          const SizedBox(height: 8),
                        ],
                        for (final entry in item.kehadiran) ...[
                          _KehadiranCard(
                            entry: entry,
                            tampilkanTanggal: false,
                            onEdit: () =>
                                _bukaEditKehadiranSheet(context, entry),
                            onHapus: () =>
                                _konfirmasiHapusKehadiran(context, entry),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _EmptyRiwayat extends StatelessWidget {
  const _EmptyRiwayat();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.textSecondary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                boxShadow: AppSurfaces.raisedShadows,
              ),
              child: Icon(
                Icons.menu_book_outlined,
                size: 34,
                color: AppColors.textSecondary.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Belum ada catatan setoran atau kehadiran',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            const EmptyStateActionHint(
              textSebelum: 'Ketuk tombol ',
              icon: Icons.add,
              textSesudah: ' untuk menambahkan setoran pertama.',
            ),
          ],
        ),
      ),
    );
  }
}

class _SetoranEntryCard extends StatelessWidget {
  const _SetoranEntryCard({
    required this.entry,
    this.namaPencatat,
    this.tampilkanTanggal = true,
    this.onHapus,
  });

  final SetoranEntryData entry;

  /// Nama pencatat hasil lookup di [_RiwayatGabunganTab] — null kalau
  /// belum termuat atau pencatatnya sudah dihapus dari halaqoh (fallback
  /// ke id mentah di [_labelDicatatOleh] supaya tetap ada info, meski
  /// kurang ramah dibaca).
  final String? namaPencatat;

  /// False saat kartu ini ditampilkan di dalam [_KartuHari] — tanggal
  /// sudah muncul di header kartu tanggal, jadi baris tanggal di sini
  /// jadi redundan.
  final bool tampilkanTanggal;

  /// Dipanggil saat pencatat memilih "Hapus" dari menu titik tiga.
  /// Konfirmasi jadi tanggung jawab pemanggil ([_KartuHari]), bukan
  /// kartu ini, supaya kartu tetap murni presentational.
  final VoidCallback? onHapus;

  /// Warna teks selaras dengan header kolom "ZIYADAH"/"MURAJAAH" di
  /// tabel rekap kertas (lihat _ziyadahHeader/_murajaahHeader di
  /// PdfHelpers, versi lebih gelap supaya terbaca sebagai teks kecil)
  /// — supaya penanda jenis di sini dan di PDF terasa satu sistem
  /// warna yang sama.
  ({String label, Color text}) get _jenisBadge => entry.jenis == 'ziyadah'
      ? (label: 'Ziyadah', text: const Color(0xFF2E7D4F))
      : (label: 'Murojaah', text: const Color(0xFFB13D73));

  /// Kalau dari == sampai (setoran cuma 1 ayat/halaman), tampilkan satu
  /// angka saja ("40") bukan rentang janggal ("40-40") — konsisten dengan
  /// form yang membolehkan field "Sampai" dikosongkan untuk kasus ini.
  ///
  /// `cakupan` (Surah/Juz) dan `tipeInput` (Ayat/Halaman) independen
  /// (lihat catatan desain di SetoranEntry.cakupan) — jadi label nama
  /// dan label satuan dirakit terpisah, bisa menghasilkan 4 kombinasi:
  /// "Al-Baqarah · Ayat 1-5", "Al-Baqarah · Hal. 3-4", "Juz 1 · Ayat
  /// 1-5", atau "Juz 1 · Hal. 3-4". Fallback ke `tipeInput` kalau
  /// `cakupan` NULL (baris lama yang belum ter-backfill migrasi
  /// v9->v10 — seharusnya tidak terjadi di praktik).
  String get _detailUtama {
    final isSurah = entry.cakupan == null
        ? entry.tipeInput == 'per_ayat'
        : entry.cakupan == 'surah';

    final String namaLabel;
    if (isSurah) {
      namaLabel = entry.surah ?? '-';
    } else {
      // Sama seperti Ayat/Halaman: kalau juzSampai kosong atau sama
      // dengan juz (setoran cuma 1 juz), tampilkan satu angka saja.
      final juzLabel =
          (entry.juzSampai == null || entry.juzSampai == entry.juz)
          ? '${entry.juz}'
          : '${entry.juz}-${entry.juzSampai}';
      namaLabel = 'Juz $juzLabel';
    }

    final String satuanLabel;
    if (entry.tipeInput == 'per_ayat') {
      final rentang = entry.ayatDari == entry.ayatSampai
          ? '${entry.ayatDari}'
          : '${entry.ayatDari}-${entry.ayatSampai}';
      satuanLabel = 'Ayat $rentang';
    } else {
      final rentang = entry.halamanDari == entry.halamanSampai
          ? '${entry.halamanDari}'
          : '${entry.halamanDari}-${entry.halamanSampai}';
      satuanLabel = 'Hal. $rentang';
    }

    return '$namaLabel · $satuanLabel';
  }

  /// Info turunan Quran-mapping OPSIONAL — null dalam semua kasus di
  /// mana lookup tidak bisa/tidak akurat dilakukan, TIDAK PERNAH
  /// throw. Logika kombinasi SAMA PERSIS dengan
  /// `_keteranganTambahanQuran` (rekap_kertas.dart) dan
  /// `_buildQuranMappingPreview` (form_setoran_screen.dart) — supaya
  /// kartu riwayat setoran ini, rekap kertas, dan form input semuanya
  /// menampilkan info turunan yang konsisten untuk kombinasi data yang
  /// sama:
  /// - Surah + Ayat -> tampilkan Halaman & Juz hasil lookup.
  /// - (Surah ATAU Juz) + Halaman -> tampilkan Surah+Ayat (dan Juz
  ///   kalau cakupannya Surah).
  /// - Juz + Ayat -> SENGAJA tidak ada info tambahan (juz + rentang
  ///   ayat generik tidak cukup menentukan surah mana).
  String? _infoQuranTambahan(QuranMappingService mapping) {
    if (!mapping.isReady) return null;

    final isPerAyat = entry.tipeInput == 'per_ayat';
    final isSurah = entry.cakupan == null
        ? isPerAyat
        : entry.cakupan == 'surah';

    if (isSurah && isPerAyat) {
      final surahNoDari = entry.surahNoDari;
      final ayatDari = entry.ayatDari;
      if (surahNoDari == null || ayatDari == null) return null;
      final hasil = mapping.halamanDariRentangSurahAyat(
        surahDari: surahNoDari,
        ayahDari: ayatDari,
        surahSampai: entry.surahNoSampai ?? surahNoDari,
        ayahSampai: entry.ayatSampai ?? ayatDari,
      );
      if (hasil == null) return null;
      final halaman = hasil.halamanAwal == hasil.halamanAkhir
          ? 'Hal. ${hasil.halamanAwal}'
          : 'Hal. ${hasil.halamanAwal}-${hasil.halamanAkhir}';
      final juz = hasil.juzAwal == hasil.juzAkhir
          ? 'Juz ${hasil.juzAwal}'
          : 'Juz ${hasil.juzAwal}-${hasil.juzAkhir}';
      return '$halaman · $juz';
    }

    if (!isPerAyat) {
      final dari = entry.halamanDari;
      if (dari == null) return null;
      final range = mapping.surahAyatDariRentangHalaman(
        dari,
        entry.halamanSampai ?? dari,
      );
      if (range == null) return null;
      final surahAyat = QuranMappingService.formatSurahAyat(range);
      if (isSurah) return surahAyat;
      return '$surahAyat · Juz ${range.juzAwal}'
          '${range.satuJuz ? '' : '-${range.juzAkhir}'}';
    }

    return null;
  }

  String get _labelDicatatOleh => namaPencatat ?? entry.dicatatOlehPencatatId;

  String get _tanggalFormatted {
    final date = AppTimestamp.toDateTime(entry.tanggal);
    const bulan = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${date.day} ${bulan[date.month - 1]}';
  }

  ({String label, Color color}) get _penilaianBadge {
    switch (entry.penilaian) {
      case 'lancar':
        return (label: 'Lancar', color: AppColors.success);
      case 'ada_diulang':
        return (label: 'Ada Diulang', color: AppColors.warning);
      case 'perlu_diulang':
        return (label: 'Perlu Diulang', color: AppColors.warning);
      default:
        return (label: entry.penilaian, color: AppColors.textSecondary);
    }
  }

  @override
  Widget build(BuildContext context) {
    final badge = _penilaianBadge;
    final jenisBadge = _jenisBadge;
    final hasMedia = entry.mediaPath != null;
    final infoQuran = _infoQuranTambahan(context.watch<QuranMappingService>());

    return _ProfileSoftCard(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _detailUtama,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (infoQuran != null) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(
                              Icons.auto_awesome_outlined,
                              size: 13,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                infoQuran,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                  fontStyle: FontStyle.italic,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 1),
                      // Jenis dan penilaian digabung jadi satu baris
                      // teks kecil ("Murojaah • Lancar"), bukan dua
                      // kotak badge terpisah — dua badge kotak
                      // bersebelahan terasa sesak untuk info sekunder
                      // ini (lihat diskusi desain), sementara detail
                      // utama (Juz/Hal atau Surah/Ayat) tetap yang
                      // paling menonjol di baris atas.
                      //
                      // Sengaja jadi child Column yang sama dengan
                      // detail utama (bukan Row terpisah yang berisi
                      // PopupMenuButton) — pola sama dengan header
                      // [_KartuHariState] yang sudah mepet:
                      // PopupMenuButton ditaruh sebagai sibling
                      // Column ini, bukan digabung dalam satu Row
                      // bersama teks, supaya tinggi baris teks tidak
                      // ikut ditarik oleh tap-target PopupMenuButton
                      // yang secara internal tetap lebih tinggi dari
                      // teks meski constraints-nya sudah dikecilkan.
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: jenisBadge.label,
                              style: TextStyle(
                                color: jenisBadge.text,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const TextSpan(
                              text: ' • ',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            TextSpan(
                              text: badge.label,
                              style: TextStyle(
                                color: badge.color,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (onHapus != null)
                  PopupMenuButton<void>(
                    tooltip: 'Opsi setoran',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 24,
                      minHeight: 24,
                    ),
                    icon: _softProfileActionIcon(Icons.more_vert),
                    itemBuilder: (context) => [
                      PopupMenuItem<void>(
                        onTap: onHapus,
                        child: const Row(
                          children: [
                            Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: AppColors.warning,
                            ),
                            SizedBox(width: 10),
                            Text('Hapus Setoran'),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            if (tampilkanTanggal) ...[
              const SizedBox(height: 4),
              Text(
                _tanggalFormatted,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'oleh: $_labelDicatatOleh',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (hasMedia)
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      shape: BoxShape.circle,
                      boxShadow: AppSurfaces.compactRaisedShadows,
                    ),
                    child: Icon(
                      entry.mediaType == 'video'
                          ? Icons.videocam_outlined
                          : Icons.image_outlined,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _KehadiranCard extends StatelessWidget {
  const _KehadiranCard({
    required this.entry,
    this.tampilkanTanggal = true,
    this.onEdit,
    this.onHapus,
  });

  final KehadiranData entry;

  /// False saat kartu ini ditampilkan di dalam [_KartuHari] — tanggal
  /// sudah muncul di header kartu tanggal, jadi baris tanggal di sini
  /// jadi redundan.
  final bool tampilkanTanggal;
  final VoidCallback? onEdit;
  final VoidCallback? onHapus;

  ({String label, Color color}) get _statusBadge {
    final status = statusKehadiranFromValue(entry.status);
    final color = switch (status) {
      StatusKehadiran.izin => AppColors.warning,
      StatusKehadiran.sakit => AppColors.warning,
      StatusKehadiran.alpa => Colors.red,
    };
    return (label: status.label, color: color);
  }

  String get _tanggalFormatted {
    final date = AppTimestamp.toDateTime(entry.tanggal);
    const bulan = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${date.day} ${bulan[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final badge = _statusBadge;
    final adaCatatan = (entry.catatan ?? '').trim().isNotEmpty;

    return _ProfileSoftCard(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: badge.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: AppSurfaces.compactRaisedShadows,
                  ),
                  child: Text(
                    badge.label,
                    style: TextStyle(
                      color: badge.color,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Spacer(),
                if (onEdit != null || onHapus != null)
                  PopupMenuButton<void>(
                    tooltip: 'Opsi kehadiran',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 24,
                      minHeight: 24,
                    ),
                    icon: _softProfileActionIcon(Icons.more_vert),
                    itemBuilder: (context) => [
                      if (onEdit != null)
                        PopupMenuItem<void>(
                          onTap: onEdit,
                          child: const Row(
                            children: [
                              Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                              SizedBox(width: 10),
                              Text('Edit Kehadiran'),
                            ],
                          ),
                        ),
                      if (onHapus != null)
                        PopupMenuItem<void>(
                          onTap: onHapus,
                          child: const Row(
                            children: [
                              Icon(
                                Icons.delete_outline,
                                size: 18,
                                color: AppColors.warning,
                              ),
                              SizedBox(width: 10),
                              Text('Hapus Kehadiran'),
                            ],
                          ),
                        ),
                    ],
                  ),
              ],
            ),
            if (tampilkanTanggal) ...[
              const SizedBox(height: 6),
              Text(
                _tanggalFormatted,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
            if (adaCatatan) ...[
              const SizedBox(height: 4),
              Text(
                entry.catatan!.trim(),
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet edit ringan untuk kehadiran yang salah input — hanya
/// status dan catatan (tanggal tetap, lihat catatan desain di
/// [KehadiranRepository.ubahKehadiran]).
class _EditKehadiranSheet extends StatefulWidget {
  const _EditKehadiranSheet({required this.entry});

  final KehadiranData entry;

  @override
  State<_EditKehadiranSheet> createState() => _EditKehadiranSheetState();
}

class _EditKehadiranSheetState extends State<_EditKehadiranSheet> {
  late StatusKehadiran _status;
  late final TextEditingController _catatanController;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _status = statusKehadiranFromValue(widget.entry.status);
    _catatanController = TextEditingController(text: widget.entry.catatan);
  }

  @override
  void dispose() {
    _catatanController.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    setState(() => _isSubmitting = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<KehadiranProvider>().ubahKehadiran(
        id: widget.entry.id,
        status: _status,
        catatan: _catatanController.text.trim().isEmpty
            ? null
            : _catatanController.text.trim(),
      );
      if (!mounted) return;
      navigator.pop();
      AppSnackBar.success(
        context,
        'Kehadiran diperbarui.',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Edit Kehadiran',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            const Text(
              'Status',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<StatusKehadiran>(
              initialValue: _status,
              items: StatusKehadiran.values
                  .map(
                    (status) => DropdownMenuItem(
                      value: status,
                      child: Text(status.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _status = value);
              },
            ),
            const SizedBox(height: 12),
            const Text(
              'Catatan Tambahan (opsional)',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _catatanController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Tambahkan catatan...',
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _isSubmitting ? null : _simpan,
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Simpan Perubahan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tab Pencapaian — pengganti tab Rekap lama. Fokus pada validasi
/// kualitatif kenaikan hafalan (ujian tasmi'/tanya jawab/dll sebelum
/// santri lanjut ke cakupan berikutnya), bukan rekap volume/PDF/kartu
/// wali — lihat diskusi desain di riwayat chat: fitur kartu progres
/// individual (PDF, Bagikan Kartu, Kirim Batch) dihapus total karena
/// digantikan konsep ini.
///
/// Desain ujian kenaikan di sini SEPENUHNYA MANUAL: app tidak tahu
/// kapan tes "seharusnya" terjadi (beda pondok beda metode — ada yang
/// wajib tiap juz, ada yang di titik tertentu saja), dan cakupan tes
/// (juz/surah/rentang ayat) disimpan sebagai teks bebas karena metode
/// pencatatan cakupan juga bervariasi antar pondok. Badge peringatan
/// "belum lulus" karena itu berbasis SANTRI (dari percobaan terakhir),
/// bukan dikelompokkan per-juz.
class _PencapaianTab extends StatefulWidget {
  const _PencapaianTab({
    required this.santri,
    required this.halaqohId,
    required this.halaqohNama,
  });

  final SantriData santri;
  final String halaqohId;
  final String halaqohNama;

  @override
  State<_PencapaianTab> createState() => _PencapaianTabState();
}

class _PencapaianTabState extends State<_PencapaianTab> {
  // Di-cache di initState (bukan dibuat inline di build) — widget ini ada
  // di dalam TabBarView (ProfilSantriScreen) dan bisa di-rebuild oleh
  // AnimatedBuilder FAB saat swipe tab, jadi identitas stream harus stabil
  // antar rebuild (lihat catatan pola bug yang sama di DaftarSantriScreen).
  //
  // Catatan: sebelumnya "ujian terakhir" (untuk badge peringatan) diambil
  // lewat query Future terpisah (getTerakhirBySantri) yang dipanggil
  // inline di FutureBuilder — selain kena bug yang sama (malah lebih
  // parah, karena Future baru SELALU balik ke ConnectionState.waiting
  // tiap rebuild, tidak seperti Stream yang setidaknya masih
  // reconnect ke data yang sama), query itu juga tidak otomatis
  // ter-refresh setelah tambah/edit/hapus ujian tanpa refresh manual.
  // Sekarang "terakhir" diturunkan langsung dari _riwayatStream (yang
  // sudah di-order desc(tanggal) sama seperti getTerakhirBySantri, lihat
  // UjianKenaikanDao) — satu sumber data, selalu sinkron, tanpa query
  // kedua dan tanpa perlu refresh manual sama sekali.
  late Stream<List<UjianKenaikanData>> _riwayatStream;

  /// Bulan mana saja yang sedang expanded — sama pola dengan
  /// [_RiwayatGabunganTabState._bulanTerbuka]: direset (bukan
  /// dipertahankan) tiap kali tab ini dibuat ulang atau berpindah santri.
  final Set<int> _bulanTerbuka = {};
  bool _defaultExpandSudahDiterapkan = false;

  @override
  void initState() {
    super.initState();
    _subscribeStream();
  }

  @override
  void didUpdateWidget(covariant _PencapaianTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.santri.id != widget.santri.id) {
      _subscribeStream();
      _bulanTerbuka.clear();
      _defaultExpandSudahDiterapkan = false;
    }
  }

  void _subscribeStream() {
    _riwayatStream = context.read<UjianKenaikanProvider>().streamBySantri(
      widget.santri.id,
    );
  }

  /// Terapkan default expand (hanya bulan berjalan) SEKALI saat daftar
  /// bulan pertama kali termuat — sama pola dengan
  /// [_RiwayatGabunganTabState._terapkanDefaultExpand].
  void _terapkanDefaultExpand(List<_ItemBulanUjian> bulanList) {
    if (_defaultExpandSudahDiterapkan) return;
    final now = DateTime.now();
    final keyBulanIni = now.year * 12 + now.month;
    if (bulanList.any((b) => b.key == keyBulanIni)) {
      _bulanTerbuka.add(keyBulanIni);
    } else if (bulanList.isNotEmpty) {
      // Santri tidak ada percobaan ujian bulan ini — buka bulan teratas
      // (paling baru) supaya tab tidak terlihat kosong total saat
      // pertama dibuka.
      _bulanTerbuka.add(bulanList.first.key);
    }
    _defaultExpandSudahDiterapkan = true;
  }

  Future<void> _bukaEditUjianSheet(UjianKenaikanData ujian) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EditUjianSheet(ujian: ujian),
    );
  }

  Future<void> _konfirmasiHapusUjian(UjianKenaikanData ujian) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Catatan Ujian?'),
        content: const Text(
          'Catatan percobaan ujian ini akan dihapus permanen dan tidak '
          'bisa dikembalikan. Gunakan ini kalau ada kesalahan input.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.warning),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<UjianKenaikanProvider>().hapusUjian(ujian.id);
      if (!mounted) return;
      AppSnackBar.success(
        context,
        'Catatan ujian dihapus.',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<UjianKenaikanData>>(
      stream: _riwayatStream,
      builder: (context, riwayatSnapshot) {
        if (riwayatSnapshot.connectionState == ConnectionState.waiting) {
          return const PencapaianListSkeleton();
        }

        final riwayat = riwayatSnapshot.data ?? [];
        // riwayat sudah terurut desc(tanggal) dari streamBySantri, jadi
        // item pertama = percobaan terakhir (sama seperti
        // getTerakhirBySantri sebelumnya).
        final terakhir = riwayat.isEmpty ? null : riwayat.first;
        final perluPerhatian =
            terakhir != null && terakhir.hasil == 'tidak_lulus';

        if (riwayat.isEmpty) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: const [
              Text(
                'Riwayat Ujian',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 12),
              _EmptyPencapaian(),
            ],
          );
        }

        final bulanList = _kelompokkanUjianPerBulan(riwayat);
        _terapkanDefaultExpand(bulanList);

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (perluPerhatian) ...[
                      _BadgePerluPerhatian(ujian: terakhir),
                      const SizedBox(height: 16),
                    ],
                    const Text(
                      'Riwayat Ujian',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            for (
              var indexBulan = 0;
              indexBulan < bulanList.length;
              indexBulan++
            )
              // SliverMainAxisGroup — lihat catatan panjang di
              // _RiwayatGabunganTabState._buildSliverBulan kenapa ini wajib
              // dipakai (bukan sliver lepas langsung): tanpa ini setiap
              // SliverPersistentHeader(pinned: true) menumpuk permanen di
              // atas begitu terlewati scroll.
              SliverMainAxisGroup(
                slivers: _buildSliverBulanUjian(bulanList[indexBulan]),
              ),
            const SliverPadding(padding: EdgeInsets.only(bottom: 96)),
          ],
        );
      },
    );
  }

  /// Bangun sepasang sliver untuk satu bulan: header sticky
  /// ([_HeaderBulanUjian], selalu terlihat) diikuti daftar [_UjianCard]
  /// bulan itu (hanya dirender kalau bulan sedang terbuka — lihat
  /// [_bulanTerbuka]). Sama pola dengan
  /// [_RiwayatGabunganTabState._buildSliverBulan].
  List<Widget> _buildSliverBulanUjian(_ItemBulanUjian bulan) {
    final terbuka = _bulanTerbuka.contains(bulan.key);

    return [
      SliverPersistentHeader(
        pinned: true,
        delegate: _HeaderBulanUjianDelegate(
          bulan: bulan,
          terbuka: terbuka,
          onTap: () => setState(() {
            if (terbuka) {
              _bulanTerbuka.remove(bulan.key);
            } else {
              _bulanTerbuka.add(bulan.key);
            }
          }),
        ),
      ),
      if (terbuka)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          sliver: SliverList.separated(
            itemCount: bulan.ujianList.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, indexUjian) {
              final ujian = bulan.ujianList[indexUjian];
              return StaggeredListItem(
                // ValueKey berbasis id ujian (bukan index) — sama alasan
                // dengan ValueKey(item.tanggal) di _KartuHari: mencegah
                // State/animasi tertukar antar kartu saat stream emit
                // ulang dengan urutan bergeser.
                key: ValueKey(ujian.id),
                index: indexUjian,
                child: _UjianCard(
                  ujian: ujian,
                  onEdit: () => _bukaEditUjianSheet(ujian),
                  onHapus: () => _konfirmasiHapusUjian(ujian),
                ),
              );
            },
          ),
        )
      else
        const SliverPadding(padding: EdgeInsets.only(bottom: 8)),
    ];
  }
}

/// Satu bulan kalender dalam tab Pencapaian — sekumpulan percobaan ujian
/// kenaikan yang jatuh di bulan yang sama, plus ringkasan lulus/tidak
/// lulus (ditampilkan di [_HeaderBulanUjian]). Sama pola dengan
/// [_ItemBulan] di tab Riwayat.
class _ItemBulanUjian {
  _ItemBulanUjian({
    required this.tahun,
    required this.bulan,
    required this.ujianList,
  });

  final int tahun;
  final int bulan;
  final List<UjianKenaikanData> ujianList;

  int get jumlahLulus => ujianList.where((u) => u.hasil == 'lulus').length;
  int get jumlahTidakLulus =>
      ujianList.where((u) => u.hasil == 'tidak_lulus').length;

  /// Key unik bulan (tahun*12+bulan) — sama definisi dengan
  /// [_ItemBulan.key].
  int get key => tahun * 12 + bulan;
}

/// Kelompokkan [riwayat] (sudah terurut desc tanggal dari
/// `streamBySantri`) jadi [_ItemBulanUjian] per bulan kalender,
/// mempertahankan urutan desc (bulan terbaru dulu, dan di dalam tiap
/// bulan ujian-nya juga tetap terbaru dulu). Sama pola dengan
/// [_kelompokkanPerBulan] di tab Riwayat.
List<_ItemBulanUjian> _kelompokkanUjianPerBulan(
  List<UjianKenaikanData> riwayat,
) {
  final map = <int, _ItemBulanUjian>{};
  final urutanKey = <int>[];

  for (final ujian in riwayat) {
    final date = AppTimestamp.toDateTime(ujian.tanggal);
    final key = date.year * 12 + date.month;
    final bulanExisting = map[key];
    if (bulanExisting == null) {
      map[key] = _ItemBulanUjian(
        tahun: date.year,
        bulan: date.month,
        ujianList: [ujian],
      );
      urutanKey.add(key);
    } else {
      bulanExisting.ujianList.add(ujian);
    }
  }

  return [for (final key in urutanKey) map[key]!];
}

/// SliverPersistentHeader delegate untuk header bulan sticky di tab
/// Pencapaian — sama pola dengan [_HeaderBulanDelegate] di tab Riwayat.
class _HeaderBulanUjianDelegate extends SliverPersistentHeaderDelegate {
  _HeaderBulanUjianDelegate({
    required this.bulan,
    required this.terbuka,
    required this.onTap,
  });

  final _ItemBulanUjian bulan;
  final bool terbuka;
  final VoidCallback onTap;

  static const _tinggi = 56.0;

  @override
  double get minExtent => _tinggi;

  @override
  double get maxExtent => _tinggi;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return _HeaderBulanUjian(bulan: bulan, terbuka: terbuka, onTap: onTap);
  }

  @override
  bool shouldRebuild(covariant _HeaderBulanUjianDelegate oldDelegate) {
    return oldDelegate.bulan.jumlahLulus != bulan.jumlahLulus ||
        oldDelegate.bulan.jumlahTidakLulus != bulan.jumlahTidakLulus ||
        oldDelegate.terbuka != terbuka;
  }
}

/// Tampilan header bulan tab Pencapaian: label bulan + ringkasan
/// lulus/tidak lulus + chevron collapse — gaya visual identik dengan
/// [_HeaderBulan] di tab Riwayat, supaya kedua tab terasa satu sistem.
class _HeaderBulanUjian extends StatelessWidget {
  const _HeaderBulanUjian({
    required this.bulan,
    required this.terbuka,
    required this.onTap,
  });

  final _ItemBulanUjian bulan;
  final bool terbuka;
  final VoidCallback onTap;

  String get _ringkasan {
    final bagian = <String>[];
    if (bulan.jumlahLulus > 0) {
      bagian.add('${bulan.jumlahLulus} lulus');
    }
    if (bulan.jumlahTidakLulus > 0) {
      bagian.add('${bulan.jumlahTidakLulus} tidak lulus');
    }
    if (bagian.isEmpty) {
      bagian.add('${bulan.ujianList.length} percobaan');
    }
    return bagian.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: Material(
        color: AppColors.background,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
              boxShadow: AppSurfaces.compactRaisedShadows,
              border: const Border(
                left: BorderSide(color: AppColors.primary, width: 3),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Text(
                        _labelBulan(bulan.tahun, bulan.bulan),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: AppColors.primary,
                        ),
                      ),
                      const Text(
                        ' · ',
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          _ringkasan,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: terbuka ? 0.5 : 0,
                  duration: AppMotion.fast,
                  curve: AppMotion.easeOut,
                  child: const Icon(
                    Icons.expand_more,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Badge peringatan di atas tab — muncul HANYA kalau percobaan ujian
/// TERAKHIR (berdasarkan tanggal) hasilnya 'tidak_lulus'. Ini sengaja
/// tidak menebak cakupan/juz mana yang bermasalah (lihat catatan desain
/// di [UjianKenaikan]) — cukup mengingatkan pencatat bahwa santri ini
/// punya percobaan yang belum lulus, supaya tidak lupa jadwalkan ujian
/// ulang.
class _BadgePerluPerhatian extends StatelessWidget {
  const _BadgePerluPerhatian({required this.ujian});

  final UjianKenaikanData ujian;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
        boxShadow: AppSurfaces.compactRaisedShadows,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.14),
              shape: BoxShape.circle,
              boxShadow: AppSurfaces.compactRaisedShadows,
            ),
            child: const Icon(
              Icons.warning_amber_rounded,
              color: AppColors.warning,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Belum lulus ujian terakhir',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${ujian.cakupan} · ${ujian.jenisTes}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyPencapaian extends StatelessWidget {
  const _EmptyPencapaian();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      alignment: Alignment.center,
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: AppColors.textSecondary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              boxShadow: AppSurfaces.raisedShadows,
            ),
            child: const Icon(
              Icons.emoji_events_outlined,
              size: 32,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Belum ada catatan Pencapaian',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: AppColors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          const Text(
            'Catatan percobaan ujian kenaikan (lulus/tidak lulus) '
            'santri ini akan muncul di sini.',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          const EmptyStateActionHint(
            textSebelum: 'Ketuk tombol',
            icon: Icons.add_task_outlined,
            textSesudah: 'untuk mencatat percobaan ujian pertama.',
          ),
        ],
      ),
    );
  }
}

/// Kartu satu percobaan ujian di daftar riwayat — hijau (lulus) atau
/// kuning (tidak lulus), konsisten dengan skema warna kualitas yang
/// dipakai di seluruh app (lihat badge penilaian setoran).
class _UjianCard extends StatelessWidget {
  const _UjianCard({required this.ujian, this.onEdit, this.onHapus});

  final UjianKenaikanData ujian;
  final VoidCallback? onEdit;
  final VoidCallback? onHapus;

  @override
  Widget build(BuildContext context) {
    final lulus = ujian.hasil == 'lulus';
    final warna = lulus ? AppColors.success : AppColors.warning;
    final tanggal = AppTimestamp.toDateTime(ujian.tanggal);

    return _ProfileSoftCard(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 6,
              height: 44,
              decoration: BoxDecoration(
                color: warna,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          ujian.cakupan,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: warna.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: AppSurfaces.compactRaisedShadows,
                        ),
                        child: Text(
                          lulus ? 'Lulus' : 'Tidak Lulus',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: warna,
                          ),
                        ),
                      ),
                      if (onEdit != null || onHapus != null)
                        PopupMenuButton<void>(
                          tooltip: 'Opsi ujian',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 24,
                            minHeight: 24,
                          ),
                          icon: _softProfileActionIcon(Icons.more_vert),
                          itemBuilder: (context) => [
                            if (onEdit != null)
                              PopupMenuItem<void>(
                                onTap: onEdit,
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.edit_outlined,
                                      size: 18,
                                      color: AppColors.textSecondary,
                                    ),
                                    SizedBox(width: 10),
                                    Text('Edit Ujian'),
                                  ],
                                ),
                              ),
                            if (onHapus != null)
                              PopupMenuItem<void>(
                                onTap: onHapus,
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.delete_outline,
                                      size: 18,
                                      color: AppColors.warning,
                                    ),
                                    SizedBox(width: 10),
                                    Text('Hapus Ujian'),
                                  ],
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${ujian.jenisTes} · ${_formatTanggalUjian(tanggal)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if ((ujian.catatan ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      ujian.catatan!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatTanggalUjian(DateTime date) {
  const bulan = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  return '${date.day} ${bulan[date.month - 1]} ${date.year}';
}

/// Ringkasan ziyadah/murojaah satu bulan kalender untuk satu santri —
/// dipakai [_RekapTab]. Ayat dan halaman SENGAJA disimpan sebagai dua
/// angka terpisah per jenis (bukan digabung/dikonversi jadi satu skala)
/// — lihat catatan desain panjang di [MushafConstants] dan
/// [RekapProgresSantri]: jumlah ayat per halaman mushaf bervariasi
/// tajam (3-15+ ayat) tergantung panjang ayatnya, jadi konversi
/// "N ayat ≈ M halaman" akan menyesatkan kalau ditampilkan sebagai
/// angka presisi ke ustadz/wali santri. Kartu rekap menampilkan kedua
/// angka apa adanya, masing-masing di baris sendiri.
class _ItemBulanRekap {
  _ItemBulanRekap({required this.tahun, required this.bulan});

  final int tahun;
  final int bulan;

  int ziyadahAyat = 0;
  int ziyadahHalaman = 0;
  int murojaahAyat = 0;
  int murojaahHalaman = 0;

  /// Label "Total" Ziyadah bulan ini ("N Juz" / "N Juz M hal."/
  /// "M hal.") — padanan persis [RekapKertasRow.labelTotalJuzZiyadah],
  /// DIHITUNG dari keanggotaan Juz sungguhan (via
  /// [MushafConstants.formatHimpunanHalamanSebagaiJuz]) atas himpunan
  /// halaman Ziyadah yang BARU tersentuh bulan ini (Juz yang sudah
  /// PENUH di bulan-bulan sebelumnya tidak dihitung ulang — lihat
  /// parameter `halamanPenuhSebelumnya` di fungsi itu), BUKAN dari
  /// [ziyadahHalaman] (count polos, lihat catatan desain di
  /// [_kelompokkanSetoranPerBulan] kenapa count itu sendiri sudah benar
  /// tapi TIDAK cukup untuk menyimpulkan jumlah Juz — count benar tidak
  /// menjamin Juz genap kalau halamannya tidak berurutan sejak batas
  /// Juz yang sama). Null kalau [ziyadahHalaman] 0 bulan itu (tidak ada
  /// yang perlu diberi label).
  String? labelJuzZiyadah;

  /// Padanan [labelJuzZiyadah] untuk Murojaah — sama pola dengan
  /// [RekapKertasTotal.labelTotalJuzMurojaahBulanIni]/`BulanLalu`.
  String? labelJuzMurojaah;

  /// Hari unik (tanggal kalender) dengan minimal satu setoran (ziyadah
  /// atau murojaah) bulan ini — dipakai baris ringkasan "N hari setoran"
  /// di kartu. Diisi dari luar (bukan getter turunan) karena
  /// [_kelompokkanSetoranPerBulan] sudah butuh menghitung hari unik
  /// sekali jalan bersamaan dengan iterasi SUM ayat/halaman, tidak perlu
  /// iterasi kedua.
  int hariSetoran = 0;

  /// Key unik bulan (tahun*12+bulan) — definisi sama dengan [_ItemBulan.key]
  /// dan [_ItemBulanUjian.key].
  int get key => tahun * 12 + bulan;

  bool get adaZiyadah => ziyadahAyat > 0 || ziyadahHalaman > 0;
  bool get adaMurojaah => murojaahAyat > 0 || murojaahHalaman > 0;
}

/// Kelompokkan [setoran] (dari [SetoranEntryDao.streamBySantri], urutan
/// bebas) jadi [_ItemBulanRekap] per bulan kalender, terurut terbaru
/// dulu — pola pengelompokan sama dengan [_kelompokkanPerBulan] dan
/// [_kelompokkanUjianPerBulan], tapi hasil tiap bulan berupa SUM
/// (ayat/halaman per jenis) alih-alih list mentah, karena itu yang
/// dibutuhkan kartu rekap ringkasan.
///
/// Dihitung di Dart dari stream yang sudah ada (bukan query SQL
/// [SetoranEntryDao.rekapSantri] terpisah per bulan) supaya tab ini
/// tetap reaktif lewat satu stream yang sama dipakai tab Riwayat,
/// konsisten dengan pola tab lain di layar ini, dan tidak menambah
/// round-trip database per bulan yang ditampilkan.
///
/// Ziyadah-Ayat dan Murajaah-Ayat tetap SUM mentah tiap entri seperti
/// sebelumnya. Ziyadah-Halaman dan Murajaah-Halaman KINI dihitung
/// dengan cara yang SAMA PERSIS: SELISIH UKURAN HIMPUNAN halaman unik
/// yang PERNAH disetor/dimuroja'ahkan (bukan SUM mentah, dan bukan lagi
/// selisih posisi tertinggi untuk Ziyadah — lihat riwayat desain di
/// bawah) — supaya santri yang menyetor halaman yang SAMA di lebih dari
/// satu hari (mis. Senin setor halaman 50 belum lancar, Selasa
/// mengulang halaman 50 yang sama sebelum lanjut ke 51) tidak dihitung
/// dobel pada bulan yang menampilkannya. Logika dan alasannya SAMA
/// PERSIS dengan [hitungTotalRekapKertas] (lihat catatan desain panjang
/// di sana) — anchor ke himpunan ABSOLUT (kumulatif sejak riwayat
/// paling awal, bukan "halaman unik DALAM bulan itu saja") supaya
/// menjumlahkan total tiap bulan yang ditampilkan kartu ini selalu sama
/// persis dengan total gabungan periode yang sama dihitung sekaligus
/// (mis. lewat PDF rentang custom yang mencakup bulan-bulan yang sama).
///
/// RIWAYAT DESAIN — kenapa Ziyadah-Halaman PINDAH dari "selisih posisi
/// tertinggi" ke "selisih ukuran himpunan": pendekatan lama berasumsi
/// Ziyadah selalu progres LINEAR MAJU dari halaman 1 ke 604, sehingga
/// "halaman tertinggi yang pernah dicapai" dianggap cukup mewakili
/// total cakupan bulan itu. Asumsi itu gagal untuk pondok yang justru
/// memulai hafalan dari Juz 30 (pola umum: Juz Amma dulu) lalu "maju"
/// dengan mundur ke Juz 1 — untuk santri itu, arah nomor halaman yang
/// naik BUKAN arah progres sebenarnya, dan santri yang setor Juz 30
/// lalu Juz 1 akan terhitung total 604 halaman (bukan 21+23 = 44
/// halaman yang benar). Himpunan halaman unik menghitung SECARA BENAR
/// untuk kedua arah (maju maupun mundur) — sama seperti Murojaah selalu
/// dihitung sejak awal (lihat catatan berikut untuk alasan Murojaah
/// memakai himpunan, yang kini turut berlaku untuk Ziyadah). SAMA
/// PERSIS pola dan alasannya dengan [hitungTotalRekapKertas]
/// (rekap_kertas.dart), yang sudah lebih dulu diselaraskan ke
/// pendekatan ini.
///
/// Kenapa himpunan bukan posisi tertinggi (alasan asli, tetap berlaku
/// untuk Murojaah dan kini juga Ziyadah): baik Murojaah (siklus, bisa
/// kembali ke halaman awal setelah mencapai batas hafalan yang sudah
/// "matang" dijaga, mis. Ziyadah sudah sampai Juz 5 tapi kapasitas
/// Murojaah baru mantap sampai Juz 3, sehingga Juz 1-3 terus diulang
/// berputar tanpa pernah melewati Juz 3) maupun Ziyadah (bisa mundur
/// nomor halaman tergantung arah hafalan santri) sama-sama TIDAK selalu
/// monoton naik nomor halamannya — satu angka posisi tidak cukup
/// merepresentasikan wilayah yang sudah dikuasai dalam kasus itu, wajib
/// himpunan penuh nomor halaman.
List<_ItemBulanRekap> _kelompokkanSetoranPerBulan(
  List<SetoranEntryData> setoran,
) {
  final map = <int, _ItemBulanRekap>{};
  final urutanKey = <int>[];
  final hariUnikPerBulan = <int, Set<int>>{};

  // Ukuran himpunan halaman Ziyadah SEBELUM bulan tersebut dimulai —
  // dipakai sebagai titik anchor "himpunan sebelum periode" (lihat
  // [hitungTotalRekapKertas]) untuk selisih COUNT ([ziyadahHalaman]).
  // Menyimpan UKURAN (bukan himpunan itu sendiri) sudah cukup untuk
  // keperluan selisih ukuran. Diisi bertahap di bawah, sambil entri
  // diurutkan menaik berdasarkan tanggal.
  final himpunanZiyadahUkuranSebelumBulan = <int, int>{};

  // Ukuran himpunan halaman Murojaah SEBELUM bulan tersebut dimulai —
  // padanan [himpunanZiyadahUkuranSebelumBulan] untuk Murojaah.
  final himpunanUkuranSebelumBulan = <int, int>{};

  // SNAPSHOT (copy) himpunan halaman Ziyadah SEBELUM bulan tersebut
  // dimulai — padanan [himpunanZiyadahUkuranSebelumBulan] tapi
  // menyimpan HIMPUNAN itu sendiri (bukan cuma ukurannya), dibutuhkan
  // sebagai `halamanPenuhSebelumnya` di
  // [MushafConstants.formatHimpunanHalamanSebagaiJuz] untuk mengisi
  // [_ItemBulanRekap.labelJuzZiyadah] — perbandingan Juz-per-Juz (bukan
  // cuma selisih ukuran) wajib tahu HALAMAN MANA SAJA yang sudah
  // tersentuh sebelum bulan ini, bukan cuma berapa banyak.
  final himpunanZiyadahSebelumBulan = <int, Set<int>>{};

  // Padanan [himpunanZiyadahSebelumBulan] untuk Murojaah.
  final himpunanMurojaahSebelumBulan = <int, Set<int>>{};

  // Entri diurutkan MENAIK berdasarkan tanggal (bukan dipakai apa
  // adanya sesuai urutan [setoran], yang bisa terbaru-dulu dari
  // [SetoranEntryDao.streamBySantri]) — perhitungan himpunan kumulatif
  // di bawah butuh urutan kronologis supaya "himpunan SEBELUM bulan X"
  // benar mencerminkan seluruh riwayat sampai sebelum bulan itu,
  // bukan sekadar bulan yang kebetulan diproses lebih dulu.
  final setoranMenaik = [...setoran]
    ..sort((a, b) => a.tanggal.compareTo(b.tanggal));

  // Himpunan halaman Ziyadah yang tercapai sejauh iterasi kronologis ini
  // berjalan — di-latch (ukurannya saja) ke
  // himpunanZiyadahUkuranSebelumBulan[key] SEBELUM entri bulan itu
  // diproses (nilai pertama kali bulan itu terlihat), lalu terus
  // diperbarui seiring entri Ziyadah-Halaman baru diproses.
  final himpunanZiyadahKumulatif = <int>{};

  // Himpunan halaman Murojaah yang tercapai sejauh iterasi kronologis
  // ini berjalan — padanan [himpunanZiyadahKumulatif] untuk Murojaah,
  // di-latch (ukurannya saja) ke himpunanUkuranSebelumBulan[key] SEBELUM
  // entri bulan itu diproses.
  final himpunanKumulatif = <int>{};

  for (final entry in setoranMenaik) {
    final date = AppTimestamp.toDateTime(entry.tanggal);
    final key = date.year * 12 + date.month;

    final bulan = map.putIfAbsent(key, () {
      urutanKey.add(key);
      hariUnikPerBulan[key] = <int>{};
      // Latch ukuran himpunan SEBELUM bulan ini pertama kali terlihat —
      // semua entri Ziyadah-Halaman/Murojaah-Halaman bulan-bulan
      // SEBELUMNYA (yang sudah diproses karena iterasi kronologis)
      // sudah tercermin di [himpunanZiyadahKumulatif]/[himpunanKumulatif]
      // pada titik ini.
      himpunanZiyadahUkuranSebelumBulan[key] = himpunanZiyadahKumulatif.length;
      himpunanUkuranSebelumBulan[key] = himpunanKumulatif.length;
      // Copy eksplisit (bukan referensi) — [himpunanZiyadahKumulatif]/
      // [himpunanKumulatif] terus berubah (mutable) seiring iterasi
      // lanjut, snapshot di sini harus BEKU di titik ini.
      himpunanZiyadahSebelumBulan[key] = Set<int>.of(himpunanZiyadahKumulatif);
      himpunanMurojaahSebelumBulan[key] = Set<int>.of(himpunanKumulatif);
      return _ItemBulanRekap(tahun: date.year, bulan: date.month);
    });

    // ayatSampai/halamanSampai bisa NULL kalau setoran cuma 1 ayat/halaman
    // — form membolehkan field "Sampai" dikosongkan untuk kasus ini (lihat
    // pola null-check yang sama di _SetoranEntryCard._detailUtama). Fallback
    // ke *Dari supaya rentang 1 ayat/halaman terhitung sebagai 1, bukan
    // menyebabkan non-null assertion gagal.
    //
    // Catatan: blok ini murni bergantung pada `tipeInput` (satuan
    // Ayat/Halaman), sama sekali tidak menyentuh `cakupan` (Surah/Juz)
    // — jadi tetap benar apa adanya untuk keempat kombinasi cakupan+
    // tipeInput, tidak perlu diubah sejak `cakupan` ditambahkan (lihat
    // SetoranEntry.cakupan untuk catatan desain lengkap).
    final jumlah = entry.tipeInput == 'per_ayat'
        ? ((entry.ayatSampai ?? entry.ayatDari!) - entry.ayatDari! + 1)
        : ((entry.halamanSampai ?? entry.halamanDari!) -
              entry.halamanDari! +
              1);

    if (entry.jenis == 'ziyadah') {
      if (entry.tipeInput == 'per_ayat') {
        bulan.ziyadahAyat += jumlah;
      } else {
        // Ziyadah-Halaman: TIDAK di-SUM langsung ke bulan.ziyadahHalaman
        // di sini — nilai akhirnya dihitung di bawah, setelah seluruh
        // riwayat diproses, lewat selisih ukuran
        // himpunanZiyadahUkuranSebelumBulan[key] vs ukuran himpunan
        // kumulatif akhir bulan itu (lihat blok "Isi ziyadahHalaman"
        // setelah loop utama) — sama pola dengan Murojaah-Halaman di
        // bawah, basisnya himpunan (bukan lagi posisi tertinggi), lihat
        // catatan desain di dokumentasi fungsi ini.
        final dari = entry.halamanDari!;
        final sampai = entry.halamanSampai ?? dari;
        for (var h = dari; h <= sampai; h++) {
          himpunanZiyadahKumulatif.add(h);
        }
      }
    } else {
      if (entry.tipeInput == 'per_ayat') {
        bulan.murojaahAyat += jumlah;
      } else {
        // Murojaah-Halaman: TIDAK di-SUM langsung ke bulan.murojaahHalaman
        // di sini — nilai akhirnya dihitung di bawah, setelah seluruh
        // riwayat diproses, lewat selisih ukuran
        // himpunanUkuranSebelumBulan[key] vs ukuran himpunan kumulatif
        // akhir bulan itu (lihat blok "Isi murojaahHalaman" setelah
        // loop utama) — sama pola dengan Ziyadah-Halaman di atas, hanya
        // basisnya himpunan (bukan posisi tertinggi), lihat catatan
        // desain di dokumentasi fungsi ini.
        final dari = entry.halamanDari!;
        final sampai = entry.halamanSampai ?? dari;
        for (var h = dari; h <= sampai; h++) {
          himpunanKumulatif.add(h);
        }
      }
    }

    hariUnikPerBulan[key]!.add(AppTimestamp.awalHari(date));
  }

  // Isi ziyadahHalaman tiap bulan lewat selisih UKURAN HIMPUNAN — ukuran
  // himpunan AKHIR bulan tertentu = ukuran himpunan SEBELUM bulan
  // berikutnya (atau ukuran himpunanZiyadahKumulatif akhir kalau ini
  // bulan terbaru dalam riwayat). urutanKey di titik ini masih terurut
  // MENAIK (belum dibalik ke terbaru-dulu, lihat sort di bawah setelah
  // blok ini) — jadi urutanKey[i + 1] valid sebagai "bulan berikutnya".
  for (var i = 0; i < urutanKey.length; i++) {
    final key = urutanKey[i];
    final ukuranSebelum = himpunanZiyadahUkuranSebelumBulan[key]!;
    final ukuranSesudah = (i + 1 < urutanKey.length)
        ? himpunanZiyadahUkuranSebelumBulan[urutanKey[i + 1]]!
        : himpunanZiyadahKumulatif.length;
    map[key]!.ziyadahHalaman = (ukuranSesudah - ukuranSebelum).clamp(
      0,
      1 << 62,
    );
  }

  // Isi murojaahHalaman tiap bulan lewat selisih UKURAN HIMPUNAN — sama
  // pola dengan blok ziyadahHalaman di atas.
  for (var i = 0; i < urutanKey.length; i++) {
    final key = urutanKey[i];
    final ukuranSebelum = himpunanUkuranSebelumBulan[key]!;
    final ukuranSesudah = (i + 1 < urutanKey.length)
        ? himpunanUkuranSebelumBulan[urutanKey[i + 1]]!
        : himpunanKumulatif.length;
    map[key]!.murojaahHalaman = (ukuranSesudah - ukuranSebelum).clamp(
      0,
      1 << 62,
    );
  }

  // Isi labelJuzZiyadah/labelJuzMurojaah tiap bulan — padanan persis
  // [RekapKertasTotal.labelTotalJuzZiyadah]/`labelTotalJuzMurojaahBulanIni`,
  // pakai [MushafConstants.formatHimpunanHalamanSebagaiJuz] atas
  // HIMPUNAN AKHIR bulan itu (bukan cuma ukurannya, beda dengan dua
  // blok count di atas) dengan `halamanPenuhSebelumnya` = snapshot
  // sebelum bulan ([himpunanZiyadahSebelumBulan]/
  // [himpunanMurojaahSebelumBulan]) — supaya Juz yang sudah PENUH di
  // bulan-bulan lampau tidak dihitung ulang sebagai "Juz baru" hanya
  // karena diulang bulan ini (lihat dokumentasi fungsi tsb). "Himpunan
  // akhir bulan X" = "himpunan sebelum bulan X+1" (atau himpunan
  // kumulatif final kalau X bulan terbaru) — pola sama dengan dua blok
  // count di atas, tapi di sini mengambil Set utuh bukan length. Null
  // (bukan string kosong) kalau bulan itu memang tidak ada Ziyadah/
  // Murojaah-Halaman sama sekali, supaya [_formatJumlah] tahu tidak
  // perlu menambahkan label Juz.
  for (var i = 0; i < urutanKey.length; i++) {
    final key = urutanKey[i];

    final himpunanZiyadahAkhirBulan = (i + 1 < urutanKey.length)
        ? himpunanZiyadahSebelumBulan[urutanKey[i + 1]]!
        : himpunanZiyadahKumulatif;
    if (map[key]!.ziyadahHalaman > 0) {
      map[key]!.labelJuzZiyadah =
          MushafConstants.formatHimpunanHalamanSebagaiJuz(
            himpunanZiyadahAkhirBulan,
            halamanPenuhSebelumnya: himpunanZiyadahSebelumBulan[key]!,
          );
    }

    final himpunanMurojaahAkhirBulan = (i + 1 < urutanKey.length)
        ? himpunanMurojaahSebelumBulan[urutanKey[i + 1]]!
        : himpunanKumulatif;
    if (map[key]!.murojaahHalaman > 0) {
      map[key]!.labelJuzMurojaah =
          MushafConstants.formatHimpunanHalamanSebagaiJuz(
            himpunanMurojaahAkhirBulan,
            halamanPenuhSebelumnya: himpunanMurojaahSebelumBulan[key]!,
          );
    }
  }

  urutanKey.sort((a, b) => b.compareTo(a));
  for (final key in urutanKey) {
    map[key]!.hariSetoran = hariUnikPerBulan[key]!.length;
  }

  return [for (final key in urutanKey) map[key]!];
}

/// Posisi hafalan Ziyadah terkini satu santri — halaman dari entry
/// ziyadah per_halaman dengan `tanggal` PALING BARU (bukan lagi halaman
/// TERTINGGI yang pernah dicapai), dipetakan ke Juz lewat
/// [MushafConstants.juzDariHalaman]. Dipakai [_RekapTab] untuk kartu
/// "Posisi Terakhir" di atas daftar bulan.
///
/// RIWAYAT DESAIN — kenapa PINDAH dari "halaman tertinggi" ke "entry
/// tanggal paling baru": pendekatan lama berasumsi progres Ziyadah
/// selalu KUMULATIF DAN LINEAR (selalu maju dari halaman 1 ke 604),
/// sehingga "halaman tertinggi yang pernah dicapai" dianggap cukup
/// mewakili "sedang di posisi mana". Asumsi itu gagal untuk pondok yang
/// justru memulai hafalan dari Juz 30 (pola umum: Juz Amma dulu) lalu
/// "maju" dengan mundur ke Juz 1 — untuk santri itu, arah nomor halaman
/// yang naik BUKAN arah progres sebenarnya. Kasus nyata: santri setor
/// Juz 30 (Hal. 582-604) tanggal 1, lalu Juz 1 (Hal. 1-21) tanggal 2 —
/// pendekatan lama tetap menampilkan "Juz 30" sebagai posisi terakhir
/// walau santri baru saja setor Juz 1. Sekarang memakai metode yang
/// SAMA PERSIS dengan [_posisiMurojaahTerakhirDariSetoran] (entry
/// tanggal paling baru) — "entry paling baru" jauh lebih mewakili
/// "santri sedang di Juz berapa sekarang" dibanding "halaman terjauh
/// yang pernah disentuh", terutama untuk santri yang arah hafalannya
/// tidak selalu menaik. SAMA PERSIS pola dan alasannya dengan
/// [posisiZiyadahTerakhirDariSetoran] (rekap_kertas.dart), yang sudah
/// lebih dulu diselaraskan ke metode ini — satu sumber kebenaran
/// konseptual yang sama, hanya beda tempat karena keduanya butuh
/// dipanggil dari layer berbeda (data vs widget).
///
/// Sengaja HANYA `jenis == 'ziyadah'` (murojaah = mengulang yang sudah
/// dihafal, bukan progres baru) dan HANYA `tipeInput == 'per_halaman'`
/// (`juzDariHalaman` butuh nomor halaman absolut; setoran per_ayat tidak
/// punya itu). `cakupan` (Surah/Juz) dibiarkan bebas — baik "Surah +
/// Halaman" maupun "Juz + Halaman" sama-sama mengisi halamanDari/
/// halamanSampai, jadi tetap sah dipakai apa pun cakupannya. Kalau lebih
/// dari satu entry Ziyadah punya `tanggal` kalender yang sama (persis),
/// entri dengan `tanggal` (timestamp, bukan cuma kalender) TERBESAR yang
/// dipakai — mewakili entry yang dicatat paling akhir pada hari itu.
/// Null kalau santri belum pernah punya setoran ziyadah per_halaman sama
/// sekali.
///
/// [halamanDari] adalah batas BAWAH entry [terbaru] itu sendiri — BUKAN
/// batas bawah keseluruhan hafalan santri sejak halaman 1. Dipakai
/// pemanggil untuk menampilkan label surah/ayat dari RENTANG entry itu
/// (lewat [QuranMappingService.surahAyatDariRentangHalaman]), supaya
/// konsisten dengan apa yang tertulis di kartu Riwayat — bukan cuma
/// surah/ayat pada satu halaman [halaman] saja, yang bisa menyesatkan
/// kalau entry itu mencakup banyak halaman/surah (mis. "Juz 30 penuh"
/// tapi yang tampil cuma surah pendek di halaman terakhirnya).
({int halaman, int halamanDari, int juz, int tanggal})?
_posisiZiyadahTerakhirDariSetoran(List<SetoranEntryData> setoran) {
  SetoranEntryData? terbaru;
  for (final entry in setoran) {
    if (entry.jenis != 'ziyadah' || entry.tipeInput != 'per_halaman') {
      continue;
    }
    if (entry.halamanDari == null) continue;
    if (terbaru == null || entry.tanggal > terbaru.tanggal) {
      terbaru = entry;
    }
  }
  if (terbaru == null) return null;
  final halamanDari = terbaru.halamanDari!;
  final halaman = terbaru.halamanSampai ?? halamanDari;
  final juz = MushafConstants.juzDariHalaman(halaman);
  if (juz == null) return null;
  return (
    halaman: halaman,
    halamanDari: halamanDari,
    juz: juz,
    tanggal: terbaru.tanggal,
  );
}

/// Posisi Murojaah terkini satu santri — halaman/Juz dari entry
/// Murojaah dengan `tanggal` PALING BARU (bukan halaman tertinggi),
/// dipetakan ke Juz lewat [MushafConstants.juzDariHalaman]. Dipakai
/// [_RekapTab] untuk kartu "Posisi Terakhir", sebagai baris kedua
/// bersebelahan dengan posisi Ziyadah dari
/// [_posisiZiyadahTerakhirDariSetoran].
///
/// Kenapa tanggal PALING BARU, bukan halaman TERTINGGI (kebalikan dari
/// [_posisiZiyadahTerakhirDariSetoran]): Murojaah TIDAK linear/berurutan
/// — santri biasa mengulang secara SIKLUS dari halaman awal hafalannya
/// lagi setelah mencapai batas hafalan yang sudah "matang" dijaga (mis.
/// Ziyadah sudah sampai Juz 5, tapi kapasitas Murojaah baru mantap
/// sampai Juz 3, sehingga Juz 1-3 terus diulang berputar tanpa pernah
/// melewati Juz 3, lalu kembali lagi ke Juz 1 setelah Juz 3). Kalau
/// dipakai "halaman tertinggi" ala Ziyadah, begitu siklus muroja'ah
/// kembali ke halaman awal, kartu akan tetap menampilkan posisi lama
/// yang sudah tidak relevan (padahal santri sedang aktif muroja'ah
/// bagian awal) — "entry paling baru" justru yang paling mewakili "hari
/// ini ustadz sedang menyimak muroja'ah bagian mana".
///
/// Sama seperti [_posisiZiyadahTerakhirDariSetoran]: HANYA
/// `jenis == 'murojaah'` dan HANYA `tipeInput == 'per_halaman'`. Kalau
/// lebih dari satu entry Murojaah punya `tanggal` kalender yang sama
/// (persis), entri dengan `tanggal` (timestamp, bukan cuma kalender)
/// TERBESAR yang dipakai — mewakili entry yang dicatat paling akhir
/// pada hari itu. Null kalau santri belum pernah punya setoran murojaah
/// per_halaman sama sekali.
///
/// [halamanDari] adalah batas bawah entry [terbaru] itu sendiri — lihat
/// catatan [halamanDari] yang sama di [_posisiZiyadahTerakhirDariSetoran]
/// untuk kenapa ini dipisah dari [halaman] (batas atas).
({int halaman, int halamanDari, int juz, int tanggal})?
_posisiMurojaahTerakhirDariSetoran(List<SetoranEntryData> setoran) {
  SetoranEntryData? terbaru;
  for (final entry in setoran) {
    if (entry.jenis != 'murojaah' || entry.tipeInput != 'per_halaman') {
      continue;
    }
    if (entry.halamanDari == null) continue;
    if (terbaru == null || entry.tanggal > terbaru.tanggal) {
      terbaru = entry;
    }
  }
  if (terbaru == null) return null;
  final halamanDari = terbaru.halamanDari!;
  final halaman = terbaru.halamanSampai ?? halamanDari;
  final juz = MushafConstants.juzDariHalaman(halaman);
  if (juz == null) return null;
  return (
    halaman: halaman,
    halamanDari: halamanDari,
    juz: juz,
    tanggal: terbaru.tanggal,
  );
}

/// RIWAYAT — [_cariCheckpointBulanSebelumnya] dan
/// [_hitungHalamanBaruSejakCheckpoint] (checkpoint posisi relatif ke
/// tanggal entry terakhir + set-difference halaman baru) DIHAPUS dari
/// sini — [_KartuPosisiTerakhir] sekarang memakai tabel "Bulan ini -
/// Agustus / Bulan lalu - Juli / Total" yang membandingkan JUMLAH
/// HALAMAN DISETOR per bulan KALENDER langsung dari
/// [_ItemBulanRekap.ziyadahHalaman]/[murojaahHalaman] (sudah dihitung
/// [_kelompokkanSetoranPerBulan]), relatif ke DateTime.now() — lebih
/// sederhana dan tidak² lagi butuh checkpoint terpisah yang relatif ke
/// tanggal entry terakhir.

/// Nama bulan singkat (3 huruf) — dipakai label kolom "Bulan ini -
/// Agustus" / "Bulan lalu - Juli" pada [_KartuPosisiTerakhir]. Terpisah
/// dari [_formatTanggalTunggal] (yang butuh hari+bulan+tahun lengkap
/// untuk konteks libur) karena di sini hanya butuh nama bulan saja.
const List<String> _namaBulanPendekPosisi = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// Kartu "Posisi Terakhir" — ringkasan snapshot halaman & Juz terkini
/// untuk Ziyadah DAN Murojaah berdampingan, ditampilkan sekali di atas
/// daftar bulan pada [_RekapTab] (BUKAN diulang per bulan seperti
/// [_KartuRekapBulan]), karena sifatnya status terkini, bukan rekap
/// historis suatu periode. Gaya visual mengikuti [_ProfileSoftCard] +
/// aksen [AppColors.accent] (bukan [AppColors.primary] yang sudah
/// dipakai badge Ziyadah) supaya kartu ini terlihat sebagai sorotan
/// tersendiri, bukan bagian dari list bulan di bawahnya.
///
/// [posisiZiyadah] WAJIB (kartu ini hanya dirender pemanggil kalau
/// posisi Ziyadah tersedia, lihat [_RekapTab.build]) — makna "posisi
/// terkini" paling utama tetap progres hafalan baru (Ziyadah).
/// [posisiMurojaah] OPSIONAL: null kalau santri belum pernah punya
/// setoran murojaah per_halaman sama sekali (mis. baru mulai dicatat,
/// atau halaqoh memakai mode per_ayat) — baris Murojaah tidak
/// dirender sama sekali dalam kasus itu, bukan menampilkan "-" atau 0
/// yang bisa disalahartikan sebagai "belum pernah muroja'ah apa pun".
///
/// [bulanIni]/[bulanLalu]/[labelZiyadahBulanIni]/[labelZiyadahBulanLalu]/
/// [labelZiyadahTotal]/[labelMurojaahBulanIni]/[labelMurojaahBulanLalu]/
/// [labelMurojaahTotal] — data tabel "Periode Ini - Agustus / Periode
/// Lalu - Juli / Total" yang dirender [_BarisPosisi] di bawah tiap
/// baris posisi, menggantikan box "Bulan lalu (...)" + badge "+N hal."
/// versi sebelumnya.
///
/// PERUBAHAN PENTING (selaras dengan PDF/TabelRekapKertas): label-label
/// ini BUKAN lagi jumlah halaman polos (int), melainkan STRING berbasis
/// Juz — dihitung [_RekapTabState.build] lewat
/// [himpunanHalamanZiyadah]/[himpunanHalamanMurojaah]/
/// [formatRangeJuzMurojaah]/[MushafConstants.formatHimpunanHalamanSebagaiJuz]
/// (rekap_kertas.dart), fungsi yang SAMA PERSIS dipakai PDF rekap kertas
/// — supaya kartu ini dan PDF selalu menampilkan angka/label yang
/// konsisten, tidak lagi dua konsep berbeda ("union Juz kumulatif" di
/// PDF vs "selisih halaman polos" di sini). Selalu dirender (tidak
/// pernah null/opsional) — string kosong kalau belum ada setoran pada
/// periode itu, bukan baris yang hilang.
class _KartuPosisiTerakhir extends StatelessWidget {
  const _KartuPosisiTerakhir({
    required this.posisiZiyadah,
    this.posisiMurojaah,
    required this.bulanIni,
    required this.bulanLalu,
    required this.labelZiyadahBulanIni,
    required this.labelZiyadahBulanLalu,
    required this.labelZiyadahTotal,
    required this.labelMurojaahBulanIni,
    required this.labelMurojaahBulanLalu,
    required this.labelMurojaahTotal,
  });

  final ({int halaman, int halamanDari, int juz, int tanggal}) posisiZiyadah;
  final ({int halaman, int halamanDari, int juz, int tanggal})? posisiMurojaah;

  /// Kalender SEKARANG ([DateTime.now()]) dan bulan sebelumnya — dipakai
  /// tabel "Periode Ini - Agustus / Periode Lalu - Juli / Total" pada
  /// [_BarisPosisi]. SENGAJA beda konsep dari posisi/checkpoint di atas
  /// (yang relatif ke tanggal entry terakhir santri) — tabel ini
  /// literal "bulan kalender berjalan", dihitung sekali di
  /// [_RekapTab.build] supaya [bulanIni]/[bulanLalu] konsisten dipakai
  /// baik untuk Ziyadah maupun Murojaah.
  final DateTime bulanIni;
  final DateTime bulanLalu;

  /// Label Ziyadah "Periode Ini"/"Periode Lalu" — POSISI (Juz+halaman
  /// entry TANGGAL PALING BARU s.d. titik itu), format
  /// [MushafConstants.formatPosisiJuz] (mis. "Juz 2 - Hal. 40", atau
  /// "Juz 30" kalau posisinya persis di batas akhir Juz) — SAMA PERSIS
  /// pola dengan kolom "Periode Ini"/"Periode Lalu" Ziyadah di
  /// TabelRekapKertas/PDF. BUKAN himpunan kumulatif seperti Murojaah di
  /// bawah — Ziyadah bersifat "sedang di posisi mana", bukan "Juz apa
  /// saja yang sudah dikuasai". String kosong kalau santri belum punya
  /// setoran Ziyadah sama sekali s.d. titik itu.
  final String labelZiyadahBulanIni;
  final String labelZiyadahBulanLalu;

  /// Label Ziyadah "Total" — Juz-Juz yang BARU penuh sampai akhir bulan
  /// ini (tidak menghitung ulang Juz yang sudah penuh sebelum bulan ini
  /// dimulai), dari [MushafConstants.formatHimpunanHalamanSebagaiJuz]
  /// dengan `halamanPenuhSebelumnya`.
  final String labelZiyadahTotal;

  /// Padanan [labelZiyadahBulanIni]/[labelZiyadahBulanLalu] untuk
  /// Murojaah — dari [formatRangeJuzMurojaah] (daftar Juz kumulatif,
  /// mis. "Juz 1-3, Juz 5 (Hal. 121-125)"), BUKAN
  /// [formatHimpunanHalamanSebagaiJuz] seperti Ziyadah, karena Murojaah
  /// bersifat siklik (lihat catatan desain [formatRangeJuzMurojaah]).
  final String labelMurojaahBulanIni;
  final String labelMurojaahBulanLalu;

  /// Padanan [labelZiyadahTotal] untuk Murojaah.
  final String labelMurojaahTotal;

  @override
  Widget build(BuildContext context) {
    // Info surah/ayat TURUNAN opsional — sama prinsip non-breaking
    // dengan pemakaian QuranMappingService di rekap_kertas.dart: kalau
    // service belum isReady atau lookup tidak ketemu, kartu tetap
    // tampil seperti semula (cuma "Halaman X · Juz Y"), TIDAK PERNAH
    // throw atau kosong karena ini.
    final mapping = context.watch<QuranMappingService>();

    // Dipakai RENTANG (halamanDari..halamanSampai dari entry sumbernya),
    // BUKAN surahAyatDariHalaman(satu halaman saja) — supaya konsisten
    // dengan label yang tampil di kartu Riwayat untuk entry yang sama.
    // Entry yang mencakup banyak halaman/surah (mis. "Juz 30 penuh" =
    // halaman 582-604, dari An-Naba sampai An-Nas) sebelumnya salah
    // ditampilkan seolah cuma surah pendek di halaman TERAKHIRnya saja
    // (mis. "Al-Ikhlas - An-Nas") kalau dilihat dari satu halaman 604.
    String? surahAyatLabelUntuk(int halamanDari, int halamanSampai) {
      if (!mapping.isReady) return null;
      final range = mapping.surahAyatDariRentangHalaman(
        halamanDari,
        halamanSampai,
      );
      if (range == null) return null;
      return QuranMappingService.formatSurahAyat(range);
    }

    return _ProfileSoftCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header "Posisi Terakhir" — di-center horizontal (bukan
            // rata kiri seperti sebelumnya) dan dibungkus chip soft-3D
            // (surfaceMuted + compactRaisedShadows) supaya menonjol
            // sebagai judul kartu, bukan sekadar baris ikon+teks polos.
            // Pola ini SAMA dengan chip soft-3D lain di app (mis. header
            // _CollapsibleFormatSection di form_setoran_screen.dart) —
            // bukan gaya baru, konsisten dengan bahasa visual yang
            // sudah ada.
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(
                    AppSurfaces.controlRadius,
                  ),
                  boxShadow: AppSurfaces.compactRaisedShadows,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.bookmark_outline,
                        size: 18,
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Posisi Terakhir',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            _BarisPosisi(
              label: 'Ziyadah',
              icon: Icons.auto_stories_outlined,
              color: AppColors.primary,
              posisi: posisiZiyadah,
              surahAyatLabel: surahAyatLabelUntuk(
                posisiZiyadah.halamanDari,
                posisiZiyadah.halaman,
              ),
              bulanIni: bulanIni,
              bulanLalu: bulanLalu,
              labelBulanIni: labelZiyadahBulanIni,
              labelBulanLalu: labelZiyadahBulanLalu,
              labelTotal: labelZiyadahTotal,
            ),
            // Baris Murojaah HANYA kalau ada riwayat murojaah
            // per_halaman — lihat catatan [posisiMurojaah] di
            // atas kenapa null bukan ditampilkan sebagai "-"/0.
            if (posisiMurojaah != null) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1),
              ),
              _BarisPosisi(
                label: 'Murojaah',
                icon: Icons.replay_outlined,
                color: AppColors.accent,
                posisi: posisiMurojaah!,
                surahAyatLabel: surahAyatLabelUntuk(
                  posisiMurojaah!.halamanDari,
                  posisiMurojaah!.halaman,
                ),
                bulanIni: bulanIni,
                bulanLalu: bulanLalu,
                labelBulanIni: labelMurojaahBulanIni,
                labelBulanLalu: labelMurojaahBulanLalu,
                labelTotal: labelMurojaahTotal,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Satu baris "Label — Halaman X · Juz Y" (+ surah/ayat opsional, +
/// tabel "Periode Ini"/"Periode Lalu"/"Total" berbasis Juz) di dalam
/// [_KartuPosisiTerakhir] — dipakai dua kali (Ziyadah, Murojaah) supaya
/// keduanya konsisten secara visual, hanya beda [label]/[icon]/[color],
/// data [posisi], dan
/// [bulanIni]/[bulanLalu]/[labelBulanIni]/[labelBulanLalu]/[labelTotal].
/// [icon]/[color] SENGAJA disamakan dengan [_BarisJenisRekap] (kartu
/// rekap bulanan) — Ziyadah selalu [Icons.auto_stories_outlined]/
/// [AppColors.primary], Murojaah selalu [Icons.replay_outlined]/
/// [AppColors.accent] — supaya satu bahasa visual yang sama dipakai di
/// seluruh tab Rekap, bukan dua pola warna berbeda untuk konsep yang
/// sama.
class _BarisPosisi extends StatelessWidget {
  const _BarisPosisi({
    required this.label,
    required this.icon,
    required this.color,
    required this.posisi,
    this.surahAyatLabel,
    required this.bulanIni,
    required this.bulanLalu,
    required this.labelBulanIni,
    required this.labelBulanLalu,
    required this.labelTotal,
  });

  final String label;
  final IconData icon;
  final Color color;
  final ({int halaman, int halamanDari, int juz, int tanggal}) posisi;
  final String? surahAyatLabel;

  /// Bulan kalender berjalan dan bulan sebelumnya — dipakai untuk label
  /// header kolom tabel ("Periode Ini - Agustus" / "Periode Lalu -
  /// Juli"). Sama untuk baris Ziyadah maupun Murojaah (diteruskan apa
  /// adanya dari [_KartuPosisiTerakhir]).
  final DateTime bulanIni;
  final DateTime bulanLalu;

  /// Label [label] (Ziyadah/Murojaah) untuk kolom "Periode Ini"/"Periode
  /// Lalu"/"Total" — string berbasis Juz (mis. "3 Juz 12 hal." untuk
  /// Ziyadah, "Juz 1-3, Juz 5 (Hal. 121-125)" untuk Murojaah), SUDAH
  /// diformat pemanggil ([_RekapTabState.build]) lewat fungsi yang sama
  /// dipakai PDF rekap kertas (rekap_kertas.dart) — lihat catatan
  /// [_KartuPosisiTerakhir] untuk daftar fungsi sumbernya. String kosong
  /// kalau santri belum punya setoran [label] sama sekali pada periode
  /// itu (BUKAN null/baris hilang — supaya tabel selalu tampil 3 kolom
  /// utuh dan bisa dibandingkan apa adanya).
  final String labelBulanIni;
  final String labelBulanLalu;
  final String labelTotal;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Baris ikon + label + posisi — TETAP indented (icon 36px +
        // spacing 12px) seperti sebelumnya.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  // Posisi SEKARANG — headline utama baris ini, ukuran
                  // lebih besar & lebih tegas dari baris "Bulan lalu" di
                  // bawahnya supaya jelas mana yang posisi terkini vs
                  // pembanding historis (dulu keduanya sama beratnya,
                  // sulit dibedakan sekilas).
                  //
                  // fontSize 14.5 (bukan 15) — pengurangan kecil disengaja
                  // untuk melonggarkan kepadatan kartu secara keseluruhan
                  // (kartu ini menumpuk banyak elemen: label, headline,
                  // subtitle surah/ayat, tabel bulan). Label "Ziyadah"/
                  // "Murojaah" di atasnya sudah cukup memberi konteks,
                  // sehingga headline "Halaman X · Juz Y" tidak perlu
                  // seberat label kartu itu sendiri.
                  Text(
                    'Halaman ${posisi.halaman} · Juz ${posisi.juz}',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  // Baris tambahan OPSIONAL — mis. "Al-An'am 111-127".
                  // Null-check: tidak dirender kalau lookup gagal/belum
                  // siap, kartu tetap utuh tanpa baris ini.
                  if (surahAyatLabel != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        surahAyatLabel!,
                        style: const TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        // Tabel "Periode ini - Agustus / Periode lalu - Juli" + baris
        // "Total" terpisah — SENGAJA DI LUAR Row ikon di atas (bukan
        // lagi di dalam Expanded yang indented ke kanan icon) supaya
        // box-nya melebar PENUH sepanjang kartu, sejajar dengan tepi
        // kiri icon dan tepi kanan kartu.
        //
        // REDESAIN (dari 3 kolom sejajar flex 3:3:2 ke 2 kolom +
        // baris Total terpisah): label di sini kini bisa berupa STRING
        // Juz yang panjang & variatif (mis. "Juz 29-30, Juz 1-2", "3
        // Juz 19 hal.") — BEDA dari versi lama yang selalu angka
        // pendek ("40 hal."). Row 3-kolom sempit (flex 2 untuk Total)
        // membuat teks panjang WRAP ke baris kedua, mendorong tinggi
        // baris jadi tidak seragam antar kolom dan baseline value
        // ketiga kolom jadi tidak sejajar — terlihat berantakan
        // terutama untuk Murojaah yang labelnya paling sering panjang.
        // 2 kolom (Periode Ini/Periode Lalu, masing-masing separuh
        // lebar penuh) memberi ruang wrap 2x lebih lega per kolom
        // tanpa saling mendorong (masing-masing Expanded independen,
        // wrap salah satu tidak memengaruhi tinggi baris lain). Baris
        // "Total" dipisah ke bawahnya sendiri (lebar penuh, sejajar
        // Row.spaceBetween) karena secara konsep memang beda: bukan
        // snapshot titik waktu seperti dua kolom di atas, melainkan
        // ringkasan akumulasi — dipisah divider tipis + given
        // treatment lebih ringkas (bukan card terpisah) supaya tetap
        // terasa satu kesatuan info, bukan tiga hal yang dipaksa
        // sejajar.
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: AppColors.textSecondary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _KolomPeriodePosisi(
                        label:
                            'Periode ini · '
                            '${_namaBulanPendekPosisi[bulanIni.month - 1]}',
                        nilai: labelBulanIni.isEmpty
                            ? 'Belum ada'
                            : labelBulanIni,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _KolomPeriodePosisi(
                        label:
                            'Periode lalu · '
                            '${_namaBulanPendekPosisi[bulanLalu.month - 1]}',
                        nilai: labelBulanLalu.isEmpty
                            ? 'Belum ada'
                            : labelBulanLalu,
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Container(
                    height: 1,
                    color: AppColors.textSecondary.withValues(alpha: 0.12),
                  ),
                ),
                // Baris Total — lebar penuh, label kiri + nilai kanan
                // (bukan lagi kolom sempit ketiga) supaya nilai
                // sepanjang apa pun ("1 Juz 19 hal.") selalu muat satu
                // baris tanpa mendesak kolom lain.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        // Label "Total" berbasis Juz-Juz yang BARU
                        // penuh sampai akhir periode ini (bukan lagi
                        // selisih |bulan ini - bulan lalu| dalam
                        // halaman polos) — lihat catatan
                        // [_KartuPosisiTerakhir.labelZiyadahTotal].
                        labelTotal.isEmpty ? 'Belum ada' : labelTotal,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Satu kolom "Periode Ini"/"Periode Lalu" pada tabel mini
/// [_BarisPosisi] — label kecil di atas (mis. "Periode ini · Agu"),
/// nilai tebal di bawah, DIBIARKAN wrap ke lebih dari satu baris kalau
/// [nilai] panjang (mis. "Juz 29-30, Juz 1-2") TANPA mendesak kolom
/// sebelahnya, karena masing-masing kolom adalah [Expanded] independen
/// dalam [Row] (tinggi baris ditentukan kolom TERTINGGI saja, wrap satu
/// kolom tidak memaksa kolom lain ikut wrap).
class _KolomPeriodePosisi extends StatelessWidget {
  const _KolomPeriodePosisi({required this.label, required this.nilai});

  final String label;
  final String nilai;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          nilai,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

/// Tab Rekap — ringkasan ziyadah/murojaah per bulan kalender untuk satu
/// santri, terbaru dulu, collapsed by default kecuali bulan berjalan.
/// Sama pola dengan [_PencapaianTab]: satu [StreamBuilder] atas
/// [SetoranEntryDao.streamBySantri] (dikonsumsi lewat
/// [SetoranProvider]), dikelompokkan ulang tiap kali stream emit lewat
/// [_kelompokkanSetoranPerBulan].
class _RekapTab extends StatefulWidget {
  const _RekapTab({required this.santriId});

  final String santriId;

  @override
  State<_RekapTab> createState() => _RekapTabState();
}

class _RekapTabState extends State<_RekapTab> {
  // Sama alasan caching di initState dengan [_PencapaianTabState]: tab
  // ini ada di dalam TabBarView yang bisa di-rebuild oleh AnimatedBuilder
  // FAB saat swipe, jadi identitas stream harus stabil antar rebuild.
  late Stream<List<SetoranEntryData>> _setoranStream;

  final Set<int> _bulanTerbuka = {};
  bool _defaultExpandSudahDiterapkan = false;

  @override
  void initState() {
    super.initState();
    _subscribeStream();
  }

  @override
  void didUpdateWidget(covariant _RekapTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.santriId != widget.santriId) {
      _subscribeStream();
      _bulanTerbuka.clear();
      _defaultExpandSudahDiterapkan = false;
    }
  }

  void _subscribeStream() {
    _setoranStream = context.read<SetoranProvider>().streamBySantri(
      widget.santriId,
    );
  }

  /// Default expand bulan berjalan saja — sama pola dengan
  /// [_PencapaianTabState._terapkanDefaultExpand].
  void _terapkanDefaultExpand(List<_ItemBulanRekap> bulanList) {
    if (_defaultExpandSudahDiterapkan) return;
    final now = DateTime.now();
    final keyBulanIni = now.year * 12 + now.month;
    if (bulanList.any((b) => b.key == keyBulanIni)) {
      _bulanTerbuka.add(keyBulanIni);
    } else if (bulanList.isNotEmpty) {
      _bulanTerbuka.add(bulanList.first.key);
    }
    _defaultExpandSudahDiterapkan = true;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<SetoranEntryData>>(
      stream: _setoranStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          // Skeleton siap pakai di widgets/common (KartuHariSkeleton,
          // UjianCardSkeleton) meniru bentuk kartu tab lain (garis warna
          // + judul + badge) yang berbeda dari bentuk kartu rekap ini
          // (ikon bulat + dua blok Ziyadah/Murojaah) — dipakai di sini
          // akan mismatch dengan konten asli yang muncul sesudahnya,
          // jadi cukup indicator loading polos.
          return const Center(child: CircularProgressIndicator());
        }

        final setoran = snapshot.data ?? [];
        if (setoran.isEmpty) {
          return const _EmptyRekap();
        }

        final bulanList = _kelompokkanSetoranPerBulan(setoran);
        _terapkanDefaultExpand(bulanList);
        final posisiZiyadahTerakhir = _posisiZiyadahTerakhirDariSetoran(
          setoran,
        );
        final posisiMurojaahTerakhir = _posisiMurojaahTerakhirDariSetoran(
          setoran,
        );

        // Tabel "Periode Ini - Agustus / Periode Lalu - Juli / Total" pada
        // [_KartuPosisiTerakhir] — relatif ke KALENDER SEKARANG
        // (DateTime.now()) sesuai makna literal "bulan ini"/"bulan lalu",
        // kalau entry terakhir bulan Juni tapi dibuka user di Agustus,
        // tabel ini tetap menampilkan Agustus (kosong) sebagai "periode
        // ini", bukan diam-diam melompat ke Juni.
        //
        // DISELARASKAN dengan PDF/TabelRekapKertas (bukan lagi selisih
        // halaman polos ala [_ItemBulanRekap.ziyadahHalaman]/
        // [murojaahHalaman]) — dihitung langsung dari [setoran] mentah
        // lewat 3 snapshot himpunan halaman KUMULATIF (s.d. akhir bulan
        // sebelum bulan lalu / s.d. akhir bulan lalu / s.d. akhir bulan
        // ini), memakai fungsi PUBLIK yang SAMA PERSIS dipakai PDF rekap
        // kertas (himpunanHalamanZiyadah/himpunanHalamanMurojaah/
        // formatRangeJuzMurojaah/MushafConstants.
        // formatHimpunanHalamanSebagaiJuz — lihat rekap_kertas.dart) —
        // satu sumber kebenaran konseptual yang sama dengan
        // [hitungHalamanBulanIniLalu], hanya dipanggil langsung di sini
        // (bukan lewat [hitungTotalRekapKertas]/[RekapKertasRow] penuh)
        // karena layar ini bekerja dari [List<SetoranEntryData>] mentah,
        // bukan lewat [SetoranRepository.rekapKertasSantri].
        final now = DateTime.now();
        final bulanSebelumnyaDate = DateTime(now.year, now.month - 1);
        final anchorBulanIni = AppTimestamp.awalHari(
          DateTime(now.year, now.month, 1),
        );

        // Ziyadah — "Periode Ini"/"Periode Lalu" BUKAN himpunan
        // kumulatif (beda dari Murojaah) — PDF/TabelRekapKertas
        // menampilkan POSISI (Juz+halaman entry TANGGAL PALING BARU
        // s.d. titik itu), lewat [posisiZiyadahTerakhirDariSetoran] +
        // [MushafConstants.formatPosisiJuz] (lihat
        // `_rekapKertasBarisPosisiJuzMiniPdf` di pdf_helpers.dart) — HANYA
        // "Total" yang memakai himpunan kumulatif
        // ([formatHimpunanHalamanSebagaiJuz]). Posisi "Periode Lalu" =
        // entry Ziyadah TERBARU sebelum awal bulan ini (s.d. akhir bulan
        // lalu).
        //
        // "Periode Ini" HARUS kosong kalau TIDAK ADA entry Ziyadah baru
        // sejak [anchorBulanIni] — BUKAN "posisi kumulatif s.d.
        // sekarang" seperti sebelumnya (bug: kalau santri belum setor
        // apa pun bulan ini, posisi kumulatif s.d. sekarang = posisi
        // kumulatif s.d. akhir bulan lalu, sehingga "Periode Ini" ikut
        // tampil terisi dan identik dengan "Periode Lalu", padahal
        // belum ada setoran sama sekali bulan ini). Maka dicek dulu
        // ADA-tidaknya entry Ziyadah per_halaman dengan
        // `tanggal >= anchorBulanIni`; kalau tidak ada, label dipaksa
        // kosong walau [posisiZiyadahTerakhirDariSetoran] (yang
        // memindai seluruh riwayat) tetap mengembalikan posisi lama.
        final adaZiyadahBulanIni = setoran.any(
          (e) =>
              e.jenis == 'ziyadah' &&
              e.tipeInput == 'per_halaman' &&
              e.tanggal >= anchorBulanIni,
        );
        final posisiZiyadahPeriodeLalu = posisiZiyadahTerakhirDariSetoran(
          setoran,
          sebelumTanggal: anchorBulanIni,
        );
        final posisiZiyadahPeriodeIni = !adaZiyadahBulanIni
            ? null
            : posisiZiyadahTerakhirDariSetoran(setoran);

        final labelZiyadahBulanIni = posisiZiyadahPeriodeIni == null
            ? ''
            : MushafConstants.formatPosisiJuz(
                posisiZiyadahPeriodeIni.juz,
                posisiZiyadahPeriodeIni.halaman,
              );
        final labelZiyadahBulanLalu = posisiZiyadahPeriodeLalu == null
            ? ''
            : MushafConstants.formatPosisiJuz(
                posisiZiyadahPeriodeLalu.juz,
                posisiZiyadahPeriodeLalu.halaman,
              );

        // Himpunan kumulatif Ziyadah HANYA dibutuhkan untuk label
        // "Total" (Juz-Juz yang BARU penuh s.d. akhir periode ini,
        // tidak menghitung ulang Juz yang sudah penuh sebelum bulan ini
        // — lihat [MushafConstants.formatHimpunanHalamanSebagaiJuz]),
        // BUKAN untuk "Periode Ini"/"Periode Lalu" (di atas).
        final himpunanZiyadahBulanLalu = himpunanHalamanZiyadah(
          setoran,
          sebelumTanggal: anchorBulanIni,
        );
        final himpunanZiyadahBulanIni = himpunanHalamanZiyadah(setoran);
        final labelZiyadahTotal =
            MushafConstants.formatHimpunanHalamanSebagaiJuz(
              himpunanZiyadahBulanIni,
              halamanPenuhSebelumnya: himpunanZiyadahBulanLalu,
            );

        // Murojaah — padanan persis di atas, plus label range per-Juz
        // ("Periode Ini"/"Periode Lalu") lewat [formatRangeJuzMurojaah].
        //
        // [himpunanMurojaahBulanIni] (kumulatif s.d. SEKARANG, tanpa
        // batas bawah tanggal) tetap dipakai apa adanya untuk "Total"
        // di bawah (aman — dipakai sebagai SELISIH terhadap
        // [himpunanMurojaahBulanLalu] lewat
        // [formatHimpunanHalamanSebagaiJuz], jadi otomatis kosong kalau
        // memang tidak ada entry baru bulan ini). TAPI untuk label
        // "Periode Ini" (baris di bawah ini) himpunan itu TIDAK BOLEH
        // dipakai langsung — sama bug-nya dengan Ziyadah di atas:
        // kalau tidak ada setoran Murojaah baru bulan ini, himpunan
        // kumulatif s.d. sekarang = identik dengan himpunan s.d. akhir
        // bulan lalu, sehingga [formatRangeJuzMurojaah] akan
        // menampilkan range LAMA seolah itu "Periode Ini". Maka dicek
        // dulu ADA-tidaknya entry Murojaah per_halaman dengan
        // `tanggal >= anchorBulanIni`; kalau tidak ada, label "Periode
        // Ini" dipaksa kosong.
        final himpunanMurojaahBulanLalu = himpunanHalamanMurojaah(
          setoran,
          sebelumTanggal: anchorBulanIni,
        );
        final himpunanMurojaahBulanIni = himpunanHalamanMurojaah(setoran);

        final adaMurojaahBulanIni = setoran.any(
          (e) =>
              e.jenis == 'murojaah' &&
              e.tipeInput == 'per_halaman' &&
              e.tanggal >= anchorBulanIni,
        );
        final labelMurojaahBulanIni = !adaMurojaahBulanIni
            ? ''
            : formatRangeJuzMurojaah(himpunanMurojaahBulanIni, setoran);
        final labelMurojaahBulanLalu = formatRangeJuzMurojaah(
          himpunanMurojaahBulanLalu,
          setoran,
        );
        final labelMurojaahTotal =
            MushafConstants.formatHimpunanHalamanSebagaiJuz(
              himpunanMurojaahBulanIni,
              halamanPenuhSebelumnya: himpunanMurojaahBulanLalu,
            );

        return CustomScrollView(
          slivers: [
            const SliverPadding(padding: EdgeInsets.only(top: 16)),
            if (posisiZiyadahTerakhir != null)
              SliverPadding(
                // Bottom 24 (bukan 16) — beri jarak yang jelas ke header
                // bulan (sticky) di bawahnya, karena keduanya konteks
                // berbeda: kartu ini "status terkini", sedangkan daftar
                // bulan "rekap historis". Sebelumnya cuma 16, terlihat
                // menyatu dengan header bulan pertama saat header itu
                // pinned tepat di bawahnya.
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverToBoxAdapter(
                  child: _KartuPosisiTerakhir(
                    posisiZiyadah: posisiZiyadahTerakhir,
                    posisiMurojaah: posisiMurojaahTerakhir,
                    bulanIni: now,
                    bulanLalu: bulanSebelumnyaDate,
                    labelZiyadahBulanIni: labelZiyadahBulanIni,
                    labelZiyadahBulanLalu: labelZiyadahBulanLalu,
                    labelZiyadahTotal: labelZiyadahTotal,
                    labelMurojaahBulanIni: labelMurojaahBulanIni,
                    labelMurojaahBulanLalu: labelMurojaahBulanLalu,
                    labelMurojaahTotal: labelMurojaahTotal,
                  ),
                ),
              ),
            for (
              var indexBulan = 0;
              indexBulan < bulanList.length;
              indexBulan++
            )
              // SliverMainAxisGroup wajib — sama alasan dengan
              // [_RiwayatGabunganTabState._buildSliverBulan]: tanpa ini
              // tiap SliverPersistentHeader(pinned: true) menumpuk
              // permanen di atas begitu terlewati scroll.
              SliverMainAxisGroup(
                slivers: _buildSliverBulanRekap(bulanList[indexBulan]),
              ),
            const SliverPadding(padding: EdgeInsets.only(bottom: 96)),
          ],
        );
      },
    );
  }

  List<Widget> _buildSliverBulanRekap(_ItemBulanRekap bulan) {
    final terbuka = _bulanTerbuka.contains(bulan.key);

    return [
      SliverPersistentHeader(
        pinned: true,
        delegate: _HeaderBulanRekapDelegate(
          bulan: bulan,
          terbuka: terbuka,
          onTap: () => setState(() {
            if (terbuka) {
              _bulanTerbuka.remove(bulan.key);
            } else {
              _bulanTerbuka.add(bulan.key);
            }
          }),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        sliver: SliverToBoxAdapter(
          child: AnimatedSize(
            duration: AppMotion.normal,
            curve: AppMotion.easeOut,
            alignment: Alignment.topCenter,
            child: terbuka
                ? _KartuRekapBulan(bulan: bulan)
                : const SizedBox.shrink(),
          ),
        ),
      ),
    ];
  }
}

/// Header sticky per bulan di tab Rekap — gaya visual identik dengan
/// [_HeaderBulan] dan [_HeaderBulanUjian] supaya ketiga tab terasa satu
/// sistem, ringkasannya menampilkan jumlah hari setoran bulan itu.
class _HeaderBulanRekapDelegate extends SliverPersistentHeaderDelegate {
  _HeaderBulanRekapDelegate({
    required this.bulan,
    required this.terbuka,
    required this.onTap,
  });

  final _ItemBulanRekap bulan;
  final bool terbuka;
  final VoidCallback onTap;

  static const _tinggi = 56.0;

  @override
  double get minExtent => _tinggi;

  @override
  double get maxExtent => _tinggi;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return _HeaderBulanRekap(bulan: bulan, terbuka: terbuka, onTap: onTap);
  }

  @override
  bool shouldRebuild(covariant _HeaderBulanRekapDelegate oldDelegate) {
    return oldDelegate.bulan.hariSetoran != bulan.hariSetoran ||
        oldDelegate.terbuka != terbuka;
  }
}

class _HeaderBulanRekap extends StatelessWidget {
  const _HeaderBulanRekap({
    required this.bulan,
    required this.terbuka,
    required this.onTap,
  });

  final _ItemBulanRekap bulan;
  final bool terbuka;
  final VoidCallback onTap;

  String get _ringkasan {
    if (bulan.hariSetoran == 0) return 'Belum ada setoran';
    return '${bulan.hariSetoran} hari setoran';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: Material(
        color: AppColors.background,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
              boxShadow: AppSurfaces.compactRaisedShadows,
              border: const Border(
                left: BorderSide(color: AppColors.primary, width: 3),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Text(
                        _labelBulan(bulan.tahun, bulan.bulan),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: AppColors.primary,
                        ),
                      ),
                      const Text(
                        ' · ',
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          _ringkasan,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: terbuka ? 0.5 : 0,
                  duration: AppMotion.fast,
                  curve: AppMotion.easeOut,
                  child: const Icon(
                    Icons.expand_more,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Isi kartu satu bulan di tab Rekap — dua blok (Ziyadah, Murojaah),
/// masing-masing menampilkan total ayat dan/atau total halaman sebagai
/// baris terpisah (lihat catatan desain di [_ItemBulanRekap]). Blok
/// yang jenis-nya tidak punya setoran sama sekali bulan itu tetap
/// ditampilkan dengan angka nol, supaya konsisten kelihatan dua-duanya
/// tiap bulan alih-alih menghilang/muncul yang bisa membingungkan.
class _KartuRekapBulan extends StatelessWidget {
  const _KartuRekapBulan({required this.bulan});

  final _ItemBulanRekap bulan;

  @override
  Widget build(BuildContext context) {
    return _ProfileSoftCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _BarisJenisRekap(
              label: 'Ziyadah',
              icon: Icons.auto_stories_outlined,
              color: AppColors.primary,
              ayat: bulan.ziyadahAyat,
              halaman: bulan.ziyadahHalaman,
              labelJuz: bulan.labelJuzZiyadah,
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1),
            ),
            _BarisJenisRekap(
              label: 'Murojaah',
              icon: Icons.replay_outlined,
              color: AppColors.accent,
              ayat: bulan.murojaahAyat,
              halaman: bulan.murojaahHalaman,
              labelJuz: bulan.labelJuzMurojaah,
            ),
          ],
        ),
      ),
    );
  }
}

/// Satu blok jenis (Ziyadah/Murojaah) dalam [_KartuRekapBulan] — baris
/// teks gabungan ("4 Juz · 45 ayat"), TERPISAH secara nilai dari ayat
/// (tidak dikonversi satu sama lain — lihat [_ItemBulanRekap]). Label
/// Juz PRESISI (bukan lagi perkiraan dari count halaman, lihat
/// [_formatJumlah]) — baris yang angkanya nol tetap dirender (bukan
/// disembunyikan) supaya ustadz bisa membedakan "santri ini memang
/// tidak pernah dicatat per-ayat" dari "datanya hilang".
class _BarisJenisRekap extends StatelessWidget {
  const _BarisJenisRekap({
    required this.label,
    required this.icon,
    required this.color,
    required this.ayat,
    required this.halaman,
    required this.labelJuz,
  });

  final String label;
  final IconData icon;
  final Color color;
  final int ayat;
  final int halaman;

  /// Label Juz presisi untuk [halaman] bulan ini — dari
  /// [_ItemBulanRekap.labelJuzZiyadah]/`labelJuzMurojaah` (hasil
  /// [MushafConstants.formatHimpunanHalamanSebagaiJuz]). Null kalau
  /// [halaman] 0 bulan ini.
  final String? labelJuz;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _formatJumlah(labelJuz: labelJuz, ayat: ayat),
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

}

/// "4 Juz" / "3 Juz 12 hal." / "45 ayat" / "4 Juz · 45 ayat" kalau
/// bulan itu ada dua-duanya / "Belum ada setoran" kalau dua-duanya
/// kosong. Top-level (bukan instance method) supaya dipakai bersama
/// kalau ada widget baris rekap lain di masa depan.
///
/// [labelJuz] sudah presisi (bukan perkiraan) — dari
/// [_ItemBulanRekap.labelJuzZiyadah]/`labelJuzMurojaah`, dihitung dari
/// keanggotaan Juz sungguhan pada HIMPUNAN HALAMAN UNIK yang pernah
/// disetor/dimuroja'ahkan (union, halaman yang sama tidak dihitung
/// dobel walau diulang di hari lain, dan Juz yang sudah penuh di
/// bulan-bulan sebelumnya tidak dihitung ulang) — lihat catatan desain
/// panjang di [_kelompokkanSetoranPerBulan] dan [hitungTotalRekapKertas]
/// untuk alasannya. TIDAK LAGI memakai
/// [MushafConstants.juzPenuhDariJumlahHalaman] (count-based, cuma
/// perkiraan "N halaman ≈ M juz" yang bisa salah kalau halamannya
/// tidak berurutan dari batas Juz yang sama, mis. santri mulai dari
/// Juz 30 lalu mundur ke Juz 1) — sekarang konsisten presisi dengan
/// kartu "Posisi Terakhir" dan PDF Rekap Kertas
/// ([RekapKertasRow.labelTotalJuzZiyadah]).
String _formatJumlah({required String? labelJuz, required int ayat}) {
  if (labelJuz == null && ayat == 0) return 'Belum ada setoran';
  if (labelJuz != null && ayat > 0) return '$labelJuz · $ayat ayat';
  if (labelJuz != null) return labelJuz;
  return '$ayat ayat';
}

/// Empty state tab Rekap — santri belum punya setoran sama sekali.
/// Gaya visual sama dengan [_EmptyPencapaian]/[_EmptyRiwayat]: lingkaran
/// soft-background di belakang icon outlined, bukan icon telanjang.
class _EmptyRekap extends StatelessWidget {
  const _EmptyRekap();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        const SizedBox(height: 40),
        Center(
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: AppColors.textSecondary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              boxShadow: AppSurfaces.raisedShadows,
            ),
            child: const Icon(
              Icons.bar_chart_outlined,
              size: 32,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Belum ada rekap',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Rekap ziyadah dan murojaah bulanan akan muncul di sini '
          'setelah ada setoran tercatat.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

/// Bottom sheet edit percobaan ujian yang sudah tercatat — mengubah
/// cakupan/jenis tes/hasil/catatan saja. Tanggal sengaja tidak bisa
/// diedit di sini, konsisten dengan kontrak
/// [UjianKenaikanRepository.ubahUjian] dan pola yang sama di
/// [_EditKehadiranSheet]: kalau tanggalnya yang salah, hapus baris ini
/// dan catat ulang lewat form "" pada tanggal yang
/// benar.
class _EditUjianSheet extends StatefulWidget {
  const _EditUjianSheet({required this.ujian});

  final UjianKenaikanData ujian;


  @override
  State<_EditUjianSheet> createState() => _EditUjianSheetState();
}

class _EditUjianSheetState extends State<_EditUjianSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _cakupanController;
  late final TextEditingController _jenisTesController;
  late final TextEditingController _catatanController;
  late HasilUjian _hasil;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _cakupanController = TextEditingController(text: widget.ujian.cakupan);
    _jenisTesController = TextEditingController(text: widget.ujian.jenisTes);
    _catatanController = TextEditingController(text: widget.ujian.catatan);
    _hasil = hasilUjianFromValue(widget.ujian.hasil);
  }

  @override
  void dispose() {
    _cakupanController.dispose();
    _jenisTesController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<UjianKenaikanProvider>().ubahUjian(
        id: widget.ujian.id,
        cakupan: _cakupanController.text.trim(),
        jenisTes: _jenisTesController.text.trim(),
        hasil: _hasil,
        catatan: _catatanController.text.trim().isEmpty
            ? null
            : _catatanController.text.trim(),
      );
      if (!mounted) return;
      navigator.pop();
      AppSnackBar.success(context, 'Ujian diperbarui.', messenger: messenger);
    } on Exception catch (error) {
      if (!mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Edit Ujian', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextFormField(
                controller: _cakupanController,
                decoration: const InputDecoration(
                  labelText: 'Cakupan yang diuji',
                  hintText: 'mis. Juz 5, Al-Mulk, Ayat 1-100 Al-Baqarah',
                ),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Cakupan tidak boleh kosong'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _jenisTesController,
                decoration: const InputDecoration(
                  labelText: 'Jenis tes',
                  hintText: "mis. Tasmi', Tanya Jawab",
                ),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Jenis tes tidak boleh kosong'
                    : null,
              ),
              const SizedBox(height: 12),
              RadioGroup<HasilUjian>(
                groupValue: _hasil,
                onChanged: (value) => setState(() => _hasil = value!),
                child: Row(
                  children: [
                    Expanded(
                      child: RadioListTile<HasilUjian>(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Lulus'),
                        value: HasilUjian.lulus,
                      ),
                    ),
                    Expanded(
                      child: RadioListTile<HasilUjian>(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Tidak Lulus'),
                        value: HasilUjian.tidakLulus,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _catatanController,
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isSubmitting ? null : _simpan,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Simpan Perubahan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet form catat percobaan ujian kenaikan — cakupan & jenis
/// tes teks bebas (lihat catatan desain di tabel [UjianKenaikan]),
/// hasil lulus/tidak lulus, catatan opsional, tanggal, dan dropdown
/// "Dicatat oleh" mengikuti pola persis [FormSetoranScreen] supaya
/// konsisten dengan form lain di app.
class _FormCatatUjianSheet extends StatefulWidget {
  const _FormCatatUjianSheet({required this.santri, required this.halaqohId});

  final SantriData santri;
  final String halaqohId;

  @override
  State<_FormCatatUjianSheet> createState() => _FormCatatUjianSheetState();
}

class _FormCatatUjianSheetState extends State<_FormCatatUjianSheet> {
  final _formKey = GlobalKey<FormState>();
  final _cakupanController = TextEditingController();
  final _jenisTesController = TextEditingController();
  final _catatanController = TextEditingController();

  HasilUjian _hasil = HasilUjian.lulus;
  DateTime _tanggal = DateTime.now();
  String? _dicatatOlehPencatatId;
  bool _sedangMenyimpan = false;

  // Di-cache di initState (bukan dibuat inline di StreamBuilder) —
  // sebelumnya `stream:` memanggil streamByHalaqoh(...) langsung di
  // build(), sehingga TIAP setState yang tidak berhubungan sama sekali
  // dengan daftar pencatat (mis. _tanggal, _sedangMenyimpan, _hasil) ikut
  // membuat instance Stream baru → dropdown "Dicatat oleh" balik ke
  // ConnectionState.waiting sesaat, dan logic "set default ke pencatat
  // utama" di bawah bisa terpicu ulang dan menimpa pilihan yang sudah
  // dipilih user secara manual.
  late final Stream<List<PencatatData>> _pencatatStream;

  @override
  void initState() {
    super.initState();
    _pencatatStream = context.read<PencatatProvider>().streamByHalaqoh(
      widget.halaqohId,
    );
  }

  @override
  void dispose() {
    _cakupanController.dispose();
    _jenisTesController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  Future<void> _pilihTanggal() async {
    final dipilih = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (dipilih != null) setState(() => _tanggal = dipilih);
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;
    if (_dicatatOlehPencatatId == null) {
      AppSnackBar.info(context, 'Pilih pencatat terlebih dahulu.');
      return;
    }

    setState(() => _sedangMenyimpan = true);
    try {
      await context.read<UjianKenaikanProvider>().catatUjian(
        santriId: widget.santri.id,
        halaqohId: widget.halaqohId,
        dicatatOlehPencatatId: _dicatatOlehPencatatId!,
        cakupan: _cakupanController.text.trim(),
        jenisTes: _jenisTesController.text.trim(),
        hasil: _hasil,
        tanggal: _tanggal,
        catatan: _catatanController.text.trim().isEmpty
            ? null
            : _catatanController.text.trim(),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        AppSnackBar.error(context, 'Gagal menyimpan: $error');
      }
    } finally {
      if (mounted) setState(() => _sedangMenyimpan = false);
    }
  }

  Widget _buildDicatatOlehDropdown() {
    return StreamBuilder<List<PencatatData>>(
      stream: _pencatatStream,
      builder: (context, snapshot) {
        final pencatatList = snapshot.data ?? [];

        if (_dicatatOlehPencatatId == null && pencatatList.isNotEmpty) {
          final utama = pencatatList.firstWhere(
            (p) => p.peran == 'utama',
            orElse: () => pencatatList.first,
          );
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _dicatatOlehPencatatId = utama.id);
          });
        }

        return DropdownButtonFormField<String>(
          initialValue: _dicatatOlehPencatatId,
          decoration: const InputDecoration(labelText: 'Dicatat oleh'),
          items: pencatatList
              .map((p) => DropdownMenuItem(value: p.id, child: Text(p.nama)))
              .toList(),
          onChanged: (value) => setState(() => _dicatatOlehPencatatId = value),
          hint: const Text('Pilih pencatat'),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppSurfaces.cardRadius),
          ),
          boxShadow: AppSurfaces.raisedShadows,
        ),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Catat Ujian',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _cakupanController,
                  decoration: const InputDecoration(
                    labelText: 'Cakupan yang diuji',
                    hintText: 'mis. Juz 5, Al-Mulk, Ayat 1-100 Al-Baqarah',
                  ),
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? 'Cakupan tidak boleh kosong'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _jenisTesController,
                  decoration: const InputDecoration(
                    labelText: 'Jenis tes',
                    hintText: "mis. Tasmi', Tanya Jawab",
                  ),
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? 'Jenis tes tidak boleh kosong'
                      : null,
                ),
                const SizedBox(height: 12),
                RadioGroup<HasilUjian>(
                  groupValue: _hasil,
                  onChanged: (value) => setState(() => _hasil = value!),
                  child: Row(
                    children: [
                      Expanded(
                        child: RadioListTile<HasilUjian>(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Lulus'),
                          value: HasilUjian.lulus,
                        ),
                      ),
                      Expanded(
                        child: RadioListTile<HasilUjian>(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Tidak Lulus'),
                          value: HasilUjian.tidakLulus,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                InkWell(
                  onTap: _pilihTanggal,
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Tanggal'),
                    child: Text(_formatTanggalUjian(_tanggal)),
                  ),
                ),
                const SizedBox(height: 12),
                _buildDicatatOlehDropdown(),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _catatanController,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (opsional)',
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _sedangMenyimpan ? null : _simpan,
                    child: _sedangMenyimpan
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Simpan'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Sheet Edit Profil Santri — prefilled dari data santri yang sudah ada
/// (beda dari `_TambahSantriSheet` di DaftarSantriScreen yang khusus
/// tambah baru dan selalu memanggil `tambahSantri`). Dibuka lewat menu
/// titik tiga di header ProfilSantriScreen. Simpan lewat
/// `ubahDataSantri` (hanya field yang berubah, sisanya dikirim apa
/// adanya karena semua field di form ini wajib diisi).
class _EditProfilSantriSheet extends StatefulWidget {
  const _EditProfilSantriSheet({required this.santri});

  final SantriData santri;

  @override
  State<_EditProfilSantriSheet> createState() => _EditProfilSantriSheetState();
}

class _EditProfilSantriSheetState extends State<_EditProfilSantriSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaController;
  late final TextEditingController _kelasController;
  late final TextEditingController _waController;
  late final TextEditingController _waliController;

  // Path foto BARU yang dipilih user (belum disalin ke folder aplikasi
  // sendiri — itu baru terjadi di _simpan, sama seperti pola
  // _TambahSantriSheet). null berarti "tidak ganti foto", BUKAN "hapus
  // foto" — beda dengan _fotoPath awal yang null kalau santri memang
  // belum punya foto sama sekali.
  String? _fotoPathBaru;
  bool _sedangMenyimpan = false;

  @override
  void initState() {
    super.initState();
    _namaController = TextEditingController(text: widget.santri.nama);
    _kelasController = TextEditingController(text: widget.santri.kelas ?? '');
    _waController = TextEditingController(text: widget.santri.noWaWali ?? '');
    _waliController = TextEditingController(text: widget.santri.namaWali ?? '');
  }

  @override
  void dispose() {
    _namaController.dispose();
    _kelasController.dispose();
    _waController.dispose();
    _waliController.dispose();
    super.dispose();
  }

  String? _required(String? value) {
    if ((value ?? '').trim().isEmpty) return 'Wajib diisi.';
    return null;
  }

  Future<void> _pickFoto() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
    );
    if (!mounted || image == null) return;
    setState(() => _fotoPathBaru = image.path);
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _sedangMenyimpan = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final santriProvider = context.read<SantriProvider>();

      // Foto disalin ke folder aplikasi sendiri DULU (kalau user ganti
      // foto), baru path permanennya dikirim bersama field lain dalam
      // satu panggilan ubahDataSantri — beda dari _TambahSantriSheet
      // yang terpaksa dua panggilan terpisah (foto baru bisa disalin
      // setelah santriId ada dari hasil insert). Di sini santriId
      // sudah ada dari awal (widget.santri.id), jadi tidak perlu
      // dipecah.
      String? fotoPermanen;
      if (_fotoPathBaru != null) {
        fotoPermanen = await PhotoStorageHelper.simpanFotoSantri(
          santriId: widget.santri.id,
          sourcePath: _fotoPathBaru!,
        );
      }

      await santriProvider.ubahDataSantri(
        id: widget.santri.id,
        nama: _namaController.text.trim(),
        kelas: _kelasController.text.trim(),
        noWaWali: _waController.text.trim(),
        namaWali: _waliController.text.trim(),
        fotoPath: fotoPermanen,
      );

      if (!mounted) return;
      navigator.pop();
      AppSnackBar.success(
        context,
        'Profil santri diperbarui.',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    } finally {
      if (mounted) setState(() => _sedangMenyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final adaFotoLama =
        widget.santri.fotoPath != null &&
        File(widget.santri.fotoPath!).existsSync();
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Edit Profil Santri',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _namaController,
                decoration: InputDecoration(
                  labelText: 'Nama santri',
                  prefixIcon: _softProfileFieldIcon(Icons.person_outline),
                ),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _kelasController,
                decoration: InputDecoration(
                  labelText: 'Kelas (opsional)',
                  prefixIcon: _softProfileFieldIcon(Icons.school_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _waController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'No WA wali (opsional)',
                  prefixIcon: _softProfileFieldIcon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _waliController,
                decoration: InputDecoration(
                  labelText: 'Nama wali (opsional)',
                  prefixIcon: _softProfileFieldIcon(
                    Icons.family_restroom_outlined,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickFoto,
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(
                  _fotoPathBaru != null
                      ? 'Foto baru dipilih'
                      : adaFotoLama
                      ? 'Ganti Foto'
                      : 'Pilih Foto',
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _sedangMenyimpan ? null : _simpan,
                  icon: _sedangMenyimpan
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.save_outlined),
                  label: const Text('Simpan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sheet "Libur Santri" — daftar rentang libur PERSONAL milik satu
/// santri (mis. sedang pulang kampung), terpisah dari libur GLOBAL
/// halaqoh yang dikelola lewat `KelolaLiburScreen` (lihat catatan
/// desain di sana untuk kenapa dipisah tempat kelolanya). Sheet ini
/// hanya query dan menampilkan/menambah/menghapus libur dengan
/// `santriId` terisi — tidak pernah membuat libur global, sehingga
/// tetap konsisten dengan cakupan "khusus santri ini" yang tersirat
/// dari mana sheet ini dibuka.
class _LiburPersonalSheet extends StatefulWidget {
  const _LiburPersonalSheet({required this.santri, required this.halaqohId});

  final SantriData santri;
  final String halaqohId;

  @override
  State<_LiburPersonalSheet> createState() => _LiburPersonalSheetState();
}

class _LiburPersonalSheetState extends State<_LiburPersonalSheet> {
  // Jendela sama seperti KelolaLiburScreen — cukup lebar untuk libur
  // yang baru lewat (masih bisa dihapus kalau salah input) dan libur
  // yang dijadwalkan jauh ke depan, tanpa memuat seluruh riwayat.
  static const _jendelaMundur = Duration(days: 60);
  static const _jendelaMaju = Duration(days: 240);

  bool _sedangTambah = false;

  // Diisi saat tombol edit sebuah libur ditekan — dipakai untuk
  // membedakan mode form inline (tambah vs edit) dan pre-fill datanya.
  // null berarti form (kalau terbuka) dalam mode TAMBAH.
  LiburData? _liburDiedit;

  // Di-cache di initState/_refresh (BUKAN dipanggil inline sebagai
  // parameter `future:` FutureBuilder dari build()) — kalau dipanggil
  // inline, setState yang tidak berhubungan sama sekali dengan daftar
  // libur (mis. toggle _sedangTambah untuk buka/tutup form inline)
  // ikut membuat instance Future BARU tiap rebuild, sehingga
  // FutureBuilder balik ke ConnectionState.waiting dan query
  // berjalan ulang setiap kali form dibuka/ditutup. Pola bug yang
  // sama persis sudah pernah ditemukan & diperbaiki di tempat lain
  // pada file ini (lihat catatan di _RiwayatGabunganTab/_PencapaianTab
  // soal Stream, dan _FormCatatUjianSheet soal Stream juga) — di sini
  // Future, tapi akar masalahnya identik.
  late Future<List<LiburData>> _liburPersonalFuture;

  @override
  void initState() {
    super.initState();
    _muatUlangLiburPersonal();
  }

  void _muatUlangLiburPersonal() {
    final now = DateTime.now();
    _liburPersonalFuture = context
        .read<LiburProvider>()
        .getBySantriDalamRentang(
          halaqohId: widget.halaqohId,
          santriId: widget.santri.id,
          dari: now.subtract(_jendelaMundur),
          sampai: now.add(_jendelaMaju),
        )
        .then((semua) {
          // getBySantriDalamRentang mencakup libur GLOBAL halaqoh juga
          // (santriId NULL, lihat LiburDao.getBySantriDalamRentang) — di
          // sheet KHUSUS santri ini, tampilkan hanya yang personal supaya
          // pencatat tidak salah kira bisa menghapus/mengedit libur
          // global dari sini. Filter di layer UI (bukan menambah method
          // DAO baru) karena query gabungan sudah tepat dipakai di
          // tempat lain (rekap), hanya tampilannya di sini yang perlu
          // lebih sempit.
          final personal =
              semua.where((l) => l.santriId == widget.santri.id).toList()
                ..sort((a, b) => a.tanggalMulai.compareTo(b.tanggalMulai));
          return personal;
        });
  }

  void _refresh() => setState(_muatUlangLiburPersonal);

  void _bukaFormTambah() {
    setState(() {
      _liburDiedit = null;
      _sedangTambah = true;
    });
  }

  void _bukaFormEdit(LiburData libur) {
    setState(() {
      _liburDiedit = libur;
      _sedangTambah = true;
    });
  }

  void _tutupFormTambah() {
    setState(() {
      _sedangTambah = false;
      _liburDiedit = null;
      _muatUlangLiburPersonal();
    });
  }

  Future<void> _konfirmasiHapus(LiburData libur) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Libur?'),
        content: Text(
          '"${libur.label}" akan dihapus permanen dan tidak bisa '
          'dikembalikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.warning),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<LiburProvider>().hapusLibur(libur.id);
      if (!mounted) return;
      _refresh();
      AppSnackBar.success(context, 'Libur dihapus.', messenger: messenger);
    } on Exception catch (error) {
      if (!mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Libur ${widget.santri.nama}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            const Text(
              'Hanya berlaku untuk santri ini — bukan seluruh halaqoh.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 16),
            if (_sedangTambah)
              // Flexible + SingleChildScrollView — SAMA pola dengan
              // [_FormLiburSheet] di KelolaLiburScreen (lihat
              // riwayat bug): tanpa ini, Column induk yang
              // `mainAxisSize: MainAxisSize.min` memaksa form
              // mengambil tinggi natural-nya penuh, sehingga begitu
              // keyboard muncul dan tinggi viewport berkurang
              // (viewInsets.bottom), form OVERFLOW ke bawah alih-alih
              // scroll. Flexible mengizinkan form menyusut ke ruang
              // tersisa di dalam ConstrainedBox (maxHeight 0.8 tinggi
              // layar) di atas, dan SingleChildScrollView membuat
              // sisa kontennya bisa digulir kalau tetap tidak muat.
              Flexible(
                child: SingleChildScrollView(
                  child: _FormLiburPersonalInline(
                    santriId: widget.santri.id,
                    halaqohId: widget.halaqohId,
                    liburDiedit: _liburDiedit,
                    onSelesai: _tutupFormTambah,
                    onBatal: () => setState(() {
                      _sedangTambah = false;
                      _liburDiedit = null;
                    }),
                  ),
                ),
              )
            else ...[
              Flexible(
                child: FutureBuilder<List<LiburData>>(
                  future: _liburPersonalFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      // Bukan LiburListSkeleton siap-pakai — widget itu
                      // dibungkus ListView sendiri dengan padding untuk
                      // layar penuh. Di sini konteksnya modal sheet
                      // (Flexible + ConstrainedBox), jadi susun manual dari
                      // LiburTileSkeleton (bentuk identik dengan item asli
                      // di bawah: _ProfileSoftCard + ikon bulat 32px +
                      // title/subtitle + 2 trailing icon-button) — Fase E2
                      // audit motion, Temuan "modal sheet pakai bare
                      // spinner". 2 item cukup untuk mengisi ruang tanpa
                      // terasa berlebihan di sheet yang biasanya pendek.
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 4),
                        child: ShimmerGroup(
                          child: Column(
                            children: [
                              LiburTileSkeleton(),
                              SizedBox(height: 8),
                              LiburTileSkeleton(),
                            ],
                          ),
                        ),
                      );
                    }
                    final liburList = snapshot.data ?? const <LiburData>[];
                    if (liburList.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          'Belum ada libur personal untuk santri ini.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: liburList.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final libur = liburList[index];
                        return _ProfileSoftCard(
                          child: ListTile(
                            leading: _softProfileActionIcon(
                              Icons.event_busy_outlined,
                              color: AppColors.primary,
                            ),
                            title: Text(
                              libur.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(_formatLiburPersonal(libur)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Edit libur',
                                  icon: _softProfileActionIcon(
                                    Icons.edit_outlined,
                                    color: AppColors.primary,
                                  ),
                                  onPressed: () => _bukaFormEdit(libur),
                                ),
                                IconButton(
                                  tooltip: 'Hapus libur',
                                  icon: _softProfileActionIcon(
                                    Icons.delete_outline,
                                    color: AppColors.warning,
                                  ),
                                  onPressed: () => _konfirmasiHapus(libur),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _bukaFormTambah,
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah Libur'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _formatTanggalTunggal(DateTime date) {
  const bulan = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  return '${date.day} ${bulan[date.month - 1]} ${date.year}';
}

String _formatRentangLibur(DateTime mulai, DateTime selesai) {
  final satuHari =
      mulai.year == selesai.year &&
      mulai.month == selesai.month &&
      mulai.day == selesai.day;
  return satuHari
      ? _formatTanggalTunggal(mulai)
      : '${_formatTanggalTunggal(mulai)} — ${_formatTanggalTunggal(selesai)}';
}

// Nama hari untuk label libur mingguan (tipe=1) — duplikat dari daftar
// yang sama di kelola_libur_screen.dart karena keduanya top-level
// private per-file (tidak bisa saling import antar library privat).
// Urutan mengikuti DateTime.weekday: index 0 = Senin (weekday 1) s.d.
// index 6 = Minggu (weekday 7).
const List<String> _namaHariDalamMingguPersonal = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

String _namaHariPersonal(int hariDalamMinggu) =>
    _namaHariDalamMingguPersonal[hariDalamMinggu - 1];

/// Label baris libur personal untuk ditampilkan di daftar — cabang
/// tipe=0 (rentang, lewat [_formatRentangLibur]) vs tipe=1 (mingguan,
/// format "Tiap `<hari>`" dengan opsional keterangan batas akhir).
/// Sama pola dengan `_formatLibur` di `KelolaLiburScreen`.
String _formatLiburPersonal(LiburData libur) {
  if (libur.tipe == 1) {
    final namaHari = _namaHariPersonal(libur.hariDalamMinggu!);
    final tanggalSelesai = libur.tanggalSelesai;
    return tanggalSelesai == null
        ? 'Tiap $namaHari'
        : 'Tiap $namaHari — sampai '
              '${_formatTanggalTunggal(AppTimestamp.toDateTime(tanggalSelesai))}';
  }
  // tipe=0 selalu punya tanggalSelesai (dijaga LiburRepository).
  return _formatRentangLibur(
    AppTimestamp.toDateTime(libur.tanggalMulai),
    AppTimestamp.toDateTime(libur.tanggalSelesai!),
  );
}

/// Form tambah/edit libur personal, ditampilkan INLINE di dalam
/// [_LiburPersonalSheet] (mengganti tampilan daftar sementara) alih-alih
/// sheet baru di atas sheet — sheet-di-atas-sheet terasa berlapis untuk
/// aksi sesederhana ini, dan santriId sudah tetap (tidak perlu dropdown
/// pilih santri seperti form ujian/setoran) sehingga form ini bisa
/// ringkas. Mode ditentukan oleh [liburDiedit] (lihat dokumentasi
/// field-nya) — sama pola tambah/edit dengan `_FormLiburSheet` di
/// `KelolaLiburScreen`.
class _FormLiburPersonalInline extends StatefulWidget {
  const _FormLiburPersonalInline({
    required this.santriId,
    required this.halaqohId,
    required this.onSelesai,
    required this.onBatal,
    this.liburDiedit,
  });

  final String santriId;
  final String halaqohId;
  final VoidCallback onSelesai;
  final VoidCallback onBatal;

  /// null = mode TAMBAH (panggil `LiburProvider.catatLibur`). Diisi =
  /// mode EDIT, form di-pre-fill dari data ini dan saat simpan
  /// memanggil `LiburProvider.ubahLibur` alih-alih catatLibur — sama
  /// pola mode tambah/edit dengan `_FormLiburSheet` di
  /// `KelolaLiburScreen`.
  final LiburData? liburDiedit;

  @override
  State<_FormLiburPersonalInline> createState() =>
      _FormLiburPersonalInlineState();
}

class _FormLiburPersonalInlineState extends State<_FormLiburPersonalInline> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _labelController;
  late DateTime _tanggalMulai;
  late DateTime _tanggalSelesai;
  bool _sedangMenyimpan = false;

  // --- State khusus tipe libur (sama pola dengan _FormLiburSheet di
  // KelolaLiburScreen — lihat komentar di sana untuk penjelasan
  // lengkap tiap field). Bedanya di sini santriId sudah tetap
  // (widget.santriId), jadi libur mingguan yang dibuat lewat form ini
  // otomatis PERSONAL untuk satu santri, bukan global halaqoh.
  int _tipe = 0;
  int? _hariDipilih;
  bool _tanpaBatas = true;
  DateTime? _tanggalSelesaiMingguan;
  bool _tampilkanErrorHari = false;

  bool get _modeEdit => widget.liburDiedit != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.liburDiedit;
    _labelController = TextEditingController(text: existing?.label ?? '');
    _tanggalMulai = existing != null
        ? AppTimestamp.toDateTime(existing.tanggalMulai)
        : DateTime.now();

    if (existing != null && existing.tipe == 1) {
      _tipe = 1;
      _hariDipilih = existing.hariDalamMinggu;
      final existingSelesai = existing.tanggalSelesai;
      _tanpaBatas = existingSelesai == null;
      _tanggalSelesaiMingguan = existingSelesai == null
          ? null
          : AppTimestamp.toDateTime(existingSelesai);
      // _tanggalSelesai (form tipe=0) tetap perlu nilai awal yang
      // valid kalau user beralih ke tab "Rentang tanggal" — default
      // ke tanggalMulai supaya tidak error null saat itu terjadi.
      _tanggalSelesai = _tanggalMulai;
    } else {
      _tipe = 0;
      _tanggalSelesai = existing != null
          ? AppTimestamp.toDateTime(existing.tanggalSelesai!)
          : DateTime.now();
    }
  }

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  Future<void> _pilihTanggalMulai() async {
    final dipilih = await showDatePicker(
      context: context,
      initialDate: _tanggalMulai,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (dipilih == null) return;
    setState(() {
      _tanggalMulai = dipilih;
      if (_tanggalSelesai.isBefore(_tanggalMulai)) {
        _tanggalSelesai = _tanggalMulai;
      }
      final selesaiMingguan = _tanggalSelesaiMingguan;
      if (selesaiMingguan != null && selesaiMingguan.isBefore(_tanggalMulai)) {
        _tanggalSelesaiMingguan = _tanggalMulai;
      }
    });
  }

  Future<void> _pilihTanggalSelesai() async {
    final dipilih = await showDatePicker(
      context: context,
      initialDate: _tanggalSelesai.isBefore(_tanggalMulai)
          ? _tanggalMulai
          : _tanggalSelesai,
      firstDate: _tanggalMulai,
      lastDate: DateTime(2035),
    );
    if (dipilih != null) setState(() => _tanggalSelesai = dipilih);
  }

  /// Date picker "Sampai kapan" untuk libur mingguan yang punya batas
  /// akhir (dipakai hanya saat _tipe == 1 && !_tanpaBatas).
  Future<void> _pilihTanggalSelesaiMingguan() async {
    final awal = _tanggalSelesaiMingguan;
    final dipilih = await showDatePicker(
      context: context,
      initialDate: (awal == null || awal.isBefore(_tanggalMulai))
          ? _tanggalMulai
          : awal,
      firstDate: _tanggalMulai,
      lastDate: DateTime(2035),
    );
    if (dipilih != null) setState(() => _tanggalSelesaiMingguan = dipilih);
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;

    // Validasi field "Hari" (tidak lewat FormField/validator biasa
    // seperti TextFormField — field ini buka sheet, bukan input teks)
    // — kalau tipe mingguan tapi belum pilih hari, tampilkan error di
    // field (lihat _HariDropdownFieldPersonal.hasError) dan batalkan
    // simpan.
    if (_tipe == 1 && _hariDipilih == null) {
      setState(() => _tampilkanErrorHari = true);
      return;
    }

    setState(() => _sedangMenyimpan = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final tanggalSelesaiDikirim = _tipe == 1
          ? (_tanpaBatas ? null : _tanggalSelesaiMingguan)
          : _tanggalSelesai;
      final hariDalamMingguDikirim = _tipe == 1 ? _hariDipilih : null;

      if (_modeEdit) {
        await context.read<LiburProvider>().ubahLibur(
          id: widget.liburDiedit!.id,
          tanggalMulai: _tanggalMulai,
          tanggalSelesai: tanggalSelesaiDikirim,
          label: _labelController.text.trim(),
          tipe: _tipe,
          hariDalamMinggu: hariDalamMingguDikirim,
        );
      } else {
        await context.read<LiburProvider>().catatLibur(
          halaqohId: widget.halaqohId,
          santriId: widget.santriId,
          tanggalMulai: _tanggalMulai,
          tanggalSelesai: tanggalSelesaiDikirim,
          label: _labelController.text.trim(),
          tipe: _tipe,
          hariDalamMinggu: hariDalamMingguDikirim,
        );
      }
      widget.onSelesai();
      if (!mounted) return;
      AppSnackBar.success(
        context,
        _modeEdit ? 'Libur diperbarui.' : 'Libur dicatat.',
        messenger: messenger,
      );
    } on DomainConstraintException catch (error) {
      if (mounted) {
        setState(() => _sedangMenyimpan = false);
        AppSnackBar.error(context, error.message, messenger: messenger);
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _sedangMenyimpan = false);
        AppSnackBar.error(context, error.toString(), messenger: messenger);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FormSectionLabelPersonal('Jenis libur'),
          const SizedBox(height: 8),
          IgnorePointer(
            ignoring: _sedangMenyimpan,
            child: Opacity(
              opacity: _sedangMenyimpan ? 0.5 : 1,
              child: SegmentedToggle<int>(
                value: _tipe,
                options: const {0: 'Rentang tanggal', 1: 'Hari tertentu'},
                onChanged: (value) => setState(() {
                  _tipe = value;
                  _tampilkanErrorHari = false;
                }),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _FormSectionLabelPersonal('Label'),
          const SizedBox(height: 8),
          TextFormField(
            controller: _labelController,
            decoration: const InputDecoration(
              hintText: 'mis. Pulang kampung',
            ),
            validator: (value) => (value == null || value.trim().isEmpty)
                ? 'Label tidak boleh kosong'
                : null,
          ),
          const SizedBox(height: 16),
          // Sama pola AnimatedSwitcher dengan _FormLiburSheet di
          // kelola_libur_screen.dart (dan form_setoran_screen.dart
          // sebelum itu) — ganti Rentang tanggal <-> Hari tertentu
          // sebelumnya menukar section dalam satu frame tanpa
          // transisi. Durasi/curve dari AppMotion (bukan angka baru)
          // supaya konsisten satu bahasa motion dengan form libur
          // global.
          AnimatedSwitcher(
            duration: AppMotion.normal,
            switchInCurve: AppMotion.easeOut,
            switchOutCurve: AppMotion.easeOut,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SizeTransition(sizeFactor: animation, child: child),
            ),
            child: KeyedSubtree(
              key: ValueKey(_tipe),
              child: _tipe == 0
                  ? _buildRentangTanggalSection()
                  : _buildHariTertentuSection(),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _sedangMenyimpan ? null : widget.onBatal,
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _sedangMenyimpan ? null : _simpan,
                  child: _sedangMenyimpan
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(_modeEdit ? 'Simpan Perubahan' : 'Simpan'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Section "Rentang tanggal" (tipe=0) — diekstrak dari `build()`
  /// supaya bisa jadi `child` `AnimatedSwitcher` di atas, dikunci key
  /// `ValueKey(_tipe)`. Isinya sama persis dengan sebelumnya, cuma
  /// dipindah jadi method sendiri.
  Widget _buildRentangTanggalSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _FormSectionLabelPersonal('Rentang tanggal'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(
                  AppSurfaces.controlRadius,
                ),
                onTap: _pilihTanggalMulai,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Dari tanggal',
                  ),
                  child: Text(_formatTanggalTunggal(_tanggalMulai)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(
                  AppSurfaces.controlRadius,
                ),
                onTap: _pilihTanggalSelesai,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Sampai tanggal',
                  ),
                  child: Text(_formatTanggalTunggal(_tanggalSelesai)),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Section "Hari tertentu" (tipe=1) — diekstrak dari `build()` sama
  /// alasan dengan [_buildRentangTanggalSection] di atas.
  Widget _buildHariTertentuSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _FormSectionLabelPersonal('Berlaku sejak'),
        const SizedBox(height: 8),
        InkWell(
          borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
          onTap: _pilihTanggalMulai,
          child: InputDecorator(
            decoration: const InputDecoration(labelText: 'Tanggal mulai'),
            child: Text(_formatTanggalTunggal(_tanggalMulai)),
          ),
        ),
        const SizedBox(height: 16),
        _FormSectionLabelPersonal('Ulangi tiap hari'),
        const SizedBox(height: 8),
        _HariDropdownFieldPersonal(
          hariDipilih: _hariDipilih,
          enabled: !_sedangMenyimpan,
          hasError: _tampilkanErrorHari,
          onDipilih: (hari) => setState(() {
            _hariDipilih = hari;
            _tampilkanErrorHari = false;
          }),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
          ),
          child: CheckboxListTile(
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text(
              'Tanpa batas akhir',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            value: _tanpaBatas,
            onChanged: _sedangMenyimpan
                ? null
                : (value) => setState(() => _tanpaBatas = value ?? true),
          ),
        ),
        if (!_tanpaBatas) ...[
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
            onTap: _pilihTanggalSelesaiMingguan,
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Sampai kapan'),
              child: Text(
                _tanggalSelesaiMingguan == null
                    ? 'Pilih tanggal'
                    : _formatTanggalTunggal(_tanggalSelesaiMingguan!),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Label kecil section — duplikat dari `_FormSectionLabel` di
/// `kelola_libur_screen.dart` (top-level private per-file, tidak bisa
/// saling import antar library privat). Lihat dokumentasi versi
/// aslinya untuk alasan desain lengkap.
class _FormSectionLabelPersonal extends StatelessWidget {
  const _FormSectionLabelPersonal(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
        color: AppColors.textSecondary,
      ),
    );
  }
}

/// Field "Ulangi tiap hari" untuk form libur personal — versi personal
/// dari `_HariDropdownField` di `kelola_libur_screen.dart` (top-level
/// private, tidak bisa lintas file). Sama alasan desain: field ini
/// SATU pilihan dari 7 opsi, jadi dibuat field + sheet selaras dengan
/// field "Tanggal mulai" di sebelahnya, bukan grid tombol.
class _HariDropdownFieldPersonal extends StatelessWidget {
  const _HariDropdownFieldPersonal({
    required this.hariDipilih,
    required this.enabled,
    required this.hasError,
    required this.onDipilih,
  });

  final int? hariDipilih;
  final bool enabled;
  final bool hasError;
  final ValueChanged<int> onDipilih;

  static const _namaLengkap = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  Future<void> _bukaSheet(BuildContext context) async {
    final dipilih = await showModalBottomSheet<int>(
      context: context,
      builder: (_) => _HariSheetContentPersonal(hariTerpilih: hariDipilih),
    );
    if (dipilih != null) onDipilih(dipilih);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
      onTap: enabled ? () => _bukaSheet(context) : null,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Hari',
          errorText: hasError ? 'Pilih salah satu hari.' : null,
          suffixIcon: const Icon(Icons.keyboard_arrow_down),
        ),
        child: Text(
          hariDipilih == null ? 'Pilih hari' : _namaLengkap[hariDipilih! - 1],
          style: hariDipilih == null
              ? const TextStyle(color: AppColors.textSecondary)
              : null,
        ),
      ),
    );
  }
}

class _HariSheetContentPersonal extends StatelessWidget {
  const _HariSheetContentPersonal({required this.hariTerpilih});

  final int? hariTerpilih;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RadioGroup<int>(
        groupValue: hariTerpilih,
        onChanged: (value) => Navigator.of(context).pop(value),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var hari = 1; hari <= 7; hari++)
              RadioListTile<int>(
                title: Text(
                  _HariDropdownFieldPersonal._namaLengkap[hari - 1],
                ),
                value: hari,
              ),
          ],
        ),
      ),
    );
  }
}