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

/// Nama file PDF rekap kertas satu halaqoh — dipakai baik oleh
/// [RekapKertasHalaqohBody] (FAB "Buat PDF" per-tab/standalone)
/// maupun `RekapMultiHalaqohScreen` (tombol PDF global, satu file per
/// halaqoh) supaya penamaan file konsisten di kedua alur, tanpa
/// duplikasi regex sanitasi nama. Format `rekap_halaqoh_<namahalaqoh>.pdf`.
String namaFilePdfHalaqoh(String halaqohNama, ModeRekapKertas mode) {
  final namaHalaqohAman = halaqohNama
      .trim()
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
  final jenisFileName = switch (mode) {
    ModeRekapKertas.hanyaMurojaah => '_murojaah',
    ModeRekapKertas.hanyaZiyadah => '_ziyadah',
    ModeRekapKertas.keduanya => '',
  };
  return 'rekap_halaqoh_$namaHalaqohAman$jenisFileName.pdf';
}

/// Nama file PDF rekap kertas untuk alur `RekapMultiHalaqohScreen`
/// (satu file per halaqoh terpilih, dibagikan sekaligus lewat satu
/// share sheet) — format sama dengan [namaFilePdfHalaqoh]
/// (`rekap_halaqoh_<namahalaqoh>.pdf`), lowercase, supaya penamaan
/// file halaqoh konsisten di semua alur (standalone maupun multi).
String namaFilePdfMultiHalaqoh(String halaqohNama, ModeRekapKertas mode) {
  final namaHalaqohAman = halaqohNama
      .trim()
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
      .toLowerCase();
  final jenisFileName = switch (mode) {
    ModeRekapKertas.hanyaMurojaah => '_murojaah',
    ModeRekapKertas.hanyaZiyadah => '_ziyadah',
    ModeRekapKertas.keduanya => '',
  };
  return 'rekap_halaqoh_$namaHalaqohAman$jenisFileName.pdf';
}

/// Nama file PDF rekap kertas untuk SATU santri, dipakai alur "Pisah
/// per santri" di `RekapKertasTerpilihScreen` (Daftar Santri) ketika
/// lebih dari satu santri dicentang dan user memilih file terpisah
/// per santri, bukan satu PDF gabungan. Format
/// `rekap_hafalan_<namasantri>.pdf`, seluruhnya lowercase.
String namaFilePdfSantri(String namaSantri, ModeRekapKertas mode) {
  final namaSantriAman = namaSantri
      .trim()
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
      .toLowerCase();
  final jenisFileName = switch (mode) {
    ModeRekapKertas.hanyaMurojaah => '_murojaah',
    ModeRekapKertas.hanyaZiyadah => '_ziyadah',
    ModeRekapKertas.keduanya => '',
  };
  return 'rekap_hafalan_$namaSantriAman$jenisFileName.pdf';
}

/// Rekap bergaya kertas untuk satu halaqoh — blok tabel Murajaah/Ziyadah
/// per santri, ditampilkan berturutan (bukan tabel gabungan ringkas per
/// santri). Diakses lewat FAB Rekap di Home ketika
/// user hanya mencentang SATU halaqoh di [RekapHalaqohPilihSheet] —
/// merekap SELURUH santri aktif di halaqoh itu sekaligus, tanpa perlu
/// centang satu-satu (beda dari alur FAB Rekap di Daftar Santri, yang
/// santrinya dipilih manual lewat [RekapKertasTerpilihScreen]).
///
/// Kalau user mencentang lebih dari satu halaqoh di sheet, isi layar
/// ini (rentang tanggal, blok santri, tombol PDF) dipakai ulang sebagai
/// isi tiap tab di [RekapMultiHalaqohScreen] lewat [RekapKertasHalaqohBody]
/// — widget terpisah yang di-extract dari layar ini — supaya format &
/// tombol "Buat PDF" per tab identik dengan versi standalone satu
/// halaqoh.
///
/// Header identitas (foto+nama+wali) dan label bulan/tahun di atas
/// tabel mengikuti format yang sama dengan [RekapKertasTerpilihScreen]
/// (lihat [PdfHelpers.buildRekapKertasHalaqohPdf], yang kini delegasi
/// ke [PdfHelpers.buildRekapKertasTerpilihPdf]) supaya PDF dari Home
/// dan dari Daftar Santri konsisten.
class RekapKertasHalaqohScreen extends StatefulWidget {
  const RekapKertasHalaqohScreen({
    required this.halaqoh,
    this.mode = ModeRekapKertas.keduanya,
    super.key,
  });

  final HalaqohData halaqoh;

  /// Jenis rekap yang dipilih user lewat [showRekapPilihanSheet] di
  /// Home sebelum layar ini dibuka.
  final ModeRekapKertas mode;

  @override
  State<RekapKertasHalaqohScreen> createState() =>
      _RekapKertasHalaqohScreenState();
}

class _RekapKertasHalaqohScreenState extends State<RekapKertasHalaqohScreen> {
  final _bodyKey = GlobalKey<RekapKertasHalaqohBodyState>();

  String get _judul => switch (widget.mode) {
    ModeRekapKertas.hanyaMurojaah => 'Rekap Murojaah',
    ModeRekapKertas.hanyaZiyadah => 'Rekap Ziyadah',
    ModeRekapKertas.keduanya => 'Rekap Kertas',
  };

  @override
  Widget build(BuildContext context) {
    final bodyState = _bodyKey.currentState;
    final sedangMembuatPdf = bodyState?.sedangMembuatPdf ?? false;
    final blocksKosong = bodyState?.blocksKosong ?? true;

    return Scaffold(
      appBar: AppBar(title: Text('$_judul — ${widget.halaqoh.nama}')),
      body: RekapKertasHalaqohBody(
        key: _bodyKey,
        halaqoh: widget.halaqoh,
        mode: widget.mode,
        onDataChanged: () => setState(() {}),
      ),
      // FAB melayang, konsisten dengan gaya FAB "Kirim" di
      // daftar_santri_screen.dart — dulu tombol lebar OutlinedButton
      // di bawah konten, sekarang FAB extended supaya seragam di
      // seluruh alur rekap (lihat juga rekap_multi_halaqoh_screen.dart).
      floatingActionButton: FloatingActionButton.extended(
        onPressed: sedangMembuatPdf || blocksKosong
            ? null
            : () => _bodyKey.currentState?.buatPdf(),
        tooltip: 'Buat PDF',
        icon: PdfFabIcon(sedangMembuatPdf: sedangMembuatPdf),
        label: const Text('Buat PDF'),
      ),
    );
  }
}

/// Isi layar rekap kertas satu halaqoh (pill bulan+tahun, rentang
/// tanggal, daftar blok santri, tombol "Buat PDF" opsional) —
/// di-extract dari [RekapKertasHalaqohScreen] supaya bisa dipakai ulang
/// persis sama sebagai isi tiap tab di [RekapMultiHalaqohScreen] tanpa
/// duplikasi kode maupun risiko dua versi tampilan berbeda drift
/// seiring waktu.
///
/// Periode bulan+tahun bisa dipakai dalam dua mode, lewat
/// [bulanTerpilih]/[onBulanBerubah]:
/// * **Uncontrolled (default, `bulanTerpilih` null)** — dipakai
///   standalone oleh [RekapKertasHalaqohScreen]. Widget ini mengelola
///   sendiri state bulan+tahunnya secara internal (default
///   [BulanTahun.sekarang]), persis seperti pola
///   `_RekapKertasSantriBodyState._bulanTerpilih`.
/// * **Controlled (`bulanTerpilih` diisi)** — dipakai
///   [RekapMultiHalaqohScreen] supaya SEMUA tab berbagi satu
///   bulan+tahun yang sama (lihat catatan desain di
///   `_RekapMultiHalaqohScreenState`). Widget ini tidak lagi menyimpan
///   state bulan sendiri; pill tetap tampil dan bisa di-tap, tapi hasil
///   pilihannya diteruskan ke [onBulanBerubah] supaya parent yang
///   men-setState lalu menyuntikkan nilai baru dari luar lewat
///   `didUpdateWidget`.
class RekapKertasHalaqohBody extends StatefulWidget {
  const RekapKertasHalaqohBody({
    required this.halaqoh,
    required this.mode,
    this.bulanTerpilih,
    this.onBulanBerubah,
    this.onDataChanged,
    super.key,
  }) : assert(
         (bulanTerpilih == null) == (onBulanBerubah == null),
         'bulanTerpilih dan onBulanBerubah harus sama-sama diisi '
         '(mode controlled) atau sama-sama null (mode uncontrolled)',
       );

  final HalaqohData halaqoh;
  final ModeRekapKertas mode;

  /// Bulan+tahun yang disuntikkan dari luar (mode controlled) — dipakai
  /// [RekapMultiHalaqohScreen] supaya satu bulan+tahun berlaku sama
  /// untuk semua tab. Null berarti mode uncontrolled: widget ini
  /// mengelola state bulan sendiri secara internal, dipakai
  /// [RekapKertasHalaqohScreen] standalone.
  final BulanTahun? bulanTerpilih;

  /// Dipanggil saat user memilih bulan+tahun baru lewat pill (mode
  /// controlled saja — lihat [bulanTerpilih]). Parent
  /// ([RekapMultiHalaqohScreen]) bertanggung jawab men-setState nilai
  /// barunya lalu meneruskannya kembali lewat [bulanTerpilih] ke SEMUA
  /// tab, supaya tab lain ikut berubah. Widget ini sendiri tidak
  /// men-setState nilai bulan dalam mode controlled.
  final ValueChanged<BulanTahun>? onBulanBerubah;

  /// Dipanggil setiap kali data (blocks) atau status sedang-membuat-PDF
  /// berubah — dipakai [_RekapKertasHalaqohScreenState] untuk rebuild
  /// FAB "Buat PDF" yang berada di level Scaffold, terpisah dari body
  /// ini, supaya FAB tahu kapan harus disable/enable atau menampilkan
  /// spinner. Null saat dipakai sebagai tab di [RekapMultiHalaqohScreen]
  /// (tombol PDF di sana sudah lewat FAB global yang berbeda alurnya).
  final VoidCallback? onDataChanged;

  @override
  State<RekapKertasHalaqohBody> createState() =>
      RekapKertasHalaqohBodyState();
}

class RekapKertasHalaqohBodyState extends State<RekapKertasHalaqohBody>
    with AutomaticKeepAliveClientMixin<RekapKertasHalaqohBody> {
  // Wajib saat widget ini dipakai sebagai tab di TabBarView
  // (RekapMultiHalaqohScreen) — tanpa keep-alive, TabBarView men-dispose
  // state tab yang ditinggalkan saat user swipe, padahal FutureBuilder
  // di build() ini bisa saja masih menunggu _future resolve atau baru
  // saja menjadwalkan addPostFrameCallback (lihat baris onDataChanged
  // di bawah). Kalau state sudah dispose sebelum callback itu jalan,
  // hasilnya deactivated-widget-ancestor lookup, GlobalKey per-halaqoh
  // di _bodyKeys jadi tidak konsisten dengan elemen yang masih hidup,
  // dan efek ikutan seperti RenderFlex overflow raksasa serta assertion
  // '_dependents.isEmpty'. Standalone (RekapKertasHalaqohScreen, bukan
  // di dalam TabBarView) tidak terpengaruh — keep-alive di luar
  // TabBarView/PageView tidak berefek apa-apa.
  @override
  bool get wantKeepAlive => true;

  bool _sedangMembuatPdf = false;

  /// State bulan+tahun internal — HANYA dipakai dalam mode uncontrolled
  /// (`widget.bulanTerpilih == null`, dipakai standalone lewat
  /// [RekapKertasHalaqohScreen]). Dalam mode controlled, nilai efektif
  /// selalu dibaca dari `widget.bulanTerpilih` lewat [_bulanTerpilih]
  /// di bawah, dan field ini diabaikan.
  BulanTahun _bulanTerpilihInternal = BulanTahun.sekarang();

  /// Bulan+tahun EFEKTIF yang sedang dipakai layar ini — dari
  /// `widget.bulanTerpilih` kalau mode controlled (diinjeksi
  /// [RekapMultiHalaqohScreen]), atau dari state internal kalau mode
  /// uncontrolled (standalone). Semua pembacaan periode di widget ini
  /// (rentang, label, query data, PDF) harus lewat getter ini, bukan
  /// langsung ke `_bulanTerpilihInternal` atau `widget.bulanTerpilih`.
  BulanTahun get _bulanTerpilih =>
      widget.bulanTerpilih ?? _bulanTerpilihInternal;

  /// Future rekap saat ini — dibuat sekali di [initState], lalu
  /// di-assign ulang HANYA saat argumen query (`halaqoh`/`mode` kalau
  /// widget di-rebuild dengan identitas baru) benar-benar berubah. Ini
  /// mencegah setiap rebuild (mis. dari setState tombol PDF, atau
  /// parent rebuild lain yang tak terkait) diam-diam memicu query
  /// ulang ke database lewat `future:` inline di FutureBuilder.
  late Future<List<RekapKertasSantri>> _future;

  /// Snapshot data blok santri paling akhir yang berhasil dimuat —
  /// disalin dari FutureBuilder setiap kali build sukses, supaya bisa
  /// dibaca dari luar lewat GlobalKey (dipakai FAB "Buat PDF" di
  /// [_RekapKertasHalaqohScreenState] yang berada di level Scaffold,
  /// terpisah dari FutureBuilder yang ada di body ini).
  List<RekapKertasSantri> _blocksTerakhir = const [];

  @override
  void initState() {
    super.initState();
    _future = _muatData();
  }

  @override
  void didUpdateWidget(RekapKertasHalaqohBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Sumber perubahan argumen query bisa dari luar widget ini:
    // halaqoh atau mode berubah (identitas widget di-rebuild dengan
    // data baru, mis. GlobalKey dipakai ulang untuk halaqoh lain), atau
    // — mode controlled saja — `bulanTerpilih` yang diinjeksi parent
    // berubah (mis. RekapMultiHalaqohScreen mengganti bulan global
    // setelah user tap pill di salah satu tab, lalu semua tab lain
    // menerima nilai baru lewat prop ini).
    if (oldWidget.halaqoh.id != widget.halaqoh.id ||
        oldWidget.mode != widget.mode ||
        oldWidget.bulanTerpilih != widget.bulanTerpilih) {
      _muatUlang();
    }
  }

  Future<List<RekapKertasSantri>> _muatData() {
    final setoranProvider = context.read<SetoranProvider>();
    final quranMapping = context.read<QuranMappingService>();
    final rentang = this.rentang;
    return setoranProvider.rekapKertasHalaqoh(
      halaqohId: widget.halaqoh.id,
      dari: rentang.dari,
      sampai: rentang.sampai,
      mode: widget.mode,
      quranMapping: quranMapping,
    );
  }

  /// Re-assign [_future] dari sumber data terbaru — dipanggil setiap
  /// kali argumen query (halaqoh/mode) benar-benar berubah, bukan di
  /// setiap rebuild.
  ///
  /// PENTING: closure di setState() harus block-body (`{ ... }`), BUKAN
  /// expression-body (`() => _future = _muatData()`). Dengan
  /// expression-body, nilai closure adalah hasil assignment itu
  /// sendiri — yaitu `Future<List<RekapKertasSantri>>` — sehingga
  /// Flutter mendeteksi closure "me-return sebuah Future" dan melempar
  /// assertion error "setState() callback argument returned a Future",
  /// meski assignment-nya sendiri sinkron.
  void _muatUlang() {
    setState(() {
      _future = _muatData();
    });
  }

  /// Rentang tanggal (hari pertama s.d. hari terakhir) bulan+tahun
  /// yang sedang dipilih untuk tab/layar ini — dulu selalu bulan
  /// berjalan (`DateTime.now()` inline), kini ikut [_bulanTerpilih]
  /// yang bisa diganti lewat [BulanTahunPicker] (pill).
  ({DateTime dari, DateTime sampai}) get rentang => _bulanTerpilih.rentang;

  /// Dipanggil dari [BulanTahunPicker.onChanged] pada pill di [build].
  /// Mode uncontrolled: update state internal langsung. Mode
  /// controlled: teruskan ke [RekapKertasHalaqohBody.onBulanBerubah]
  /// supaya parent yang mengendalikan nilai baru untuk semua tab —
  /// widget ini TIDAK men-setState nilai bulan sendiri dalam mode ini,
  /// menunggu nilai baru datang lewat `didUpdateWidget` seperti prop
  /// lain.
  void _gantiBulan(BulanTahun bulanBaru) {
    if (bulanBaru == _bulanTerpilih) return;
    final onBulanBerubah = widget.onBulanBerubah;
    if (onBulanBerubah != null) {
      onBulanBerubah(bulanBaru);
      return;
    }
    setState(() {
      _bulanTerpilihInternal = bulanBaru;
      _future = _muatData();
    });
  }

  /// Dipanggil dari FAB "Buat PDF" di [_RekapKertasHalaqohScreenState]
  /// lewat GlobalKey — publik (bukan `_buatPdf` privat lagi) karena
  /// FAB berada di level Scaffold parent, terpisah dari body ini.
  /// Pakai [_blocksTerakhir] (snapshot data terakhir), bukan parameter
  /// langsung, supaya parent tidak perlu tahu bentuk data internal.
  Future<void> buatPdf() async {
    if (_sedangMembuatPdf || _blocksTerakhir.isEmpty) return;
    setState(() => _sedangMembuatPdf = true);
    widget.onDataChanged?.call();
    try {
      final rentang = this.rentang;
      final doc = await PdfHelpers.buildRekapKertasHalaqohPdf(
        halaqohNama: widget.halaqoh.nama,
        blocks: _blocksTerakhir,
        periodeDari: rentang.dari,
        periodeSampai: rentang.sampai,
        mode: widget.mode,
        quranMapping: context.read<QuranMappingService>(),
      );
      await Printing.sharePdf(
        bytes: await doc.save(),
        filename: namaFilePdfHalaqoh(widget.halaqoh.nama, widget.mode),
      );
    } finally {
      // Printing.sharePdf() di atas bisa berlangsung lama (share sheet
      // OS terbuka, user bisa berlama-lama memilih tujuan atau
      // membatalkannya) — widget ini (atau parent
      // [_RekapKertasHalaqohScreenState] yang menerima callback
      // onDataChanged) bisa saja sudah unmount di titik ini kalau user
      // navigasi keluar layar sebelum share selesai. Guard `mounted`
      // WAJIB mendahului kedua efek samping di bawah, bukan hanya
      // `setState` milik state ini sendiri.
      if (mounted) {
        setState(() => _sedangMembuatPdf = false);
        widget.onDataChanged?.call();
      }
    }
  }

  /// Dibaca FAB di parent untuk menentukan apakah tombol dinonaktifkan
  /// (belum ada data) — sama dengan kondisi lama `blocks.isEmpty` yang
  /// dulu dicek inline di tombol dalam body.
  bool get blocksKosong => _blocksTerakhir.isEmpty;

  /// Dibaca FAB di parent untuk menampilkan spinner saat PDF sedang
  /// dibuat, dan menonaktifkan tombol supaya tidak double-tap.
  bool get sedangMembuatPdf => _sedangMembuatPdf;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final rentang = this.rentang;

    return FutureBuilder<List<RekapKertasSantri>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          // Pill tetap ditampilkan saat memuat ulang (mis. setelah
          // ganti bulan) — sama seperti pola
          // `_RekapKertasSantriBodyState`, supaya user tetap bisa
          // membuka sheet lagi untuk membatalkan/mengganti pilihan
          // alih-alih pill ikut hilang bersama seluruh ListView selama
          // loading. Pill disembunyikan dalam mode controlled (dipakai
          // sebagai tab) karena pill "global"-nya sudah ditampilkan
          // satu kali oleh RekapMultiHalaqohScreen di atas TabBarView.
          //
          // Pill + rentang tanggal digabung SATU BARIS (sama pola
          // dengan [RekapKertasSantriScreen]/
          // [RekapKertasTerpilihScreen]) — layar ini TIDAK punya satu
          // "kartu profil" tunggal di body (beda dari
          // [HeaderIdentitasSantri] per-santri di layar itu; di sini
          // isinya banyak blok santri per halaqoh), jadi pasangan
          // sejajarnya adalah rentang tanggal ("1 Agu 2026 - 31 Agu
          // 2026") yang biasanya tampil di bawah pill — rata kiri,
          // pill nempel di kanan, bukan lagi berdiri sendiri rata
          // kiri di baris sendiri. [rentang] tidak bergantung
          // [_future] (dihitung langsung dari [_bulanTerpilih]), jadi
          // aman ditampilkan di state loading ini juga, supaya Row
          // tidak "meloncat" begitu data selesai dimuat.
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              children: [
                if (widget.bulanTerpilih == null)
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
                const SizedBox(height: 24),
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
            ),
          );
        }
        final blocks = snapshot.data ?? const [];
        if (!identical(_blocksTerakhir, blocks)) {
          _blocksTerakhir = blocks;
          // Beri tahu parent (FAB di _RekapKertasHalaqohScreenState)
          // supaya rebuild dan mengevaluasi ulang blocksKosong — tanpa
          // ini, FAB tetap disabled walau data sudah datang, karena
          // parent tidak tahu body ini baru saja selesai load.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            widget.onDataChanged?.call();
          });
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            // Mode uncontrolled (standalone) menampilkan pill+rentang
            // digabung satu Row di sini (lihat catatan panjang di
            // state loading di atas). Mode controlled (tab
            // RekapMultiHalaqohScreen) TIDAK menampilkan apa pun di
            // sini — pill DAN rentang tanggal "global" (satu untuk
            // semua tab) sudah ditampilkan sekali oleh
            // RekapMultiHalaqohScreen di atas TabBarView, jadi
            // menampilkannya lagi di sini akan duplikat.
            if (widget.bulanTerpilih == null) ...[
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
                  BulanTahunPicker(value: _bulanTerpilih, onChanged: _gantiBulan),
                ],
              ),
              const SizedBox(height: 20),
            ] else
              // Mode controlled: pill+rentang "global" sudah tampil
              // sekali di RekapMultiHalaqohScreen (di atas TabBarView)
              // — di sini cukup jarak kecil ke blok santri pertama
              // (bukan 0, supaya tidak terlalu mepet ke tab bar di
              // atasnya), tanpa mengulang teks rentang tanggal.
              const SizedBox(height: 8),
            if (blocks.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'Belum ada santri di halaqoh ini.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              for (final block in blocks) ...[
                // Label bulan+tahun digabung SATU BARIS dengan header
                // identitas santri — sama pola dengan penyelarasan di
                // [RekapKertasSantriScreen]/[RekapKertasTerpilihScreen]:
                // foto+nama di kiri (lewat Expanded), label bulan
                // nempel di kanan sejajar vertikal dengan avatar+nama.
                // BUKAN [BulanTahunPicker] (label statis, tidak bisa
                // di-tap — periode dikontrol pill di atas ListView ini
                // sendiri, atau pill "global" RekapMultiHalaqohScreen
                // dalam mode controlled), jadi cukup [Text] biasa.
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
                  rows: block.rows,
                  mode: widget.mode,
                  himpunanHalamanZiyadahSebelumPeriode:
                      block.himpunanHalamanZiyadahSebelumPeriode,
                  himpunanHalamanMurojaahSebelumPeriode:
                      block.himpunanHalamanMurojaahSebelumPeriode,
                  juzSebelumPeriode: block.juzSebelumPeriode,
                  posisiZiyadahSebelumPeriode:
                      block.posisiZiyadahSebelumPeriode,
                  periodeSampai: rentang.sampai,
                  halamanBulanIniLalu: block.halamanBulanIniLalu,
                ),
                const SizedBox(height: 24),
              ],
          ],
        );
      },
    );
  }
}


