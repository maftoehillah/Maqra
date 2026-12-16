import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../data/local/database.dart';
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
import 'rekap_kertas_halaqoh_screen.dart' show namaFilePdfSantri;

/// Rekap bergaya kertas untuk satu santri — tabel dua kolom
/// Murajaah/Ziyadah (atau satu kolom saja sesuai [mode]), baris
/// kehadiran full-width, meniru layout buku catatan hafalan fisik.
/// Diakses dari Tab Rekap di Profil Santri (tombol "Lihat Rekap
/// Kertas") sesudah user memilih jenis rekap lewat
/// [showRekapPilihanSheet], melengkapi ringkasan angka yang sudah ada
/// di sana, bukan menggantikannya.
///
/// Struktur: FAB "Buat PDF" tetap di [Scaffold] level ini (sama sekali
/// tidak berada di dalam subtree [_RekapKertasSantriBody]), dan body
/// diserahkan ke widget+State terpisah — sama seperti pola
/// `RekapKertasHalaqohScreen`/`RekapKertasHalaqohBody`. Periode dulu
/// selalu bulan berjalan (toggle Mingguan/Bulanan sudah dihapus); kini
/// bisa diganti lewat [BulanTahunPicker] (pill di atas [ListView] body)
/// yang membuka [showBulanTahunSheet]. Pemisahan State ini
/// dipertahankan karena body tetap memuat data lewat FutureBuilder-nya
/// sendiri, sehingga FAB di Scaffold luar tidak ikut rebuild saat body
/// memuat ulang data — termasuk saat body reload akibat ganti bulan.
class RekapKertasSantriScreen extends StatefulWidget {
  const RekapKertasSantriScreen({
    required this.santri,
    required this.halaqohNama,
    this.mode = ModeRekapKertas.keduanya,
    super.key,
  });

  final SantriData santri;
  final String halaqohNama;

  /// Jenis rekap yang dipilih user lewat [showRekapPilihanSheet]
  /// sebelum layar ini dibuka — padanan [RekapKertasHalaqohScreen.mode]
  /// supaya alur "1 santri" dan "banyak santri" konsisten sama-sama
  /// menawarkan pilihan Ziyadah/Murojaah/Semua, bukan cuma yang
  /// terakhir hardcode ke Semua.
  final ModeRekapKertas mode;

  @override
  State<RekapKertasSantriScreen> createState() =>
      _RekapKertasSantriScreenState();
}

class _RekapKertasSantriScreenState extends State<RekapKertasSantriScreen> {
  final _bodyKey = GlobalKey<_RekapKertasSantriBodyState>();
  bool _sedangMembuatPdf = false;

  String get _judul => switch (widget.mode) {
    ModeRekapKertas.hanyaMurojaah => 'Rekap Murojaah',
    ModeRekapKertas.hanyaZiyadah => 'Rekap Ziyadah',
    ModeRekapKertas.keduanya => 'Rekap Hafalan',
  };

  Future<void> _buatPdf() async {
    final bodyState = _bodyKey.currentState;
    if (bodyState == null || _sedangMembuatPdf || bodyState.rowsKosong) {
      return;
    }
    setState(() => _sedangMembuatPdf = true);
    try {
      final rentang = bodyState.rentang;
      final doc = await PdfHelpers.buildRekapKertasSantriPdf(
        santri: widget.santri,
        halaqohNama: widget.halaqohNama,
        rows: bodyState.rows,
        mode: widget.mode,
        periodeDari: rentang.dari,
        periodeSampai: rentang.sampai,
        himpunanHalamanZiyadahSebelumPeriode:
            bodyState.himpunanHalamanZiyadahSebelumPeriode,
        himpunanHalamanMurojaahSebelumPeriode:
            bodyState.himpunanHalamanMurojaahSebelumPeriode,
        juzSebelumPeriode: bodyState.juzSebelumPeriode,
        posisiZiyadahSebelumPeriode: bodyState.posisiZiyadahSebelumPeriode,
        posisiMurojaahSebelumPeriode: bodyState.posisiMurojaahSebelumPeriode,
        halamanBulanIniLalu: bodyState.halamanBulanIniLalu,
        quranMapping: context.read<QuranMappingService>(),
      );
      await Printing.sharePdf(
        bytes: await doc.save(),
        filename: namaFilePdfSantri(widget.santri.nama, widget.mode),
      );
    } finally {
      if (mounted) setState(() => _sedangMembuatPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rowsKosong = _bodyKey.currentState?.rowsKosong ?? true;

    return Scaffold(
      appBar: AppBar(title: Text('$_judul — ${widget.santri.nama}')),
      body: _RekapKertasSantriBody(
        key: _bodyKey,
        santri: widget.santri,
        mode: widget.mode,
        onDataChanged: () => setState(() {}),
      ),
      // FAB melayang, konsisten dengan gaya FAB "Buat PDF" di
      // rekap_kertas_halaqoh_screen.dart dan
      // rekap_kertas_terpilih_screen.dart (Daftar Santri).
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _sedangMembuatPdf || rowsKosong ? null : _buatPdf,
        tooltip: 'Buat PDF',
        icon: PdfFabIcon(sedangMembuatPdf: _sedangMembuatPdf),
        label: const Text('Buat PDF'),
      ),
    );
  }
}

/// Isi layar rekap kertas satu santri (header identitas, rentang
/// tanggal, tabel). State ini sengaja terpisah dari
/// [_RekapKertasSantriScreenState] — lihat catatan struktur di
/// [RekapKertasSantriScreen] — supaya reload data body tidak ikut
/// men-setState FAB di Scaffold induk.
class _RekapKertasSantriBody extends StatefulWidget {
  const _RekapKertasSantriBody({
    required this.santri,
    required this.mode,
    required this.onDataChanged,
    super.key,
  });

  final SantriData santri;
  final ModeRekapKertas mode;
  final VoidCallback onDataChanged;

  @override
  State<_RekapKertasSantriBody> createState() =>
      _RekapKertasSantriBodyState();
}

class _RekapKertasSantriBodyState extends State<_RekapKertasSantriBody> {
  /// Snapshot rows terakhir dari FutureBuilder — dibaca parent
  /// ([RekapKertasSantriScreen]) lewat [_bodyKey] untuk menentukan
  /// enable/disable FAB dan menyusun PDF, tanpa FAB ikut jadi child
  /// FutureBuilder ini.
  List<RekapKertasRow> _rowsTerakhir = const [];

  /// Himpunan halaman Ziyadah yang sudah pernah disetor SEBELUM periode
  /// ini — diteruskan ke [PdfHelpers.buildRekapKertasSantriPdf] supaya
  /// total Ziyadah-Halaman di PDF dihitung lewat selisih ukuran
  /// himpunan, konsisten dengan total yang ditampilkan
  /// [TabelRekapKertas] di layar ini (lihat catatan desain di
  /// [hitungTotalRekapKertas]).
  Set<int> _himpunanHalamanZiyadahSebelumPeriodeTerakhir = const {};

  /// Himpunan halaman Murojaah SEBELUM periode ini — padanan
  /// [_himpunanHalamanZiyadahSebelumPeriodeTerakhir] untuk Murojaah,
  /// diteruskan ke [PdfHelpers.buildRekapKertasSantriPdf] supaya total
  /// Murojaah-Halaman di PDF konsisten dengan [TabelRekapKertas] di
  /// layar ini.
  Set<int> _himpunanHalamanMurojaahSebelumPeriodeTerakhir = const {};

  /// Juz (1-30) posisi Ziyadah TERAKHIR (entry tanggal paling baru)
  /// SEBELUM periode ini — diteruskan ke
  /// [PdfHelpers.buildRekapKertasSantriPdf] supaya kolom "Periode Lalu"
  /// pada tabel mini Ziyadah di PDF konsisten dengan [TabelRekapKertas]
  /// di layar ini.
  int? _juzSebelumPeriodeTerakhir;

  /// Posisi Ziyadah TERAKHIR SEBELUM periode ini (record lengkap Juz +
  /// halaman) — diteruskan ke [PdfHelpers.buildRekapKertasSantriPdf]
  /// supaya kolom "Periode Lalu" bisa menampilkan "Juz X - Hal. Y",
  /// bukan cuma "Juz X" — lihat catatan desain di
  /// [RekapKertasTotal.halamanSebelumPeriode].
  PosisiRekapKertas? _posisiZiyadahSebelumPeriodeTerakhir;

  /// Posisi Murojaah TERAKHIR SEBELUM periode ini — padanan
  /// [_juzSebelumPeriodeTerakhir] untuk Murojaah, diteruskan ke
  /// [PdfHelpers.buildRekapKertasSantriPdf].
  PosisiRekapKertas? _posisiMurojaahSebelumPeriodeTerakhir;

  /// 4 angka "halaman bulan ini"/"bulan lalu" (Ziyadah + Murojaah) —
  /// diteruskan ke [PdfHelpers.buildRekapKertasSantriPdf] supaya tabel
  /// mini "Bulan ini/Bulan lalu/Total" (baris Murojaah) dan kolom
  /// "Periode Ini/Periode Lalu" (baris Ziyadah, lihat
  /// [TabelRekapKertas._buildBarisPosisiJuzMini]) di PDF terisi
  /// (sebelumnya tidak pernah diteruskan sama sekali sehingga selalu
  /// tampil 0 di PDF).
  HalamanBulanIniLalu? _halamanBulanIniLaluTerakhir;

  List<RekapKertasRow> get rows => _rowsTerakhir;
  bool get rowsKosong => _rowsTerakhir.isEmpty;
  Set<int> get himpunanHalamanZiyadahSebelumPeriode =>
      _himpunanHalamanZiyadahSebelumPeriodeTerakhir;
  Set<int> get himpunanHalamanMurojaahSebelumPeriode =>
      _himpunanHalamanMurojaahSebelumPeriodeTerakhir;
  int? get juzSebelumPeriode => _juzSebelumPeriodeTerakhir;
  PosisiRekapKertas? get posisiZiyadahSebelumPeriode =>
      _posisiZiyadahSebelumPeriodeTerakhir;
  PosisiRekapKertas? get posisiMurojaahSebelumPeriode =>
      _posisiMurojaahSebelumPeriodeTerakhir;
  HalamanBulanIniLalu? get halamanBulanIniLalu =>
      _halamanBulanIniLaluTerakhir;
  ({DateTime dari, DateTime sampai}) get rentang => _bulanTerpilih.rentang;

  /// Bulan+tahun periode rekap yang sedang ditampilkan — dulu selalu
  /// bulan berjalan (`DateTime.now()` inline lewat `_rentang`), kini
  /// bisa diganti lewat [BulanTahunPicker] di atas [ListView] body.
  /// Default bulan berjalan, sama seperti perilaku lama.
  BulanTahun _bulanTerpilih = BulanTahun.sekarang();

  /// Future rekap saat ini — dibuat di [initState], lalu diganti ulang
  /// (bukan cuma di-set dalam [setState] langsung) tiap [_bulanTerpilih]
  /// berubah lewat [_gantiBulan], supaya [FutureBuilder] memicu fetch
  /// baru alih-alih menampilkan hasil cache Future lama.
  late Future<RekapKertasSantriTunggal> _future;

  @override
  void initState() {
    super.initState();
    _future = _muatData();
  }

  Future<RekapKertasSantriTunggal> _muatData() {
    final setoranProvider = context.read<SetoranProvider>();
    final quranMapping = context.read<QuranMappingService>();
    final rentang = _bulanTerpilih.rentang;
    return setoranProvider.rekapKertasSantri(
      santriId: widget.santri.id,
      dari: rentang.dari,
      sampai: rentang.sampai,
      mode: widget.mode,
      quranMapping: quranMapping,
    );
  }

  /// Dipanggil dari [BulanTahunPicker.onChanged] — ganti periode lalu
  /// muat ulang data untuk bulan+tahun yang baru dipilih. Snapshot rows
  /// lama (dipakai FAB parent untuk cek `rowsKosong` di antara frame)
  /// sengaja TIDAK direset di sini; [FutureBuilder] akan
  /// menampilkan `ConnectionState.waiting` dulu lalu memperbarui
  /// snapshot begitu data bulan baru datang, sama seperti alur normal
  /// [initState].
  void _gantiBulan(BulanTahun bulanBaru) {
    if (bulanBaru == _bulanTerpilih) return;
    setState(() {
      _bulanTerpilih = bulanBaru;
      _future = _muatData();
    });
  }

  @override
  Widget build(BuildContext context) {
    final rentang = _bulanTerpilih.rentang;

    return FutureBuilder<RekapKertasSantriTunggal>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          // Pill + rentang tanggal tetap ditampilkan saat memuat ulang
          // (mis. setelah ganti bulan) — tanpa ini, keduanya ikut
          // hilang bersama seluruh ListView selama loading dan user
          // tidak bisa membuka sheet lagi untuk membatalkan/mengganti
          // pilihan. Header identitas santri JUGA tetap ditampilkan di
          // sini (bukan cuma pill) — datanya (nama/wali/foto) berasal
          // dari [widget.santri] yang sudah tersedia sejak awal, bukan
          // dari [_future], jadi tidak perlu menunggu; menyusun Column
          // yang SAMA PERSIS dengan versi sesudah loading supaya tidak
          // ada yang "meloncat" begitu data tabel selesai dimuat.
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        '${ShareHelpers.formatTanggalRingkas(rentang.dari)} - '
                        '${ShareHelpers.formatTanggalRingkas(rentang.sampai)}',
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
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: HeaderIdentitasSantri(
                        nama: widget.santri.nama,
                        namaWali: widget.santri.namaWali,
                        fotoPath: widget.santri.fotoPath,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _bulanTerpilih.label,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
            ),
          );
        }
        final hasil = snapshot.data;
        final rows = hasil?.rows ?? const [];
        final himpunanZiyadahSebelumPeriode =
            hasil?.himpunanHalamanZiyadahSebelumPeriode ?? const {};
        final himpunanSebelumPeriode =
            hasil?.himpunanHalamanMurojaahSebelumPeriode ?? const {};
        final juzSebelumPeriode = hasil?.juzSebelumPeriode;
        final posisiZiyadahSebelumPeriode =
            hasil?.posisiZiyadahSebelumPeriode;
        final posisiMurojaahSebelumPeriode =
            hasil?.posisiMurojaahSebelumPeriode;
        final halamanBulanIniLalu = hasil?.halamanBulanIniLalu;
        if (!identical(_rowsTerakhir, rows)) {
          _rowsTerakhir = rows;
          _himpunanHalamanZiyadahSebelumPeriodeTerakhir =
              himpunanZiyadahSebelumPeriode;
          _himpunanHalamanMurojaahSebelumPeriodeTerakhir =
              himpunanSebelumPeriode;
          _juzSebelumPeriodeTerakhir = juzSebelumPeriode;
          _posisiZiyadahSebelumPeriodeTerakhir =
              posisiZiyadahSebelumPeriode;
          _posisiMurojaahSebelumPeriodeTerakhir =
              posisiMurojaahSebelumPeriode;
          _halamanBulanIniLaluTerakhir = halamanBulanIniLalu;
          // Beri tahu parent (FAB di _RekapKertasSantriScreenState)
          // supaya rebuild dan mengevaluasi ulang apakah tombol harus
          // enable/disable — tanpa ini FAB tetap disabled walau data
          // sudah datang. Ini setState pada State PARENT lewat
          // callback, bukan setState menembus dari builder ini sendiri
          // ke State yang sama — makanya FAB tidak ikut jadi bagian
          // dari rebuild subtree ini.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.onDataChanged();
          });
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            // Pill + rentang tanggal digabung SATU BARIS (sama pola
            // dengan [RekapKertasHalaqohScreen]/
            // [RekapKertasTerpilihScreen]/[RekapMultiHalaqohScreen]) —
            // rentang tanggal ("1 Agu 2026 - 31 Agu 2026") di kiri,
            // pill "Agustus 2026" di kanan.
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    '${ShareHelpers.formatTanggalRingkas(rentang.dari)} - '
                    '${ShareHelpers.formatTanggalRingkas(rentang.sampai)}',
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
            const SizedBox(height: 16),
            // Label bulan+tahun digabung SATU BARIS dengan header
            // identitas santri — sama pola dengan
            // [RekapKertasHalaqohScreen]/[RekapKertasTerpilihScreen]:
            // foto+nama di kiri (lewat Expanded), label bulan nempel
            // di kanan sejajar vertikal dengan avatar+nama. BUKAN
            // [BulanTahunPicker] lagi di sini (label statis, tidak
            // bisa di-tap) — periode kini dikontrol oleh pill di baris
            // rentang tanggal di atas, konsisten dengan layar lain.
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: HeaderIdentitasSantri(
                    nama: widget.santri.nama,
                    namaWali: widget.santri.namaWali,
                    fotoPath: widget.santri.fotoPath,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _bulanTerpilih.label,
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
              rows: rows,
              mode: widget.mode,
              himpunanHalamanZiyadahSebelumPeriode:
                  himpunanZiyadahSebelumPeriode,
              himpunanHalamanMurojaahSebelumPeriode: himpunanSebelumPeriode,
              juzSebelumPeriode: juzSebelumPeriode,
              posisiZiyadahSebelumPeriode: posisiZiyadahSebelumPeriode,
              periodeSampai: rentang.sampai,
              halamanBulanIniLalu: halamanBulanIniLalu,
            ),
          ],
        );
      },
    );
  }
}
