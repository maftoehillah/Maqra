import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/local/database.dart';
import '../../data/repositories/rekap_kertas.dart';
import '../../providers/setoran_provider.dart';
import '../../services/quran_mapping_service.dart';
import '../../utils/app_snackbar.dart';
import '../../utils/app_theme.dart';
import '../../utils/pdf_helpers.dart';
import '../../utils/share_helpers.dart';
import '../../widgets/common/loading_action_icon.dart';
import '../../widgets/rekap/bulan_tahun_picker.dart';
import 'rekap_kertas_halaqoh_screen.dart';

/// Rekap kertas untuk beberapa halaqoh sekaligus — dibuka dari FAB
/// Rekap di Home ketika user mencentang lebih dari satu halaqoh
/// langsung di kartu halaqoh (mode pilih di `HomeScreen`, sama seperti
/// mode pilih santri di Daftar Santri — bukan lagi lewat bottom sheet
/// terpisah). Satu tab per halaqoh dicentang, dan isi tiap tab persis
/// sama dengan [RekapKertasHalaqohScreen] standalone (lewat
/// [RekapKertasHalaqohBody] yang di-reuse) — termasuk header identitas
/// santri dan label bulan/tahun.
///
/// BEDA dari versi standalone:
/// * Tidak ada tombol "Buat PDF" per-tab. Sebagai gantinya ada SATU
///   FAB extended berlabel "Buat PDF" (melayang di kanan bawah,
///   bukan tombol lebar penuh di bawah konten seperti versi
///   standalone) yang menghasilkan PDF terpisah untuk SETIAP halaqoh
///   terpilih (bukan satu file gabungan) lalu membagikannya sekaligus
///   lewat satu share sheet.
/// * SATU periode bulan+tahun global untuk SEMUA tab (bukan per-tab
///   sendiri-sendiri) — lihat [_bulanTerpilih]. Alasan satu bulan
///   global (bukan per-tab): use case multi-halaqoh ini muncul saat
///   user ingin membandingkan/mengirim rekap beberapa halaqoh untuk
///   PERIODE YANG SAMA, dan FAB "Buat PDF" global di layar ini
///   memakai satu rentang tanggal yang sama untuk seluruh halaqoh
///   (lihat [_buatPdfSemuaHalaqoh]) — kalau tiap tab punya bulan
///   sendiri, FAB itu jadi ambigu. Satu pill (digabung satu Row
///   dengan rentang tanggal, rata kanan — sama pola dengan
///   [RekapKertasHalaqohScreen]/[RekapKertasSantriScreen]/
///   [RekapKertasTerpilihScreen]) ditampilkan sekali di atas
///   [TabBarView] (bukan diulang identik di tiap tab), dan
///   [RekapKertasHalaqohBody] tiap tab menerima nilai ini lewat
///   parameter `bulanTerpilih` (mode "controlled" — lihat dokumentasi
///   [RekapKertasHalaqohBody]).
///
/// Kalau cuma satu halaqoh dicentang, `HomeScreen._kirimRekap` tidak
/// membuka layar ini — langsung ke [RekapKertasHalaqohScreen] seperti
/// sebelumnya, karena TabBar satu tab dan FAB PDF global tidak ada
/// gunanya untuk kasus itu.
class RekapMultiHalaqohScreen extends StatefulWidget {
  const RekapMultiHalaqohScreen({
    required this.halaqohList,
    this.mode = ModeRekapKertas.keduanya,
    super.key,
  });

  /// Halaqoh-halaqoh yang dicentang user di kartu halaqoh (mode pilih
  /// `HomeScreen`). Diasumsikan tidak kosong (lihat validasi FAB
  /// "Kirim" di `_HomeScreenState._kirimRekap`).
  final List<HalaqohData> halaqohList;

  /// Jenis rekap yang dipilih user lewat `showRekapPilihanSheet` di
  /// Home — sama untuk semua tab, karena dipilih sekali sebelum layar
  /// ini dibuka.
  final ModeRekapKertas mode;

  @override
  State<RekapMultiHalaqohScreen> createState() =>
      _RekapMultiHalaqohScreenState();
}

class _RekapMultiHalaqohScreenState extends State<RekapMultiHalaqohScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  /// Satu GlobalKey per halaqoh (bukan per index tab) supaya tetap
  /// merujuk body/state Flutter yang benar meski daftar halaqoh
  /// berubah.
  late final Map<String, GlobalKey<RekapKertasHalaqohBodyState>> _bodyKeys;

  bool _sedangMembuatPdf = false;

  /// Bulan+tahun global — SATU nilai yang sama berlaku untuk semua
  /// tab (lihat catatan desain di dokumentasi kelas ini). Default
  /// bulan berjalan, sama seperti perilaku lama sebelum pill ada.
  /// Diteruskan ke tiap [RekapKertasHalaqohBody] lewat parameter
  /// `bulanTerpilih` (mode controlled), dan diperbarui lewat
  /// [_gantiBulan] baik dari pill di layar ini maupun callback
  /// `onBulanBerubah` yang naik dari pill di dalam salah satu tab.
  BulanTahun _bulanTerpilih = BulanTahun.sekarang();

  String get _judul => switch (widget.mode) {
    ModeRekapKertas.hanyaMurojaah => 'Rekap Murojaah',
    ModeRekapKertas.hanyaZiyadah => 'Rekap Ziyadah',
    ModeRekapKertas.keduanya => 'Rekap Kertas',
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: widget.halaqohList.length,
      vsync: this,
    );
    _bodyKeys = {
      for (final halaqoh in widget.halaqohList)
        halaqoh.id: GlobalKey<RekapKertasHalaqohBodyState>(),
    };
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// Rentang tanggal bulan+tahun global saat ini, berlaku sama untuk
  /// semua tab dan untuk [_buatPdfSemuaHalaqoh].
  ({DateTime dari, DateTime sampai}) get _rentang => _bulanTerpilih.rentang;

  /// Ganti bulan+tahun global — dipanggil baik dari pill di layar ini
  /// (di atas [TabBarView]) maupun dari callback `onBulanBerubah` yang
  /// diteruskan ke tiap tab [RekapKertasHalaqohBody] (kalau user
  /// men-tap pill DI DALAM salah satu tab). Kedua sumber berujung ke
  /// setState yang sama, supaya nilai baru mengalir ke SEMUA tab lewat
  /// parameter `bulanTerpilih` yang di-rebuild dengan nilai baru.
  void _gantiBulan(BulanTahun bulanBaru) {
    if (bulanBaru == _bulanTerpilih) return;
    setState(() => _bulanTerpilih = bulanBaru);
  }

  /// Buat PDF untuk SETIAP halaqoh terpilih (satu file per halaqoh,
  /// tetap terpisah — bukan digabung jadi satu dokumen), lalu bagikan
  /// semuanya sekaligus lewat satu share sheet. Rentang tanggal yang
  /// dipakai untuk seluruh halaqoh adalah [_bulanTerpilih] (bulan+tahun
  /// global yang sedang dipilih lewat pill), sama untuk semua tab.
  Future<void> _buatPdfSemuaHalaqoh() async {
    final rentang = _rentang;

    setState(() => _sedangMembuatPdf = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final setoranProvider = context.read<SetoranProvider>();
      final quranMapping = context.read<QuranMappingService>();
      // Pasangan (namaFile, bytes) dijaga selalu 1:1 — halaqoh yang
      // di-skip (blocks kosong) tidak menambah entri sama sekali di
      // sini, supaya tidak ada risiko namaFileTerpakai dan files
      // desync urutan/panjangnya seperti kalau keduanya dikelola
      // sebagai dua koleksi terpisah.
      final hasil = <(String namaFile, Uint8List bytes)>[];
      final namaFileTerpakai = <String>{};

      for (final halaqoh in widget.halaqohList) {
        final blocks = await setoranProvider.rekapKertasHalaqoh(
          halaqohId: halaqoh.id,
          dari: rentang.dari,
          sampai: rentang.sampai,
          mode: widget.mode,
          quranMapping: quranMapping,
        );
        if (blocks.isEmpty) continue;

        final doc = await PdfHelpers.buildRekapKertasHalaqohPdf(
          halaqohNama: halaqoh.nama,
          blocks: blocks,
          periodeDari: rentang.dari,
          periodeSampai: rentang.sampai,
          mode: widget.mode,
        );
        final bytes = await doc.save();

        // Nama file bisa bentrok kalau dua halaqoh punya nama sama
        // persis (mis. "Halaqoh A" dua kali) — file share_plus butuh
        // nama unik dalam satu batch, jadi tambahkan sufiks angka
        // kalau perlu, tanpa mengubah pola nama untuk kasus normal.
        //
        // Pakai namaFilePdfMultiHalaqoh (bukan namaFilePdfHalaqoh yang
        // dipakai alur standalone) — formatnya
        // `rekap_halaqoh_<namahalaqoh>.pdf`, seluruhnya lowercase.
        var namaFile = namaFilePdfMultiHalaqoh(halaqoh.nama, widget.mode);
        var sufiks = 2;
        while (!namaFileTerpakai.add(namaFile)) {
          namaFile = namaFilePdfMultiHalaqoh(
            '${halaqoh.nama}_$sufiks',
            widget.mode,
          );
          sufiks++;
        }

        hasil.add((namaFile, bytes));
      }

      if (hasil.isEmpty) {
        if (!mounted) return;
        AppSnackBar.info(
          context,
          'Belum ada data untuk dibuat PDF pada periode ini.',
          messenger: messenger,
        );
        return;
      }

      await SharePlus.instance.share(
        ShareParams(
          files: [
            for (final (_, bytes) in hasil)
              XFile.fromData(bytes, mimeType: 'application/pdf'),
          ],
          fileNameOverrides: [for (final (nama, _) in hasil) nama],
        ),
      );
    } finally {
      if (mounted) setState(() => _sedangMembuatPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_judul),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            for (final halaqoh in widget.halaqohList) Tab(text: halaqoh.nama),
          ],
        ),
      ),
      body: Column(
        children: [
          // Pill "global" + rentang tanggal digabung SATU BARIS (sama
          // pola dengan [RekapKertasSantriScreen]/
          // [RekapKertasHalaqohScreen]/[RekapKertasTerpilihScreen]) —
          // rata kanan, bukan lagi berdiri sendiri rata kiri. Berlaku
          // untuk semua tab (bukan diulang identik di tiap tab, lihat
          // catatan desain di dokumentasi kelas ini). Baris pill+
          // rentang DI DALAM masing-masing RekapKertasHalaqohBody
          // (tab) disembunyikan otomatis (bukan diulang) karena widget
          // itu menerima `bulanTerpilih` non-null (mode controlled) —
          // menampilkannya lagi di tiap tab akan duplikat dengan pill+
          // rentang global di sini.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    '${ShareHelpers.formatTanggalRingkas(_bulanTerpilih.rentang.dari)} - '
                    '${ShareHelpers.formatTanggalRingkas(_bulanTerpilih.rentang.sampai)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                BulanTahunPicker(
                  value: _bulanTerpilih,
                  onChanged: _gantiBulan,
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                for (final halaqoh in widget.halaqohList)
                  RekapKertasHalaqohBody(
                    key: _bodyKeys[halaqoh.id],
                    halaqoh: halaqoh,
                    mode: widget.mode,
                    bulanTerpilih: _bulanTerpilih,
                    onBulanBerubah: _gantiBulan,
                  ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _sedangMembuatPdf ? null : _buatPdfSemuaHalaqoh,
        tooltip: 'Buat PDF semua halaqoh',
        icon: PdfFabIcon(sedangMembuatPdf: _sedangMembuatPdf),
        label: const Text('Buat PDF'),
      ),
    );
  }
}



