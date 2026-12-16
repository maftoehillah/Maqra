/// Angka baku mushaf standar (riwayat Hafs dari 'Asim, hitungan Kufi) —
/// dipakai sebagai penyebut skala progres hafalan ("X dari 6236 ayat").
///
/// Ini BUKAN angka estimasi/rata-rata — 6236 ayat dan 604 halaman adalah
/// definisi mushaf cetakan Standar Indonesia dan Timur Tengah yang paling
/// umum dipakai saat ini. 30 juz adalah pembagian baku yang sama di semua
/// cetakan mushaf, terlepas dari layout halamannya.
///
/// Sengaja TIDAK ada konversi ayat↔halaman berbasis RASIO di sini
/// (mis. "1 halaman ≈ 10 ayat") — jumlah ayat per halaman bervariasi
/// tajam (3-15+ ayat) tergantung panjang ayat, sehingga rasio
/// rata-rata akan menyesatkan kalau ditampilkan sebagai angka presisi
/// ke wali santri. Konversi ayat↔halaman yang AKURAT (berbasis tabel
/// pemetaan per-ayat sungguhan, bukan rasio) memang dibawa masuk ke
/// app ini — lewat [QuranMappingService] (asset `assets/quran/
/// quran_pages.json` + layer service terpisah), BUKAN sebagai
/// constant di file ini. Kartu rekap (lihat `_BarisJenisRekap` di
/// profil_santri_screen.dart) tetap memilih SATU skala (ayat ATAU
/// halaman) sesuai mode pencatatan santri sebagai angka utama;
/// [QuranMappingService] hanya menambahkan info turunan read-only
/// (preview Surah/Ayat/Halaman/Juz), tidak pernah menggantikan atau
/// menggabungkan skala pencatatan itu sendiri.
///
/// [juzDariHalaman]/[juzPenuhDariHalaman] BUKAN konversi ayat↔halaman —
/// keduanya murni pemetaan halaman→juz dari [_halamanAwalJuz], yang
/// merupakan angka baku (bukan rata-rata) yang sama dipakai seluruh
/// ekosistem mushaf Madinah 604 halaman.
class MushafConstants {
  const MushafConstants._();

  static const int totalAyat = 6236;
  static const int totalHalaman = 604;
  static const int totalJuz = 30;

  /// Halaman AWAL tiap juz pada mushaf Madinah standar 604 halaman
  /// (indeks 0 = Juz 1, dst — lihat [juzDariHalaman]). Ini angka baku
  /// yang sama dipakai di seluruh ekosistem mushaf Madinah (quran.com,
  /// quran_android, Noble Qur'an, dkk), BUKAN hasil pembagian rata
  /// 604/30 ("≈20.13 halaman per juz") yang dipakai method ini
  /// sebelumnya — pembagian rata itu meleset dari batas juz sungguhan
  /// (batas juz jatuh di ayat tertentu, bukan kelipatan halaman genap),
  /// sehingga santri yang hafalannya baru pas mencapai batas 1 juz
  /// utuh bisa saja masih ditampilkan "≈0.9 juz" atau "≈1.1 juz" alih-
  /// alih tepat "1 juz". Tiap juz genap 20 halaman kecuali Juz 1 (21
  /// halaman: 1-21, karena memuat Al-Fatihah + awal Al-Baqarah yang
  /// bertele dengan basmalah/pembuka) dan Juz 30 (23 halaman: 582-604,
  /// memuat lebih banyak surah pendek Juz Amma).
  static const List<int> _halamanAwalJuz = [
    1, 22, 42, 62, 82, 102, 122, 142, 162, 182, //
    202, 222, 242, 262, 282, 302, 322, 342, 362, 382,
    402, 422, 442, 462, 482, 502, 522, 542, 562, 582,
  ];

  /// Halaman AWAL juz [juz] (1-30) pada mushaf Madinah standar —
  /// accessor tipis ke [_halamanAwalJuz] (canonical boundary source)
  /// supaya pemakai luar (mis. [QuranMappingService.juzBoundary]) bisa
  /// delegasi ke tabel ini tanpa perlu tabel duplikat sendiri. Throw
  /// [RangeError] kalau [juz] di luar 1-30 — beda dari
  /// [juzDariHalaman] (arah kebalikan: halaman -> juz) yang null-safe,
  /// karena accessor ini murni index tabel, bukan lookup/pencarian.
  static int halamanAwalJuz(int juz) {
    if (juz < 1 || juz > totalJuz) {
      throw RangeError.value(juz, 'juz', 'Harus di antara 1-$totalJuz.');
    }
    return _halamanAwalJuz[juz - 1];
  }

  /// Juz keberapa (1-30) yang MEMUAT halaman [halaman] (1-604) pada
  /// mushaf Madinah standar — pencarian dari [_halamanAwalJuz], bukan
  /// pembagian rata. Null kalau [halaman] di luar rentang 1-604.
  static int? juzDariHalaman(int halaman) {
    if (halaman < 1 || halaman > totalHalaman) return null;
    var juz = 1;
    for (var i = 0; i < _halamanAwalJuz.length; i++) {
      if (halaman >= _halamanAwalJuz[i]) juz = i + 1;
    }
    return juz;
  }

  /// Halaman AKHIR (batas atas inklusif) juz [juz] (1-30) pada mushaf
  /// Madinah standar — pasangan [halamanAwalJuz]. Untuk [juz] < 30,
  /// ini adalah `halamanAwalJuz(juz + 1) - 1`; untuk Juz 30 (juz
  /// terakhir, tidak ada "juz sesudahnya" untuk dijadikan batas), ini
  /// adalah [totalHalaman]. Throw [RangeError] kalau [juz] di luar
  /// 1-30, sama kontrak dengan [halamanAwalJuz].
  ///
  /// Dipakai untuk mengecek apakah suatu himpunan halaman "PENUH"
  /// mencakup satu juz tertentu (lihat `formatRangeJuzMurojaah` di
  /// rekap_kertas.dart) — perlu tahu batas atas juz, bukan cuma batas
  /// bawahnya.
  static int halamanAkhirJuz(int juz) {
    if (juz < 1 || juz > totalJuz) {
      throw RangeError.value(juz, 'juz', 'Harus di antara 1-$totalJuz.');
    }
    return juz == totalJuz ? totalHalaman : _halamanAwalJuz[juz] - 1;
  }

  /// Pecah rentang Juz [juzDari]..[juzSampai] jadi 1 atau 2 SEGMEN
  /// menaik — dipakai untuk mendukung input "wrap-around" mushaf, mis.
  /// santri yang mulai hafalan dari Juz 30 (Juz Amma) lalu mundur ke
  /// Juz 1 dan seterusnya, dicatat pencatat sebagai satu rentang "Juz
  /// 30 - 1" alih-alih beberapa entri terpisah.
  ///
  /// - [juzSampai] >= [juzDari] (kasus normal, mayoritas): SATU segmen,
  ///   `(juzDari, juzSampai)` apa adanya — TIDAK wrap.
  /// - [juzSampai] < [juzDari] (mis. "30 - 1"): DUA segmen berurutan
  ///   mengikuti arah baca mushaf — `(juzDari, totalJuz)` lalu
  ///   `(1, juzSampai)`. Mis. "30 - 1" -> `[(30, 30), (1, 1)]`, "29 -
  ///   2" -> `[(29, 30), (1, 2)]`.
  ///
  /// Validasi domain (1-30) TETAP tanggung jawab pemanggil sebelum
  /// memanggil method ini — sama seperti [halamanAwalJuz], method ini
  /// murni transformasi rentang, bukan validator.
  static List<(int dari, int sampai)> splitJuzWrap(int juzDari, int juzSampai) {
    if (juzSampai >= juzDari) return [(juzDari, juzSampai)];
    return [(juzDari, totalJuz), (1, juzSampai)];
  }

  /// Pecah rentang Surah [surahDari]..[surahSampai] (nomor 1-114) jadi
  /// 1 atau 2 SEGMEN menaik — padanan [splitJuzWrap] untuk cakupan
  /// Surah, mis. rentang "An-Naba - Al-Baqarah" (Juz Amma balik ke awal
  /// mushaf) ditulis pencatat sebagai satu rentang lintas-wrap.
  ///
  /// - [surahSampai] >= [surahDari]: SATU segmen apa adanya — TIDAK
  ///   wrap.
  /// - [surahSampai] < [surahDari]: DUA segmen — `(surahDari, 114)`
  ///   lalu `(1, surahSampai)`.
  ///
  /// Validasi domain (1-114) tetap tanggung jawab pemanggil.
  static List<(int dari, int sampai)> splitSurahWrap(
    int surahDari,
    int surahSampai,
  ) {
    if (surahSampai >= surahDari) return [(surahDari, surahSampai)];
    return [(surahDari, namaSurah.length), (1, surahSampai)];
  }

  /// Pecah rentang Halaman [halamanDari]..[halamanSampai] jadi 1 atau 2
  /// SEGMEN menaik — padanan [splitJuzWrap]/[splitSurahWrap] untuk
  /// satuan Halaman mode Sebagian (input manual pencatat), mis. "600 -
  /// 10" (Juz 30 mundur ke Juz 1, ditulis sebagai halaman langsung).
  ///
  /// - [halamanSampai] >= [halamanDari]: SATU segmen apa adanya — TIDAK
  ///   wrap.
  /// - [halamanSampai] < [halamanDari]: DUA segmen — `(halamanDari,
  ///   totalHalaman)` lalu `(1, halamanSampai)`.
  ///
  /// Validasi domain (1-604) tetap tanggung jawab pemanggil.
  static List<(int dari, int sampai)> splitHalamanWrap(
    int halamanDari,
    int halamanSampai,
  ) {
    if (halamanSampai >= halamanDari) return [(halamanDari, halamanSampai)];
    return [(halamanDari, totalHalaman), (1, halamanSampai)];
  }

  /// Berapa juz PENUH sudah tercakup kalau seseorang sudah menghafal
  /// [halaman] halaman berturutan DARI AWAL mushaf (halaman 1) — dipakai
  /// untuk baris "N juz" pada kartu rekap hafalan, menggantikan estimasi
  /// "≈ N juz" yang dipakai sebelumnya. Method ini menjawab "sudah
  /// berapa juz UTUH yang lengkap", jadi hasilnya pembulatan KE BAWAH ke
  /// batas juz asli terdekat, bukan pembulatan biasa — 20 halaman BELUM
  /// cukup untuk Juz 1 penuh (Juz 1 perlu 21 halaman), sedangkan 21
  /// halaman pas Juz 1 penuh dan 41 halaman pas Juz 1+2 penuh. Dipakai
  /// HANYA saat setoran memang berurutan dari awal mushaf (progres
  /// hafalan kumulatif); tidak berlaku kalau santri menghafal
  /// halaman-halaman lepas yang tidak berurutan.
  static int juzPenuhDariHalaman(int halaman) {
    if (halaman < 1) return 0;
    final dibatasi = halaman > totalHalaman ? totalHalaman : halaman;
    var juzPenuh = 0;
    for (var i = 0; i < _halamanAwalJuz.length; i++) {
      final akhirJuzIni = i + 1 < _halamanAwalJuz.length
          ? _halamanAwalJuz[i + 1] - 1
          : totalHalaman;
      if (dibatasi >= akhirJuzIni) {
        juzPenuh = i + 1;
      } else {
        break;
      }
    }
    return juzPenuh;
  }

  /// Berapa juz PENUH setara dengan suatu JUMLAH halaman (count, bukan
  /// posisi absolut di mushaf) — asumsi "seolah dari halaman 1" dengan
  /// [juzPenuhDariHalaman] (lihat detailnya di dokumentasi
  /// [formatJumlahHalamanSebagaiJuz], yang memakai method ini sebagai
  /// bagian dari perhitungannya).
  ///
  /// TIDAK LAGI dipakai kartu rekap bulanan (`_BarisJenisRekap` di
  /// profil_santri_screen.dart) — sejak label Juz di kartu itu diganti
  /// ke [formatHimpunanHalamanSebagaiJuz] (presisi, dari keanggotaan
  /// Juz sungguhan pada himpunan halaman yang benar-benar disetor,
  /// BUKAN count "seolah dari halaman 1"), method ini HANYA tersisa
  /// sebagai FALLBACK defensif di [PdfHelpers] dan [TabelRekapKertas]
  /// untuk pemanggil yang belum menyediakan label Juz presisi (lihat
  /// parameter `labelTotalJuz` di `_rekapKertasBarisPosisiJuzMiniPdf`/
  /// `_buildBarisPosisiJuzMini`) — bukan jalur utama lagi. Tanda "≈"
  /// yang dulu menandai hasil method ini di UI SUDAH TIDAK MUNCUL di
  /// mana pun sejak perubahan itu (Panduan Istilah sudah diperbarui
  /// mengikuti — cari section "Label \"N Juz\" di Kartu Rekap").
  static int juzPenuhDariJumlahHalaman(int jumlahHalaman) {
    return juzPenuhDariHalaman(jumlahHalaman);
  }

  /// Format [jumlahHalaman] (count, sama asumsi "seolah dari halaman 1"
  /// dengan [juzPenuhDariJumlahHalaman]) sebagai label gabungan "N Juz M
  /// hal." — PENGGANTI pola lama yang MEMBUANG sisa halaman begitu
  /// sudah ≥1 juz penuh (mis. kartu "Total" Ziyadah rekap kertas
  /// dulu menampilkan "1 Juz" untuk 44 halaman, padahal 44 halaman
  /// = 1 Juz PENUH (21 hal, Juz 1) + 23 halaman sisa yang hilang dari
  /// tampilan — sisa itu bukan APA-APA, tapi progres sungguhan yang
  /// harusnya tetap terlihat).
  ///
  /// STATUS SAAT INI: kartu "Total" Ziyadah rekap kertas (in-app & PDF)
  /// SUDAH TIDAK memakai method ini sebagai jalur utama — sudah pindah
  /// ke [formatHimpunanHalamanSebagaiJuz] (presisi, dari himpunan
  /// halaman sungguhan). Method ini kini murni fallback defensif untuk
  /// pemanggil yang belum menyediakan himpunan halamannya (lihat
  /// catatan status di [juzPenuhDariJumlahHalaman]).
  ///
  /// ATURAN (dari tabel [_halamanAwalJuz] yang sama, bukan rata-rata):
  /// - 0 halaman -> "0 hal."
  /// - < 1 juz penuh -> "N hal." (sama seperti sebelumnya, tidak berubah)
  /// - >= 1 juz penuh, sisa 0 -> "N Juz" (genap, tanpa embel-embel
  ///   "0 hal." yang tidak berarti apa-apa)
  /// - >= 1 juz penuh, ada sisa -> "N Juz M hal." (juz penuh + sisa
  ///   halaman yang BELUM cukup untuk juz penuh berikutnya)
  ///
  /// Sisa dihitung dari [jumlahHalaman] dikurangi total halaman
  /// kumulatif seluruh juz penuh yang sudah terhitung (via
  /// [halamanAkhirJuz] pada juz penuh terakhir) — BUKAN sisa dari
  /// pembagian rata, supaya konsisten dengan [_halamanAwalJuz]/
  /// [halamanAkhirJuz] yang jadi satu-satunya sumber kebenaran batas
  /// juz di seluruh app ini.
  static String formatJumlahHalamanSebagaiJuz(int jumlahHalaman) {
    if (jumlahHalaman <= 0) return '0 hal.';
    final juzPenuh = juzPenuhDariJumlahHalaman(jumlahHalaman);
    if (juzPenuh < 1) return '$jumlahHalaman hal.';
    final sisa = jumlahHalaman - halamanAkhirJuz(juzPenuh);
    if (sisa <= 0) return '$juzPenuh Juz';
    return '$juzPenuh Juz $sisa hal.';
  }

  /// Format posisi Ziyadah santri pada satu titik waktu (mis. akhir
  /// periode, atau akhir periode sebelumnya) sebagai "Juz [juz]" kalau
  /// [halaman] persis di batas akhir juz itu ([halamanAkhirJuz]) —
  /// artinya juz tersebut sudah PENUH dihafal, jadi menyebut nomor
  /// halaman tidak menambah informasi ("Juz 30 - Hal. 604" berlebihan
  /// kalau 604 memang halaman terakhir mushaf/akhir Juz 30; cukup "Juz
  /// 30"). Kalau [halaman] BUKAN di batas akhir juz (santri baru
  /// separuh jalan di juz itu), tetap tampilkan detail halamannya:
  /// "Juz [juz] - Hal. [halaman]", karena di situ nomor halaman
  /// justru info penting (menunjukkan separuh mana yang sudah
  /// tercapai).
  ///
  /// Dipakai untuk KEDUA kolom "Periode Ini" dan "Periode Lalu" pada
  /// kartu mini Ziyadah — sebelumnya HANYA "Periode Ini" yang dicek
  /// kondisi penuh/tidaknya (lihat riwayat bug: "Periode Lalu" selalu
  /// menampilkan halaman walau sudah tepat di batas juz, mis. "Juz 30 -
  /// Hal. 604" padahal 604 = [halamanAkhirJuz](30), harusnya cukup
  /// "Juz 30").
  static String formatPosisiJuz(int juz, int halaman) {
    return halaman == halamanAkhirJuz(juz) ? 'Juz $juz' : 'Juz $juz - Hal. $halaman';
  }

  /// Format [halaman] (HIMPUNAN nomor halaman absolut mushaf, BUKAN
  /// count/jumlah polos) sebagai label "N Juz M hal." — padanan
  /// [formatJumlahHalamanSebagaiJuz] TAPI untuk kasus di mana halaman
  /// yang dicakup TIDAK BOLEH diasumsikan berurutan dari halaman 1
  /// (mis. kartu Total Murojaah rekap kertas: santri bisa muroja'ah
  /// Juz 29-30 dulu baru Juz 1, atau mengulang Juz yang sama berkali-
  /// kali di bulan berbeda).
  ///
  /// [formatJumlahHalamanSebagaiJuz] mengambil sebuah COUNT (mis. 44)
  /// lalu berasumsi itu "44 halaman pertama mushaf" untuk dicocokkan ke
  /// [_halamanAwalJuz] — asumsi itu SALAH untuk Murojaah: 44 halaman
  /// dari gabungan Juz 30 (23 hal.) + Juz 1 (21 hal.) BUKAN "44 halaman
  /// pertama mushaf" (yang jatuh di tengah Juz 2), tapi harusnya persis
  /// "2 Juz" (Juz 1 dan Juz 30 keduanya penuh). Fungsi ini menghitung
  /// LANGSUNG dari keanggotaan Juz sungguhan pada [halaman], bukan dari
  /// posisi count-nya di mushaf.
  ///
  /// [halamanPenuhSebelumnya] (default kosong): himpunan halaman dari
  /// TITIK SEBELUMNYA (mis. akhir periode lalu) — dipakai supaya Juz
  /// yang SUDAH PENUH di titik itu TIDAK dihitung lagi sebagai
  /// kontribusi "Total" periode sekarang, walau Juz itu tetap muncul
  /// (diulang) di [halaman]. Ini BUKAN sekadar "kurangi jumlah halaman
  /// sebelumnya" (itu bisa salah kalau ada Juz yang tadinya parsial
  /// lalu jadi penuh) — pengecekan dilakukan PER JUZ: satu Juz dianggap
  /// "Juz baru" pada label ini kalau PENUH di [halaman] TAPI BELUM
  /// PENUH (parsial atau tidak tersentuh sama sekali) di
  /// [halamanPenuhSebelumnya]. Contoh nyata (lihat riwayat bug): santri
  /// muroja'ah Juz 29 bulan lalu (SUDAH penuh saat itu), lalu bulan ini
  /// mengulang Juz 29 lagi SEKALIGUS menambah Juz 30, 1, 2 (juga
  /// masing-masing penuh) — [halaman] (kumulatif sampai akhir bulan
  /// ini) berisi 4 Juz penuh (29,30,1,2), tapi Label "Total" HARUS "3
  /// Juz" (30,1,2 — yang BENAR-BENAR baru), bukan "4 Juz", karena Juz
  /// 29 sudah tercatat di "Total" bulan-bulan sebelumnya dan tidak
  /// boleh dihitung ulang hanya karena diulang.
  ///
  /// Juz yang PARSIAL di [halaman] diselisihkan PER HALAMAN dengan
  /// [halamanPenuhSebelumnya] sebelum masuk hitungan "sisa halaman" —
  /// HANYA halaman yang belum pernah tercatat di
  /// [halamanPenuhSebelumnya] yang dihitung baru. Ini konsisten dengan
  /// alasan langkah 3 (Juz PENUH yang diulang tidak dihitung dobel):
  /// bug lama membuat Juz parsial yang TIDAK punya progres sama sekali
  /// sejak titik sebelumnya (mis. santri belum setor bulan ini, jadi
  /// himpunan kumulatif "sekarang" == himpunan kumulatif "sebelumnya")
  /// tetap menyumbang penuh ke "sisa halaman", padahal seharusnya 0 —
  /// lihat riwayat bug: kartu "Posisi Terakhir" pada profil santri
  /// menampilkan "Periode Ini: Belum ada" berdampingan dengan "Total: 7
  /// hal." untuk santri yang memang belum ada setoran baru sama sekali
  /// bulan ini.
  ///
  /// ALGORITMA:
  /// 1. Kelompokkan [halaman] per Juz (via [juzDariHalaman]).
  /// 2. Tiap Juz yang tersentuh ditandai PENUH (seluruh halaman
  ///    [halamanAwalJuz]..[halamanAkhirJuz] Juz itu ada di [halaman])
  ///    atau PARSIAL.
  /// 3. Juz PENUH yang JUGA sudah penuh di [halamanPenuhSebelumnya]
  ///    (kalau diisi) DIABAIKAN dari hitungan jumlah Juz — bukan Juz
  ///    baru, jangan dihitung lagi.
  /// 4. Juz PARSIAL disaring per-halaman: hanya halaman di [halaman]
  ///    yang TIDAK ADA di [halamanPenuhSebelumnya] yang dihitung ke
  ///    "sisa halaman" (set difference) — halaman yang sudah tercatat
  ///    di titik sebelumnya (baik dulu bagian Juz parsial maupun Juz
  ///    yang belakangan jadi penuh) tidak dihitung ulang.
  /// 5. Hasil = "`<jumlah Juz PENUH BARU>` Juz" + (kalau ada sisa
  ///    halaman BARU) " `<total sisa halaman BARU>` hal.".
  ///    Juz yang sudah PENUH tidak pernah menyumbang halaman "sisa" —
  ///    beda dengan [formatJumlahHalamanSebagaiJuz] yang sisanya
  ///    berasal dari potongan count, di sini "sisa" murni jumlah
  ///    halaman BARU milik Juz-Juz yang belum genap.
  ///
  /// Karena [halaman] adalah HIMPUNAN (Set), Juz yang sama yang
  /// tersentuh berulang kali (mis. Juz 30 dimuroja'ah bulan lalu MAUPUN
  /// bulan ini) otomatis tidak dihitung dobel di level "sudah PENUH
  /// atau belum" — ditambah langkah 3 di atas untuk mencegah Juz yang
  /// sudah PENUH di periode SEBELUMNYA dihitung lagi sebagai "baru" di
  /// periode SEKARANG, dan langkah 4 mencegah halaman parsial yang
  /// sudah tercatat sebelumnya dihitung lagi sebagai "sisa" baru.
  ///
  /// 0 kalau [halaman] kosong, atau kalau [halaman] identik dengan
  /// [halamanPenuhSebelumnya] (tidak ada progres baru sama sekali) ->
  /// "0 hal.".
  static String formatHimpunanHalamanSebagaiJuz(
    Set<int> halaman, {
    Set<int> halamanPenuhSebelumnya = const {},
  }) {
    if (halaman.isEmpty) return '0 hal.';

    final halamanPerJuz = <int, Set<int>>{};
    for (final h in halaman) {
      final juz = juzDariHalaman(h);
      if (juz == null) continue;
      halamanPerJuz.putIfAbsent(juz, () => {}).add(h);
    }
    if (halamanPerJuz.isEmpty) return '0 hal.';

    // Juz mana saja yang SUDAH penuh di titik sebelumnya — dihitung
    // sekali di awal, dipakai untuk menyaring langkah 3 di atas.
    final juzPenuhSebelumnya = <int>{};
    if (halamanPenuhSebelumnya.isNotEmpty) {
      final halamanPerJuzSebelumnya = <int, Set<int>>{};
      for (final h in halamanPenuhSebelumnya) {
        final juz = juzDariHalaman(h);
        if (juz == null) continue;
        halamanPerJuzSebelumnya.putIfAbsent(juz, () => {}).add(h);
      }
      for (final entry in halamanPerJuzSebelumnya.entries) {
        final awal = halamanAwalJuz(entry.key);
        final akhir = halamanAkhirJuz(entry.key);
        if (akhir - awal + 1 == entry.value.length) {
          juzPenuhSebelumnya.add(entry.key);
        }
      }
    }

    var juzPenuhCount = 0;
    var sisaHalaman = 0;
    for (final entry in halamanPerJuz.entries) {
      final juz = entry.key;
      final isi = entry.value;
      final awal = halamanAwalJuz(juz);
      final akhir = halamanAkhirJuz(juz);
      final penuh = akhir - awal + 1 == isi.length;
      if (penuh) {
        if (!juzPenuhSebelumnya.contains(juz)) {
          juzPenuhCount++;
        }
      } else {
        // Hanya halaman yang BELUM ADA di [halamanPenuhSebelumnya] yang
        // dihitung sebagai "sisa" baru (set difference) — mencegah Juz
        // parsial yang tidak berubah sama sekali sejak titik
        // sebelumnya ikut menyumbang "sisa halaman" (lihat riwayat bug
        // di dokumentasi atas fungsi ini).
        sisaHalaman += isi.difference(halamanPenuhSebelumnya).length;
      }
    }

    if (juzPenuhCount < 1) return '$sisaHalaman hal.';
    if (sisaHalaman <= 0) return '$juzPenuhCount Juz';
    return '$juzPenuhCount Juz $sisaHalaman hal.';
  }

  /// Nama 114 surah urut mushaf (1 = Al-Fatihah ... 114 = An-Nas).
  /// Dipakai sebagai sumber saran Autocomplete di field "Surah" pada
  /// form setoran — bukan validasi/enum wajib, jadi pencatat tetap
  /// boleh ketik bebas kalau ejaannya beda dengan daftar ini.
  static const List<String> namaSurah = [
    'Al-Fatihah',
    'Al-Baqarah',
    'Ali \'Imran',
    'An-Nisa',
    'Al-Ma\'idah',
    'Al-An\'am',
    'Al-A\'raf',
    'Al-Anfal',
    'At-Taubah',
    'Yunus',
    'Hud',
    'Yusuf',
    'Ar-Ra\'d',
    'Ibrahim',
    'Al-Hijr',
    'An-Nahl',
    'Al-Isra',
    'Al-Kahfi',
    'Maryam',
    'Ta Ha',
    'Al-Anbiya',
    'Al-Hajj',
    'Al-Mu\'minun',
    'An-Nur',
    'Al-Furqan',
    'Asy-Syu\'ara',
    'An-Naml',
    'Al-Qasas',
    'Al-\'Ankabut',
    'Ar-Rum',
    'Luqman',
    'As-Sajdah',
    'Al-Ahzab',
    'Saba',
    'Fatir',
    'Ya Sin',
    'As-Saffat',
    'Sad',
    'Az-Zumar',
    'Gafir',
    'Fussilat',
    'Asy-Syura',
    'Az-Zukhruf',
    'Ad-Dukhan',
    'Al-Jasiyah',
    'Al-Ahqaf',
    'Muhammad',
    'Al-Fath',
    'Al-Hujurat',
    'Qaf',
    'Az-Zariyat',
    'At-Tur',
    'An-Najm',
    'Al-Qamar',
    'Ar-Rahman',
    'Al-Waqi\'ah',
    'Al-Hadid',
    'Al-Mujadilah',
    'Al-Hasyr',
    'Al-Mumtahanah',
    'As-Saff',
    'Al-Jumu\'ah',
    'Al-Munafiqun',
    'At-Tagabun',
    'At-Talaq',
    'At-Tahrim',
    'Al-Mulk',
    'Al-Qalam',
    'Al-Haqqah',
    'Al-Ma\'arij',
    'Nuh',
    'Al-Jinn',
    'Al-Muzzammil',
    'Al-Muddassir',
    'Al-Qiyamah',
    'Al-Insan',
    'Al-Mursalat',
    'An-Naba',
    'An-Nazi\'at',
    '\'Abasa',
    'At-Takwir',
    'Al-Infitar',
    'Al-Mutaffifin',
    'Al-Insyiqaq',
    'Al-Buruj',
    'At-Tariq',
    'Al-A\'la',
    'Al-Gasyiyah',
    'Al-Fajr',
    'Al-Balad',
    'Asy-Syams',
    'Al-Lail',
    'Ad-Duha',
    'Asy-Syarh',
    'At-Tin',
    'Al-\'Alaq',
    'Al-Qadr',
    'Al-Bayyinah',
    'Az-Zalzalah',
    'Al-\'Adiyat',
    'Al-Qari\'ah',
    'At-Takasur',
    'Al-\'Asr',
    'Al-Humazah',
    'Al-Fil',
    'Quraisy',
    'Al-Ma\'un',
    'Al-Kausar',
    'Al-Kafirun',
    'An-Nasr',
    'Al-Lahab',
    'Al-Ikhlas',
    'Al-Falaq',
    'An-Nas',
  ];

  /// Tanda rentang di teks nama surah bebas (mis. field `surah` pada
  /// SetoranEntry, yang bisa berisi "Al-Baqarah - Ali 'Imran") — satu
  /// definisi dipakai bersama oleh `_SurahAutocompleteField`
  /// (form_setoran_screen.dart, untuk saran ketik-sebagian), migrasi
  /// v10->v11 (database.dart, untuk backfill), dan
  /// [SetoranRepository.catatSetoran] (untuk baris baru) — supaya
  /// ketiganya SELALU mengenali pola rentang yang sama persis, tidak
  /// bisa diam-diam berbeda kalau salah satu diedit sendiri-sendiri.
  ///
  /// PENTING — kenapa dash TIDAK dicocokkan telanjang: mayoritas nama
  /// surah (95 dari 114, mis. "Al-Baqarah", "At-Taubah") mengandung
  /// strip DI DALAM namanya sendiri. Kalau dash dicocokkan di mana
  /// saja (`[-–—]` telanjang), regex ini salah mengira strip internal
  /// itu sebagai tanda rentang — akibatnya "Al-Baqarah" (satu surah,
  /// tanpa rentang sama sekali) terpecah jadi ("Al-", "Baqarah") dan
  /// gagal cocok ke surah manapun. Supaya dash tetap dikenali sebagai
  /// pemisah rentang HANYA saat dash itu memang berdiri sendiri
  /// sebagai pemisah kata (diapit spasi, atau di ujung teks setelah
  /// spasi) — bukan menempel rapat di antara dua huruf seperti pada
  /// nama surah — dash di sini dibatasi lookaround spasi. Word marker
  /// (s.d./sampai/hingga) tidak perlu pembatasan sama karena tidak
  /// bisa tertukar dengan substring nama surah dengan cara yang sama.
  ///
  /// Konsekuensi: rentang dua surah yang ditulis TANPA spasi sama
  /// sekali di sekitar dash (mis. "Al-Anfal-At-Taubah") tidak
  /// terdeteksi sebagai rentang — sesuai prinsip "tidak yakin -> NULL"
  /// yang sama dipakai di seluruh file ini, gagal-diam untuk kasus
  /// super-jarang ini jauh lebih aman daripada salah memecah nama
  /// surah tunggal yang jadi mayoritas kasus.
  ///
  /// Lookahead spasi SETELAH dash (mis. `(?=\s)`) SENGAJA sudah tidak
  /// dipakai lagi (beda dari versi sebelumnya) — alur ketik nyata
  /// pencatat biasanya "Al-Fatihah" + spasi + "-" lalu LANGSUNG lanjut
  /// mengetik huruf pertama surah kedua tanpa spasi lagi (mis.
  /// "Al-Fatihah -An-Nas"). Dash di sana didahului spasi tapi TIDAK
  /// diikuti spasi — versi lama gagal cocok sama sekali di kasus ini,
  /// [pisahRentangSurah] pun menganggap belum ada rentang dan
  /// `_SurahAutocompleteField.onSelected` mengganti SELURUH field
  /// dengan surah yang baru dipilih (menghapus surah pertama yang
  /// sudah diketik) alih-alih menambahkannya ke rentang. Lookbehind
  /// spasi SEBELUM dash tetap dipertahankan — itu satu-satunya penjaga
  /// yang mencegah strip internal nama surah (mis. "Al-Baqarah",
  /// "At-Taubah") ikut kepotong sebagai tanda rentang, karena strip
  /// internal itu tidak pernah didahului spasi.
  ///
  /// Singkatan "s.d."/"sd" WAJIB diapit word-boundary (`(?<=^|\s)` di
  /// depan, `(?=\s|$)` di belakang) — bukan sekadar `s\.?d\.?` bebas.
  /// BUG yang diperbaiki: pola bebas lama cocok dengan huruf "s"
  /// diikuti langsung "d" di MANA SAJA, termasuk di tengah nama surah
  /// yang sedang diketik. Nama surah "Sad" (QS. 38) memicu ini secara
  /// nyata — begitu pencatat mengetik rentang lintas-surah dan sampai
  /// ke huruf kedua "d" pada "Sad" tanpa vokal "a" di antaranya belum
  /// lengkap (skenario input battery-of-keystrokes lain yang mirip),
  /// regex lama salah mendeteksinya sebagai tanda rentang "s.d." baru,
  /// memecah teks di tengah nama surah kedua yang sedang diketik.
  /// Akibatnya [pisahRentangSurah] mengira surah kedua sudah "selesai"
  /// dan pencatat mulai mengetik surah KETIGA, sehingga
  /// `optionsBuilder` mencari saran dari string yang salah/kosong
  /// (saran hilang), dan kalau pencatat sempat memilih dari daftar
  /// dalam kondisi ini, `onSelected` menyusun ulang teks dari
  /// `sebelum` yang sudah salah — nama surah pertama bisa ikut korup.
  /// Dengan word-boundary di sini, "s.d."/"sd" hanya cocok sebagai
  /// TOKEN utuh (didahului awal-string/spasi, diikuti spasi/akhir-
  /// string) — tidak akan pernah nyangkut di tengah kata seperti "Sad"
  /// atau "As-Sajdah".
  static final RegExp rangeMarkerSurah = RegExp(
    r'(?<=\s)[-–—]|^[-–—]|(?<=\s)s\.?d\.?(?=\s|$)|^s\.?d\.?(?=\s|$)|sampai|hingga',
    caseSensitive: false,
  );

  /// Buang semua karakter selain huruf/angka lalu lowercase, supaya
  /// pencocokan tidak peduli user pakai spasi/strip/apostrof atau
  /// tidak — "al f", "al-f", "alf" semua cocok ke "Al-Fatihah". Dipakai
  /// [cariNomorSurahExact] (exact-match, untuk migrasi/repository) DAN
  /// `_SurahAutocompleteField` (`.contains()`, untuk saran ketik-
  /// sebagian) — level normalisasi sama, cara membandingkan beda
  /// sesuai kebutuhan tiap pemakai.
  static String normalisasiNamaSurah(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  /// Pisah teks field jadi (bagianSebelumRentang, bagianSetelahRentang)
  /// berdasarkan kemunculan TERAKHIR dari [rangeMarkerSurah]. Kalau
  /// belum ada tanda rentang sama sekali, bagianSebelumRentang kosong
  /// dan bagianSetelahRentang = seluruh teks (berarti "satu surah
  /// saja", bukan rentang).
  static (String sebelum, String setelah) pisahRentangSurah(String text) {
    final matches = rangeMarkerSurah.allMatches(text).toList();
    if (matches.isEmpty) return ('', text);
    final last = matches.last;
    return (text.substring(0, last.end), text.substring(last.end));
  }

  /// Alias EJAAN INFORMAL yang umum dipakai tapi TIDAK tereduksi ke
  /// bentuk normalisasi yang sama dengan [namaSurah] lewat
  /// [normalisasiNamaSurah] saja (beda dari variasi spasi/strip/
  /// apostrof yang sudah otomatis cocok, mis. "Al Baqarah" vs
  /// "Al-Baqarah"). Kasus di sini murni variasi TRANSLITERASI — huruf
  /// yang ditambah/dibuang/diganti (mis. "Ali 'Imran" sering ditulis
  /// "Al-Imran", tanpa huruf "i" di "Ali"; "Ta Ha" sering "Thaha"/
  /// "Toha"; "Gafir" sering "Ghafir").
  ///
  /// Key SUDAH dinormalisasi ([normalisasiNamaSurah]); value adalah
  /// nomor surah (1-114) — hindari saling silang dengan [namaSurah]
  /// asli supaya tidak ada 2 sumber kebenaran untuk surah yang sama.
  /// SENGAJA daftar tertutup & konservatif (bukan heuristik fonetik
  /// umum yang bisa salah tebak) — hanya alias yang benar-benar lazim
  /// dipakai pencatat, sesuai prinsip "tidak yakin -> NULL" yang sama
  /// dengan [cariNomorSurahExact].
  static final Map<String, int> _aliasNamaSurah = {
    normalisasiNamaSurah('Al-Imran'): 3, // Ali 'Imran
    normalisasiNamaSurah('Al Imran'): 3,
    normalisasiNamaSurah('Thaha'): 20, // Ta Ha
    normalisasiNamaSurah('Toha'): 20,
    normalisasiNamaSurah('Ghafir'): 40, // Gafir
    normalisasiNamaSurah('Fusilat'): 41, // Fussilat
    normalisasiNamaSurah('Fushilat'): 41,
  };

  /// Cari nomor surah (1-114) untuk satu nama surah lepas — EXACT
  /// match setelah [normalisasiNamaSurah] terhadap [namaSurah], dengan
  /// fallback ke [_aliasNamaSurah] untuk ejaan informal yang dikenal
  /// (BUKAN `.contains()` yang dipakai autocomplete untuk saran ketik-
  /// sebagian — di sini butuh presisi: "an" TIDAK boleh cocok ke
  /// "An-Nisa" dkk). Null kalau tidak ada kecocokan persis maupun
  /// alias — dipakai migrasi v10->v11 dan
  /// [SetoranRepository.catatSetoran] dengan prinsip "tidak yakin ->
  /// NULL" (lihat catatan lengkap di kedua tempat itu).
  static int? cariNomorSurahExact(String nama) {
    final target = normalisasiNamaSurah(nama);
    if (target.isEmpty) return null;
    for (var i = 0; i < namaSurah.length; i++) {
      if (normalisasiNamaSurah(namaSurah[i]) == target) return i + 1;
    }
    return _aliasNamaSurah[target];
  }

  /// Parse teks `surah` bebas (mis. "Al-Baqarah" atau "Al-Baqarah -
  /// Ali 'Imran") jadi (surahNoDari, surahNoSampai) — satu fungsi
  /// dipakai migrasi v10->v11 (backfill data lama) DAN
  /// [SetoranRepository.catatSetoran] (mengisi field ini konsisten
  /// setiap kali `surah` ditulis untuk baris baru).
  ///
  /// surahNoSampai null berarti "satu surah saja" (sama makna dengan
  /// pola juzSampai null di SetoranEntry) — BUKAN berarti sama dengan
  /// surahNoDari. surahNoDari null (surahNoSampai ikut null) berarti
  /// tidak ada kecocokan persis sama sekali untuk surah pertama.
  static (int? dari, int? sampai) surahNoDariTeks(String surahText) {
    final (sebelum, setelah) = pisahRentangSurah(surahText);
    if (sebelum.isEmpty) {
      // Tidak ada tanda rentang sama sekali -> satu surah.
      return (cariNomorSurahExact(setelah), null);
    }
    // sebelum berisi "<surah pertama><tanda rentang>" — buang tanda
    // rentang di ujungnya sebelum dicocokkan.
    final namaAwal = sebelum.replaceAll(rangeMarkerSurah, '').trim();
    final dari = cariNomorSurahExact(namaAwal);
    final sampai = cariNomorSurahExact(setelah);
    if (dari == null) return (null, null);
    return (dari, sampai);
  }
}