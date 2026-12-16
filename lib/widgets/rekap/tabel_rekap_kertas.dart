import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/kehadiran_repository.dart';
import '../../data/repositories/rekap_kertas.dart';
import '../../services/quran_mapping_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/mushaf_constants.dart';

/// Tabel rekap bergaya kertas — kolom tanggal terpisah di sisi paling
/// kiri (angka hari saja, mis. "15"), diikuti satu atau dua kolom isi
/// (Murajaah dan/atau Ziyadah sesuai [mode]). Baris ujian kenaikan,
/// baris kehadiran (izin/sakit/alpa), dan baris libur tampil
/// full-width menembus seluruh kolom isi — beda warna & label supaya
/// "santri sedang diuji kenaikan", "santri tidak hadir tanpa
/// keterangan", dan "memang hari libur" tidak tertukar (lihat
/// [RekapKertasRow.isUjianKenaikan], [RekapKertasRow.isLibur]).
///
/// Kolom tanggal "digabung" secara visual untuk baris-baris dengan
/// tanggal kalender yang sama (mis. 2x setoran dalam sehari): angka
/// tanggal hanya dicetak pada baris pertama grup tersebut, baris
/// berikutnya dibiarkan kosong tanpa garis pemisah di antaranya,
/// sehingga terlihat sebagai satu kotak tanggal yang menaungi beberapa
/// baris isi — meniru layout buku catatan hafalan kertas fisik.
///
/// Bulan dan tahun periode TIDAK ditampilkan di dalam tabel ini (sesuai
/// keputusan produk: tabel hanya angka tanggal) — label "Bulan Tahun"
/// ditaruh oleh pemanggil di luar/di atas widget ini.
///
/// Kolom penilaian (Lancar/Ada Diulang/Perlu Diulang) sengaja tidak
/// dirender di sini agar Juz/Surat dan Halaman/Ayat lebih menonjol.
/// Data penilaian tetap tersimpan di model ([RekapKertasSel.penilaianLabel])
/// untuk kompatibilitas, hanya tidak ditampilkan.
class TabelRekapKertas extends StatelessWidget {
  const TabelRekapKertas({
    required this.rows,
    this.mode = ModeRekapKertas.keduanya,
    this.himpunanHalamanZiyadahSebelumPeriode = const {},
    this.himpunanHalamanMurojaahSebelumPeriode = const {},
    this.juzSebelumPeriode,
    this.posisiZiyadahSebelumPeriode,
    this.periodeSampai,
    this.halamanBulanIniLalu,
    super.key,
  });

  final List<RekapKertasRow> rows;

  /// Tanggal akhir periode yang sedang direkap — dipakai sebagai anchor
  /// "bulan ini"/"bulan lalu" untuk kalkulasi breakdown Ziyadah/Murojaah
  /// (lihat [RekapKertasTotal.ziyadahHalamanBulanIni] untuk catatan
  /// desain anchor ini). "Bulan ini" dianggap bulan kalender yang
  /// memuat [periodeSampai], supaya breakdown yang dihitung tetap
  /// relevan dengan periode yang SEDANG dilihat, bukan diam-diam
  /// melompat ke bulan kalender hari ini. Kartu Ziyadah/Murojaah sendiri
  /// (lihat [_buildKartuZiyadahMurojaah]) TIDAK LAGI menampilkan nama
  /// bulan di label kolomnya ("Periode Ini"/"Periode Lalu" polos,
  /// diseragamkan dengan Ziyadah) — [periodeSampai] di sini murni
  /// input kalkulasi (diteruskan ke [SetoranRepository] di luar widget
  /// ini untuk menghasilkan [halamanBulanIniLalu]), bukan sumber teks
  /// tampilan. Boleh null untuk pemanggil lama yang belum menyediakan
  /// nilai ini — widget ini sendiri tidak butuh fallback
  /// `DateTime.now()` karena tidak lagi memakai [periodeSampai]
  /// langsung di build method manapun.
  final DateTime? periodeSampai;

  /// Menentukan kolom isi mana yang dirender: satu kolom (Murajaah
  /// saja / Ziyadah saja) atau dua kolom (keduanya, default).
  final ModeRekapKertas mode;

  /// Himpunan halaman Ziyadah yang sudah pernah disetor SEBELUM periode
  /// [rows] ini — diteruskan ke [hitungTotalRekapKertas] supaya total
  /// Ziyadah-Halaman yang ditampilkan konsisten dengan versi PDF (lihat
  /// catatan desain di [hitungTotalRekapKertas]: total kini dihitung
  /// lewat selisih ukuran himpunan, bukan lagi selisih posisi
  /// tertinggi). Default himpunan kosong untuk pemanggil lama yang
  /// belum menyediakan nilai ini.
  final Set<int> himpunanHalamanZiyadahSebelumPeriode;

  /// Juz (1-30) posisi Ziyadah TERAKHIR (entry tanggal paling baru)
  /// SEBELUM periode [rows] ini — diteruskan ke [hitungTotalRekapKertas]
  /// untuk kartu "Posisi Juz" (lihat catatan desain di
  /// [hitungTotalRekapKertas] untuk kenapa "entry tanggal paling baru",
  /// bukan lagi "halaman tertinggi"). Null (dianggap belum ada riwayat)
  /// untuk pemanggil lama yang belum menyediakan nilai ini.
  final int? juzSebelumPeriode;

  /// Posisi (halaman+Juz+tanggal) Ziyadah TERAKHIR SEBELUM periode
  /// [rows] ini — padanan [juzSebelumPeriode] tapi membawa RECORD
  /// LENGKAP (Juz + halaman), diteruskan ke [hitungTotalRekapKertas]
  /// supaya kartu "Periode Lalu" bisa menampilkan "Juz X - Hal. Y"
  /// (lihat [RekapKertasTotal.halamanSebelumPeriode] untuk catatan
  /// desain lengkap). Null (dianggap belum ada riwayat, tabel mini
  /// jatuh ke tampilan "Juz X" tanpa halaman) untuk pemanggil lama yang
  /// belum menyediakan nilai ini.
  final PosisiRekapKertas? posisiZiyadahSebelumPeriode;

  /// Himpunan halaman Murojaah yang sudah pernah dicapai SEBELUM
  /// periode [rows] ini — diteruskan ke [hitungTotalRekapKertas] supaya
  /// total Murojaah-Halaman yang ditampilkan konsisten dengan versi PDF
  /// (lihat catatan desain di [hitungTotalRekapKertas]). Default
  /// himpunan kosong untuk pemanggil lama yang belum menyediakan nilai
  /// ini.
  final Set<int> himpunanHalamanMurojaahSebelumPeriode;

  /// 4 angka "halaman bulan ini"/"bulan lalu" (Ziyadah + Murojaah) —
  /// SUDAH DIHITUNG PEMANGGIL ([SetoranRepository], lihat
  /// [RekapKertasSantriTunggal.halamanBulanIniLalu] /
  /// [RekapKertasSantri.halamanBulanIniLalu]), diteruskan apa adanya ke
  /// [hitungTotalRekapKertas] — PERBAIKAN BUG: sebelumnya widget ini
  /// TIDAK menerima nilai ini sama sekali, sehingga
  /// [hitungTotalRekapKertas] selalu memakai default 0/0/0/0 untuk
  /// breakdown "Bulan ini"/"Bulan lalu" di preview in-app, padahal
  /// [PdfHelpers.buildRekapKertasSantriPdf] SUDAH menerima dan memakai
  /// nilai asli ini — akibatnya kartu "Bulan ini"/"Bulan lalu" di
  /// preview selalu tampil 0 hal. walau PDF yang dihasilkan sudah benar
  /// (baris Total tabel mini tidak terpengaruh karena dihitung dari
  /// [rows] langsung, bukan dari nilai ini). Null (dianggap belum
  /// dihitung, sama seperti default [hitungTotalRekapKertas]) untuk
  /// pemanggil lama yang belum menyediakan nilai ini.
  final HalamanBulanIniLalu? halamanBulanIniLalu;

  static const _tanggalColumnWidth = 40.0;
  static const _murajaahHeaderColor = Color(0xFFE8A5C4);
  static const _ziyadahHeaderColor = Color(0xFF8FCB9B);
  // AppColors.border (0xFFE5E2DA) terlalu terang untuk garis pemisah
  // tabel ini — nyaris tak kelihatan di atas background putih (lihat
  // keluhan desain). Warna khusus tabel ini dibuat lebih gelap, hanya
  // dipakai di sini supaya tidak mengubah tampilan border di layar
  // lain yang memang cocok dengan AppColors.border yang lembut.
  static const _garisTabel = Color(0xFFBFBAAE);
  static const _kehadiranColors = {
    'Izin': Color(0xFFFFF3CD),
    'Sakit': Color(0xFFF8D7DA),
    'Alpa': Color(0xFFE2E3E5),
  };
  // Sama persis dengan _liburColor di pdf_helpers.dart — biru muda
  // pastel, sengaja beda rumpun warna dari _kehadiranColors supaya
  // baris libur langsung terlihat beda kategori (bukan ketidakhadiran)
  // baik di app maupun di PDF, konsisten satu sama lain.
  static const _liburColor = Color(0xFFDDEBF7);
  // Ujian kenaikan beda rumpun warna lagi dari kehadiran & libur —
  // emas untuk Lulus (pencapaian, bukan sekadar aktivitas rutin) dan
  // merah muda (dipakai ulang dari _kehadiranColors['Sakit']) untuk
  // Tidak Lulus, supaya hasil ujian langsung kebaca tanpa perlu
  // membaca teks labelnya dulu.
  static const _ujianLulusColor = Color(0xFFFFE9A8);
  static const _ujianTidakLulusColor = Color(0xFFF8D7DA);

  /// Sentinel — lihat catatan pemakaiannya di parameter
  /// `juzSebelumPeriode` pada [_buildBarisJenis].
  static const _tidakDipakai = Object();

  bool get _tampilkanMurojaah => mode != ModeRekapKertas.hanyaZiyadah;
  bool get _tampilkanZiyadah => mode != ModeRekapKertas.hanyaMurojaah;

  @override
  Widget build(BuildContext context) {
    // Sama seperti footer total di pdf_helpers.dart
    // (_rekapKertasTotalFooter + hitungTotalRekapKertas): dihitung dari
    // rows yang sama supaya angkanya konsisten antara preview in-app
    // dan PDF yang dihasilkan. Ditaruh DI LUAR Container tabel (bukan
    // di dalam Column body) supaya visualnya konsisten dengan versi
    // PDF yang juga menaruh total sebagai kartu terpisah di bawah
    // tabel, bukan sebagai baris tabel tambahan.
    final total = hitungTotalRekapKertas(
      rows,
      himpunanHalamanZiyadahSebelumPeriode:
          himpunanHalamanZiyadahSebelumPeriode,
      himpunanHalamanMurojaahSebelumPeriode:
          himpunanHalamanMurojaahSebelumPeriode,
      juzSebelumPeriode: juzSebelumPeriode,
      posisiZiyadahSebelumPeriode: posisiZiyadahSebelumPeriode,
      ziyadahHalamanBulanIni: halamanBulanIniLalu?.ziyadahBulanIni ?? 0,
      ziyadahHalamanBulanLalu: halamanBulanIniLalu?.ziyadahBulanLalu ?? 0,
      murojaahHalamanBulanIni: halamanBulanIniLalu?.murojaahBulanIni ?? 0,
      murojaahHalamanBulanLalu: halamanBulanIniLalu?.murojaahBulanLalu ?? 0,
    );
    // Selalu ter-Provide di root aplikasi (lihat main.dart) — sama
    // pola akses dengan layar lain (mis. profil_santri_screen.dart,
    // form_setoran_screen.dart). Baris surah/ayat italic pada kartu di
    // bawah tetap null-safe terhadap `!isReady` (lihat
    // [_buildKartuZiyadahMurojaah]), jadi kartu tetap tampil tanpa
    // baris itu selama proses load asset saat cold start.
    final quranMapping = context.watch<QuranMappingService>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: _garisTabel),
            borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
            boxShadow: AppSurfaces.compactRaisedShadows,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _buildHeaderRow(),
              if (rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Belum ada data pada periode ini.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              else
                ..._buildBodyRows(),
            ],
          ),
        ),
        if (!total.kosong) ...[
          const SizedBox(height: 10),
          _buildKartuZiyadahMurojaah(total, quranMapping),
        ],
      ],
    );
  }

  /// Kartu Ziyadah/Murojaah baru — GANTI dari kartu "Total ringkas"
  /// lama (label+angka 3 kolom Ziyadah/Murajaah/Hari Setoran, lihat
  /// riwayat di bawah). Desain baru: 2 baris (Ziyadah lalu Murojaah,
  /// dipisah [Divider]), tiap baris punya:
  /// - Ikon bulat kecil (sama gaya dengan [_BarisJenisRekap] di
  ///   profil_santri_screen.dart) + label jenis.
  /// - Headline "Halaman N · Juz M" — posisi entry TERAKHIR (tanggal
  ///   paling baru) sampai akhir periode ini, dari
  ///   [RekapKertasTotal.halamanAkhirPeriode]/[juzAkhirPeriode]
  ///   (Ziyadah) atau [RekapKertasTotal.halamanMurojaahAkhirPeriode]/
  ///   [juzMurojaahAkhirPeriode] (Murojaah) — BUKAN total halaman
  ///   periode ini (yang tetap tersedia di kolom "Total" tabel mini di
  ///   bawahnya), melainkan "santri terakhir sampai di mana" (untuk
  ///   Ziyadah, posisi ini JUGA muncul di kolom "Periode Ini" tabel
  ///   mini di bawah — lihat [_buildBarisPosisiJuzMini]).
  /// - Baris italic surah/ayat dari [QuranMappingService
  ///   .surahAyatDariRentangHalaman] + [formatSurahAyat] (mis.
  ///   "Al-Baqarah 146-153") — null-safe, baris ini disembunyikan kalau
  ///   [mapping] belum `isReady` atau lookup tidak ketemu (lihat
  ///   [_labelSurahAyat]).
  /// - Tabel mini 3 kolom, "Periode Ini" / "Periode Lalu" / "Total" —
  ///   label diseragamkan untuk Ziyadah maupun Murojaah (tidak lagi
  ///   menyertakan nama bulan kalender):
  ///   - Murojaah: "Periode Ini"/"Periode Lalu" menampilkan daftar Juz
  ///     yang sudah dikuasai KUMULATIF sampai akhir periode itu (lewat
  ///     [formatRangeJuzMurojaah], mis. "Juz 29-30, Juz 1"), dari
  ///     [HalamanBulanIniLalu.rangeJuzMurojaahBulanIni]/
  ///     [rangeJuzMurojaahBulanLalu]. "Total" menampilkan label "N Juz"/
  ///     "N Juz M hal." yang dihitung dari KEANGGOTAAN JUZ SUNGGUHAN
  ///     pada himpunan halaman kumulatif itu (lewat
  ///     [MushafConstants.formatHimpunanHalamanSebagaiJuz], sumbernya
  ///     [HalamanBulanIniLalu.labelTotalJuzMurojaahBulanIni]) — BUKAN
  ///     dari total angka halaman yang diasumsikan berurutan dari
  ///     halaman 1 (asumsi itu salah untuk Murojaah yang siklik/bisa
  ///     loncat Juz, mis. Juz 30 lalu Juz 1: dulu keliru dilaporkan
  ///     "2 Juz 3 hal.", sekarang benar "2 Juz" kalau keduanya penuh).
  ///     Karena sumbernya himpunan (Set), Juz yang sudah pernah
  ///     tersentuh di periode sebelumnya dan diulang lagi TIDAK
  ///     menambah hitungan Juz pada "Total".
  ///   - Ziyadah: "Periode Ini"/"Periode Lalu" — posisi Juz dibanding,
  ///     BUKAN breakdown per bulan kalender (lihat
  ///     [_buildBarisPosisiJuzMini] untuk detail lengkap, termasuk kenapa
  ///     Ziyadah dan Murojaah sengaja beda isi kolom di sini walau
  ///     labelnya kini sama).
  ///
  /// RIWAYAT: kartu lama ("Total Ziyadah"/"Total Murajaah"/"Hari
  /// Setoran", padanan persis `_rekapKertasTotalFooter` di
  /// pdf_helpers.dart) diganti sesuai desain app terbaru. "Hari
  /// Setoran" (satu-satunya info di kartu lama yang tidak
  /// direpresentasikan ulang di desain baru) dipertahankan sebagai
  /// keterangan kecil di bagian bawah kartu supaya info itu tidak
  /// hilang, hanya dipindah jadi caption alih-alih blok angka
  /// sejajar Ziyadah/Murajaah.
  Widget _buildKartuZiyadahMurojaah(
    RekapKertasTotal total,
    QuranMappingService mapping,
  ) {
    final tampilkanZiyadah = _tampilkanZiyadah && total.adaZiyadah;
    final tampilkanMurojaah = _tampilkanMurojaah && total.adaMurojaah;
    // Kalau [mode] memfilter satu-satunya jenis yang datanya ada (mis.
    // mode hanyaMurojaah tapi periode ini ternyata cuma ada Ziyadah),
    // DAN tidak ada hari setoran untuk ditampilkan sebagai caption,
    // kartu ini tidak punya apa pun untuk dirender — kembalikan
    // SizedBox kosong daripada kartu kosong dengan border+padding yang
    // terlihat seperti bug visual.
    if (!tampilkanZiyadah && !tampilkanMurojaah && total.hariSetoran == 0) {
      return const SizedBox();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // `_tampilkanZiyadah`/`_tampilkanMurojaah` (dari [mode]) DITAMBAHKAN
          // sebagai guard tambahan di sini — kartu total lama HANYA
          // menggantungkan kemunculan blok pada `adaZiyadah`/`adaMurojaah`
          // (data), tidak pernah dicek terhadap [mode], sehingga screen
          // "Rekap Murojaah" (mode hanyaMurojaah) yang seharusnya cuma
          // menampilkan Murojaah tetap ikut menampilkan blok Ziyadah kalau
          // datanya kebetulan ada. Gating serupa dipakai juga oleh
          // tabel mini "Periode Ini/Periode Lalu" Ziyadah di dalam baris
          // ini (lihat [_buildBarisPosisiJuzMini]) — diselaraskan
          // di sini juga supaya kartu baru tidak mewarisi ketidak-konsistenan
          // yang sama.
          if (tampilkanZiyadah)
            _buildBarisJenis(
              icon: Icons.auto_stories_outlined,
              color: AppColors.primary,
              label: 'Ziyadah',
              halamanAkhir: total.halamanAkhirPeriode,
              halamanDariAkhir: total.halamanDariAkhirPeriode,
              juzAkhir: total.juzAkhirPeriode,
              halamanBulanIni: total.ziyadahHalamanBulanIni,
              halamanBulanLalu: total.ziyadahHalamanBulanLalu,
              halamanTotal: total.ziyadahHalaman,
              mapping: mapping,
              // KHUSUS Ziyadah — tabel mini menampilkan perbandingan
              // "Periode Lalu" vs "Periode Ini" (posisi Juz/halaman),
              // menggantikan kartu "Posisi Juz (Ziyadah)" terpisah yang
              // sudah dihapus (lihat riwayat git). juzSebelumPeriode null
              // berarti belum ada riwayat Ziyadah sebelum periode ini.
              juzSebelumPeriode: total.juzSebelumPeriode,
              halamanSebelumPeriode: total.halamanSebelumPeriode,
              labelTotalJuzPosisi: total.labelTotalJuzZiyadah,
            ),
          if (tampilkanZiyadah && tampilkanMurojaah)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, color: AppColors.border),
            ),
          if (tampilkanMurojaah)
            _buildBarisJenis(
              icon: Icons.replay_outlined,
              color: AppColors.accent,
              label: 'Murojaah',
              halamanAkhir: total.halamanMurojaahAkhirPeriode,
              halamanDariAkhir: total.halamanDariMurojaahAkhirPeriode,
              juzAkhir: total.juzMurojaahAkhirPeriode,
              halamanBulanIni: total.murojaahHalamanBulanIni,
              halamanBulanLalu: total.murojaahHalamanBulanLalu,
              halamanTotal: total.murojaahHalaman,
              mapping: mapping,
              // Murojaah SATU-SATUNYA yang mengisi ini — lihat catatan
              // [_buildKolomMini]/[formatRangeJuzMurojaah] untuk kenapa
              // Murojaah butuh representasi "Juz apa saja" alih-alih
              // satu angka halaman biasa (siklik, bukan progres
              // linear). Null untuk Ziyadah (lihat pemanggilan di
              // atas) — [_buildBarisJenis] jatuh balik ke tampilan
              // "N hal." lama kalau ini null.
              rangeJuzBulanIni: halamanBulanIniLalu?.rangeJuzMurojaahBulanIni,
              rangeJuzBulanLalu:
                  halamanBulanIniLalu?.rangeJuzMurojaahBulanLalu,
              labelTotalJuzBulanIni:
                  halamanBulanIniLalu?.labelTotalJuzMurojaahBulanIni,
            ),
          if (total.hariSetoran > 0) ...[
            const SizedBox(height: 10),
            Text(
              '${total.hariSetoran} hari setoran pada periode ini',
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Satu baris jenis (Ziyadah atau Murojaah) di dalam
  /// [_buildKartuZiyadahMurojaah] — lihat catatan lengkap di sana untuk
  /// arti tiap bagian. [halamanAkhir]/[halamanDariAkhir]/[juzAkhir]
  /// null kalau jenis ini belum pernah punya entry Halaman sama sekali
  /// sampai akhir periode (mis. santri baru yang seluruh setorannya
  /// masih per-Ayat) — dalam kasus itu baris headline+italic disembunyikan,
  /// hanya tabel mini 3 kolom yang tetap tampil (angka tetap valid,
  /// posisi Halaman/Juz saja yang tidak berlaku).
  ///
  /// [rangeJuzBulanIni]/[rangeJuzBulanLalu]: KHUSUS Murojaah (lihat
  /// pemanggilan di [_buildKartuZiyadahMurojaah]) — kalau non-null,
  /// kolom "Periode Ini"/"Periode Lalu" pada tabel mini menampilkan
  /// label [formatRangeJuzMurojaah] langsung ("Juz 29, Juz 30, Juz
  /// 1-3, ..."), alih-alih angka "N hal." biasa — karena Murojaah
  /// bersifat siklik, "Juz apa saja yang sudah dikuasai sejauh ini"
  /// lebih bermakna daripada satu angka halaman polos (lihat catatan
  /// desain panjang di [formatRangeJuzMurojaah], rekap_kertas.dart).
  /// Selalu null untuk
  /// Ziyadah — tapi Ziyadah TIDAK jatuh ke layout "N hal." ini; lihat
  /// parameter [juzSebelumPeriode] di bawah untuk layout khusus Ziyadah
  /// ("Periode Ini/Periode Lalu/Total").
  Widget _buildBarisJenis({
    required IconData icon,
    required Color color,
    required String label,
    required int? halamanAkhir,
    required int? halamanDariAkhir,
    required int? juzAkhir,
    required int halamanBulanIni,
    required int halamanBulanLalu,
    required int halamanTotal,
    required QuranMappingService mapping,
    String? rangeJuzBulanIni,
    String? rangeJuzBulanLalu,
    // KHUSUS Murojaah — padanan [rangeJuzBulanIni] untuk kolom "Total".
    // Lihat catatan lengkap di
    // [HalamanBulanIniLalu.labelTotalJuzMurojaahBulanIni]
    // (rekap_kertas.dart) untuk kenapa "Total" Murojaah TIDAK BOLEH
    // dihitung ulang dari [halamanTotal] polos lewat
    // [MushafConstants.formatJumlahHalamanSebagaiJuz] (asumsi
    // "berurutan dari halaman 1" salah untuk Murojaah yang
    // siklik/loncat Juz). Null → fallback ke [halamanTotal] mentah.
    String? labelTotalJuzBulanIni,
    // KHUSUS Ziyadah — pemanggilan baris Murojaah TIDAK PERNAH mengisi
    // parameter ini (lihat _buildKartuZiyadahMurojaah), jadi kehadiran
    // sentinel ini (bukan hanya null-check nilainya) dipakai untuk
    // membedakan "baris Ziyadah, tapi kebetulan belum ada riwayat"
    // (juzSebelumPeriode: null, tabel mini tetap pakai layout Ziyadah)
    // dari "baris Murojaah, layout Bulan ini/Bulan lalu/Total lama
    // tetap dipakai" — lihat [tampilkanPosisiJuz] di bawah.
    Object? juzSebelumPeriode = _tidakDipakai,
    // Halaman (batas atas/bawah entry sumbernya) posisi Ziyadah SEBELUM
    // periode ini — padanan [juzSebelumPeriode], HANYA dipakai kalau
    // [tampilkanPosisiJuz] true (Ziyadah). Lihat
    // [RekapKertasTotal.halamanSebelumPeriode] untuk catatan desain.
    int? halamanSebelumPeriode,
    // KHUSUS Ziyadah (jalur [tampilkanPosisiJuz] true) — padanan
    // [labelTotalJuzBulanIni] TAPI untuk [_buildBarisPosisiJuzMini].
    // Lihat [RekapKertasTotal.labelTotalJuzZiyadah]. Murojaah tidak
    // pernah mengisi ini (pakai [labelTotalJuzBulanIni] sendiri).
    String? labelTotalJuzPosisi,
  }) {
    final tampilkanPosisiJuz = !identical(
      juzSebelumPeriode,
      _tidakDipakai,
    );
    final punyaPosisi = halamanAkhir != null && juzAkhir != null;
    final labelSurahAyat = punyaPosisi
        ? _labelSurahAyat(
            mapping,
            halamanDariAkhir ?? halamanAkhir,
            halamanAkhir,
          )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (punyaPosisi) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Halaman $halamanAkhir · Juz $juzAkhir',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                  if (labelSurahAyat != null) ...[
                    const SizedBox(height: 1),
                    Text(
                      labelSurahAyat,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontStyle: FontStyle.italic,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(
              AppSurfaces.controlRadius / 1.5,
            ),
          ),
          // Dua mode tabel mini, gantung pada jenis baris:
          // - Ziyadah ([tampilkanPosisiJuz] true): "Periode Ini/Periode
          //   Lalu/Total" — posisi Juz dibanding, menggantikan kartu
          //   "Posisi Juz (Ziyadah)" terpisah yang sudah dihapus (lihat
          //   [_buildBarisPosisiJuzMini]).
          // - Murojaah (rangeJuzBulanIni/Lalu terisi) ATAU fallback lama:
          //   SAMA-SAMA Row 3 kolom sejajar ("Bulan ini/Bulan lalu/Total"),
          //   disamakan gaya dengan Ziyadah — sebelumnya Murojaah dengan
          //   rangeJuzBulanIni/Lalu terisi memakai Column 2 baris terpisah
          //   (bukan Row 3 kolom) karena label [formatRangeJuzMurojaah]
          //   ("Juz 1-3, Juz 5 (Hal. 121-125)") dianggap terlalu panjang
          //   untuk 3 kolom sempit sejajar — TAPI [_buildKolomMini] sudah
          //   dibungkus [Expanded] yang otomatis wrap teks panjang ke
          //   baris berikutnya di dalam kolomnya sendiri, jadi Row 3
          //   kolom tetap aman dipakai, sekaligus label kini menyertakan
          //   jumlah halaman lewat [_formatRangeJuzDenganHalaman] (mis.
          //   "Juz 29-30, Juz 1 (44 hal.)") — SEBELUMNYA hanya daftar Juz
          //   tanpa angka halaman sama sekali.
          child: tampilkanPosisiJuz
              ? _buildBarisPosisiJuzMini(
                  juzAkhir: juzAkhir,
                  halamanAkhir: halamanAkhir,
                  juzSebelumPeriode: juzSebelumPeriode as int?,
                  halamanSebelumPeriode: halamanSebelumPeriode,
                  halamanTotal: halamanTotal,
                  labelTotalJuz: labelTotalJuzPosisi,
                )
              : rangeJuzBulanIni != null && rangeJuzBulanLalu != null
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildKolomMini(
                        label: 'Periode Ini',
                        nilai: rangeJuzBulanIni.isEmpty
                            ? 'Belum ada'
                            : rangeJuzBulanIni,
                      ),
                    ),
                    Expanded(
                      child: _buildKolomMini(
                        label: 'Periode Lalu',
                        nilai: rangeJuzBulanLalu.isEmpty
                            ? 'Belum ada'
                            : rangeJuzBulanLalu,
                        alignCenter: true,
                      ),
                    ),
                    Expanded(
                      child: _buildKolomMini(
                        label: 'Total',
                        nilai:
                            labelTotalJuzBulanIni ??
                            MushafConstants.formatJumlahHalamanSebagaiJuz(
                              halamanTotal,
                            ),
                        alignEnd: true,
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: _buildKolomMini(
                        label: 'Periode Ini',
                        nilai: '$halamanBulanIni hal.',
                      ),
                    ),
                    Expanded(
                      child: _buildKolomMini(
                        label: 'Periode Lalu',
                        nilai: '$halamanBulanLalu hal.',
                        alignCenter: true,
                      ),
                    ),
                    Expanded(
                      child: _buildKolomMini(
                        label: 'Total',
                        nilai: labelTotalJuzBulanIni ?? '$halamanTotal hal.',
                        alignEnd: true,
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  /// Isi tabel mini 3 kolom KHUSUS Ziyadah — "Periode Ini" / "Periode
  /// Lalu" / "Total", menggantikan kartu "Posisi Juz (Ziyadah)"
  /// terpisah yang sebelumnya berdiri sendiri di bawah kartu ini (lihat
  /// riwayat git untuk implementasi lama `_buildPosisiJuzFooter`).
  ///
  /// - "Periode Ini": posisi Ziyadah TERAKHIR sampai akhir periode ini
  ///   ([juzAkhir]/[halamanAkhir], sama sumber data dengan headline
  ///   "Halaman N · Juz M" di atas kartu ini). Diformat lewat
  ///   [MushafConstants.formatPosisiJuz] — "Juz X" polos kalau
  ///   [halamanAkhir] persis di batas akhir Juz itu (Juz tersebut sudah
  ///   PENUH, menyebut halaman jadi berlebihan), atau "Juz X - Hal. Y"
  ///   kalau belum penuh.
  /// - "Periode Lalu": posisi Ziyadah SEBELUM periode ini dimulai —
  ///   [juzSebelumPeriode] + [halamanSebelumPeriode], format PERSIS sama
  ///   gaya dengan "Periode Ini" (lewat [MushafConstants.formatPosisiJuz]
  ///   yang sama — PERBAIKAN BUG: versi sebelumnya SELALU menampilkan
  ///   halaman di sini walau Juz-nya sudah penuh, mis. "Juz 30 - Hal.
  ///   604" padahal 604 sudah akhir mushaf/akhir Juz 30, harusnya cukup
  ///   "Juz 30" — beda dengan "Periode Ini" yang sudah lebih dulu
  ///   dicek) kalau halamannya tersedia
  ///   ([RekapKertasTotal.halamanSebelumPeriode], BARU — sebelumnya
  ///   field ini tidak ada sama sekali sehingga baris ini HANYA bisa
  ///   menampilkan "Juz X" tanpa halaman, terkesan seolah santri "pas"
  ///   di akhir Juz itu padahal bisa saja baru separuh jalan). Fallback
  ///   ke "Juz X" polos kalau [halamanSebelumPeriode] null (pemanggil
  ///   lama yang belum mengisi
  ///   [RekapKertasTotal.posisiZiyadahSebelumPeriode], BUKAN berarti
  ///   halamannya memang tidak ada). "Belum ada" kalau [juzSebelumPeriode]
  ///   sendiri null (santri belum punya riwayat Ziyadah-Halaman sebelum
  ///   periode ini).
  /// - "Total": SELISIH halaman ([halamanTotal], union halaman unik
  ///   periode ini — SAMA angka yang sebelumnya tampil sebagai "Total
  ///   Ziyadah", BUKAN `juzAkhir - juzSebelum` yang bisa salah kalau
  ///   santri setor dari halaman belakang mushaf, mis. Juz 30 → Juz 1).
  ///   Diformat lewat [MushafConstants.formatJumlahHalamanSebagaiJuz]
  ///   ("N Juz M hal." kalau ada sisa, "N Juz" kalau genap, "N hal."
  ///   kalau belum sampai 1 juz penuh) — PERBAIKAN BUG: versi sebelumnya
  ///   MEMBUANG sisa halaman begitu sudah ≥1 juz penuh (mis. 44 halaman
  ///   ditampilkan "1 Juz" saja, padahal seharusnya "1 Juz 23 hal.").
  Widget _buildBarisPosisiJuzMini({
    required int? juzAkhir,
    required int? halamanAkhir,
    required int? juzSebelumPeriode,
    required int? halamanSebelumPeriode,
    required int halamanTotal,
    // Label "Total" yang SUDAH dihitung dari keanggotaan Juz sungguhan
    // — lihat catatan lengkap di [RekapKertasTotal.labelTotalJuzZiyadah]
    // (padanan persis [PdfHelpers._rekapKertasBarisPosisiJuzMiniPdf]).
    // Null → fallback ke [halamanTotal] untuk pemanggil lama.
    String? labelTotalJuz,
  }) {
    final labelPeriodeIni = juzAkhir == null || halamanAkhir == null
        ? 'Belum ada'
        : MushafConstants.formatPosisiJuz(juzAkhir, halamanAkhir);
    final labelPeriodeLalu = juzSebelumPeriode == null
        ? 'Belum ada'
        : halamanSebelumPeriode == null
        ? 'Juz $juzSebelumPeriode'
        : MushafConstants.formatPosisiJuz(
            juzSebelumPeriode,
            halamanSebelumPeriode,
          );
    final labelTotal =
        labelTotalJuz ??
        MushafConstants.formatJumlahHalamanSebagaiJuz(halamanTotal);

    return Row(
      children: [
        Expanded(
          child: _buildKolomMini(label: 'Periode Ini', nilai: labelPeriodeIni),
        ),
        Expanded(
          child: _buildKolomMini(
            label: 'Periode Lalu',
            nilai: labelPeriodeLalu,
            alignCenter: true,
          ),
        ),
        Expanded(
          child: _buildKolomMini(
            label: 'Total',
            nilai: labelTotal,
            alignEnd: true,
          ),
        ),
      ],
    );
  }

  /// Satu kolom generik pada tabel mini 3 kolom di dalam kartu Ziyadah/
  /// Murojaah — dipakai untuk ketiga variannya ("Bulan ini/Bulan lalu/
  /// Total" pada Murojaah, "Periode Ini/Periode Lalu/Total" pada
  /// Ziyadah lewat [_buildBarisPosisiJuzMini], dan layout rentang Juz
  /// Murojaah). [alignEnd] rata kanan, dipakai khusus kolom "Total"
  /// yang ada di ujung kanan (sama pola rata kanan dengan kolom
  /// terakhir tabel lain di app ini).
  Widget _buildKolomMini({
    required String label,
    required String nilai,
    bool alignEnd = false,
    // BARU — lihat catatan lengkap di
    // [PdfHelpers._rekapKertasKolomMiniPdf] (padanan persis fungsi ini
    // untuk PDF): tanpa ini, kolom TENGAH ("Periode Lalu"/"Bulan lalu")
    // jatuh ke rata KIRI di dalam area [Expanded]-nya sendiri, terlihat
    // condong ke kiri dibanding kolom kiri (rata ke tepi kiri kartu)
    // dan kolom kanan (rata ke tepi kanan kartu) yang sama-sama
    // simetris terhadap tepi kartu.
    bool alignCenter = false,
  }) {
    final align = alignEnd
        ? CrossAxisAlignment.end
        : alignCenter
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start;
    final textAlign = alignEnd
        ? TextAlign.end
        : alignCenter
        ? TextAlign.center
        : TextAlign.start;
    return Column(
      crossAxisAlignment: align,
      children: [
        Text(
          label,
          textAlign: textAlign,
          style: const TextStyle(
            fontSize: 9.5,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          nilai,
          textAlign: textAlign,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  /// "Al-Baqarah 146-153" dari rentang halaman [dari]-[sampai] — null
  /// kalau [mapping] belum `isReady` atau lookup-nya tidak ketemu
  /// (TIDAK PERNAH throw), sama kontrak null-safe dengan
  /// [QuranMappingService.surahAyatDariRentangHalaman]. [dari]/[sampai]
  /// wajib non-null di titik panggil (lihat guard [_buildBarisJenis]
  /// yang hanya memanggil ini kalau `punyaPosisi` true).
  String? _labelSurahAyat(
    QuranMappingService mapping,
    int? dari,
    int? sampai,
  ) {
    if (dari == null || sampai == null || !mapping.isReady) return null;
    final range = mapping.surahAyatDariRentangHalaman(dari, sampai);
    if (range == null) return null;
    return QuranMappingService.formatSurahAyat(range);
  }

  Widget _buildHeaderRow() {
    return Row(
      children: [
        // Sebelumnya SizedBox kosong tanpa warna — terlihat seperti
        // "lubang" putih di pojok kiri atas tabel, tidak jelas kolom
        // ini isinya tanggal. Ikon kalender + background abu-abu
        // netral (bukan warna Murajaah/Ziyadah, supaya tidak dikira
        // kolom isi) menandai pojok ini sebagai bagian header kolom
        // tanggal.
        Container(
          width: _tanggalColumnWidth,
          color: AppColors.background,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: const Icon(
            Icons.calendar_today_outlined,
            size: 14,
            color: AppColors.textSecondary,
          ),
        ),
        if (_tampilkanZiyadah)
          Expanded(
            child: Container(
              color: _ziyadahHeaderColor,
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: const Text(
                'ZIYADAH',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
        if (_tampilkanMurojaah && _tampilkanZiyadah)
          const VerticalDivider(width: 1.5, color: _garisTabel),
        if (_tampilkanMurojaah)
          Expanded(
            child: Container(
              color: _murajaahHeaderColor,
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: const Text(
                'MURAJAAH',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Susun [rows] jadi widget baris. Baris pertama pada setiap grup
  /// tanggal kalender yang sama mencetak angka tanggal dan menggambar
  /// garis pemisah di atasnya; baris lanjutan grup yang sama
  /// mengosongkan angka tanggal dan tanpa garis pemisah, sehingga
  /// terlihat sebagai satu kotak tanggal yang menaungi beberapa baris.
  List<Widget> _buildBodyRows() {
    final widgets = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      final isAwalGrup =
          i == 0 || !_tanggalSama(rows[i - 1].tanggal, row.tanggal);
      widgets.add(
        _buildRow(row, tampilkanTanggal: isAwalGrup, garisAtas: isAwalGrup),
      );
    }
    return widgets;
  }

  bool _tanggalSama(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Widget _buildRow(
    RekapKertasRow row, {
    required bool tampilkanTanggal,
    required bool garisAtas,
  }) {
    final tanggalLabel = tampilkanTanggal ? '${row.tanggal.day}' : '';

    if (row.isUjianKenaikan) {
      final ujian = row.ujianKenaikan!;
      final lulus = ujian.hasilLabel.toLowerCase() == 'lulus';
      return Container(
        width: double.infinity,
        color: lulus ? _ujianLulusColor : _ujianTidakLulusColor,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: _tanggalColumnWidth,
              child: Text(
                tanggalLabel,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            Expanded(
              child: Text(
                'UJIAN — ${ujian.cakupan} (${ujian.jenisTes}) — '
                '${ujian.hasilLabel.toUpperCase()}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (row.isKehadiran) {
      final label = row.statusKehadiran!.label;
      return Container(
        width: double.infinity,
        color: _kehadiranColors[label] ?? AppColors.background,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: _tanggalColumnWidth,
              child: Text(
                tanggalLabel,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            Expanded(
              child: Text(
                row.catatanKehadiran == null || row.catatanKehadiran!.isEmpty
                    ? label.toUpperCase()
                    : '${label.toUpperCase()} — ${row.catatanKehadiran}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (row.isLibur) {
      return Container(
        width: double.infinity,
        color: _liburColor,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: _tanggalColumnWidth,
              child: Text(
                tanggalLabel,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            Expanded(
              child: Text(
                'LIBUR — ${row.labelLibur}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: garisAtas
          ? const BoxDecoration(
              border: Border(top: BorderSide(color: _garisTabel, width: 1.5)),
            )
          : null,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: _tanggalColumnWidth,
              child: Center(
                child: Text(
                  tanggalLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
            const VerticalDivider(width: 1.5, color: _garisTabel),
            if (_tampilkanZiyadah)
              Expanded(child: _buildSelCell(row.ziyadah)),
            if (_tampilkanMurojaah && _tampilkanZiyadah)
              const VerticalDivider(width: 1.5, color: _garisTabel),
            if (_tampilkanMurojaah)
              Expanded(child: _buildSelCell(row.murojaah)),
          ],
        ),
      ),
    );
  }

  Widget _buildSelCell(RekapKertasSel? sel) {
    if (sel == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: SizedBox.shrink(),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            sel.namaSurahAtauJuz,
            // Dua baris (bukan sebaris) supaya nama surah panjang
            // (mis. "Al-Mutaffifin") tidak perlu terpotong ellipsis
            // dalam kolom sempit — baris kedua jadi ruang cadangan.
            //
            // Ukuran & bobot font DISAMAKAN dengan baris keterangan
            // di bawah (bukan lagi judul 11px bold vs keterangan
            // 10px reguler) supaya keduanya sama-sama menonjol.
            // Pembeda visual dipindah ke italic saja pada baris ini
            // — cukup untuk menandai "ini nama Surah/Juz" tanpa
            // membuatnya terlihat lebih/kurang penting dari baris
            // Halaman/Ayat di bawahnya.
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              fontStyle: FontStyle.italic,
              color: AppColors.textPrimary,
            ),
          ),
          Text(
            sel.keteranganAyatAtauHalaman,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          // Baris ketiga OPSIONAL — info turunan QuranMappingService
          // (mis. "Hal. 145-147 · Juz 8"), sama seperti di
          // pdf_helpers.dart. Font lebih kecil & warna sekunder supaya
          // tidak bersaing dengan dua baris data utama di atas; hanya
          // dirender kalau tersedia (null-check).
          if (sel.keteranganTambahan != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                sel.keteranganTambahan!,
                style: const TextStyle(
                  fontSize: 9.5,
                  fontStyle: FontStyle.italic,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
