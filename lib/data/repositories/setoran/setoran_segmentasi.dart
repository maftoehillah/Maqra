import '../../../utils/mushaf_constants.dart';

/// Fungsi-fungsi murni (pure, tanpa akses database) untuk memecah
/// rentang wrap-around mushaf jadi beberapa segmen menaik.
///
/// Diekstrak dari `setoran_repository.dart` (lihat Audit Menyeluruh —
/// Temuan 12) karena helper-helper ini murni computational — tidak
/// butuh `AppDatabase`/DAO sama sekali — sehingga bisa dites independen
/// dari layer database, dan tidak perlu ikut membengkakkan file
/// repository yang berisi I/O.
///
/// Dipakai oleh [SetoranWriteRepository.catatSetoran] (lihat catatan
/// desain lengkap "SEGMENTASI WRAP-AROUND" di sana untuk kenapa
/// wrap-around dipecah jadi beberapa baris `SetoranEntry` menaik,
/// bukan disimpan sebagai satu baris dengan `juzSampai < juz`).
abstract final class SetoranSegmentasi {
  /// "Juz 5" (satu juz) atau "Juz 5-7" (rentang) — dipakai murni untuk
  /// menyusun pesan [DomainConstraintException] yang mudah dibaca
  /// pencatat saat validasi halaman Sebagian gagal (lihat
  /// `SetoranWriteRepository.catatSetoran`). Sengaja fungsi tipis
  /// terpisah (bukan reuse `_formatJuz` di `rekap_kertas.dart` yang
  /// formatnya "Juz -" untuk null) karena di sini [juz] sudah
  /// dipastikan non-null oleh pemanggil sebelum fungsi ini dipakai.
  static String labelJuzUntukPesan(int juz, int juzSampai) =>
      juzSampai == juz ? 'Juz $juz' : 'Juz $juz-$juzSampai';

  /// Pecah teks `surah` (mis. "An-Naba - Al-Baqarah") jadi 1 atau 2
  /// TEKS segmen surah menaik lewat [MushafConstants.splitSurahWrap] —
  /// dipakai `catatSetoran` untuk cakupan Surah. Kalau `surah` tidak
  /// cocok ke nomor surah yang dikenal sama sekali (surahNoDari null),
  /// dikembalikan apa adanya sebagai 1 segmen tunggal — biarkan jalur
  /// Penuh/Sebagian yang menangani pesan error "surah tidak dikenali"
  /// dengan konteks yang lebih jelas, bukan didiamkan di sini.
  static List<String> segmenTeksSurahWrap(String surahText) {
    final (dari, sampai) = MushafConstants.surahNoDariTeks(surahText);
    if (dari == null || sampai == null) return [surahText];
    if (sampai >= dari) return [surahText];
    final segmen = MushafConstants.splitSurahWrap(dari, sampai);
    return segmen.map((s) {
      final namaDari = MushafConstants.namaSurah[s.$1 - 1];
      final namaSampai = MushafConstants.namaSurah[s.$2 - 1];
      return s.$1 == s.$2 ? namaDari : '$namaDari - $namaSampai';
    }).toList();
  }

  /// Pecah [halamanDari]..[halamanSampai] (input manual Sebagian) jadi
  /// [jumlahSegmenCakupan] pasangan (dari, sampai) — dipakai
  /// `catatSetoran` supaya jumlah segmen Halaman selalu SINKRON dengan
  /// jumlah segmen Juz/Surah pada baris yang sama.
  ///
  /// - [jumlahSegmenCakupan] == 1: halaman dikembalikan apa adanya,
  ///   TIDAK dipecah — berlaku juga kalau halaman sendiri kebetulan
  ///   wrap ("600 - 10") padahal cakupannya (Juz/Surah) TIDAK wrap;
  ///   kasus itu bukan wrap valid (rentang cakupannya menaik tapi
  ///   halamannya menurun tidak konsisten) — dibiarkan apa adanya di
  ///   sini, validasi isPageRangeInsideJuzRange/SurahRange di pemanggil
  ///   yang akan menangkapnya sebagai "di luar batas" dengan pesan
  ///   jelas (karena `dari > sampai` pasti gagal dalam-batas terhadap
  ///   rentang cakupan mana pun).
  /// - [jumlahSegmenCakupan] == 2: kalau halaman JUGA wrap
  ///   (halamanSampai < halamanDari), dipecah lewat
  ///   [MushafConstants.splitHalamanWrap] — 1:1 dengan segmen
  ///   cakupannya. Kalau halaman TIDAK wrap padahal cakupannya wrap
  ///   (mis. pencatat kirim rentang halaman menaik biasa untuk cakupan
  ///   Juz "30 - 1"), TETAP dipecah di titik akhir mushaf/wrap yang
  ///   sama (splitHalamanWrap tidak dipanggil untuk kasus ini — lihat
  ///   fallback di bawah) supaya validasi in-bounds tiap segmen tetap
  ///   berjalan wajar tanpa membuat asumsi baru soal di mana pencatat
  ///   "maksud" memotongnya.
  static List<(int, int)> segmenHalamanSebagian({
    required int halamanDari,
    required int halamanSampai,
    required int jumlahSegmenCakupan,
  }) {
    if (jumlahSegmenCakupan == 1) return [(halamanDari, halamanSampai)];
    final segmen = MushafConstants.splitHalamanWrap(
      halamanDari,
      halamanSampai,
    );
    if (segmen.length == jumlahSegmenCakupan) return segmen;
    // Cakupan wrap (2 segmen) tapi halaman manual TIDAK wrap (1
    // segmen) — pencatat kemungkinan salah isi halaman untuk rentang
    // wrap; alih-alih menebak titik potong, ulangi rentang yang sama
    // di kedua segmen supaya validasi isPageRangeInsideJuzRange/
    // SurahRange masing-masing segmen yang menolaknya dengan pesan
    // jelas (rentang penuh nyaris pasti di luar batas salah satu
    // segmen kecuali kebetulan sama persis).
    return List.filled(jumlahSegmenCakupan, (halamanDari, halamanSampai));
  }
}
