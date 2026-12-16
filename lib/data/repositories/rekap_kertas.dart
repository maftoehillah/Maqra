import '../local/database.dart';
import '../../services/quran_mapping_service.dart';
import '../../utils/mushaf_constants.dart';
import '../../utils/timestamp.dart';
import 'kehadiran_repository.dart';
import 'ujian_kenaikan_repository.dart';

/// Menentukan kolom mana yang ditampilkan pada rekap kertas: hanya
/// Murajaah, hanya Ziyadah, atau keduanya (default).
enum ModeRekapKertas { hanyaMurojaah, hanyaZiyadah, keduanya }

/// Satu sisi (Murajaah atau Ziyadah) pada satu baris tabel kertas.
/// Null kalau tidak ada entri jenis tersebut pada tanggal baris ini.
class RekapKertasSel {
  RekapKertasSel({
    required this.namaSurahAtauJuz,
    required this.keteranganAyatAtauHalaman,
    required this.penilaianLabel,
    required this.entryId,
    this.jumlahAyat = 0,
    this.jumlahHalaman = 0,
    this.halamanRentangZiyadah,
    this.halamanRentangMurojaah,
    this.keteranganTambahan,
  });

  /// "Al-Baqarah" (cakupan surah) atau "Juz 5" (cakupan juz) — lihat
  /// [keteranganAyatAtauHalaman] untuk satuan (ayat/halaman), yang
  /// independen dari cakupan ini.
  final String namaSurahAtauJuz;

  /// "40-45" (ayat) atau "Hal. 12-15" (halaman)
  final String keteranganAyatAtauHalaman;

  /// Label penilaian ("Lancar" / "Ada Diulang" / "Perlu Diulang") —
  /// dipakai kolom "Pengulangan" di sisi Murajaah.
  final String penilaianLabel;

  final String entryId;

  /// Jumlah ayat mentah kalau tipe input entri ini `per_ayat`, 0 kalau
  /// bukan — dipakai [hitungTotalRekapKertas] untuk baris total di
  /// footer PDF/tabel. SENGAJA angka mentah terpisah dari
  /// [keteranganAyatAtauHalaman] (yang cuma string tampilan, mis.
  /// "Ayat 40-45") karena parsing balik string tampilan untuk
  /// mendapatkan angka rawan salah kalau format teksnya berubah di
  /// masa depan — satu sumber kebenaran yang sama dipakai
  /// `_kelompokkanSetoranPerBulan` di tab Rekap profil santri.
  final int jumlahAyat;

  /// Jumlah halaman mentah kalau tipe input entri ini `per_halaman`,
  /// 0 kalau bukan — lihat catatan [jumlahAyat].
  final int jumlahHalaman;

  /// Rentang halaman mushaf absolut (dari, sampai inklusif) yang
  /// dicakup entri ini, HANYA diisi untuk kombinasi Ziyadah + satuan
  /// Halaman (baik cakupan Surah maupun Juz) — null untuk Murojaah,
  /// satuan Ayat, atau kalau `halamanDari` null.
  ///
  /// Dipakai KHUSUS oleh [hitungTotalRekapKertas] untuk menghitung
  /// total Ziyadah-Halaman lewat HIMPUNAN HALAMAN UNIK yang PERNAH
  /// disetor (bukan SUM mentah tiap baris, dan bukan lagi SELISIH
  /// POSISI/halaman tertinggi seperti sebelumnya) — pola dan alasannya
  /// kini SAMA PERSIS dengan [halamanRentangMurojaah] (lihat catatan
  /// desain panjang di [hitungTotalRekapKertas]): pendekatan "posisi
  /// tertinggi" ASUMSINYA santri selalu maju dari halaman 1→604, padahal
  /// banyak pondok justru memulai hafalan dari Juz 30 lalu mundur ke Juz
  /// 1, sehingga "halaman tertinggi yang pernah dicapai" salah total
  /// untuk pola itu (santri setor Juz 30 lalu Juz 1 akan tetap dihitung
  /// "sudah di halaman 604" walau baru mengerjakan Juz 30 + Juz 1, bukan
  /// seluruh rentang di antaranya). Himpunan halaman unik menyerap kedua
  /// arah (maju maupun mundur) secara natural, sama seperti Murojaah.
  /// [jumlahHalaman] (SUM per-baris) TETAP tersimpan di model untuk
  /// kebutuhan lain, tapi tetap TIDAK dipakai sebagai basis total (baik
  /// Ziyadah maupun Murojaah) — [hitungTotalRekapKertas] memakai UNION
  /// himpunan halaman unik untuk keduanya (lihat catatan desain panjang
  /// di sana).
  final (int dari, int sampai)? halamanRentangZiyadah;

  /// Rentang halaman mushaf absolut (dari, sampai inklusif) yang
  /// dicakup entri ini, HANYA diisi untuk kombinasi Murojaah + satuan
  /// Halaman — null untuk Ziyadah, satuan Ayat, atau kalau
  /// `halamanDari` null.
  ///
  /// Dipakai KHUSUS oleh [hitungTotalRekapKertas] untuk menghitung
  /// total Murojaah-Halaman lewat HIMPUNAN HALAMAN UNIK yang PERNAH
  /// dimuroja'ahkan (bukan SELISIH POSISI seperti Ziyadah, karena
  /// murojaah tidak linear/berurutan — santri bisa mengulang siklus
  /// dari halaman awal lagi setelah mencapai batas hafalan yang sudah
  /// matang, lihat catatan desain panjang di [hitungTotalRekapKertas]).
  final (int dari, int sampai)? halamanRentangMurojaah;

  /// Info TURUNAN opsional dari [QuranMappingService] — mis. "Hal.
  /// 145-147" untuk entri cakupan Surah, atau "Al-An'am 111-127" untuk
  /// entri cakupan Juz+Halaman. Null kalau [QuranMappingService] tidak
  /// diberikan ke [_selFromSetoran] (mis. service belum `isReady`) atau
  /// lookup-nya tidak ketemu — dalam kedua kasus itu baris tetap
  /// tampil normal tanpa baris tambahan ini, TIDAK PERNAH throw.
  ///
  /// SENGAJA read-only display-only, sama prinsipnya dengan
  /// [QuranMappingService] sendiri (lihat catatan desain lengkap di
  /// sana) — [namaSurahAtauJuz]/[keteranganAyatAtauHalaman] TETAP
  /// satu-satunya sumber kebenaran yang dibaca langsung dari kolom
  /// `SetoranEntry`; field ini murni tambahan konteks di baris ketiga.
  final String? keteranganTambahan;
}

/// Satu percobaan ujian kenaikan pada satu baris tabel kertas.
///
/// Kalau satu tanggal punya lebih dari satu percobaan (santri dites
/// dua kali di hari yang sama — jarang tapi mungkin), hanya percobaan
/// TERAKHIR yang tercatat (berdasarkan [UjianKenaikanData.createdAt],
/// bukan urutan input) yang dipakai; lihat [_ujianTerakhirByTanggal].
class RekapKertasUjian {
  RekapKertasUjian({
    required this.cakupan,
    required this.jenisTes,
    required this.hasilLabel,
    required this.entryId,
  });

  /// Cakupan yang diuji, teks bebas — lihat [UjianKenaikan.cakupan].
  final String cakupan;

  /// Jenis tes, teks bebas — lihat [UjianKenaikan.jenisTes].
  final String jenisTes;

  /// "Lulus" atau "Tidak Lulus" — lihat [HasilUjianValue.label].
  final String hasilLabel;

  final String entryId;
}

/// Satu baris tabel kertas untuk satu tanggal kalender.
///
/// [isKehadiran] true berarti santri izin/sakit/alpa pada tanggal ini —
/// baris ini ditampilkan full-width menembus dua kolom, dan [murojaah]
/// / [ziyadah] selalu null (lihat catatan desain di Kehadiran table:
/// tidak ada setoran sama sekali kalau kehadiran tercatat).
///
/// Kalau tidak kehadiran, [murojaah] dan [ziyadah] masing-masing berisi
/// entri jenis tersebut pada tanggal ini (null kalau salah satu jenis
/// tidak ada). Kalau ada lebih dari satu entri jenis yang sama pada
/// tanggal yang sama (santri setor 2x sehari), entri tambahan menjadi
/// baris berikutnya dengan [tanggal] yang sama tapi sel yang lain
/// kosong — lihat [susunBarisRekapKertas].
///
/// [isLibur] true berarti tanggal ini masuk rentang libur (global
/// halaqoh atau personal santri) DAN tidak ada kehadiran/setoran
/// tercatat pada tanggal yang sama — baris ini juga full-width seperti
/// kehadiran, tapi kategori berbeda (bukan ketidakhadiran, melainkan
/// "memang tidak ada kegiatan"). Prioritas tampilan per tanggal: ujian
/// kenaikan > kehadiran > setoran > libur > kosong — ujian kenaikan
/// adalah peristiwa yang sengaja dicatat pencatat pada tanggal
/// tertentu (bukan aktivitas harian rutin), jadi kalau ada percobaan
/// ujian pada satu tanggal, itu yang ditampilkan, menggantikan
/// kehadiran/setoran/libur pada tanggal yang sama (kasus ganda yang
/// seharusnya jarang — pencatat umumnya tidak mencatat setoran biasa
/// dan ujian kenaikan di hari yang sama). Lihat [susunBarisRekapKertas].
class RekapKertasRow {
  RekapKertasRow({
    required this.tanggal,
    this.murojaah,
    this.ziyadah,
    this.statusKehadiran,
    this.catatanKehadiran,
    this.labelLibur,
    this.ujianKenaikan,
  });

  final DateTime tanggal;
  final RekapKertasSel? murojaah;
  final RekapKertasSel? ziyadah;
  final StatusKehadiran? statusKehadiran;
  final String? catatanKehadiran;

  /// Label libur (mis. "Libur Jumat", "Libur Idul Fitri") kalau baris
  /// ini adalah baris libur — lihat [isLibur]. Null kalau bukan baris
  /// libur.
  final String? labelLibur;

  /// Percobaan ujian kenaikan pada tanggal ini — lihat
  /// [isUjianKenaikan]. Null kalau tidak ada percobaan ujian pada
  /// tanggal ini.
  final RekapKertasUjian? ujianKenaikan;

  bool get isUjianKenaikan => ujianKenaikan != null;

  bool get isKehadiran => statusKehadiran != null;

  bool get isLibur => labelLibur != null;

  /// Baris kosong sepenuhnya (tanggal tanpa setoran, kehadiran, ujian,
  /// maupun libur) — dipakai untuk mengisi tanggal yang tidak punya
  /// aktivitas sama sekali di rentang periode, supaya tabel tetap
  /// menunjukkan satu baris per tanggal kalender.
  bool get isKosong =>
      murojaah == null &&
      ziyadah == null &&
      statusKehadiran == null &&
      labelLibur == null &&
      ujianKenaikan == null;
}

/// Format tampilan Juz — "Juz 1" untuk 1 juz, "Juz 1 - 4" kalau
/// setoran mencakup rentang juz (`juzSampai` terisi dan beda dari
/// `juz`). Sama pola dengan keterangan Ayat/Halaman di bawah.
String _formatJuz(int? juz, int? juzSampai) {
  if (juz == null) return 'Juz -';
  if (juzSampai != null && juzSampai != juz) return 'Juz $juz - $juzSampai';
  return 'Juz $juz';
}

/// Hitung [RekapKertasSel.keteranganTambahan] dari [mapping] (kalau
/// diberikan dan sudah `isReady`) — null dalam semua kasus lain
/// (mapping tidak diberikan, belum ready, atau data entri tidak cukup
/// untuk lookup akurat), TIDAK PERNAH throw. Lihat catatan lengkap
/// kombinasi mana yang dapat tambahan info ini di
/// `_buildQuranMappingPreview` (form_setoran_screen.dart) — logika
/// "kombinasi mana dapat preview" SAMA PERSIS di sini supaya rekap
/// kertas dan form konsisten menampilkan info turunan yang sama.
///
/// Baris ini TIDAK PERNAH menyertakan label Juz untuk cakupan Juz
/// (hanya untuk cakupan Surah) — [RekapKertasSel.namaSurahAtauJuz]
/// (baris pertama sel) sudah menampilkan label Juz untuk cakupan itu,
/// jadi mengulanginya lagi di sini adalah duplikasi murni.
String? _keteranganTambahanQuran({
  required QuranMappingService? mapping,
  required bool isSurah,
  required bool isPerAyat,
  required SetoranEntryData entry,
}) {
  if (mapping == null || !mapping.isReady) return null;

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
    // Cakupan Surah: baris ini sudah sejak awal TIDAK menambahkan Juz
    // (nama surah di baris pertama sudah cukup) — tidak diubah.
    if (isSurah) return surahAyat;
    // Cakupan Juz: sebelumnya baris ini menambahkan suffix
    // "· Juz X-Y" — dihapus, karena `namaSurahAtauJuz` di baris
    // pertama SUDAH menampilkan label Juz yang sama persis. Tanpa
    // perubahan ini, satu Juz bisa tampil sampai 2x dalam satu sel
    // (mis. "Juz 1-2" di baris pertama, lalu "... · Juz 1-2" lagi di
    // baris ketiga ini). Baris ini sekarang murni info surah/ayah
    // turunan, info baru yang belum tampil di baris pertama (yang
    // isinya Juz, bukan surah).
    return surahAyat;
  }

  // Juz + Ayat: sengaja tidak ada info tambahan — lihat catatan di
  // `_buildQuranMappingPreview` (form_setoran_screen.dart) untuk alasan
  // (juz + rentang ayat generik tidak cukup menentukan surah mana).
  return null;
}

RekapKertasSel _selFromSetoran(
  SetoranEntryData entry, {
  QuranMappingService? mapping,
}) {
  // `cakupan` (Surah/Juz) dan `tipeInput` (Ayat/Halaman) SENGAJA dua
  // sumbu independen (lihat catatan desain di SetoranEntry.cakupan) —
  // namaSurahAtauJuz mengikuti `cakupan`, sedangkan blok
  // keterangan/jumlah di bawah mengikuti `tipeInput`. Fallback ke
  // `tipeInput` kalau `cakupan` NULL murni jaga-jaga untuk baris lama
  // yang entah kenapa belum ter-backfill migrasi v9->v10 (seharusnya
  // tidak terjadi di praktik — lihat migrasi di database.dart).
  final isPerAyat = entry.tipeInput == 'per_ayat';
  final isSurah = entry.cakupan == null
      ? isPerAyat
      : entry.cakupan == 'surah';
  final namaSurahAtauJuz = isSurah
      ? (entry.surah ?? '-')
      : _formatJuz(entry.juz, entry.juzSampai);
  final String keterangan;
  // Jumlah ayat/halaman mentah untuk baris total (lihat
  // [RekapKertasSel.jumlahAyat]/[jumlahHalaman]) — dihitung bersamaan
  // dengan string tampilan supaya keduanya konsisten dari sumber yang
  // sama, alih-alih memparsing balik string tampilan di tempat lain.
  // *Sampai bisa NULL kalau setoran cuma 1 ayat/halaman (field "Sampai"
  // boleh dikosongkan di form) — fallback ke *Dari, sama pola dengan
  // [_kelompokkanSetoranPerBulan] di profil_santri_screen.dart.
  var jumlahAyat = 0;
  var jumlahHalaman = 0;
  (int dari, int sampai)? halamanRentangZiyadah;
  (int dari, int sampai)? halamanRentangMurojaah;
  if (isPerAyat) {
    final dari = entry.ayatDari;
    final sampai = entry.ayatSampai;
    keterangan = (dari != null && sampai != null && sampai != dari)
        ? 'Ayat $dari-$sampai'
        : 'Ayat ${dari ?? '-'}';
    if (dari != null) jumlahAyat = (sampai ?? dari) - dari + 1;
  } else {
    final dari = entry.halamanDari;
    final sampai = entry.halamanSampai;
    final halamanLabel = (dari != null && sampai != null && sampai != dari)
        ? 'Hal. $dari-$sampai'
        : 'Hal. ${dari ?? '-'}';
    // Baris kedua HANYA "Hal. X-Y", untuk KEDUA cakupan (Surah maupun
    // Juz) — sebelumnya cakupan Juz menyisipkan label Juz lagi di sini
    // ("Juz 5-7 (Hal. 90-135)"), padahal `namaSurahAtauJuz` di baris
    // pertama SUDAH menampilkan "Juz 5-7" persis di atasnya, sehingga
    // satu sel bisa menampilkan label Juz yang sama sampai 2-3 kali
    // (baris pertama, lagi di baris kedua, lagi di keteranganTambahan
    // baris ketiga). Kombinasi Surah+Halaman sudah lebih dulu tidak
    // mengulang nama surah di baris kedua — perilaku Juz kini
    // disamakan (konsisten: baris kedua selalu murni satuan, tidak
    // pernah mengulang cakupan yang sudah tampil di baris pertama).
    keterangan = halamanLabel;
    if (dari != null) {
      jumlahHalaman = (sampai ?? dari) - dari + 1;
      // Rentang halaman penuh (bukan cuma titik akhir) — hanya diisi
      // untuk Ziyadah, dipakai [hitungTotalRekapKertas] menghitung
      // total lewat himpunan halaman unik — lihat catatan desain di
      // [RekapKertasSel.halamanRentangZiyadah].
      if (entry.jenis == 'ziyadah') {
        halamanRentangZiyadah = (dari, sampai ?? dari);
      } else if (entry.jenis == 'murojaah') {
        // Rentang halaman penuh (bukan cuma titik akhir) — dipakai
        // [hitungTotalRekapKertas] menghitung total lewat himpunan
        // halaman unik, lihat catatan desain di
        // [RekapKertasSel.halamanRentangMurojaah].
        halamanRentangMurojaah = (dari, sampai ?? dari);
      }
    }
  }
  final penilaianLabel = switch (entry.penilaian) {
    'lancar' => 'Lancar',
    'ada_diulang' => 'Ada Diulang',
    'perlu_diulang' => 'Perlu Diulang',
    _ => entry.penilaian,
  };
  return RekapKertasSel(
    namaSurahAtauJuz: namaSurahAtauJuz,
    keteranganAyatAtauHalaman: keterangan,
    penilaianLabel: penilaianLabel,
    entryId: entry.id,
    jumlahAyat: jumlahAyat,
    jumlahHalaman: jumlahHalaman,
    halamanRentangZiyadah: halamanRentangZiyadah,
    halamanRentangMurojaah: halamanRentangMurojaah,
    keteranganTambahan: _keteranganTambahanQuran(
      mapping: mapping,
      isSurah: isSurah,
      isPerAyat: isPerAyat,
      entry: entry,
    ),
  );
}

RekapKertasUjian _selFromUjian(UjianKenaikanData entry) {
  return RekapKertasUjian(
    cakupan: entry.cakupan,
    jenisTes: entry.jenisTes,
    hasilLabel: hasilUjianFromValue(entry.hasil).label,
    entryId: entry.id,
  );
}

/// Kelompokkan [ujianEntries] per tanggal kalender, dan kalau lebih
/// dari satu percobaan jatuh pada tanggal yang sama, ambil hanya yang
/// TERAKHIR tercatat (berdasarkan [UjianKenaikanData.createdAt] —
/// urutan pencatatan, bukan urutan tampil di histori) — lihat catatan
/// desain di [RekapKertasUjian].
Map<DateTime, UjianKenaikanData> _ujianTerakhirByTanggal(
  List<UjianKenaikanData> ujianEntries,
) {
  final hasil = <DateTime, UjianKenaikanData>{};
  for (final entry in ujianEntries) {
    final tanggal = _tanggalKalender(AppTimestamp.toDateTime(entry.tanggal));
    final existing = hasil[tanggal];
    if (existing == null || entry.createdAt > existing.createdAt) {
      hasil[tanggal] = entry;
    }
  }
  return hasil;
}

/// Hasil [SetoranRepository.rekapKertasSantri] — baris tabel kertas
/// SATU santri, dibungkus bersama riwayat sebelum periode (bukan
/// `List<RekapKertasRow>` polos seperti sebelumnya) supaya pemanggil
/// ([RekapKertasSantriScreen], [PdfHelpers.buildRekapKertasSantriPdf])
/// bisa meneruskan riwayat itu ke [hitungTotalRekapKertas] — lihat
/// catatan desain panjang di sana untuk kenapa nilai-nilai ini
/// dibutuhkan.
class RekapKertasSantriTunggal {
  RekapKertasSantriTunggal({
    required this.rows,
    this.himpunanHalamanZiyadahSebelumPeriode = const {},
    this.himpunanHalamanMurojaahSebelumPeriode = const {},
    this.juzSebelumPeriode,
    this.posisiZiyadahSebelumPeriode,
    this.posisiMurojaahSebelumPeriode,
    this.halamanBulanIniLalu,
  });

  final List<RekapKertasRow> rows;

  /// Lihat catatan sama di [RekapKertasSantri.himpunanHalamanZiyadahSebelumPeriode].
  final Set<int> himpunanHalamanZiyadahSebelumPeriode;

  /// Lihat catatan sama di [RekapKertasSantri.himpunanHalamanMurojaahSebelumPeriode].
  final Set<int> himpunanHalamanMurojaahSebelumPeriode;

  /// Lihat catatan sama di [RekapKertasSantri.juzSebelumPeriode].
  final int? juzSebelumPeriode;

  /// Lihat catatan sama di [RekapKertasSantri.posisiZiyadahSebelumPeriode].
  final PosisiRekapKertas? posisiZiyadahSebelumPeriode;

  /// Lihat catatan sama di [RekapKertasSantri.posisiMurojaahSebelumPeriode].
  final PosisiRekapKertas? posisiMurojaahSebelumPeriode;

  /// Lihat catatan sama di [RekapKertasSantri.halamanBulanIniLalu].
  final HalamanBulanIniLalu? halamanBulanIniLalu;
}

/// Satu blok santri dalam rekap kertas per-halaqoh — nama santri +
/// baris tabel kertasnya sendiri. Dipakai layar Rekap per-halaqoh
/// (blok per santri berturutan, lihat [SetoranRepository.rekapKertasHalaqoh]).
class RekapKertasSantri {
  RekapKertasSantri({
    required this.santriId,
    required this.nama,
    required this.rows,
    this.namaWali,
    this.fotoPath,
    this.himpunanHalamanZiyadahSebelumPeriode = const {},
    this.himpunanHalamanMurojaahSebelumPeriode = const {},
    this.juzSebelumPeriode,
    this.posisiZiyadahSebelumPeriode,
    this.posisiMurojaahSebelumPeriode,
    this.halamanBulanIniLalu,
  });

  final String santriId;
  final String nama;
  final List<RekapKertasRow> rows;

  /// Nama wali santri — untuk header identitas di rekap kertas
  /// (foto+nama+wali) supaya orang tua bisa mengenali anaknya.
  final String? namaWali;

  /// Path foto lokal santri — untuk header identitas di rekap kertas.
  final String? fotoPath;

  /// Himpunan halaman Ziyadah yang SUDAH pernah disetor santri ini
  /// SEBELUM periode [rows] ini dimulai — input
  /// `himpunanHalamanZiyadahSebelumPeriode` untuk
  /// [hitungTotalRekapKertas] saat menghitung total Ziyadah-Halaman
  /// blok santri ini lewat selisih ukuran himpunan (bukan lagi selisih
  /// posisi tertinggi — lihat catatan desain panjang di
  /// [hitungTotalRekapKertas] untuk kenapa berubah dari pendekatan
  /// posisi). Default himpunan kosong (dianggap belum ada riwayat)
  /// untuk pemanggil lama yang belum mengisi ini secara eksplisit.
  final Set<int> himpunanHalamanZiyadahSebelumPeriode;

  /// Himpunan halaman Murojaah yang SUDAH pernah dicapai santri ini
  /// SEBELUM periode [rows] ini dimulai — input
  /// `himpunanHalamanMurojaahSebelumPeriode` untuk
  /// [hitungTotalRekapKertas] saat menghitung total Murojaah-Halaman
  /// blok santri ini lewat selisih ukuran himpunan (lihat catatan
  /// desain panjang di [hitungTotalRekapKertas]). Default himpunan
  /// kosong (dianggap belum ada riwayat) untuk pemanggil lama yang
  /// belum mengisi ini secara eksplisit.
  final Set<int> himpunanHalamanMurojaahSebelumPeriode;

  /// Juz (1-30) posisi Ziyadah TERAKHIR (entry tanggal paling baru)
  /// SEBELUM periode [rows] ini dimulai — input `juzSebelumPeriode`
  /// untuk [hitungTotalRekapKertas] saat menghitung "Posisi Juz" blok
  /// santri ini (lihat catatan desain panjang di [hitungTotalRekapKertas]
  /// untuk kenapa "entry tanggal paling baru" dipakai, bukan lagi
  /// "halaman tertinggi"). Null (dianggap belum ada riwayat) untuk
  /// pemanggil lama yang belum mengisi ini secara eksplisit.
  ///
  /// DIPERTAHANKAN untuk pemanggil lama yang hanya butuh angka Juz-nya
  /// saja — tapi kalau [posisiZiyadahSebelumPeriode] (record lengkap)
  /// diisi, [juzSebelumPeriode] SEHARUSNYA sama dengan
  /// `posisiZiyadahSebelumPeriode.juz` (lihat pemanggil di
  /// [SetoranRepository] yang selalu mengisi keduanya sekaligus dari
  /// sumber yang sama).
  final int? juzSebelumPeriode;

  /// Posisi (halaman+Juz+tanggal) Ziyadah TERAKHIR SEBELUM periode
  /// [rows] ini dimulai — padanan [posisiMurojaahSebelumPeriode] untuk
  /// Ziyadah, lewat [posisiZiyadahTerakhirDariSetoran]. BARU — sebelum
  /// ini hanya `.juz` yang diteruskan ([juzSebelumPeriode]), padahal
  /// halamannya SUDAH TERSEDIA di [posisiZiyadahTerakhirDariSetoran]
  /// sejak awal, hanya belum diteruskan ke sini (asimetri dengan
  /// Murojaah yang sejak awal membawa record lengkap). Dibutuhkan
  /// supaya kartu "Periode Lalu" bisa menampilkan "Juz X - Hal. Y"
  /// (persis gaya "Periode Ini"), bukan cuma "Juz X" tanpa halaman.
  /// Null (dianggap belum ada riwayat) untuk pemanggil lama yang belum
  /// mengisi ini secara eksplisit.
  final PosisiRekapKertas? posisiZiyadahSebelumPeriode;

  /// Posisi (halaman+Juz+tanggal) Murojaah TERAKHIR santri ini SEBELUM
  /// periode [rows] ini dimulai, lewat [posisiMurojaahTerakhirDariSetoran]
  /// — padanan [juzSebelumPeriode] untuk Murojaah, tapi membawa RECORD
  /// LENGKAP (bukan cuma Juz) karena [PdfHelpers] butuh
  /// halaman+halamanDari untuk lookup label surah/ayat, sama seperti
  /// [PosisiRekapKertas]. Null (dianggap belum ada riwayat Murojaah)
  /// untuk pemanggil lama yang belum mengisi ini secara eksplisit.
  final PosisiRekapKertas? posisiMurojaahSebelumPeriode;

  /// 4 angka "halaman bulan ini/bulan lalu" (Ziyadah+Murojaah) santri
  /// ini — input `ziyadahHalamanBulanIni`/dst untuk
  /// [hitungTotalRekapKertas], lihat [hitungHalamanBulanIniLalu] untuk
  /// cara hitungnya. Null (dianggap 0/0/0/0, lihat default parameter di
  /// [hitungTotalRekapKertas]) untuk pemanggil lama yang belum mengisi
  /// ini secara eksplisit.
  final HalamanBulanIniLalu? halamanBulanIniLalu;
}

/// Ringkasan total satu rentang rekap kertas — SUM ayat/halaman
/// Ziyadah & Murojaah plus jumlah hari unik yang ada setoran. Dipakai
/// sebagai baris total di footer tabel PDF ([PdfHelpers]) — lihat
/// [hitungTotalRekapKertas].
///
/// Field & pola SUM ini sengaja disamakan dengan `_ItemBulanRekap` di
/// profil_santri_screen.dart (tab Rekap in-app) supaya angka total di
/// PDF konsisten dengan angka yang wali/ustadz lihat di tab itu — beda
/// sumbernya (di sini dari [RekapKertasRow] yang sudah tersusun,
/// bukan dari `List<SetoranEntryData>` mentah langsung) karena
/// pemanggil PDF ([RekapKertasSantriScreen] dkk.) sudah pegang `rows`,
/// bukan entri mentahnya.
class RekapKertasTotal {
  RekapKertasTotal({
    this.ziyadahAyat = 0,
    this.ziyadahHalaman = 0,
    this.murojaahAyat = 0,
    this.murojaahHalaman = 0,
    this.hariSetoran = 0,
    this.juzSebelumPeriode,
    this.halamanSebelumPeriode,
    this.halamanDariSebelumPeriode,
    this.juzAkhirPeriode,
    this.halamanAkhirPeriode,
    this.halamanDariAkhirPeriode,
    this.juzMurojaahSebelumPeriode,
    this.juzMurojaahAkhirPeriode,
    this.halamanMurojaahAkhirPeriode,
    this.halamanDariMurojaahAkhirPeriode,
    this.ziyadahHalamanBulanIni = 0,
    this.ziyadahHalamanBulanLalu = 0,
    this.murojaahHalamanBulanIni = 0,
    this.murojaahHalamanBulanLalu = 0,
    this.labelTotalJuzZiyadah,
  });

  final int ziyadahAyat;
  final int ziyadahHalaman;
  final int murojaahAyat;
  final int murojaahHalaman;

  /// Label "Total" Ziyadah ("N Juz" / "N Juz M hal.") — DIHITUNG dari
  /// keanggotaan Juz sungguhan pada himpunan halaman Ziyadah kumulatif
  /// periode ini (lewat
  /// [MushafConstants.formatHimpunanHalamanSebagaiJuz], dengan
  /// `halamanPenuhSebelumnya` = himpunan sebelum periode ini supaya Juz
  /// yang sudah penuh sebelumnya tidak dihitung ulang — pola PERSIS
  /// sama dengan [HalamanBulanIniLalu.labelTotalJuzMurojaahBulanIni]).
  /// BUKAN dari [MushafConstants.formatJumlahHalamanSebagaiJuz] atas
  /// [ziyadahHalaman] (count polos) — count itu mengasumsikan halaman
  /// SELALU berurutan dari halaman 1, yang SALAH kalau santri Ziyadah
  /// tidak monoton menaik dari Juz 1 (mis. mulai dari Juz 30/Juz Amma
  /// dulu baru mundur ke Juz 1, atau posisi Ziyadah "reset" karena
  /// pindah target hafalan): 23 halaman (persis 1 Juz 30 PENUH) keliru
  /// dilaporkan "1 Juz 2 hal." oleh count-based (23 halaman dianggap 23
  /// halaman PERTAMA mushaf = Juz 1 penuh + 2 sisa dari Juz 2, padahal
  /// yang benar-benar penuh itu Juz 30, bukan Juz 1). Null kalau
  /// pemanggil lama belum menyediakan himpunan halaman yang dibutuhkan
  /// — [PdfHelpers]/[TabelRekapKertas] fallback ke
  /// [MushafConstants.formatJumlahHalamanSebagaiJuz] atas
  /// [ziyadahHalaman] dalam kondisi itu.
  final String? labelTotalJuzZiyadah;

  /// Jumlah hari kalender unik dengan minimal satu setoran (ziyadah
  /// atau murojaah) — tidak menghitung hari kehadiran/libur/ujian yang
  /// tidak ada setorannya.
  final int hariSetoran;

  /// Juz (1-30) posisi Ziyadah SEBELUM periode ini dimulai, atau null
  /// kalau santri belum punya entry Ziyadah-Halaman sama sekali sebelum
  /// periode ini. BUKAN LAGI "Juz yang memuat halaman tertinggi yang
  /// pernah dicapai" (pendekatan lama yang salah untuk pondok yang
  /// mulai dari Juz 30 lalu mundur ke Juz 1) — sekarang diambil dari
  /// Juz entry ziyadah dengan TANGGAL PALING BARU sebelum periode ini,
  /// persis metode yang sudah dipakai Murojaah untuk "posisi terkini"
  /// (lihat [posisiZiyadahTerakhirDariSetoran] dan
  /// [posisiMurojaahTerakhirDariSetoran]) — "entry paling baru" jauh
  /// lebih mewakili "santri sedang di Juz berapa sekarang" dibanding
  /// "halaman terjauh yang pernah disentuh", terutama untuk santri yang
  /// arah hafalannya tidak selalu menaik. Dipakai [PdfHelpers] untuk
  /// baris "Posisi Juz bulan lalu" — lihat [juzAkhirPeriode] untuk
  /// pasangannya (posisi akhir periode ini).
  final int? juzSebelumPeriode;

  /// Halaman (batas ATAS entry sumbernya) posisi Ziyadah SEBELUM
  /// periode ini dimulai — pasangan [juzSebelumPeriode], null dalam
  /// kondisi yang sama ([juzSebelumPeriode] null). BARU — sebelumnya
  /// kartu "Periode Lalu" pada tabel mini Ziyadah HANYA menampilkan
  /// "Juz X" tanpa halaman (padahal data halamannya sudah tersedia di
  /// [posisiZiyadahTerakhirDariSetoran], hanya belum diteruskan sampai
  /// ke sini), sehingga tampak seolah santri "pas" di akhir Juz itu
  /// walau kenyataannya baru separuh jalan (mis. "Juz 30" padahal baru
  /// sampai Hal. 590 dari 604) — lihat [halamanAkhirPeriode] untuk
  /// pasangan versi akhir periode yang SUDAH lebih dulu membawa
  /// halaman. Bersama [halamanDariSebelumPeriode], dipakai [PdfHelpers]
  /// untuk menampilkan label "Juz X - Hal. Y" yang konsisten dengan
  /// gaya "Periode Ini", dan untuk kalkulasi "Total" via tabel Juz asli
  /// (lihat [MushafConstants.formatJumlahHalamanSebagaiJuz]) alih-alih
  /// SUM mentah yang tidak selalu 100% akurat kalau posisi awal bukan
  /// pas di batas Juz.
  final int? halamanSebelumPeriode;

  /// Lihat [halamanSebelumPeriode] — batas BAWAH entry sumbernya.
  final int? halamanDariSebelumPeriode;

  /// Juz (1-30) posisi Ziyadah SAMPAI AKHIR periode ini, yaitu Juz dari
  /// entry ziyadah dengan tanggal PALING BARU di antara seluruh riwayat
  /// (termasuk sebelum periode ini) sampai akhir `rows` periode ini —
  /// null kalau santri belum punya entry Ziyadah-Halaman sama sekali.
  /// Sama alasan perubahan seperti [juzSebelumPeriode] di atas. Dipakai
  /// untuk menampilkan "posisi Juz bulan ini" di footer PDF.
  final int? juzAkhirPeriode;

  /// Halaman (batas ATAS entry sumbernya) posisi Ziyadah SAMPAI AKHIR
  /// periode ini — pasangan [juzAkhirPeriode], null dalam kondisi yang
  /// sama ([juzAkhirPeriode] null). Bersama [halamanDariAkhirPeriode]
  /// (batas BAWAH entry sumbernya), dipakai [PdfHelpers] untuk mencari
  /// label surah/ayat posisi terakhir lewat
  /// [QuranMappingService.surahAyatDariRentangHalaman] — RENTANG entry
  /// itu sendiri, bukan cuma satu halaman [halamanAkhirPeriode] (lihat
  /// catatan [PosisiRekapKertas.halamanDari] untuk alasan kenapa rentang
  /// penuh, bukan satu titik).
  final int? halamanAkhirPeriode;

  /// Lihat [halamanAkhirPeriode] — batas BAWAH entry sumbernya.
  final int? halamanDariAkhirPeriode;

  /// Padanan [juzSebelumPeriode] untuk Murojaah — Juz (1-30) posisi
  /// Murojaah SEBELUM periode ini dimulai, null kalau santri belum
  /// punya entry Murojaah-Halaman sama sekali sebelum periode ini.
  /// BARU (rekap kertas PDF sebelum ini tidak punya kartu "Posisi"
  /// untuk Murojaah, hanya Ziyadah — lihat rencana penambahan kartu
  /// Murojaah setara di `_rekapKertasPosisiJuzFooter`,
  /// pdf_helpers.dart).
  final int? juzMurojaahSebelumPeriode;

  /// Padanan [juzAkhirPeriode] untuk Murojaah — Juz (1-30) posisi
  /// Murojaah SAMPAI AKHIR periode ini, null kalau santri belum punya
  /// entry Murojaah-Halaman sama sekali. Beda [juzAkhirPeriode]
  /// (Ziyadah), "posisi Murojaah" TIDAK punya makna progres linear
  /// (Murojaah bisa kembali berputar ke Juz awal, lihat catatan desain
  /// panjang di [hitungTotalRekapKertas]) — tetap ditampilkan sebagai
  /// STATUS TERKINI ("sedang di Juz berapa"), bukan diberi label
  /// "naik"/progres seperti Ziyadah.
  final int? juzMurojaahAkhirPeriode;

  /// Padanan [halamanAkhirPeriode] untuk Murojaah.
  final int? halamanMurojaahAkhirPeriode;

  /// Padanan [halamanDariAkhirPeriode] untuk Murojaah.
  final int? halamanDariMurojaahAkhirPeriode;

  /// Jumlah halaman Ziyadah BARU (himpunan unik, bukan SUM mentah — sama
  /// pola dengan [ziyadahHalaman]) yang disetor pada bulan kalender
  /// "bulan ini" — anchor bulan ini DITENTUKAN PEMANGGIL
  /// ([SetoranRepository]), BUKAN selalu `DateTime.now()`: untuk PDF,
  /// "bulan ini" dianggap bulan kalender yang memuat `periodeSampai`
  /// (tanggal akhir periode yang SEDANG DICETAK), supaya PDF yang dicetak
  /// belakangan untuk periode lampau tetap menampilkan bulan yang relevan
  /// dengan PDF itu sendiri, bukan diam-diam melompat ke bulan kalender
  /// hari ini yang tidak ada hubungannya dengan periode yang dicetak.
  /// Default 0 (bukan opsional) — kalau santri tidak punya setoran pada
  /// bulan itu, nilainya memang 0, bukan "tidak diketahui".
  final int ziyadahHalamanBulanIni;

  /// Padanan [ziyadahHalamanBulanIni] untuk bulan kalender SEBELUM
  /// "bulan ini" (satu bulan mundur dari bulan yang memuat
  /// `periodeSampai`).
  final int ziyadahHalamanBulanLalu;

  /// Padanan [ziyadahHalamanBulanIni] untuk Murojaah.
  final int murojaahHalamanBulanIni;

  /// Padanan [ziyadahHalamanBulanLalu] untuk Murojaah.
  final int murojaahHalamanBulanLalu;

  bool get adaZiyadah => ziyadahAyat > 0 || ziyadahHalaman > 0;
  bool get adaMurojaah => murojaahAyat > 0 || murojaahHalaman > 0;

  /// Semua total nol — dipakai [TabelRekapKertas] untuk memutuskan
  /// apakah kartu Ziyadah/Murojaah di bawah tabel masih layak
  /// ditampilkan (mis. rentang yang filter mode-nya membuat satu sisi
  /// memang selalu kosong tetap menampilkan "0", tapi kalau BENAR-BENAR
  /// tidak ada setoran sama sekali kartunya tidak perlu muncul untuk
  /// periode kosong). [PdfHelpers] mengecek kondisi yang sama secara
  /// inline (`adaZiyadah`/`adaMurojaah`/`hariSetoran == 0` terpisah,
  /// lihat `_rekapKertasKartuZiyadahMurojaah`), bukan lewat getter ini.
  bool get kosong => !adaZiyadah && !adaMurojaah && hariSetoran == 0;
}

/// Hitung [RekapKertasTotal] dari [rows] yang sudah tersusun
/// ([susunBarisRekapKertas]).
///
/// Ziyadah-Ayat dan Murajaah-Ayat TETAP SUM mentah tiap baris seperti
/// sebelumnya (lihat [RekapKertasSel.jumlahAyat]) — tidak berubah.
///
/// Ziyadah-Halaman dan Murajaah-Halaman KINI dihitung dengan cara yang
/// SAMA PERSIS: SELISIH UKURAN HIMPUNAN halaman unik yang PERNAH
/// disetor/dimuroja'ahkan, BUKAN SUM mentah tiap baris, dan BUKAN LAGI
/// selisih posisi tertinggi (pendekatan lama Ziyadah, lihat riwayat
/// desain di bawah untuk kenapa itu berubah). Definisi (identik untuk
/// keduanya, hanya beda himpunan sumbernya):
///   totalHalaman = |himpunanAkhirPeriode| - |himpunanSebelumPeriode|
/// di mana himpunanAkhirPeriode = himpunanSebelumPeriode ∪ (seluruh
/// halaman yang muncul di baris Ziyadah/Murojaah pada [rows]).
///
/// RIWAYAT DESAIN — kenapa Ziyadah PINDAH dari "posisi tertinggi" ke
/// "himpunan unik": pendekatan lama berasumsi Ziyadah selalu progres
/// LINEAR MAJU dari halaman 1 ke 604, sehingga "halaman tertinggi yang
/// pernah dicapai" dianggap cukup mewakili total cakupan. Asumsi itu
/// gagal untuk pondok yang justru memulai hafalan dari Juz 30 (pola
/// umum: Juz Amma dulu) lalu "maju" dengan mundur ke Juz 1 — untuk
/// santri itu, arah nomor halaman yang naik BUKAN arah progres
/// sebenarnya. Kasus nyata: santri setor Juz 30 (Hal. 582-604) tanggal
/// 1, lalu Juz 1 (Hal. 1-21) tanggal 2 — pendekatan lama menghitung
/// total sebagai "sudah sampai halaman 604" (padahal Hal. 22-581 belum
/// pernah disentuh sama sekali) dan kartu "Posisi Juz" tetap menampilkan
/// Juz 30 walau santri baru saja setor Juz 1. Himpunan halaman unik
/// menghitung SECARA BENAR untuk kedua arah (maju maupun mundur): kasus
/// di atas menghasilkan total 21+23 = 44 halaman (union Hal. 1-21 dan
/// Hal. 582-604), bukan 604 — sama seperti Murojaah selalu dihitung
/// sejak awal (lihat catatan lama di bawah untuk alasan Murojaah
/// memakai himpunan, yang kini turut berlaku untuk Ziyadah).
///
/// Kenapa himpunan bukan posisi tertinggi (alasan asli, tetap berlaku
/// untuk Murojaah dan kini juga Ziyadah): baik Murojaah (siklus, bisa
/// kembali ke halaman awal) maupun Ziyadah (bisa mundur nomor halaman
/// tergantung arah hafalan santri) sama-sama TIDAK selalu monoton naik
/// nomor halamannya — satu angka posisi tidak cukup merepresentasikan
/// wilayah yang sudah dikuasai dalam kasus itu, wajib himpunan penuh
/// nomor halaman. Halaman yang SUDAH PERNAH masuk himpunan (baik dari
/// periode ini maupun periode-periode sebelumnya) tidak menambah ukuran
/// himpunan lagi walau disetor/diulang berkali-kali, sementara halaman
/// yang BENAR-BENAR baru tetap dihitung sebagai pertambahan cakupan.
/// SUM mentah [RekapKertasSel.jumlahHalaman] pada tiap sel TETAP
/// tersimpan di model untuk kebutuhan lain, hanya sudah tidak dipakai
/// lagi sebagai basis total di sini.
///
/// "Posisi Juz" (SEBELUM dan SAMPAI AKHIR periode) sekarang dihitung
/// TERPISAH dari total halaman di atas, lewat entry dengan TANGGAL
/// PALING BARU (bukan lagi dari posisi/himpunan) — persis metode yang
/// sudah dipakai Murojaah untuk "posisi terkini" (lihat
/// `_posisiMurojaahTerakhirDariSetoran` di profil_santri_screen.dart).
/// Ini FUNGSI BERBEDA dari total halaman: total halaman menjawab
/// "berapa banyak cakupan baru selama periode ini" (union tetap benar
/// dipakai di sini), sedangkan posisi Juz menjawab "santri SEKARANG
/// sedang di Juz berapa" — untuk pertanyaan kedua, entry ter-anyar jauh
/// lebih tepat daripada himpunan/posisi tertinggi, karena santri yang
/// baru saja mundur ke Juz 1 SEDANG di Juz 1, bukan "masih di Juz 30"
/// hanya karena pernah menyentuhnya.
///
/// [himpunanHalamanZiyadahSebelumPeriode] dan
/// [himpunanHalamanMurojaahSebelumPeriode] OPSIONAL (default himpunan
/// kosong) — kalau pemanggil tidak/tidak bisa menyediakan riwayat
/// sebelum periode (mis. pemanggil lama yang belum diupdate), total
/// akan dihitung seolah santri mulai dari nol, yang tetap benar untuk
/// periode itu sendiri (halaman berulang DALAM periode itu sendiri
/// tetap tidak dihitung dobel, karena union yang dipakai sudah otomatis
/// dedup) — parameter ini murni tambahan non-breaking, hanya
/// mempengaruhi ketepatan terhadap riwayat DI LUAR periode yang sedang
/// direkap. Posisi Juz SEBELUM periode tetap dihitung dari [rows] +
/// riwayat sebelumnya kalau pemanggil (mis. [SetoranRepository]) turut
/// menyediakan entry-entry itu lewat parameter terpisah — lihat
/// [posisiZiyadahTerakhirDariSetoran] untuk fungsi query riwayat SEBELUM
/// periode yang dipakai pemanggil sebelum baris ini dipanggil.
///
/// Baris kehadiran/libur/ujian/kosong tidak menyumbang apa pun ke
/// total ini (murni `null` di kedua sisi murojaah/ziyadah).
RekapKertasTotal hitungTotalRekapKertas(
  List<RekapKertasRow> rows, {
  Set<int> himpunanHalamanZiyadahSebelumPeriode = const {},
  Set<int> himpunanHalamanMurojaahSebelumPeriode = const {},
  int? juzSebelumPeriode,
  // Posisi Ziyadah SEBELUM periode ini, lewat
  // [posisiZiyadahTerakhirDariSetoran] — record LENGKAP (Juz + halaman),
  // BARU. Kalau diisi, MENGGANTIKAN [juzSebelumPeriode] polos di atas
  // sebagai sumber [RekapKertasTotal.juzSebelumPeriode] (nilai `.juz`
  // keduanya harus sama — lihat pemanggil [SetoranRepository] yang
  // selalu mengisi keduanya dari sumber yang sama persis), SEKALIGUS
  // mengisi [RekapKertasTotal.halamanSebelumPeriode]/
  // [halamanDariSebelumPeriode] yang sebelumnya tidak ada. OPSIONAL
  // (default null) supaya pemanggil lama yang hanya mengisi
  // [juzSebelumPeriode] polos tetap berjalan seperti sebelumnya (hanya
  // saja [halamanSebelumPeriode] akan null, kartu "Periode Lalu" jatuh
  // ke tampilan "Juz X" tanpa halaman seperti sebelum perubahan ini).
  PosisiRekapKertas? posisiZiyadahSebelumPeriode,
  // Posisi Murojaah SEBELUM periode ini, lewat
  // [posisiMurojaahTerakhirDariSetoran] — padanan [juzSebelumPeriode]
  // untuk Murojaah. BARU (belum ada versi Murojaah sebelum ini) — sama
  // seperti [juzSebelumPeriode], OPSIONAL (default null) supaya
  // pemanggil lama yang belum diupdate tetap menghasilkan
  // [RekapKertasTotal.juzMurojaahSebelumPeriode] null (dianggap belum
  // ada riwayat), bukan error.
  PosisiRekapKertas? posisiMurojaahSebelumPeriode,
  // 4 angka "halaman bulan ini"/"bulan lalu" (Ziyadah + Murojaah) —
  // SUDAH DIHITUNG PEMANGGIL ([SetoranRepository]) sebelum memanggil
  // fungsi ini, BUKAN dihitung ulang di sini. Alasannya: fungsi ini
  // hanya tahu "sebelum periode" vs "sampai akhir periode" (dua
  // snapshot himpunan), bukan per-BULAN KALENDER — menghitung breakdown
  // bulanan butuh snapshot himpunan pada BATAS BULAN (awal bulan
  // ini/bulan lalu), yang bisa jatuh DI LUAR rentang [rows] kalau PDF
  // dicetak untuk rentang custom yang tidak persis satu bulan kalender.
  // Snapshot itu perlu query riwayat tambahan (lihat
  // [SetoranRepository.rekapKertasSantri] untuk cara menghitungnya,
  // pola SAMA PERSIS dengan [himpunanHalamanZiyadah]/
  // [himpunanHalamanMurojaah] — selisih ukuran himpunan, hanya beda titik
  // anchor-nya) — di luar tanggung jawab fungsi murni ini yang hanya
  // menerima [rows] dan snapshot "sebelum periode". Default 0 (bukan
  // opsional int?) supaya pemanggil lama yang belum mengisi ini tetap
  // menghasilkan [RekapKertasTotal] dengan breakdown bulanan 0/0/0/0,
  // BUKAN null yang bisa disalahartikan sebagai "tidak ada setoran" vs
  // "belum dihitung".
  int ziyadahHalamanBulanIni = 0,
  int ziyadahHalamanBulanLalu = 0,
  int murojaahHalamanBulanIni = 0,
  int murojaahHalamanBulanLalu = 0,
}) {
  var ziyadahAyat = 0;
  var murojaahAyat = 0;
  final hariUnik = <DateTime>{};

  // Himpunan halaman Ziyadah yang pernah disetor sampai akhir periode
  // ini — mulai dari himpunan sebelum periode (halaman yang sudah
  // pernah disetor tidak pernah "lupa"/hilang dari himpunan), lalu
  // ditambah seluruh halaman Ziyadah baru di [rows]. Sama pola dengan
  // himpunanAkhirPeriodeMurojaah di bawah.
  final himpunanAkhirPeriodeZiyadah = {...himpunanHalamanZiyadahSebelumPeriode};

  // Himpunan halaman Murojaah yang pernah dicapai sampai akhir periode
  // ini — mulai dari himpunan sebelum periode (halaman yang sudah
  // pernah dimuroja'ahkan tidak pernah "lupa"/hilang dari himpunan),
  // lalu ditambah seluruh halaman Murojaah baru di [rows].
  final himpunanAkhirPeriodeMurojaah = {...himpunanHalamanMurojaahSebelumPeriode};

  // Juz + halaman (dari-sampai) posisi Ziyadah TERAKHIR (entry tanggal
  // paling baru) — mulai dari [juzSebelumPeriode] (kalau ada), lalu
  // diperbarui begitu ketemu baris Ziyadah pada [rows] (rows sudah
  // terurut tanggal menaik dari [susunBarisRekapKertas], jadi baris
  // yang diproses paling akhir dalam loop = entry Ziyadah paling baru).
  // [halamanAkhirPeriode]/[halamanDariAkhirPeriode] BARU (sebelumnya
  // fungsi ini hanya melacak Juz, bukan rentang halaman penuh) —
  // dibutuhkan [PdfHelpers] untuk lookup label surah/ayat posisi
  // terakhir, sama pola dengan [PosisiRekapKertas.halamanDari].
  // [juzSebelumPeriode] EFEKTIF — kalau [posisiZiyadahSebelumPeriode]
  // (record lengkap) diisi, `.juz`-nya dipakai (harus sama persis
  // dengan parameter [juzSebelumPeriode] kalau pemanggil mengisi
  // keduanya); fallback ke parameter polos untuk pemanggil lama yang
  // belum diupdate.
  final juzSebelumPeriodeEfektif =
      posisiZiyadahSebelumPeriode?.juz ?? juzSebelumPeriode;
  var juzAkhirPeriode = juzSebelumPeriodeEfektif;
  int? halamanAkhirPeriode;
  int? halamanDariAkhirPeriode;

  // Padanan persis untuk Murojaah — BARU (fungsi ini sebelumnya sama
  // sekali tidak melacak "posisi Juz Murojaah", hanya himpunan halaman
  // untuk total). Mulai dari [posisiMurojaahSebelumPeriode] (kalau ada).
  var juzMurojaahAkhirPeriode = posisiMurojaahSebelumPeriode?.juz;
  int? halamanMurojaahAkhirPeriode = posisiMurojaahSebelumPeriode?.halaman;
  int? halamanDariMurojaahAkhirPeriode =
      posisiMurojaahSebelumPeriode?.halamanDari;

  for (final row in rows) {
    final murojaah = row.murojaah;
    if (murojaah != null) {
      murojaahAyat += murojaah.jumlahAyat;
      final rentang = murojaah.halamanRentangMurojaah;
      if (rentang != null) {
        for (var h = rentang.$1; h <= rentang.$2; h++) {
          himpunanAkhirPeriodeMurojaah.add(h);
        }
        final juzBaris = MushafConstants.juzDariHalaman(rentang.$2);
        if (juzBaris != null) {
          juzMurojaahAkhirPeriode = juzBaris;
          halamanMurojaahAkhirPeriode = rentang.$2;
          halamanDariMurojaahAkhirPeriode = rentang.$1;
        }
      }
      hariUnik.add(row.tanggal);
    }
    final ziyadah = row.ziyadah;
    if (ziyadah != null) {
      ziyadahAyat += ziyadah.jumlahAyat;
      final rentang = ziyadah.halamanRentangZiyadah;
      if (rentang != null) {
        for (var h = rentang.$1; h <= rentang.$2; h++) {
          himpunanAkhirPeriodeZiyadah.add(h);
        }
        final juzBaris = MushafConstants.juzDariHalaman(rentang.$2);
        if (juzBaris != null) {
          juzAkhirPeriode = juzBaris;
          halamanAkhirPeriode = rentang.$2;
          halamanDariAkhirPeriode = rentang.$1;
        }
      }
      hariUnik.add(row.tanggal);
    }
  }

  final ziyadahHalaman =
      himpunanAkhirPeriodeZiyadah.length -
      himpunanHalamanZiyadahSebelumPeriode.length;
  final murojaahHalaman =
      himpunanAkhirPeriodeMurojaah.length -
      himpunanHalamanMurojaahSebelumPeriode.length;
  final labelTotalJuzZiyadah = MushafConstants.formatHimpunanHalamanSebagaiJuz(
    himpunanAkhirPeriodeZiyadah,
    halamanPenuhSebelumnya: himpunanHalamanZiyadahSebelumPeriode,
  );

  return RekapKertasTotal(
    ziyadahAyat: ziyadahAyat,
    ziyadahHalaman: ziyadahHalaman.clamp(0, 1 << 62),
    labelTotalJuzZiyadah: labelTotalJuzZiyadah,
    murojaahAyat: murojaahAyat,
    murojaahHalaman: murojaahHalaman.clamp(0, 1 << 62),
    hariSetoran: hariUnik.length,
    juzSebelumPeriode: juzSebelumPeriodeEfektif,
    halamanSebelumPeriode: posisiZiyadahSebelumPeriode?.halaman,
    halamanDariSebelumPeriode: posisiZiyadahSebelumPeriode?.halamanDari,
    juzAkhirPeriode: juzAkhirPeriode,
    halamanAkhirPeriode: halamanAkhirPeriode,
    halamanDariAkhirPeriode: halamanDariAkhirPeriode,
    juzMurojaahSebelumPeriode: posisiMurojaahSebelumPeriode?.juz,
    juzMurojaahAkhirPeriode: juzMurojaahAkhirPeriode,
    halamanMurojaahAkhirPeriode: halamanMurojaahAkhirPeriode,
    halamanDariMurojaahAkhirPeriode: halamanDariMurojaahAkhirPeriode,
    ziyadahHalamanBulanIni: ziyadahHalamanBulanIni,
    ziyadahHalamanBulanLalu: ziyadahHalamanBulanLalu,
    murojaahHalamanBulanIni: murojaahHalamanBulanIni,
    murojaahHalamanBulanLalu: murojaahHalamanBulanLalu,
  );
}

/// Himpunan seluruh nomor halaman mushaf absolut yang PERNAH dicakup
/// oleh [setoranEntries] dengan `jenis == 'ziyadah'` dan
/// `tipeInput == 'per_halaman'` yang tanggalnya SEBELUM [sebelumTanggal]
/// (`entry.tanggal < sebelumTanggal`, dibandingkan sebagai Unix
/// timestamp mentah — [sebelumTanggal] wajib berupa AWAL HARI, mis.
/// lewat [AppTimestamp.awalHari], supaya entri pada tanggal kalender
/// yang sama tidak ikut kehitung sebagai "sebelum"). Himpunan kosong
/// kalau tidak ada entri yang cocok sama sekali (santri belum punya
/// riwayat Ziyadah-Halaman sebelum tanggal itu).
///
/// Dipakai [SetoranRepository.rekapKertasSantri] (dan turunannya,
/// rekapKertasHalaqoh/rekapKertasSantriTerpilih) untuk mendapatkan
/// `himpunanHalamanZiyadahSebelumPeriode` yang dibutuhkan
/// [hitungTotalRekapKertas] — SENGAJA fungsi terpisah dari
/// [_selFromSetoran]/[susunBarisRekapKertas] karena pemanggilnya butuh
/// query RIWAYAT DI LUAR rentang [dari, sampai] yang sedang direkap
/// (bukan dari [rows] yang sudah tersusun), lihat catatan panjang di
/// [hitungTotalRekapKertas] untuk kenapa anchor ini penting.
///
/// SAMA PERSIS pola dan alasannya dengan [himpunanHalamanMurojaah] di
/// bawah (union halaman unik, bukan lagi posisi tertinggi) — lihat
/// catatan desain panjang di [hitungTotalRekapKertas] untuk riwayat
/// kenapa Ziyadah pindah dari pendekatan posisi ke himpunan.
Set<int> himpunanHalamanZiyadah(
  List<SetoranEntryData> setoranEntries, {
  int? sebelumTanggal,
}) {
  final halaman = <int>{};
  for (final entry in setoranEntries) {
    if (entry.jenis != 'ziyadah' || entry.tipeInput != 'per_halaman') {
      continue;
    }
    if (sebelumTanggal != null && entry.tanggal >= sebelumTanggal) continue;
    final dari = entry.halamanDari;
    if (dari == null) continue;
    final sampai = entry.halamanSampai ?? dari;
    for (var h = dari; h <= sampai; h++) {
      halaman.add(h);
    }
  }
  return halaman;
}

/// Posisi (halaman/Juz) TERAKHIR pada satu jenis setoran (Ziyadah atau
/// Murojaah) — hasil [posisiZiyadahTerakhirDariSetoran]/
/// [posisiMurojaahTerakhirDariSetoran]. SAMA PERSIS bentuknya dengan
/// record privat yang tadinya didefinisikan berulang di
/// profil_santri_screen.dart (`_posisiZiyadahTerakhirDariSetoran`/
/// `_posisiMurojaahTerakhirDariSetoran`) — kini satu definisi publik di
/// sini supaya layar itu maupun [SetoranRepository]/[PdfHelpers] bisa
/// memakai tipe yang sama persis, tidak ada lagi duplikasi bentuk record
/// di dua tempat yang riskan diam-diam berbeda.
///
/// [halaman] adalah batas ATAS entry sumbernya (halamanSampai, fallback
/// ke halamanDari kalau null) — dipakai memetakan ke [juz] lewat
/// [MushafConstants.juzDariHalaman]. [halamanDari] adalah batas BAWAH
/// entry itu SENDIRI (bukan batas bawah keseluruhan hafalan santri sejak
/// halaman 1) — dipakai pemanggil yang butuh label surah/ayat dari
/// RENTANG entry itu (lewat
/// [QuranMappingService.surahAyatDariRentangHalaman]), supaya konsisten
/// dengan apa yang tertulis di kartu Riwayat untuk entry yang sama,
/// bukan cuma surah/ayat pada satu halaman [halaman] saja (yang bisa
/// menyesatkan kalau entry itu mencakup banyak halaman/surah). [tanggal]
/// adalah Unix timestamp mentah entry sumbernya — dipakai pemanggil yang
/// butuh tahu KAPAN posisi ini dicatat (mis. menentukan bulan kalender
/// posisi ini berada).
typedef PosisiRekapKertas = ({
  int halaman,
  int halamanDari,
  int juz,
  int tanggal,
});

/// Juz (1-30) + halaman posisi Ziyadah TERAKHIR dari seluruh
/// [setoranEntries] dengan `jenis == 'ziyadah'` dan
/// `tipeInput == 'per_halaman'` yang tanggalnya SEBELUM [sebelumTanggal]
/// (aturan `<` sama seperti [himpunanHalamanZiyadah]) — diambil dari
/// entry dengan `tanggal` PALING BARU (bukan halaman tertinggi) — null
/// kalau tidak ada entri yang cocok sama sekali.
///
/// Dipakai [SetoranRepository.rekapKertasSantri] (dan turunannya) untuk
/// mendapatkan `juzSebelumPeriode`/posisi lengkap yang dibutuhkan
/// [hitungTotalRekapKertas] menghitung "Posisi Juz" — lihat catatan
/// desain panjang di sana untuk kenapa "entry tanggal paling baru" kini
/// dipakai untuk posisi (bukan lagi "halaman tertinggi"): input di app
/// ini kadang telat/tidak berurutan, TAPI yang lebih penting, progres
/// hafalan TIDAK selalu monoton naik nomor halaman (pondok yang mulai
/// dari Juz 30 mundur ke Juz 1 adalah pola umum) — "entry tanggal
/// paling baru" jauh lebih mewakili "santri sedang di Juz berapa
/// sekarang" dibanding "halaman terjauh yang pernah disentuh".
///
/// SAMA PERSIS logikanya dengan [posisiMurojaahTerakhirDariSetoran] di
/// bawah (dan dengan `_posisiZiyadahTerakhirDariSetoran`/
/// `_posisiMurojaahTerakhirDariSetoran` yang tadinya privat di
/// profil_santri_screen.dart, kini disatukan lewat [PosisiRekapKertas])
/// — satu sumber kebenaran konseptual yang sama.
///
/// MENGEMBALIKAN [PosisiRekapKertas] LENGKAP (bukan lagi `int?` Juz
/// saja) — perubahan tanda tangan ini dibutuhkan supaya pemanggil (baik
/// [SetoranRepository] maupun [PdfHelpers]) bisa menampilkan halaman +
/// surah/ayat posisi terakhir, bukan cuma nomor Juz-nya. Nilai `.juz`
/// tetap sama persis dengan `int?` versi sebelumnya untuk pemanggil yang
/// hanya butuh itu (mis. `juzSebelumPeriode` di [RekapKertasTotal]).
PosisiRekapKertas? posisiZiyadahTerakhirDariSetoran(
  List<SetoranEntryData> setoranEntries, {
  int? sebelumTanggal,
}) {
  SetoranEntryData? terbaru;
  for (final entry in setoranEntries) {
    if (entry.jenis != 'ziyadah' || entry.tipeInput != 'per_halaman') {
      continue;
    }
    if (sebelumTanggal != null && entry.tanggal >= sebelumTanggal) continue;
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

/// Juz (1-30) + halaman posisi Murojaah TERAKHIR dari seluruh
/// [setoranEntries] dengan `jenis == 'murojaah'` dan
/// `tipeInput == 'per_halaman'` yang tanggalnya SEBELUM [sebelumTanggal]
/// — padanan [posisiZiyadahTerakhirDariSetoran] untuk Murojaah, BELUM
/// ADA sebelumnya di file ini (rekap kertas PDF sebelum ini hanya
/// menampilkan "Posisi Juz" untuk Ziyadah, lihat
/// `_rekapKertasPosisiJuzFooter` di pdf_helpers.dart) — versi privat
/// yang sudah ada duluan di profil_santri_screen.dart
/// (`_posisiMurojaahTerakhirDariSetoran`, dipakai kartu "Posisi
/// Terakhir" in-app) kini disatukan ke sini lewat [PosisiRekapKertas]
/// supaya PDF bisa menampilkan kartu Murojaah yang setara.
///
/// Kenapa tanggal PALING BARU dipakai (sama seperti Ziyadah, BUKAN
/// halaman tertinggi): Murojaah TIDAK linear/berurutan — santri biasa
/// mengulang secara SIKLUS dari halaman awal hafalannya lagi setelah
/// mencapai batas hafalan yang sudah "matang" dijaga (mis. Ziyadah
/// sudah sampai Juz 5, tapi kapasitas Murojaah baru mantap sampai Juz
/// 3, sehingga Juz 1-3 terus diulang berputar tanpa pernah melewati Juz
/// 3, lalu kembali lagi ke Juz 1 setelah Juz 3). Kalau dipakai "halaman
/// tertinggi", begitu siklus muroja'ah kembali ke halaman awal, posisi
/// akan tetap menampilkan posisi lama yang sudah tidak relevan (padahal
/// santri sedang aktif muroja'ah bagian awal) — "entry paling baru"
/// justru yang paling mewakili "hari ini ustadz sedang menyimak
/// muroja'ah bagian mana".
PosisiRekapKertas? posisiMurojaahTerakhirDariSetoran(
  List<SetoranEntryData> setoranEntries, {
  int? sebelumTanggal,
}) {
  SetoranEntryData? terbaru;
  for (final entry in setoranEntries) {
    if (entry.jenis != 'murojaah' || entry.tipeInput != 'per_halaman') {
      continue;
    }
    if (sebelumTanggal != null && entry.tanggal >= sebelumTanggal) continue;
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

/// Himpunan seluruh nomor halaman mushaf absolut yang PERNAH dicakup
/// oleh [setoranEntries] dengan `jenis == 'murojaah'` dan
/// `tipeInput == 'per_halaman'` yang tanggalnya SEBELUM [sebelumTanggal]
/// (Unix timestamp AWAL HARI, sama aturan `<` seperti
/// [himpunanHalamanZiyadah]) — dipakai [SetoranRepository.
/// rekapKertasSantri] untuk mendapatkan "halaman apa saja yang sudah
/// pernah dimuroja'ahkan SEBELUM periode ini dimulai", input
/// [hitungTotalRekapKertas] menghitung total Murojaah-Halaman lewat
/// SELISIH UKURAN HIMPUNAN — lihat catatan desain panjang di
/// [hitungTotalRekapKertas].
///
/// SAMA PERSIS pola dengan [himpunanHalamanZiyadah] (keduanya kini
/// memakai himpunan, bukan posisi tunggal) karena baik Murojaah maupun
/// Ziyadah TIDAK selalu linear/berurutan: Murojaah bisa mengulang
/// siklus dari halaman awal lagi setelah mencapai batas hafalan yang
/// sudah matang (mis. Ziyadah sudah Juz 5, tapi kapasitas Murojaah baru
/// mantap sampai Juz 3, jadi Juz 1-3 diulang berputar tanpa pernah
/// "maju" melewati Juz 3), sedangkan Ziyadah bisa mundur nomor halaman
/// tergantung arah hafalan santri (lihat catatan panjang di
/// [hitungTotalRekapKertas]) — 1 angka posisi tidak cukup
/// merepresentasikan wilayah yang sudah dikuasai dalam kedua kasus ini,
/// wajib himpunan penuh nomor halaman.
///
/// Setiap entri men-generate SELURUH nomor halaman dalam rentang
/// `halamanDari..halamanSampai` (inklusif), bukan cuma titik akhir —
/// satu entri Murojaah bisa mencakup blok halaman sekaligus (mis. "Hal.
/// 22-41" dalam satu kali setor).
Set<int> himpunanHalamanMurojaah(
  List<SetoranEntryData> setoranEntries, {
  int? sebelumTanggal,
}) {
  final halaman = <int>{};
  for (final entry in setoranEntries) {
    if (entry.jenis != 'murojaah' || entry.tipeInput != 'per_halaman') {
      continue;
    }
    if (sebelumTanggal != null && entry.tanggal >= sebelumTanggal) continue;
    final dari = entry.halamanDari;
    if (dari == null) continue;
    final sampai = entry.halamanSampai ?? dari;
    for (var h = dari; h <= sampai; h++) {
      halaman.add(h);
    }
  }
  return halaman;
}

/// Label ringkas "Juz apa saja yang pernah dimuroja'ahkan" dari
/// [halaman] (himpunan halaman unik, mis. hasil [himpunanHalamanMurojaah])
/// — PENGGANTI "Posisi Juz" untuk Murojaah pada kartu "Bulan ini"/"Bulan
/// lalu" (lihat [TabelRekapKertas._buildBarisJenis] dan padanannya di
/// pdf_helpers.dart).
///
/// KENAPA LABEL LIST, BUKAN SATU POSISI (beda dari Ziyadah yang
/// memakai [posisiZiyadahTerakhirDariSetoran]): Murojaah bersifat
/// SIKLIK — santri bisa memuroja'ah Juz 29, 30, lalu balik lagi ke
/// Juz 1, 2, dst tanpa itu berarti "mundur" (justru itu pola normal
/// murojaah: mengulang Juz yang sudah pernah dihafal). Satu angka
/// "Juz terakhir yang disetor" akan menyesatkan untuk pola ini —
/// "sedang di Juz berapa" bukan pertanyaan yang bermakna untuk
/// Murojaah, sebaliknya "Juz apa saja yang sudah dikuasai" (himpunan)
/// jauh lebih mewakili. Lihat juga catatan desain di
/// [TabelRekapKertas._buildBarisPosisiJuzMini] (tabel_rekap_kertas.dart)
/// untuk kenapa Murojaah SENGAJA tidak diberi tabel mini "Posisi Juz"
/// bergaya Ziyadah sejak awal.
///
/// ALGORITMA:
/// 1. Kelompokkan [halaman] per Juz (lewat [MushafConstants.
///    juzDariHalaman]), tandai tiap Juz PENUH (seluruh halaman Juz
///    itu — [MushafConstants.halamanAwalJuz]..[MushafConstants.
///    halamanAkhirJuz] — ada di [halaman]) atau PARSIAL.
/// 2. Urutkan Juz-Juz yang tersentuh berdasarkan KAPAN PERTAMA KALI
///    disentuh secara KRONOLOGIS (entry Murojaah-Halaman dengan
///    tanggal PALING AWAL yang menyentuh Juz itu, dari [semuaEntries])
///    — BUKAN urut numerik — supaya pola wrap-around (mis. mulai Juz
///    30 mundur ke Juz 1) tampil sesuai riwayat sesungguhnya ("Juz 30,
///    Juz 1-3", BUKAN "Juz 1-3, Juz 30" yang terkesan santri baru
///    "sampai" Juz 30 di akhir).
/// 3. Juz PENUH yang bersebelahan SECARA NUMERIK (`juz` berikutnya
///    persis `juz + 1`) DAN bersebelahan pada urutan kronologis di
///    atas (indeks kemunculan juga berurutan) di-GABUNG jadi satu
///    range, mis. "Juz 1-3". Wrap-around (mis. Juz 30 lalu Juz 1)
///    TIDAK pernah digabung karena secara numerik 30 dan 1 tidak
///    bersebelahan (`30 + 1 = 31 != 1`) — dua Juz itu selalu tampil
///    sebagai entri terpisah, PERSIS mekanisme yang sama yang membuat
///    santri "mundur" dari Juz 30 ke Juz 1 tidak pernah disalahartikan
///    sebagai "maju terus sampai Juz 31".
/// 4. Juz PARSIAL tidak pernah ikut digabung ke range Juz penuh di
///    sebelahnya (baik sebelum maupun sesudahnya) — parsial SELALU
///    tampil sebagai entri sendiri dengan rentang halaman persis yang
///    sudah disentuh, mis. "Juz 5 (Hal. 121-125)", supaya bagian yang
///    BELUM tersentuh di Juz itu tidak diam-diam "dianggap selesai"
///    hanya karena digabung dengan Juz penuh di sebelahnya.
/// 5. Kalau ada beberapa Juz PENUH berurutan digabung jadi satu range
///    yang KEBETULAN diikuti Juz PARSIAL yang numeriknya juga
///    bersebelahan (mis. Juz 1 penuh + Juz 2 penuh + Juz 3 baru
///    separuh, Hal. 42-50 dari total Hal. 42-61 Juz 3), keduanya
///    TETAP digabung jadi SATU label gabungan yang mencakup seluruh
///    range (termasuk Juz parsialnya): "Juz 1-3 (Hal. 42-50)" —
///    bagian "(...)" berisi HANYA rentang halaman milik Juz PARSIAL
///    di ujung range itu (bukan rentang penuh dari halaman awal Juz
///    pertama), karena Juz-Juz penuh di depannya sudah cukup
///    terwakili oleh nomornya sendiri.
///
/// Hasil dipisah koma, mis. "Juz 29, Juz 30, Juz 1-3, Juz 5 (Hal.
/// 121-125)". String kosong kalau [halaman] kosong (belum ada
/// Murojaah-Halaman sama sekali) — pemanggil yang memutuskan fallback
/// tampilan untuk kasus itu (mis. "Belum ada").
String formatRangeJuzMurojaah(
  Set<int> halaman,
  List<SetoranEntryData> semuaEntries,
) {
  if (halaman.isEmpty) return '';

  // Juz -> himpunan halaman Juz itu yang ADA di [halaman].
  final halamanPerJuz = <int, Set<int>>{};
  for (final h in halaman) {
    final juz = MushafConstants.juzDariHalaman(h);
    if (juz == null) continue;
    halamanPerJuz.putIfAbsent(juz, () => {}).add(h);
  }
  if (halamanPerJuz.isEmpty) return '';

  // Juz -> tanggal (Unix timestamp) entry Murojaah-Halaman PALING AWAL
  // yang menyentuh Juz itu — dipakai urutan kronologis kemunculan.
  final tanggalPertamaPerJuz = <int, int>{};
  for (final entry in semuaEntries) {
    if (entry.jenis != 'murojaah' || entry.tipeInput != 'per_halaman') {
      continue;
    }
    final dari = entry.halamanDari;
    if (dari == null) continue;
    final sampai = entry.halamanSampai ?? dari;
    for (var h = dari; h <= sampai; h++) {
      if (!halaman.contains(h)) continue;
      final juz = MushafConstants.juzDariHalaman(h);
      if (juz == null) continue;
      final tanggalSekarang = tanggalPertamaPerJuz[juz];
      if (tanggalSekarang == null || entry.tanggal < tanggalSekarang) {
        tanggalPertamaPerJuz[juz] = entry.tanggal;
      }
    }
  }

  // Urut Juz berdasarkan kemunculan kronologis; Juz tanpa tanggal
  // (harusnya tidak terjadi kalau [semuaEntries] konsisten dengan
  // [halaman], tapi dijaga null-safe) ditaruh di akhir berdasarkan
  // nomor Juz-nya sendiri supaya urutan tetap deterministik.
  final juzTersentuh = halamanPerJuz.keys.toList()
    ..sort((a, b) {
      final ta = tanggalPertamaPerJuz[a];
      final tb = tanggalPertamaPerJuz[b];
      if (ta == null && tb == null) return a.compareTo(b);
      if (ta == null) return 1;
      if (tb == null) return -1;
      final cmp = ta.compareTo(tb);
      return cmp != 0 ? cmp : a.compareTo(b);
    });

  bool juzPenuh(int juz) {
    final awal = MushafConstants.halamanAwalJuz(juz);
    final akhir = MushafConstants.halamanAkhirJuz(juz);
    final isi = halamanPerJuz[juz]!;
    for (var h = awal; h <= akhir; h++) {
      if (!isi.contains(h)) return false;
    }
    return true;
  }

  final label = <String>[];
  var i = 0;
  while (i < juzTersentuh.length) {
    final juzAwalRange = juzTersentuh[i];
    var juzAkhirRange = juzAwalRange;
    var jTerakhirPenuh = juzPenuh(juzAwalRange);

    // Perluas range selama Juz SEBELUMNYA di range ini PENUH, dan Juz
    // berikutnya (baik penuh maupun parsial) bersebelahan numerik DAN
    // bersebelahan pada urutan kronologis (indeks i+1 tepat berikutnya
    // di [juzTersentuh]) — begitu ketemu Juz parsial, range berhenti
    // MELEBAR setelah Juz itu (Juz parsial jadi anggota TERAKHIR range
    // ini, tidak ada Juz sesudahnya yang ikut digabung lagi).
    while (jTerakhirPenuh &&
        i + 1 < juzTersentuh.length &&
        juzTersentuh[i + 1] == juzAkhirRange + 1) {
      i++;
      juzAkhirRange = juzTersentuh[i];
      jTerakhirPenuh = juzPenuh(juzAkhirRange);
    }

    if (juzAwalRange == juzAkhirRange) {
      // Range 1 Juz saja.
      if (jTerakhirPenuh) {
        label.add('Juz $juzAwalRange');
      } else {
        final isi = halamanPerJuz[juzAwalRange]!;
        label.add(
          'Juz $juzAwalRange (Hal. ${isi.reduce((a, b) => a < b ? a : b)}-'
          '${isi.reduce((a, b) => a > b ? a : b)})',
        );
      }
    } else if (jTerakhirPenuh) {
      // Range multi-Juz, semuanya penuh.
      label.add('Juz $juzAwalRange-$juzAkhirRange');
    } else {
      // Range multi-Juz, Juz TERAKHIR di range ini parsial — kurung
      // hanya berisi rentang halaman milik Juz parsial itu sendiri
      // (Juz-Juz penuh sebelumnya sudah cukup terwakili oleh nomor
      // range-nya).
      final isi = halamanPerJuz[juzAkhirRange]!;
      label.add(
        'Juz $juzAwalRange-$juzAkhirRange (Hal. '
        '${isi.reduce((a, b) => a < b ? a : b)}-'
        '${isi.reduce((a, b) => a > b ? a : b)})',
      );
    }

    i++;
  }

  return label.join(', ');
}

/// Hasil [hitungHalamanBulanIniLalu] — 4 angka "halaman bulan ini/bulan
/// lalu" untuk Ziyadah dan Murojaah, siap diteruskan ke parameter sama
/// nama di [hitungTotalRekapKertas].
///
/// [rangeJuzMurojaahBulanIni]/[rangeJuzMurojaahBulanLalu]: PADANAN
/// Murojaah dari kartu "Posisi Juz" Ziyadah, format [formatRangeJuzMurojaah]
/// — KUMULATIF (seluruh Juz yang PERNAH dimuroja'ahkan sampai akhir
/// bulan itu, bukan cuma yang disetor DI bulan itu saja), beda dengan
/// [murojaahBulanIni]/[murojaahBulanLalu] (angka HALAMAN BARU per
/// bulan). Kumulatif dipilih karena Murojaah bersifat status "Juz apa
/// saja yang sudah dikuasai sejauh ini", bukan "aktivitas baru bulan
/// ini" — santri yang bulan ini tidak menambah Juz baru (murni
/// mengulang Juz lama) tetap ingin melihat seluruh Juz yang sudah
/// dikuasainya, bukan daftar kosong. String kosong kalau belum ada
/// Murojaah-Halaman sama sekali sampai akhir bulan itu.
typedef HalamanBulanIniLalu = ({
  int ziyadahBulanIni,
  int ziyadahBulanLalu,
  int murojaahBulanIni,
  int murojaahBulanLalu,
  String rangeJuzMurojaahBulanIni,
  String rangeJuzMurojaahBulanLalu,
  // Label "Total" Murojaah ("N Juz" / "N Juz M hal.") — Juz-Juz yang
  // BARU menjadi penuh sampai akhir "bulan ini", TIDAK termasuk Juz
  // yang sudah penuh SEBELUM bulan ini dimulai walau Juz itu diulang
  // lagi di bulan ini (lewat
  // [MushafConstants.formatHimpunanHalamanSebagaiJuz] dengan
  // `halamanPenuhSebelumnya` = himpunan kumulatif s.d. akhir bulan
  // lalu). BUKAN dari [MushafConstants.formatJumlahHalamanSebagaiJuz]
  // atas count polos [murojaahBulanIni]/[murojaahBulanLalu] — count itu
  // HANYA halaman BARU periode ini/lalu (bisa 0 kalau santri murni
  // mengulang Juz lama), dan bahkan kalau tidak 0, mengubahnya jadi "N
  // Juz" dengan asumsi "berurutan dari halaman 1" salah untuk Murojaah
  // yang siklik/bisa loncat Juz (lihat riwayat bug: Juz 29+30+1 penuh
  // malah dilaporkan "2 Juz 3 hal." karena 44 halaman dianggap 44
  // halaman PERTAMA mushaf).
  //
  // JUGA BUKAN himpunan kumulatif keseluruhan (percobaan pertama fitur
  // ini) — kalau Juz 29 sudah penuh bulan lalu lalu diulang lagi bulan
  // ini bersama Juz 30, 1, 2 (baru), "Total" bulan ini yang BENAR
  // adalah "3 Juz" (30, 1, 2 — yang benar-benar baru), BUKAN "4 Juz"
  // (yang keliru menghitung ulang Juz 29 padahal sudah tercatat di
  // Total periode-periode sebelumnya). "Periode Ini"/"Periode Lalu"
  // ([rangeJuzMurojaahBulanIni]/dst) tetap menampilkan Juz 29 APA
  // ADANYA (santri memang menyetorkannya lagi), hanya "Total" yang
  // TIDAK menghitungnya ulang.
  String labelTotalJuzMurojaahBulanIni,
  // Padanan [labelTotalJuzMurojaahBulanIni] untuk "bulan lalu" — Juz
  // yang BARU penuh SELAMA bulan lalu, tidak termasuk Juz yang sudah
  // penuh SEBELUM bulan lalu dimulai.
  String labelTotalJuzMurojaahBulanLalu,
});

/// Hitung 4 angka "jumlah halaman BARU (himpunan unik, sama pola dengan
/// [hitungTotalRekapKertas]) yang disetor pada bulan kalender 'bulan
/// ini'/'bulan lalu'" untuk Ziyadah dan Murojaah — dipakai
/// [SetoranRepository] menyiapkan parameter
/// `ziyadahHalamanBulanIni`/`ziyadahHalamanBulanLalu`/dst untuk
/// [hitungTotalRekapKertas].
///
/// [anchorBulanLalu]/[anchorBulanIni]/[anchorSetelahBulanIni] adalah
/// TIGA BATAS Unix timestamp (AWAL HARI, lewat [AppTimestamp.awalHari])
/// yang membagi riwayat jadi 3 rentang: [..anchorBulanLalu) = sebelum
/// bulan lalu, [anchorBulanLalu..anchorBulanIni) = bulan lalu,
/// [anchorBulanIni..anchorSetelahBulanIni) = bulan ini. Pemanggil
/// (lihat [SetoranRepository.rekapKertasSantri]) mengirim [anchorBulanIni]
/// = awal hari pertama bulan kalender "bulan ini" (biasanya bulan yang
/// memuat `periodeSampai` PDF, BUKAN selalu `DateTime.now()` — lihat
/// catatan di [RekapKertasTotal.ziyadahHalamanBulanIni] untuk kenapa),
/// [anchorBulanLalu] = awal hari pertama bulan SEBELUMNYA, dan
/// [anchorSetelahBulanIni] = awal hari pertama bulan SETELAH "bulan ini"
/// (batas atas eksklusif, supaya seluruh hari di bulan ini ikut
/// terhitung terlepas dari [periodeSampai] jatuh di tanggal berapa pun
/// dalam bulan itu).
///
/// [ziyadahSebelumSetelahBulanIni]/[murojaahSebelumSetelahBulanIni]:
/// SELURUH riwayat Ziyadah-Halaman/Murojaah-Halaman santri (atau
/// halaqoh) dengan tanggal SEBELUM [anchorSetelahBulanIni] — cakupan ini
/// PALING LEBAR di antara 3 anchor (mencakup "sebelum bulan lalu" +
/// "bulan lalu" + "bulan ini" sekaligus) supaya fungsi ini bisa
/// memfilter ulang ke rentang yang lebih sempit sendiri di Dart tanpa
/// perlu 3 query DAO terpisah — cukup SATU query per jenis dengan anchor
/// [anchorSetelahBulanIni] (lihat pemanggil untuk query sesungguhnya,
/// pola query DAO yang sama dengan `getZiyadahHalamanSebelumTanggal`).
///
/// Cara hitung SAMA PERSIS dengan [hitungTotalRekapKertas]/
/// [_kelompokkanSetoranPerBulan] (profil_santri_screen.dart): selisih
/// UKURAN HIMPUNAN halaman unik antar 2 snapshot berurutan, bukan SUM
/// mentah — lihat catatan desain panjang di [hitungTotalRekapKertas]
/// untuk alasan lengkap (progres tidak selalu linear/monoton).
HalamanBulanIniLalu hitungHalamanBulanIniLalu({
  required List<SetoranEntryData> ziyadahSebelumSetelahBulanIni,
  required List<SetoranEntryData> murojaahSebelumSetelahBulanIni,
  required int anchorBulanLalu,
  required int anchorBulanIni,
  required int anchorSetelahBulanIni,
}) {
  int ukuranHimpunanSebelum(List<SetoranEntryData> entries, int sebelum) {
    final halaman = <int>{};
    for (final entry in entries) {
      if (entry.tanggal >= sebelum) continue;
      final dari = entry.halamanDari;
      if (dari == null) continue;
      final sampai = entry.halamanSampai ?? dari;
      for (var h = dari; h <= sampai; h++) {
        halaman.add(h);
      }
    }
    return halaman.length;
  }

  // Padanan [ukuranHimpunanSebelum] tapi mengembalikan HIMPUNAN
  // halaman itu sendiri (bukan cuma ukurannya) — dibutuhkan
  // [formatRangeJuzMurojaah] untuk menyusun label per-Juz, bukan
  // sekadar angka total.
  Set<int> himpunanSebelum(List<SetoranEntryData> entries, int sebelum) {
    final halaman = <int>{};
    for (final entry in entries) {
      if (entry.tanggal >= sebelum) continue;
      final dari = entry.halamanDari;
      if (dari == null) continue;
      final sampai = entry.halamanSampai ?? dari;
      for (var h = dari; h <= sampai; h++) {
        halaman.add(h);
      }
    }
    return halaman;
  }

  final ziyadahSebelumBulanLalu = ukuranHimpunanSebelum(
    ziyadahSebelumSetelahBulanIni,
    anchorBulanLalu,
  );
  final ziyadahSebelumBulanIni = ukuranHimpunanSebelum(
    ziyadahSebelumSetelahBulanIni,
    anchorBulanIni,
  );
  final ziyadahSebelumSetelah = ukuranHimpunanSebelum(
    ziyadahSebelumSetelahBulanIni,
    anchorSetelahBulanIni,
  );

  final murojaahSebelumBulanLalu = ukuranHimpunanSebelum(
    murojaahSebelumSetelahBulanIni,
    anchorBulanLalu,
  );
  final murojaahSebelumBulanIni = ukuranHimpunanSebelum(
    murojaahSebelumSetelahBulanIni,
    anchorBulanIni,
  );
  final murojaahSebelumSetelah = ukuranHimpunanSebelum(
    murojaahSebelumSetelahBulanIni,
    anchorSetelahBulanIni,
  );

  // "Bulan lalu" murojaah = kumulatif SAMPAI AKHIR bulan lalu, yaitu
  // himpunan halaman dengan tanggal SEBELUM [anchorBulanIni] (awal
  // bulan ini — batas atas eksklusif bulan lalu). "Bulan ini" =
  // kumulatif SAMPAI AKHIR bulan ini, yaitu himpunan halaman dengan
  // tanggal SEBELUM [anchorSetelahBulanIni]. Lihat catatan
  // [HalamanBulanIniLalu.rangeJuzMurojaahBulanIni] untuk kenapa
  // kumulatif (bukan cuma halaman baru bulan itu).
  final himpunanMurojaahBulanLalu = himpunanSebelum(
    murojaahSebelumSetelahBulanIni,
    anchorBulanIni,
  );
  final himpunanMurojaahBulanIni = himpunanSebelum(
    murojaahSebelumSetelahBulanIni,
    anchorSetelahBulanIni,
  );
  // Kumulatif SAMPAI AKHIR bulan SEBELUM "bulan lalu" (yaitu SEBELUM
  // [anchorBulanLalu]) — baseline BUKAN untuk kolom "Periode
  // Ini/Lalu" (yang selalu kumulatif s.d. titik itu, lihat komentar di
  // atas), tapi KHUSUS untuk [HalamanBulanIniLalu.
  // labelTotalJuzMurojaahBulanLalu]: Juz mana saja yang SUDAH penuh
  // sebelum "bulan lalu" mulai, supaya Juz itu tidak dihitung ulang
  // sebagai "baru" pada Total bulan lalu — persis pola yang dipakai
  // [labelTotalJuzMurojaahBulanIni] terhadap [himpunanMurojaahBulanLalu].
  final himpunanMurojaahSebelumBulanLalu = himpunanSebelum(
    murojaahSebelumSetelahBulanIni,
    anchorBulanLalu,
  );

  return (
    ziyadahBulanIni: (ziyadahSebelumSetelah - ziyadahSebelumBulanIni).clamp(
      0,
      1 << 62,
    ),
    ziyadahBulanLalu:
        (ziyadahSebelumBulanIni - ziyadahSebelumBulanLalu).clamp(0, 1 << 62),
    murojaahBulanIni: (murojaahSebelumSetelah - murojaahSebelumBulanIni)
        .clamp(0, 1 << 62),
    murojaahBulanLalu:
        (murojaahSebelumBulanIni - murojaahSebelumBulanLalu).clamp(
      0,
      1 << 62,
    ),
    rangeJuzMurojaahBulanIni: formatRangeJuzMurojaah(
      himpunanMurojaahBulanIni,
      murojaahSebelumSetelahBulanIni,
    ),
    rangeJuzMurojaahBulanLalu: formatRangeJuzMurojaah(
      himpunanMurojaahBulanLalu,
      murojaahSebelumSetelahBulanIni,
    ),
    labelTotalJuzMurojaahBulanIni: MushafConstants.formatHimpunanHalamanSebagaiJuz(
      himpunanMurojaahBulanIni,
      halamanPenuhSebelumnya: himpunanMurojaahBulanLalu,
    ),
    labelTotalJuzMurojaahBulanLalu: MushafConstants.formatHimpunanHalamanSebagaiJuz(
      himpunanMurojaahBulanLalu,
      halamanPenuhSebelumnya: himpunanMurojaahSebelumBulanLalu,
    ),
  );
}

DateTime _tanggalKalender(DateTime dateTime) =>
    DateTime(dateTime.year, dateTime.month, dateTime.day);

/// Ekspansi [liburEntries] (rentang [LiburData.tanggalMulai]–
/// [LiburData.tanggalSelesai] untuk tipe=0, atau hari berulang untuk
/// tipe=1) jadi map tanggal kalender → label yang ditampilkan. Kalau
/// lebih dari satu libur overlap di tanggal yang sama (mis. libur
/// global halaqoh bertumpuk dengan libur personal santri di tanggal
/// itu), libur PERSONAL menang — lebih spesifik daripada libur
/// global, sama prinsipnya dengan kehadiran/setoran yang menang atas
/// libur karena keduanya data yang lebih spesifik pada satu santri di
/// satu tanggal. Aturan prioritas personal-vs-global ini berlaku sama
/// untuk tipe=0 maupun tipe=1 — keduanya ditulis ke [hasil]/
/// [sumberPersonal] lewat mekanisme yang sama, hanya beda cara
/// menghasilkan daftar `tanggal` yang di-iterate.
///
/// [dari] dan [sampai] (batas rentang laporan rekap, BUKAN
/// [LiburData.tanggalMulai]/[LiburData.tanggalSelesai] baris itu
/// sendiri) dibutuhkan untuk baris tipe=1 (mingguan) tanpa batas akhir
/// (`tanggalSelesai == null`) — tanpa batas atas dari luar, loop
/// ekspansi mingguan tidak tahu kapan harus berhenti. Baris tipe=0
/// tidak butuh [dari]/[sampai] sama sekali karena rentangnya sudah
/// eksplisit dan selalu terbatas (tanggalSelesai selalu ada, dijaga
/// [LiburRepository.catatLibur]).
Map<DateTime, String> _liburByTanggal(
  List<LiburData> liburEntries, {
  required DateTime dari,
  required DateTime sampai,
}) {
  final hasil = <DateTime, String>{};
  final sumberPersonal = <DateTime, bool>{};
  final batasAwal = _tanggalKalender(dari);
  final batasAkhir = _tanggalKalender(sampai);

  for (final libur in liburEntries) {
    final isPersonal = libur.santriId != null;
    final mulai = _tanggalKalender(AppTimestamp.toDateTime(libur.tanggalMulai));

    if (libur.tipe == 1) {
      // Berulang mingguan — iterate HANYA hari kalender yang cocok
      // dengan hariDalamMinggu baris ini, dibatasi irisan antara
      // [mulai, selesaiEfektif] milik baris dan [batasAwal, batasAkhir]
      // milik laporan (rekap tidak perlu, dan tidak boleh, mengekspansi
      // di luar rentang yang sedang dilaporkan).
      final selesaiEfektif = libur.tanggalSelesai == null
          ? batasAkhir
          : _tanggalKalender(AppTimestamp.toDateTime(libur.tanggalSelesai!));

      final mulaiEfektif = mulai.isAfter(batasAwal) ? mulai : batasAwal;
      final akhirEfektif = selesaiEfektif.isBefore(batasAkhir)
          ? selesaiEfektif
          : batasAkhir;
      if (akhirEfektif.isBefore(mulaiEfektif)) continue;

      for (
        var tanggal = mulaiEfektif;
        !tanggal.isAfter(akhirEfektif);
        tanggal = tanggal.add(const Duration(days: 1))
      ) {
        if (tanggal.weekday != libur.hariDalamMinggu) continue;
        final sudahPersonal = sumberPersonal[tanggal] ?? false;
        if (sudahPersonal && !isPersonal) continue;
        hasil[tanggal] = libur.label;
        sumberPersonal[tanggal] = isPersonal;
      }
      continue;
    }

    // tipe == 0 (rentang tanggal eksplisit) — logika lama, tidak
    // berubah.
    final selesai = _tanggalKalender(
      AppTimestamp.toDateTime(libur.tanggalSelesai!),
    );

    for (
      var tanggal = mulai;
      !tanggal.isAfter(selesai);
      tanggal = tanggal.add(const Duration(days: 1))
    ) {
      final sudahPersonal = sumberPersonal[tanggal] ?? false;
      // Kalau tanggal ini sudah diisi libur personal sebelumnya, libur
      // global tidak boleh menimpa — personal selalu menang, apa pun
      // urutan kemunculan di [liburEntries].
      if (sudahPersonal && !isPersonal) continue;
      hasil[tanggal] = libur.label;
      sumberPersonal[tanggal] = isPersonal;
    }
  }

  return hasil;
}

/// Susun [setoranEntries] + [kehadiranEntries] + [liburEntries]
/// (semuanya bisa berasal dari rentang tanggal berapa pun) menjadi
/// baris tabel kertas terurut tanggal menaik, satu baris per tanggal
/// kalender antara [dari] dan [sampai] inklusif — termasuk tanggal
/// yang sama sekali tidak punya aktivitas (baris kosong atau baris
/// libur), supaya bentuk tabelnya konsisten dengan jumlah hari dalam
/// periode yang dipilih (mis. rekap bulanan = jumlah hari di bulan
/// itu).
///
/// Kalau satu tanggal punya lebih dari satu entri Murajaah atau
/// Ziyadah, entri tambahan menghasilkan baris ekstra pada tanggal yang
/// sama (bukan menimpa/menghilangkan data).
///
/// Prioritas tampilan per tanggal: ujian kenaikan > kehadiran >
/// setoran > libur > kosong. Tanggal yang punya percobaan ujian
/// kenaikan ([ujianKenaikanEntries]) SELALU menang, menggantikan
/// kehadiran/setoran/libur pada tanggal yang sama — lihat catatan
/// desain di [RekapKertasRow]. Tanggal yang masuk rentang
/// [liburEntries] TIDAK menjadi baris libur kalau tanggal itu sudah
/// punya kehadiran atau setoran — data konkret yang sudah tercatat
/// tidak boleh "ketutup" oleh catatan libur di rentang yang sama
/// (lihat [_liburByTanggal] untuk aturan prioritas antar-libur itu
/// sendiri, global vs personal).
List<RekapKertasRow> susunBarisRekapKertas({
  required List<SetoranEntryData> setoranEntries,
  required List<KehadiranData> kehadiranEntries,
  List<LiburData> liburEntries = const [],
  List<UjianKenaikanData> ujianKenaikanEntries = const [],
  required DateTime dari,
  required DateTime sampai,
  ModeRekapKertas mode = ModeRekapKertas.keduanya,
  // Opsional SENGAJA — [SetoranRepository] (pemanggil utama fungsi
  // ini) tidak punya akses ke [QuranMappingService] (service ini
  // dibuat/di-init di `main.dart` dan di-provide lewat Provider di
  // layer widget, bukan repository). Pemanggil dari layar yang punya
  // akses `context.watch<QuranMappingService>()` bisa mengopernya di
  // sini supaya [RekapKertasSel.keteranganTambahan] terisi; kalau
  // tidak diberikan (null, default), semua perilaku existing TIDAK
  // berubah — parameter ini murni tambahan non-breaking.
  QuranMappingService? quranMapping,
}) {
  final tampilkanMurojaah = mode != ModeRekapKertas.hanyaZiyadah;
  final tampilkanZiyadah = mode != ModeRekapKertas.hanyaMurojaah;

  final murojaahByTanggal = <DateTime, List<SetoranEntryData>>{};
  final ziyadahByTanggal = <DateTime, List<SetoranEntryData>>{};
  for (final entry in setoranEntries) {
    final isMurojaah = entry.jenis == 'murojaah';
    if (isMurojaah && !tampilkanMurojaah) continue;
    if (!isMurojaah && !tampilkanZiyadah) continue;
    final tanggal = _tanggalKalender(AppTimestamp.toDateTime(entry.tanggal));
    final target = isMurojaah ? murojaahByTanggal : ziyadahByTanggal;
    target.putIfAbsent(tanggal, () => []).add(entry);
  }

  final kehadiranByTanggal = <DateTime, KehadiranData>{};
  for (final entry in kehadiranEntries) {
    final tanggal = _tanggalKalender(AppTimestamp.toDateTime(entry.tanggal));
    kehadiranByTanggal[tanggal] = entry;
  }

  final liburByTanggal = _liburByTanggal(
    liburEntries,
    dari: dari,
    sampai: sampai,
  );
  final ujianByTanggal = _ujianTerakhirByTanggal(ujianKenaikanEntries);

  final rows = <RekapKertasRow>[];
  final awal = _tanggalKalender(dari);
  final akhir = _tanggalKalender(sampai);

  for (
    var tanggal = awal;
    !tanggal.isAfter(akhir);
    tanggal = tanggal.add(const Duration(days: 1))
  ) {
    final ujian = ujianByTanggal[tanggal];
    if (ujian != null) {
      rows.add(
        RekapKertasRow(tanggal: tanggal, ujianKenaikan: _selFromUjian(ujian)),
      );
      continue;
    }

    final kehadiran = kehadiranByTanggal[tanggal];
    if (kehadiran != null) {
      rows.add(
        RekapKertasRow(
          tanggal: tanggal,
          statusKehadiran: statusKehadiranFromValue(kehadiran.status),
          catatanKehadiran: kehadiran.catatan,
        ),
      );
      continue;
    }

    final murojaahList = murojaahByTanggal[tanggal] ?? const [];
    final ziyadahList = ziyadahByTanggal[tanggal] ?? const [];
    final adaSetoran = murojaahList.isNotEmpty || ziyadahList.isNotEmpty;

    // Tanggal libur tanpa kehadiran maupun setoran → satu baris libur
    // full-width, menggantikan baris kosong biasa (bukan ditambahkan
    // sebagai baris ekstra).
    if (!adaSetoran && liburByTanggal.containsKey(tanggal)) {
      rows.add(
        RekapKertasRow(tanggal: tanggal, labelLibur: liburByTanggal[tanggal]),
      );
      continue;
    }

    final jumlahBaris = [
      1,
      murojaahList.length,
      ziyadahList.length,
    ].reduce((a, b) => a > b ? a : b);

    for (var i = 0; i < jumlahBaris; i++) {
      rows.add(
        RekapKertasRow(
          tanggal: tanggal,
          murojaah: i < murojaahList.length
              ? _selFromSetoran(murojaahList[i], mapping: quranMapping)
              : null,
          ziyadah: i < ziyadahList.length
              ? _selFromSetoran(ziyadahList[i], mapping: quranMapping)
              : null,
        ),
      );
    }
  }

  return rows;
}