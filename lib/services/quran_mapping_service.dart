import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../utils/mushaf_constants.dart';

/// Cek duplikasi pasangan (surah, ayah) pada [ayatList] — throw
/// [StateError] yang menyebutkan surah/ayah duplikat pertama yang
/// ditemukan kalau ada, no-op kalau semua unik.
///
/// Fungsi TERPISAH (bukan private di dalam [QuranMappingService.init])
/// supaya bisa ditest terisolasi dengan fixture data sintetis tanpa
/// perlu mengubah `init()` menerima parameter data hanya demi
/// testability (yang akan mengubah API publik secara tidak perlu).
void checkDuplicateAyat(List<QuranAyah> ayatList) {
  final seen = <int>{};
  for (final a in ayatList) {
    // Kunci gabungan surah+ayah jadi satu int (surah maks 3 digit,
    // ayah maks 3 digit — cukup aman untuk 114 surah / maks 286 ayat)
    // supaya tidak perlu alokasi Set<(int, int)> record per entri.
    final key = a.surah * 1000 + a.ayah;
    if (!seen.add(key)) {
      throw StateError(
        'QuranMappingService.init(): dataset mengandung duplikasi '
        'ayat ${a.surah}:${a.ayah} (muncul lebih dari sekali). '
        'Dataset $_assetPathForErrorMessage kemungkinan korup.',
      );
    }
  }
}

/// Nama asset path dipakai murni untuk pesan error di
/// [checkDuplicateAyat] — disalin sebagai top-level const (bukan
/// mengacu ke [QuranMappingService._assetPath] yang private) supaya
/// fungsi itu tetap bisa dipakai berdiri sendiri di luar instance.
const String _assetPathForErrorMessage = 'assets/quran/quran_pages.json';

/// Satu baris pemetaan ayat pada mushaf Madinah 604 halaman: surah,
/// ayat, juz, dan halaman tempat ayat itu berada.
class QuranAyah {
  const QuranAyah({
    required this.surah,
    required this.ayah,
    required this.juz,
    required this.page,
  });

  final int surah;
  final int ayah;
  final int juz;
  final int page;
}

/// Hasil lookup halaman → rentang surah/ayat yang termuat pada
/// halaman (atau rentang halaman) tersebut — dipakai untuk tampilan
/// "Hal. 145-147 → Al-An'am 111-127" di rekap kertas dan kartu
/// posisi terakhir profil santri.
///
/// [surahAwal]/[ayahAwal] adalah ayat PERTAMA yang termuat pada
/// halaman awal rentang; [surahAkhir]/[ayahAkhir] adalah ayat
/// TERAKHIR pada halaman akhir rentang. Kalau rentang halaman
/// melintasi lebih dari satu surah, [surahAwal] != [surahAkhir].
class QuranPageRange {
  const QuranPageRange({
    required this.halamanAwal,
    required this.halamanAkhir,
    required this.surahAwal,
    required this.ayahAwal,
    required this.surahAkhir,
    required this.ayahAkhir,
    required this.juzAwal,
    required this.juzAkhir,
  });

  final int halamanAwal;
  final int halamanAkhir;
  final int surahAwal;
  final int ayahAwal;
  final int surahAkhir;
  final int ayahAkhir;
  final int juzAwal;
  final int juzAkhir;

  /// True kalau rentang ini hanya mencakup 1 surah (surahAwal ==
  /// surahAkhir) — dipakai UI untuk memilih format tampilan singkat
  /// ("Al-An'am 111-127") vs lintas-surah ("Al-Anfal 40 - At-Taubah 5").
  bool get satuSurah => surahAwal == surahAkhir;

  /// True kalau rentang ini hanya mencakup 1 juz.
  bool get satuJuz => juzAwal == juzAkhir;
}

/// Layanan lookup OFFLINE murni surah/ayat ↔ halaman ↔ juz, berbasis
/// dataset per-ayat mushaf Madinah 604 halaman (`assets/quran/quran_pages.json`,
/// 6236 baris — satu baris per ayat, lihat [QuranAyah]).
///
/// SENGAJA read-only, tidak pernah dipakai sebagai sumber kebenaran
/// pencatatan setoran — `SetoranEntry.cakupan`/`tipeInput` dan
/// field ayat/halaman/juz yang diinput pencatat TETAP jadi satu-
/// satunya sumber kebenaran (lihat catatan desain di
/// SetoranEntry.cakupan dan diskusi non-breaking enhancement).
/// Service ini murni lapisan TAMPILAN TURUNAN: dari apa pun yang
/// sudah diinput (surah+ayat, ATAU halaman, ATAU juz), hitung
/// representasi lain untuk ditampilkan di form (preview read-only),
/// rekap kertas, dan profil santri — tidak pernah ditulis balik ke
/// database sebagai field baru selain surahNoDari/surahNoSampai
/// (lihat migrasi v10->v11 di database.dart, yang JUGA murni
/// derivasi dari teks `surah` yang sudah ada, bukan input baru).
///
/// Data dimuat SEKALI dari asset JSON saat [init] dipanggil (lihat
/// `main.dart`), lalu di-cache di memori sebagai beberapa index
/// (per surah+ayat, per halaman) untuk lookup O(1)/O(log n) tanpa
/// baca file berulang. ~186KB JSON, ~6236 objek kecil — aman di-
/// cache penuh di memori untuk sisa umur aplikasi.
class QuranMappingService {
  QuranMappingService();

  static const String _assetPath = 'assets/quran/quran_pages.json';

  bool _initialized = false;

  /// Index utama: List terurut (surah, ayah) menaik — sama urutan
  /// mushaf. Dipakai untuk lookup surah+ayat -> halaman/juz (langsung
  /// index ke posisi (surahAwal-1 dst tidak konstan karena jumlah
  /// ayat per surah beda-beda) — lihat [_offsetAwalSurah] untuk
  /// lookup O(1) posisi awal tiap surah di List ini.
  List<QuranAyah> _ayatUrutMushaf = const [];

  /// Offset (index di [_ayatUrutMushaf]) tempat surah ke-N (1-114)
  /// dimulai — dibangun sekali di [init] dari hitung panjang tiap
  /// surah, dipakai [_ayahDiSurah] untuk lookup O(1) alih-alih linear
  /// scan tiap kali cari ayat tertentu dalam surah tertentu.
  final Map<int, int> _offsetAwalSurah = {};

  /// Index kedua: halaman (1-604) -> daftar ayat pada halaman itu,
  /// terurut mushaf. Dipakai [ayatDiHalaman]/[surahAyatDariHalaman].
  final Map<int, List<QuranAyah>> _ayatPerHalaman = {};

  /// True kalau [init] sudah selesai dan lookup siap dipakai. UI yang
  /// memanggil service ini SEBELUM [init] selesai (mis. race saat app
  /// baru start) akan mendapat hasil null dari semua method lookup,
  /// BUKAN exception — lihat catatan di tiap method lookup.
  bool get isReady => _initialized;

  /// Muat dan indeks dataset dari asset — WAJIB dipanggil sekali saat
  /// startup app (lihat `main.dart`, sebelum `runApp`) sebelum method
  /// lookup lain dipakai. Aman dipanggil berkali-kali (no-op kalau
  /// sudah [isReady]) — supaya widget yang butuh lookup tapi tidak
  /// yakin service sudah di-init boleh memanggil ulang tanpa efek
  /// samping/reload data.
  Future<void> init() async {
    if (_initialized) return;

    final raw = await rootBundle.loadString(_assetPath);
    final decoded = json.decode(raw) as List<dynamic>;

    final ayatList = <QuranAyah>[];
    for (final item in decoded) {
      final map = item as Map<String, dynamic>;
      ayatList.add(
        QuranAyah(
          surah: map['surah'] as int,
          ayah: map['ayah'] as int,
          juz: map['juz'] as int,
          page: map['page'] as int,
        ),
      );
    }

    // Dataset asset SUDAH terurut (surah, ayah) menaik saat digenerate
    // (lihat catatan produksi asset) — sort ulang di sini murni jaga-
    // jaga kalau file diganti manual di masa depan tanpa urutan yang
    // sama, karena seluruh index di bawah ini ASUMSI urutan mushaf.
    ayatList.sort((a, b) {
      final bySurah = a.surah.compareTo(b.surah);
      if (bySurah != 0) return bySurah;
      return a.ayah.compareTo(b.ayah);
    });

    // Integrity check 1: duplikasi surah:ayah. Dataset ini adalah
    // canonical source — duplikasi berarti data korup (mis. asset
    // diedit manual/diregenerasi keliru). Melanjutkan dengan strategi
    // "ambil yang pertama" akan diam-diam menghasilkan lookup yang
    // salah tanpa jejak error sama sekali — jauh lebih sulit dilacak
    // daripada gagal cepat di init().
    checkDuplicateAyat(ayatList);

    // Integrity check 2: semua page harus 1-604 (batas fisik mushaf
    // Madinah 604 halaman — lihat MushafConstants.totalHalaman). Page
    // di luar rentang ini tidak mungkin valid dan akan merusak index
    // [_ayatPerHalaman] serta semua method yang mendelegasikan
    // boundary juz ke MushafConstants (yang mengasumsikan page 1-604).
    for (final a in ayatList) {
      if (a.page < 1 || a.page > MushafConstants.totalHalaman) {
        throw StateError(
          'QuranMappingService.init(): page ${a.page} pada ayat '
          '${a.surah}:${a.ayah} di luar rentang valid 1-'
          '${MushafConstants.totalHalaman}. Dataset '
          '$_assetPath kemungkinan korup.',
        );
      }
    }

    final offsetAwalSurah = <int, int>{};
    final ayatPerHalaman = <int, List<QuranAyah>>{};
    for (var i = 0; i < ayatList.length; i++) {
      final a = ayatList[i];
      offsetAwalSurah.putIfAbsent(a.surah, () => i);
      ayatPerHalaman.putIfAbsent(a.page, () => []).add(a);
    }

    _ayatUrutMushaf = ayatList;
    _offsetAwalSurah
      ..clear()
      ..addAll(offsetAwalSurah);
    _ayatPerHalaman
      ..clear()
      ..addAll(ayatPerHalaman);
    _initialized = true;
  }

  /// Cari [QuranAyah] persis untuk surah+ayat tertentu, atau null kalau
  /// [surah]/[ayah] di luar jangkauan mushaf (mis. surah 115, atau ayah
  /// yang melebihi jumlah ayat surah itu) ATAU service belum [isReady].
  ///
  /// Dipakai internal oleh [halamanDariSurahAyat]/[juzDariSurahAyat],
  /// tapi juga di-expose public untuk kasus UI yang cuma butuh 1 ayat
  /// (bukan rentang) — mis. validasi ringan di form.
  QuranAyah? cariAyat(int surah, int ayah) {
    if (!_initialized) return null;
    final offset = _offsetAwalSurah[surah];
    if (offset == null) return null;

    // Linear scan dari offset awal surah — cukup cepat karena surah
    // terpanjang (Al-Baqarah) cuma 286 ayat, jauh di bawah skala yang
    // butuh binary search sungguhan. Berhenti begitu keluar dari surah
    // yang dicari (data terurut per surah lalu ayah menaik).
    for (var i = offset; i < _ayatUrutMushaf.length; i++) {
      final a = _ayatUrutMushaf[i];
      if (a.surah != surah) break;
      if (a.ayah == ayah) return a;
    }
    return null;
  }

  /// Halaman (1-604) tempat ayat [surah]:[ayah] berada, atau null
  /// kalau tidak ditemukan (surah/ayah tidak valid, atau service
  /// belum [isReady]).
  int? halamanDariSurahAyat(int surah, int ayah) =>
      cariAyat(surah, ayah)?.page;

  /// Juz (1-30) tempat ayat [surah]:[ayah] berada, atau null kalau
  /// tidak ditemukan.
  int? juzDariSurahAyat(int surah, int ayah) => cariAyat(surah, ayah)?.juz;

  /// Daftar ayat (terurut mushaf) yang termuat pada [halaman] (1-604).
  /// List kosong kalau [halaman] di luar 1-604 atau service belum
  /// [isReady] — TIDAK PERNAH null, supaya pemanggil bisa langsung
  /// `.isEmpty` / `.isNotEmpty` tanpa null-check tambahan.
  List<QuranAyah> ayatDiHalaman(int halaman) =>
      _ayatPerHalaman[halaman] ?? const [];

  /// Rentang surah+ayat (awal..akhir) yang termuat pada SATU [halaman],
  /// atau null kalau halaman itu tidak ada datanya (di luar 1-604,
  /// atau service belum [isReady]).
  ///
  /// Kalau [halaman] memuat lebih dari satu surah (mis. akhir satu
  /// surah pendek + awal surah berikutnya di halaman yang sama —
  /// umum di Juz Amma), [QuranPageRange.surahAwal] != [surahAkhir].
  QuranPageRange? surahAyatDariHalaman(int halaman) {
    final ayat = ayatDiHalaman(halaman);
    if (ayat.isEmpty) return null;
    final pertama = ayat.first;
    final terakhir = ayat.last;
    return QuranPageRange(
      halamanAwal: halaman,
      halamanAkhir: halaman,
      surahAwal: pertama.surah,
      ayahAwal: pertama.ayah,
      surahAkhir: terakhir.surah,
      ayahAkhir: terakhir.ayah,
      juzAwal: pertama.juz,
      juzAkhir: terakhir.juz,
    );
  }

  /// Sama seperti [surahAyatDariHalaman], tapi untuk RENTANG halaman
  /// [halamanDari]..[halamanSampai] inklusif — dipakai rekap kertas
  /// dan form (field halaman selalu berupa rentang "dari-sampai").
  ///
  /// Ayat AWAL diambil dari ayat pertama pada [halamanDari]; ayat
  /// AKHIR diambil dari ayat terakhir pada [halamanSampai]. Null
  /// kalau salah satu ujung halaman tidak ada datanya, atau
  /// [halamanDari] > [halamanSampai].
  QuranPageRange? surahAyatDariRentangHalaman(
    int halamanDari,
    int halamanSampai,
  ) {
    if (halamanDari > halamanSampai) return null;
    final awal = ayatDiHalaman(halamanDari);
    final akhir = ayatDiHalaman(halamanSampai);
    if (awal.isEmpty || akhir.isEmpty) return null;
    final pertama = awal.first;
    final terakhir = akhir.last;
    return QuranPageRange(
      halamanAwal: halamanDari,
      halamanAkhir: halamanSampai,
      surahAwal: pertama.surah,
      ayahAwal: pertama.ayah,
      surahAkhir: terakhir.surah,
      ayahAkhir: terakhir.ayah,
      juzAwal: pertama.juz,
      juzAkhir: terakhir.juz,
    );
  }

  /// Rentang halaman (awal..akhir) yang termuat oleh rentang ayat
  /// [surahDari]:[ayahDari] .. [surahSampai]:[ayahSampai] — kebalikan
  /// dari [surahAyatDariRentangHalaman], dipakai saat pencatat input
  /// per-ayat (cakupan surah, tipeInput per_ayat) dan preview ingin
  /// menampilkan halaman + juz yang sesuai.
  ///
  /// Null kalau salah satu ujung ayat tidak ditemukan.
  ({int halamanAwal, int halamanAkhir, int juzAwal, int juzAkhir})?
  halamanDariRentangSurahAyat({
    required int surahDari,
    required int ayahDari,
    required int surahSampai,
    required int ayahSampai,
  }) {
    final awal = cariAyat(surahDari, ayahDari);
    final akhir = cariAyat(surahSampai, ayahSampai);
    if (awal == null || akhir == null) return null;
    return (
      halamanAwal: awal.page,
      halamanAkhir: akhir.page,
      juzAwal: awal.juz,
      juzAkhir: akhir.juz,
    );
  }

  /// Nama surah (dari [MushafConstants.namaSurah]) untuk nomor surah
  /// [surah] (1-114), atau null kalau di luar jangkauan. Helper tipis
  /// supaya pemanggil tidak perlu tahu detail index 0-based
  /// [MushafConstants.namaSurah] vs nomor surah 1-based.
  static String? namaSurahDariNomor(int surah) {
    if (surah < 1 || surah > MushafConstants.namaSurah.length) return null;
    return MushafConstants.namaSurah[surah - 1];
  }

  /// Format ringkas satu [QuranPageRange] untuk tampilan UI, mis.
  /// "Al-An'am 111-127" (satu surah) atau "Al-Anfal 40 - At-Taubah 5"
  /// (lintas surah). Dipakai rekap kertas & kartu posisi terakhir —
  /// satu fungsi format supaya konsisten di semua tempat yang
  /// menampilkan hasil lookup ini.
  static String formatSurahAyat(QuranPageRange range) {
    final namaAwal = namaSurahDariNomor(range.surahAwal) ?? '-';
    if (range.satuSurah) {
      return range.ayahAwal == range.ayahAkhir
          ? '$namaAwal ${range.ayahAwal}'
          : '$namaAwal ${range.ayahAwal}-${range.ayahAkhir}';
    }
    final namaAkhir = namaSurahDariNomor(range.surahAkhir) ?? '-';
    return '$namaAwal ${range.ayahAwal} - $namaAkhir ${range.ayahAkhir}';
  }

  // ---------------------------------------------------------------
  // API BARU — domain Juz/PageInfo.
  //
  // KONTRAK BERBEDA dari method lama di atas: method-method di bawah
  // ini BOLEH throw StateError kalau dipanggil sebelum [init] selesai
  // (lewat [_ensureLoaded]), TIDAK null-safe/empty-safe seperti
  // method lama (cariAyat, halamanDariSurahAyat, dst — yang TETAP
  // mengembalikan null/list-kosong dan TIDAK PERNAH throw, sesuai
  // kontrak aslinya, tidak diubah oleh penambahan ini).
  //
  // [juzBoundary]/[juzRangeBoundary] mendelegasikan ke
  // [MushafConstants] (canonical BOUNDARY source, sudah terverifikasi
  // 30/30 cocok dengan dataset granular — lihat test
  // 'boundary juz konsisten...'), BUKAN menghitung ulang dari
  // [_ayatUrutMushaf]/[_ayatPerHalaman] saat runtime — menghindari dua
  // sumber kebenaran untuk hal yang sama.
  // ---------------------------------------------------------------

  /// Throw [StateError] kalau service belum [isReady] — dipanggil di
  /// awal setiap method API BARU (domain Juz/PageInfo) di bawah ini.
  /// SENGAJA TIDAK dipasang di method API LAMA di atas (cariAyat, dst)
  /// supaya kontrak null-safe/empty-safe method lama tidak berubah.
  void _ensureLoaded() {
    if (!_initialized) {
      throw StateError(
        'QuranMappingService belum di-init(); panggil init() dulu '
        'sebelum memakai method domain Juz/PageInfo.',
      );
    }
  }

  /// Halaman awal & akhir (inklusif) yang dicakup [juz] (1-30), pada
  /// mushaf Madinah 604 halaman.
  ///
  /// Delegasi RINGAN ke [MushafConstants] (canonical boundary source),
  /// bukan hitung ulang dari dataset. Throw [StateError] kalau
  /// dipanggil sebelum [init] (lihat [_ensureLoaded]); throw
  /// [RangeError] kalau [juz] di luar 1-30 (bukan angka mushaf yang
  /// valid sama sekali, beda kelas error dari "belum di-init").
  ({int firstPage, int lastPage}) juzBoundary(int juz) {
    _ensureLoaded();
    if (juz < 1 || juz > MushafConstants.totalJuz) {
      throw RangeError.value(juz, 'juz', 'Harus di antara 1-30.');
    }
    final firstPage = MushafConstants.halamanAwalJuz(juz);
    final lastPage = juz < MushafConstants.totalJuz
        ? MushafConstants.halamanAwalJuz(juz + 1) - 1
        : MushafConstants.totalHalaman;
    return (firstPage: firstPage, lastPage: lastPage);
  }

  /// Halaman awal (dari [juzFrom]) & akhir (dari [juzTo]) yang
  /// mencakup RENTANG juz [juzFrom]..[juzTo] inklusif — kebutuhan
  /// nyata untuk murajaah/tasmi' lintas-juz (mis. Juz 5-7, Juz 28-30).
  ///
  /// Tetap delegasi ringan ke [MushafConstants] lewat [juzBoundary],
  /// TIDAK menghitung ulang dari dataset. Throw [StateError] kalau
  /// belum [init]; throw [ArgumentError] kalau [juzFrom] > [juzTo].
  ({int firstPage, int lastPage}) juzRangeBoundary(int juzFrom, int juzTo) {
    _ensureLoaded();
    if (juzFrom > juzTo) {
      throw ArgumentError(
        'juzRangeBoundary: juzFrom ($juzFrom) tidak boleh lebih besar '
        'dari juzTo ($juzTo).',
      );
    }
    final awal = juzBoundary(juzFrom);
    final akhir = juzBoundary(juzTo);
    return (firstPage: awal.firstPage, lastPage: akhir.lastPage);
  }

  /// True kalau [pageFrom]..[pageTo] (inklusif) seluruhnya berada di
  /// dalam rentang halaman yang dicakup juz [juzFrom]..[juzTo] — mis.
  /// dipakai validasi "apakah setoran murajaah Juz 5-7 ini benar-benar
  /// dalam batas halaman Juz 5-7 (82-141)".
  ///
  /// Throw [StateError] kalau belum [init] (lewat [juzRangeBoundary]).
  bool isPageRangeInsideJuzRange(
    int pageFrom,
    int pageTo,
    int juzFrom,
    int juzTo,
  ) {
    final batas = juzRangeBoundary(juzFrom, juzTo);
    return pageFrom >= batas.firstPage && pageTo <= batas.lastPage;
  }

  /// Halaman awal & akhir (inklusif) yang dicakup SATU [surah] (1-114)
  /// SECARA PENUH — padanan [juzBoundary] untuk cakupan Surah, dipakai
  /// jalur "Penuh" pada kombinasi Surah+Halaman (lihat [SetoranEntry.penuh],
  /// sekarang digeneralisasi berlaku juga untuk cakupan Surah, bukan
  /// cuma Juz seperti sebelumnya).
  ///
  /// Beda dari [juzBoundary] yang delegasi ke [MushafConstants] (data
  /// batas juz sudah dikurasi terpisah), method ini menghitung LANGSUNG
  /// dari dataset per-ayat ([_ayatUrutMushaf]) via [_offsetAwalSurah]:
  /// ayat pertama surah = elemen di offset awalnya, ayat terakhir =
  /// elemen tepat sebelum offset awal surah berikutnya (atau elemen
  /// terakhir dataset untuk surah 114/An-Nas, tidak ada surah 115).
  ///
  /// Throw [StateError] kalau belum [init]; throw [RangeError] kalau
  /// [surah] di luar 1-114 ATAU tidak ditemukan di dataset (offset
  /// null — seharusnya tidak terjadi untuk dataset yang valid/lengkap,
  /// tapi dijaga eksplisit alih-alih ditembus null sebagai out-of-range
  /// error yang membingungkan).
  ({int firstPage, int lastPage}) surahBoundary(int surah) {
    _ensureLoaded();
    if (surah < 1 || surah > MushafConstants.namaSurah.length) {
      throw RangeError.value(
        surah,
        'surah',
        'Harus di antara 1-${MushafConstants.namaSurah.length}.',
      );
    }
    final offsetAwal = _offsetAwalSurah[surah];
    if (offsetAwal == null) {
      throw RangeError.value(surah, 'surah', 'Surah tidak ditemukan di dataset.');
    }
    final firstPage = _ayatUrutMushaf[offsetAwal].page;

    // Cari offset awal surah BERIKUTNYA (surah dengan nomor lebih besar
    // yang ada di dataset — biasanya surah+1, tapi dicari eksplisit
    // alih-alih diasumsikan supaya tetap benar kalau suatu saat dataset
    // punya celah nomor surah). Kalau tidak ada (surah ini yang
    // terakhir di dataset, mis. 114/An-Nas), ayat terakhirnya adalah
    // elemen paling akhir di [_ayatUrutMushaf].
    var offsetAwalBerikutnya = _ayatUrutMushaf.length;
    for (var s = surah + 1; s <= MushafConstants.namaSurah.length; s++) {
      final o = _offsetAwalSurah[s];
      if (o != null) {
        offsetAwalBerikutnya = o;
        break;
      }
    }
    final lastPage = _ayatUrutMushaf[offsetAwalBerikutnya - 1].page;
    return (firstPage: firstPage, lastPage: lastPage);
  }

  /// Halaman awal (dari [surahFrom]) & akhir (dari [surahTo]) yang
  /// mencakup RENTANG surah [surahFrom]..[surahTo] inklusif SECARA
  /// PENUH — padanan [juzRangeBoundary] untuk cakupan Surah, dipakai
  /// jalur "Penuh" saat pencatat memilih rentang lintas-surah (mis.
  /// "An-Naba - An-Nas") dan menandainya penuh sekaligus.
  ///
  /// Throw [StateError] kalau belum [init]; throw [ArgumentError] kalau
  /// [surahFrom] > [surahTo].
  ({int firstPage, int lastPage}) surahRangeBoundary(
    int surahFrom,
    int surahTo,
  ) {
    _ensureLoaded();
    if (surahFrom > surahTo) {
      throw ArgumentError(
        'surahRangeBoundary: surahFrom ($surahFrom) tidak boleh lebih '
        'besar dari surahTo ($surahTo).',
      );
    }
    final awal = surahBoundary(surahFrom);
    final akhir = surahBoundary(surahTo);
    return (firstPage: awal.firstPage, lastPage: akhir.lastPage);
  }

  /// True kalau [pageFrom]..[pageTo] (inklusif) seluruhnya berada di
  /// dalam rentang halaman yang dicakup surah [surahFrom]..[surahTo] —
  /// padanan [isPageRangeInsideJuzRange] untuk cakupan Surah, dipakai
  /// validasi jalur Sebagian pada Surah+Halaman (lihat
  /// [SetoranRepository.catatSetoran]).
  ///
  /// Throw [StateError] kalau belum [init] (lewat [surahRangeBoundary]).
  bool isPageRangeInsideSurahRange(
    int pageFrom,
    int pageTo,
    int surahFrom,
    int surahTo,
  ) {
    final batas = surahRangeBoundary(surahFrom, surahTo);
    return pageFrom >= batas.firstPage && pageTo <= batas.lastPage;
  }

  /// Info lengkap SATU [page] (1-604): rentang surah:ayah yang
  /// termuat (bisa lintas beberapa surah, mis. halaman 604 memuat
  /// akhir Al-Ikhlas + Al-Falaq + An-Nas sekaligus) dan juz halaman
  /// itu.
  ///
  /// Memakai [QuranPageRange] yang sudah ada — cukup untuk
  /// merepresentasikan hasil ini (halamanAwal == halamanAkhir == page,
  /// juzAwal == juzAkhir karena SUDAH DIVERIFIKASI dari dataset: tidak
  /// ada halaman yang lintas 2 juz sekaligus, batas juz selalu jatuh
  /// tepat di batas halaman) — tidak perlu kelas baru.
  ///
  /// Throw [StateError] kalau belum [init]; throw [RangeError] kalau
  /// [page] di luar 1-604 (beda dari [surahAyatDariHalaman] versi API
  /// lama yang null-safe untuk kasus yang sama).
  QuranPageRange pageToInfo(int page) {
    _ensureLoaded();
    if (page < 1 || page > MushafConstants.totalHalaman) {
      throw RangeError.value(
        page,
        'page',
        'Harus di antara 1-${MushafConstants.totalHalaman}.',
      );
    }
    // Pakai method API LAMA secara internal — datanya sama, tinggal
    // ubah kontrak null ke throw sesuai aturan API baru.
    return surahAyatDariHalaman(page)!;
  }

  /// Sama seperti [pageToInfo] tapi untuk RENTANG halaman [from]..[to]
  /// inklusif — rentang surah:ayah bisa lintas-surah secara eksplisit
  /// (mis. halaman 49-50 -> "Al-Baqarah 283 - Ali 'Imran 9", diambil
  /// dari ayat PERTAMA halaman 49 s.d. ayat TERAKHIR halaman 50), dan
  /// [QuranPageRange.juzAwal]/[juzAkhir] bisa berbeda kalau rentang
  /// halamannya lintas batas juz (mis. halaman 20-22 lintas Juz 1 ->
  /// Juz 2) — beda dari [pageToInfo] yang selalu 1 juz karena hanya 1
  /// halaman.
  ///
  /// Throw [StateError] kalau belum [init]; throw [ArgumentError]
  /// kalau [from] > [to]; throw [RangeError] kalau salah satu ujung di
  /// luar 1-604.
  QuranPageRange pageRangeToInfo(int from, int to) {
    _ensureLoaded();
    if (from > to) {
      throw ArgumentError(
        'pageRangeToInfo: from ($from) tidak boleh lebih besar dari '
        'to ($to).',
      );
    }
    if (from < 1 || to > MushafConstants.totalHalaman) {
      throw RangeError(
        'pageRangeToInfo: rentang [$from, $to] harus di dalam '
        '1-${MushafConstants.totalHalaman}.',
      );
    }
    return surahAyatDariRentangHalaman(from, to)!;
  }
}
