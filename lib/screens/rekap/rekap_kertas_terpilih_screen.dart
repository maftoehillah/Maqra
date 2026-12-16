import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/repositories/rekap_kertas.dart';
import '../../providers/setoran_provider.dart';
import '../../services/quran_mapping_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/pdf_helpers.dart';
import '../../utils/share_helpers.dart';
import '../../widgets/common/loading_action_icon.dart';
import '../../widgets/rekap/bulan_tahun_picker.dart';
import '../../widgets/rekap/header_identitas_santri.dart';
import '../../widgets/rekap/tabel_rekap_kertas.dart';
import 'rekap_kertas_halaqoh_screen.dart'
    show namaFilePdfHalaqoh, namaFilePdfSantri;

/// Rekap bergaya kertas untuk santri-santri terpilih — hasil alur
/// "Kirim" setelah user mencentang satu atau beberapa santri dari
/// Daftar Santri lewat salah satu tombol Rekap Murojaah / Rekap
/// Ziyadah / Rekap Murojaah & Ziyadah.
///
/// Menggantikan peran RekapKertasSantriScreen/RekapKertasHalaqohScreen
/// untuk kasus "santri dipilih manual" — kalau [santriIds] cuma berisi
/// satu id, tampilannya secara alami jadi satu blok saja (bukan layar
/// terpisah), dan kalau lebih dari satu, blok-blok santri ditampilkan
/// berturutan sama seperti rekap per-halaqoh.
///
/// Setiap blok santri diawali [HeaderIdentitasSantri] (foto+nama+wali)
/// supaya wali bisa mengenali anaknya di rekap yang dicetak/dibagikan.
/// Label bulan+tahun periode ditaruh di atas tabel (bukan di dalamnya)
/// — lihat [TabelRekapKertas], yang kolom tanggalnya hanya angka hari.
///
/// Struktur FAB: berbeda dari revisi sebelumnya, FAB "Buat PDF" dan
/// checkbox "Pisah per santri" sekarang berada di [Scaffold] yang
/// TIDAK dibungkus [FutureBuilder] — hanya body (`ListView`) yang jadi
/// child FutureBuilder. Sebelumnya seluruh Scaffold (termasuk FAB) ada
/// di dalam FutureBuilder, dan `floatingActionButton: null` saat
/// loading, sehingga FAB benar-benar hilang lalu muncul lagi setiap
/// kali data dimuat ulang (retrigger `_future`). Sekarang FAB tidak
/// pernah null — cukup di-disable via `onPressed: null` saat data
/// belum siap — jadi tidak pernah lenyap/berpindah posisi.
///
/// Periode bulan+tahun (dulu selalu bulan berjalan lewat `_rentang`
/// inline dari `DateTime.now()`) kini disimpan sebagai state
/// [_bulanTerpilih] di level [Scaffold] ini — BUKAN di dalam
/// [_TerpilihBody] seperti pola `_RekapKertasSantriBodyState` — karena
/// layar ini sudah lebih dulu memisahkan rentang tanggal jadi milik
/// parent (diteruskan ke body lewat parameter `rentang`), berbeda dari
/// Santri/Halaqoh yang rentangnya dihitung di dalam body. Pill
/// [BulanTahunPicker] ditaruh di atas [_TerpilihBody] (dalam `Column`
/// menggantikan body langsung), sehingga tetap terlihat & bisa ditekan
/// saat body memuat ulang, sama seperti pola pill "tetap tampil saat
/// loading" di Santri/Halaqoh.
class RekapKertasTerpilihScreen extends StatefulWidget {
  const RekapKertasTerpilihScreen({
    required this.santriIds,
    required this.mode,
    required this.halaqohNama,
    super.key,
  });

  /// Id santri yang dicentang user sebelum menekan "Kirim". Urutan
  /// tampil mengikuti urutan hasil query (nama, lihat
  /// [SetoranRepository.rekapKertasSantriTerpilih]), bukan urutan
  /// centang, karena hasilnya diambil per-santri dari database.
  final List<String> santriIds;

  /// Jenis rekap yang dipilih user lewat salah satu dari 3 tombol aksi
  /// (Rekap Murojaah / Rekap Ziyadah / Rekap Murojaah & Ziyadah).
  final ModeRekapKertas mode;

  /// Nama halaqoh untuk judul layar dan nama file PDF — santri
  /// terpilih diasumsikan berasal dari halaqoh yang sama sesuai alur
  /// akses (dipilih dari satu Daftar Santri), meski
  /// [SetoranRepository.rekapKertasSantriTerpilih] sendiri tidak
  /// mensyaratkan itu.
  final String halaqohNama;

  @override
  State<RekapKertasTerpilihScreen> createState() =>
      _RekapKertasTerpilihScreenState();
}

class _RekapKertasTerpilihScreenState extends State<RekapKertasTerpilihScreen> {
  bool _sedangMembuatPdf = false;

  /// True kalau user mencentang "Pisah per santri" — setiap santri
  /// terpilih menghasilkan file PDF sendiri-sendiri (bukan satu PDF
  /// gabungan), lalu dibagikan sekaligus lewat satu share sheet, sama
  /// polanya dengan FAB PDF di `RekapMultiHalaqohScreen` untuk
  /// multi-halaqoh. Cuma relevan/ditampilkan kalau santri terpilih
  /// lebih dari satu — untuk 1 santri, "gabungan" dan "terpisah" hasil
  /// filenya identik.
  bool _pisahPerSantri = false;

  /// Snapshot blocks terakhir dari FutureBuilder di [_TerpilihBody] —
  /// dipakai FAB/checkbox di level Scaffold ini untuk enable/disable
  /// dan menyusun PDF, tanpa FAB ikut jadi child FutureBuilder itu.
  List<RekapKertasSantri> _blocksTerakhir = const [];
  bool _sedangMemuat = true;

  /// Bulan+tahun periode rekap yang sedang ditampilkan — dulu selalu
  /// bulan berjalan (`DateTime.now()` inline lewat `_rentang`), kini
  /// bisa diganti lewat [BulanTahunPicker] di atas [_TerpilihBody].
  /// Default bulan berjalan, sama seperti perilaku lama.
  BulanTahun _bulanTerpilih = BulanTahun.sekarang();

  String get _judul => switch (widget.mode) {
    ModeRekapKertas.hanyaMurojaah => 'Rekap Murojaah',
    ModeRekapKertas.hanyaZiyadah => 'Rekap Ziyadah',
    ModeRekapKertas.keduanya => 'Rekap Murojaah & Ziyadah',
  };

  /// Nama file PDF: kalau cuma 1 santri terpilih, pakai pola
  /// `rekap_hafalan_<namasantri>` supaya wali/ustadz langsung tahu isinya
  /// punya siapa tanpa buka file dulu — konsisten dengan
  /// [namaFilePdfSantri]. Kalau lebih dari satu, pakai pola
  /// `rekap_halaqoh_<namahalaqoh>` seperti sebelumnya (perilaku rekap
  /// gabungan), konsisten dengan [namaFilePdfHalaqoh].
  String _namaFile(List<RekapKertasSantri> blocks) {
    if (blocks.length == 1) {
      return namaFilePdfSantri(blocks.first.nama, widget.mode);
    }
    return namaFilePdfHalaqoh(widget.halaqohNama, widget.mode);
  }

  /// Rentang tanggal (hari pertama s.d. hari terakhir) bulan yang
  /// sedang dipilih — dulu dihitung inline dari `DateTime.now()`, kini
  /// didelegasikan ke [BulanTahun.rentang].
  ({DateTime dari, DateTime sampai}) get _rentang => _bulanTerpilih.rentang;

  /// "Juli 2026" — bulan+tahun periode, ditampilkan sekali di atas
  /// seluruh tabel (bukan diulang di dalam tabel per baris). Dulu
  /// dihitung manual dari `_rentang` (termasuk penanganan rentang
  /// lintas-bulan yang sebenarnya tidak pernah terjadi karena
  /// `_rentang` lama selalu satu bulan penuh), kini didelegasikan ke
  /// [BulanTahun.label].
  String get _labelBulanTahun => _bulanTerpilih.label;

  /// Dipanggil dari [BulanTahunPicker.onChanged] — ganti periode lalu
  /// picu [_TerpilihBody] memuat ulang data untuk bulan+tahun baru
  /// (lewat `didUpdateWidget`, karena `rentang` yang diteruskan ke body
  /// ikut berubah).
  void _gantiBulan(BulanTahun bulanBaru) {
    if (bulanBaru == _bulanTerpilih) return;
    setState(() => _bulanTerpilih = bulanBaru);
  }

  Future<void> _buatPdf(List<RekapKertasSantri> blocks) async {
    setState(() => _sedangMembuatPdf = true);
    try {
      final rentang = _rentang;
      final doc = await PdfHelpers.buildRekapKertasTerpilihPdf(
        judul: _judul,
        halaqohNama: widget.halaqohNama,
        blocks: blocks,
        mode: widget.mode,
        periodeDari: rentang.dari,
        periodeSampai: rentang.sampai,
        quranMapping: context.read<QuranMappingService>(),
      );
      await Printing.sharePdf(
        bytes: await doc.save(),
        filename: _namaFile(blocks),
      );
    } finally {
      if (mounted) setState(() => _sedangMembuatPdf = false);
    }
  }

  /// Buat PDF untuk SETIAP santri terpilih secara terpisah (satu file
  /// per santri, bukan satu PDF gabungan seperti [_buatPdf]), lalu
  /// bagikan semuanya sekaligus lewat satu share sheet — pola yang
  /// sama dengan tombol PDF global di `RekapMultiHalaqohScreen` untuk
  /// multi-halaqoh. Nama file per santri ikut [namaFilePdfSantri]
  /// (`rekap_hafalan_<namasantri>.pdf`, lowercase).
  Future<void> _buatPdfTerpisah(List<RekapKertasSantri> blocks) async {
    setState(() => _sedangMembuatPdf = true);
    try {
      final rentang = _rentang;
      // Dibaca sekali di luar loop (bukan context.read per-iterasi)
      // karena nilainya tidak berubah selama proses pembuatan semua
      // PDF terpisah ini — sama alasan [rentang] juga dibaca sekali di
      // atas, bukan dipanggil ulang di setiap iterasi.
      final quranMapping = context.read<QuranMappingService>();
      // Pasangan (namaFile, bytes) dijaga selalu 1:1 — sama seperti
      // pola di RekapMultiHalaqohScreen._buatPdfSemuaHalaqoh, supaya
      // namaFileTerpakai dan hasil tidak desync urutan/panjangnya.
      final hasil = <(String namaFile, Uint8List bytes)>[];
      final namaFileTerpakai = <String>{};

      for (final block in blocks) {
        final doc = await PdfHelpers.buildRekapKertasTerpilihPdf(
          judul: _judul,
          halaqohNama: widget.halaqohNama,
          blocks: [block],
          mode: widget.mode,
          periodeDari: rentang.dari,
          periodeSampai: rentang.sampai,
          quranMapping: quranMapping,
        );
        final bytes = await doc.save();

        // Nama file bisa bentrok kalau dua santri punya nama sama
        // persis — file share_plus butuh nama unik dalam satu batch,
        // jadi tambahkan sufiks angka kalau perlu, tanpa mengubah
        // pola nama untuk kasus normal.
        var namaFile = namaFilePdfSantri(block.nama, widget.mode);
        var sufiks = 2;
        while (!namaFileTerpakai.add(namaFile)) {
          namaFile = namaFilePdfSantri('${block.nama}_$sufiks', widget.mode);
          sufiks++;
        }

        hasil.add((namaFile, bytes));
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
    final blocks = _blocksTerakhir;
    final blocksKosong = _sedangMemuat || blocks.isEmpty;

    return Scaffold(
      appBar: AppBar(title: Text(_judul)),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Column(
          children: [
            // Pill + rentang tanggal digabung SATU BARIS (sama pola
            // dengan [RekapKertasSantriScreen]/
            // [RekapKertasHalaqohScreen]) — layar ini TIDAK punya
            // satu "kartu profil" tunggal (isinya banyak blok santri
            // terpilih), jadi pasangan sejajarnya adalah rentang
            // tanggal ("1 Agu 2026 - 31 Agu 2026") — dipindah ke sini
            // dari dalam [_TerpilihBody] (sebelumnya baris pertama
            // ListView-nya) supaya bisa sejajar satu Row dengan pill
            // di level Scaffold ini. [_rentang] tidak bergantung
            // FutureBuilder di dalam [_TerpilihBody] (dihitung
            // langsung dari [_bulanTerpilih]), jadi aman ditampilkan
            // di sini walau body masih loading.
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    '${ShareHelpers.formatTanggalRingkas(_rentang.dari)} - '
                    '${ShareHelpers.formatTanggalRingkas(_rentang.sampai)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                BulanTahunPicker(value: _bulanTerpilih, onChanged: _gantiBulan),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _TerpilihBody(
                santriIds: widget.santriIds,
                mode: widget.mode,
                rentang: _rentang,
                labelBulanTahun: _labelBulanTahun,
                onDataChanged: (blocks, loading) {
                  setState(() {
                    _blocksTerakhir = blocks;
                    _sedangMemuat = loading;
                  });
                },
              ),
            ),
          ],
        ),
      ),
      // FAB tidak pernah null — hanya di-disable selagi memuat/kosong,
      // supaya tidak hilang-muncul setiap kali data dimuat ulang
      // (lihat catatan struktur di [RekapKertasTerpilihScreen]).
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Hanya relevan kalau lebih dari satu santri terpilih —
          // untuk 1 santri, PDF "gabungan" dan "terpisah" sama persis
          // hasilnya, jadi checkbox ini tidak perlu ditampilkan dan
          // membingungkan.
          if (blocks.length > 1)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                boxShadow: AppSurfaces.compactRaisedShadows,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    value: _pisahPerSantri,
                    onChanged: _sedangMembuatPdf
                        ? null
                        : (value) =>
                              setState(() => _pisahPerSantri = value ?? false),
                    visualDensity: VisualDensity.compact,
                  ),
                  const Text(
                    'Pisah per santri',
                    style: TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
          FloatingActionButton.extended(
            onPressed: _sedangMembuatPdf || blocksKosong
                ? null
                : () => (_pisahPerSantri && blocks.length > 1)
                      ? _buatPdfTerpisah(blocks)
                      : _buatPdf(blocks),
            icon: PdfFabIcon(sedangMembuatPdf: _sedangMembuatPdf),
            label: Text(
              (_pisahPerSantri && blocks.length > 1)
                  ? 'Buat PDF per santri'
                  : 'Buat PDF',
            ),
          ),
        ],
      ),
    );
  }
}

/// Isi layar (daftar blok santri) — State terpisah dari
/// [_RekapKertasTerpilihScreenState] supaya reload data hanya
/// men-setState subtree ini, tidak ikut men-setState FAB di Scaffold
/// induk (lihat catatan struktur di [RekapKertasTerpilihScreen]).
class _TerpilihBody extends StatefulWidget {
  const _TerpilihBody({
    required this.santriIds,
    required this.mode,
    required this.rentang,
    required this.labelBulanTahun,
    required this.onDataChanged,
  });

  final List<String> santriIds;
  final ModeRekapKertas mode;
  final ({DateTime dari, DateTime sampai}) rentang;
  final String labelBulanTahun;
  final void Function(List<RekapKertasSantri> blocks, bool loading)
  onDataChanged;

  @override
  State<_TerpilihBody> createState() => _TerpilihBodyState();
}

class _TerpilihBodyState extends State<_TerpilihBody> {
  /// Future rekap saat ini — dibuat sekali di [initState], di-assign
  /// ulang hanya saat `santriIds`/`mode`/`rentang` berubah (lihat
  /// [didUpdateWidget]), supaya rebuild lain tidak diam-diam memicu
  /// query ulang.
  late Future<List<RekapKertasSantri>> _future;

  @override
  void initState() {
    super.initState();
    _future = _muatData();
  }

  @override
  void didUpdateWidget(_TerpilihBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    // `rentang` ikut dicek di sini (selain mode/santriIds) — sumber
    // perubahannya adalah [_bulanTerpilih] di parent
    // ([_RekapKertasTerpilihScreenState]) yang berganti lewat
    // [BulanTahunPicker]. Tanpa kondisi ini, pill akan tampak berganti
    // label tapi tabel tetap menampilkan data bulan lama sampai
    // mode/santriIds ikut berubah.
    if (widget.mode != oldWidget.mode ||
        widget.rentang != oldWidget.rentang ||
        !_sameSantriIds(widget.santriIds, oldWidget.santriIds)) {
      _muatUlang();
    }
  }

  bool _sameSantriIds(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<List<RekapKertasSantri>> _muatData() {
    final setoranProvider = context.read<SetoranProvider>();
    final quranMapping = context.read<QuranMappingService>();
    final rentang = widget.rentang;
    return setoranProvider.rekapKertasSantriTerpilih(
      santriIds: widget.santriIds,
      dari: rentang.dari,
      sampai: rentang.sampai,
      mode: widget.mode,
      quranMapping: quranMapping,
    );
  }

  /// PENTING: closure setState() harus block-body, bukan expression-body
  /// (`() => _future = _muatData()`) — expression-body membuat nilai
  /// closure adalah hasil assignment itu sendiri (`Future<...>`),
  /// sehingga Flutter salah mendeteksinya sebagai closure async dan
  /// melempar "setState() callback argument returned a Future".
  void _muatUlang() {
    setState(() {
      _future = _muatData();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<RekapKertasSantri>>(
      future: _future,
      builder: (context, snapshot) {
        final loading = snapshot.connectionState == ConnectionState.waiting;
        final blocks = snapshot.data ?? const [];

        // Beri tahu parent (FAB/checkbox di Scaffold induk) supaya
        // rebuild dan mengevaluasi ulang enable/disable — dilakukan
        // lewat callback ke State PARENT, bukan setState menembus dari
        // builder ini sendiri, sehingga FAB tidak ikut jadi bagian
        // dari rebuild subtree ini.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onDataChanged(blocks, loading);
        });

        if (loading) {
          return const Center(child: CircularProgressIndicator());
        }

        // Padding horizontal (kiri/kanan) sengaja TIDAK diulang di
        // sini — sudah ditangani sekali oleh `Padding` pembungkus
        // Column (pill + body) di level Scaffold
        // ([_RekapKertasTerpilihScreenState.build]), supaya pill dan
        // isi ListView sejajar tanpa margin ganda.
        //
        // Text rentang tanggal SEBELUMNYA ada di sini sebagai baris
        // pertama — DIPINDAH ke level Scaffold
        // ([_RekapKertasTerpilihScreenState.build]) supaya bisa
        // digabung satu Row dengan [BulanTahunPicker] (rata kanan),
        // lihat catatan di sana. Jangan ditambahkan lagi di sini agar
        // tidak duplikat.
        return ListView(
          padding: const EdgeInsets.only(top: 4, bottom: 32),
          children: [
            if (blocks.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'Tidak ada santri terpilih.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              for (final block in blocks) ...[
                // Label bulan+tahun digabung SATU BARIS dengan header
                // identitas santri (bukan lagi baris sendiri di
                // bawahnya) — sama pola dengan penyelarasan di
                // [RekapKertasSantriScreen]: foto+nama di kiri (lewat
                // Expanded), label bulan nempel di kanan sejajar
                // vertikal dengan avatar+nama. BUKAN [BulanTahunPicker]
                // (label ini statis, tidak bisa di-tap — periode
                // dikontrol satu pill "global" di atas ListView, lihat
                // dokumentasi kelas ini), jadi cukup [Text] biasa,
                // bukan widget pill.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: HeaderIdentitasSantri(
                        nama: block.nama,
                        namaWali: block.namaWali,
                        fotoPath: block.fotoPath,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      widget.labelBulanTahun,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TabelRekapKertas(
                  rows: block.rows,
                  mode: widget.mode,
                  periodeSampai: widget.rentang.sampai,
                  himpunanHalamanZiyadahSebelumPeriode:
                      block.himpunanHalamanZiyadahSebelumPeriode,
                  himpunanHalamanMurojaahSebelumPeriode:
                      block.himpunanHalamanMurojaahSebelumPeriode,
                  juzSebelumPeriode: block.juzSebelumPeriode,
                  posisiZiyadahSebelumPeriode:
                      block.posisiZiyadahSebelumPeriode,
                  halamanBulanIniLalu: block.halamanBulanIniLalu,
                ),
                const SizedBox(height: 24),
              ],
            // Ruang kosong di bawah supaya konten terakhir tidak
            // ketutupan FAB mengambang.
            const SizedBox(height: 64),
          ],
        );
      },
    );
  }
}
