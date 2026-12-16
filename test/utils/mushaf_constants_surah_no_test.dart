import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/utils/mushaf_constants.dart';

/// [MushafConstants] tidak menyentuh binding Flutter sama sekali (pure
/// Dart), jadi test di sini murni memakai `test()`/`group()` biasa dari
/// `flutter_test` (tanpa `testWidgets`) — mengikuti konvensi
/// `utils_test.dart` yang sudah ada di proyek ini. Fokus file ini: 3 fungsi
/// lookup nomor surah yang jadi satu sumber kebenaran bersama migrasi
/// v10->v11 (database.dart), `_SurahAutocompleteField`
/// (form_setoran_screen.dart), dan `SetoranRepository.catatSetoran` —
///
/// - [MushafConstants.cariNomorSurahExact]
/// - [MushafConstants.pisahRentangSurah]
/// - [MushafConstants.surahNoDariTeks]
///
/// Prinsip "tidak yakin -> NULL" yang didokumentasikan di
/// mushaf_constants.dart diverifikasi eksplisit di sini untuk kasus
/// ambigu/tidak dikenal, bukan cuma kasus jalur mulus.
void main() {
  group('cariNomorSurahExact — semua 114 surah', () {
    for (var i = 0; i < MushafConstants.namaSurah.length; i++) {
      final nomor = i + 1;
      final nama = MushafConstants.namaSurah[i];
      test('"$nama" -> $nomor (nama baku persis)', () {
        expect(MushafConstants.cariNomorSurahExact(nama), nomor);
      });
    }

    test('nomor surah pertama dan terakhir sesuai urutan mushaf', () {
      expect(MushafConstants.cariNomorSurahExact('Al-Fatihah'), 1);
      expect(MushafConstants.cariNomorSurahExact('An-Nas'), 114);
    });

    test('variasi spasi/strip/apostrof tetap cocok (via normalisasi)', () {
      expect(MushafConstants.cariNomorSurahExact('Al Baqarah'), 2);
      expect(MushafConstants.cariNomorSurahExact('AlBaqarah'), 2);
      expect(MushafConstants.cariNomorSurahExact("Ali 'Imran"), 3);
      expect(MushafConstants.cariNomorSurahExact('Ali Imran'), 3);
      expect(MushafConstants.cariNomorSurahExact('ali imran'), 3);
    });

    test('case-insensitive', () {
      expect(MushafConstants.cariNomorSurahExact('AL-BAQARAH'), 2);
      expect(MushafConstants.cariNomorSurahExact('al-baqarah'), 2);
    });

    test('alias ejaan informal dikenal lewat _aliasNamaSurah', () {
      expect(MushafConstants.cariNomorSurahExact('Al-Imran'), 3);
      expect(MushafConstants.cariNomorSurahExact('Al Imran'), 3);
      expect(MushafConstants.cariNomorSurahExact('Thaha'), 20);
      expect(MushafConstants.cariNomorSurahExact('Toha'), 20);
      expect(MushafConstants.cariNomorSurahExact('Ghafir'), 40);
      expect(MushafConstants.cariNomorSurahExact('Fusilat'), 41);
      expect(MushafConstants.cariNomorSurahExact('Fushilat'), 41);
    });

    test('nama tidak dikenal (typo/ngasal) -> null, bukan tebakan', () {
      expect(MushafConstants.cariNomorSurahExact('Al-Baqoroh'), isNull);
      expect(MushafConstants.cariNomorSurahExact('Surah Ngasal'), isNull);
      expect(MushafConstants.cariNomorSurahExact('xyz123'), isNull);
    });

    test('teks kosong atau hanya simbol -> null', () {
      expect(MushafConstants.cariNomorSurahExact(''), isNull);
      expect(MushafConstants.cariNomorSurahExact('   '), isNull);
      expect(MushafConstants.cariNomorSurahExact('---'), isNull);
    });

    test('substring nama surah lain TIDAK ikut cocok (exact match, '
        'bukan .contains())', () {
      // "an" tidak boleh cocok ke An-Nisa/An-Nur/dkk.
      expect(MushafConstants.cariNomorSurahExact('an'), isNull);
      // "al" tidak boleh cocok ke Al-Fatihah/Al-Baqarah/dkk.
      expect(MushafConstants.cariNomorSurahExact('al'), isNull);
    });
  });

  group('pisahRentangSurah', () {
    test('teks tanpa tanda rentang -> (kosong, seluruh teks)', () {
      final (sebelum, setelah) = MushafConstants.pisahRentangSurah(
        'Al-Baqarah',
      );
      expect(sebelum, isEmpty);
      expect(setelah, 'Al-Baqarah');
    });

    test('dash diapit spasi dikenali sebagai pemisah rentang', () {
      final (sebelum, setelah) = MushafConstants.pisahRentangSurah(
        'Al-Baqarah - Ali \'Imran',
      );
      // Catatan: lookahead `(?=\s)` pada rangeMarkerSurah adalah
      // zero-width — spasi SETELAH tanda rentang tidak ikut termakan
      // ke `sebelum`, melainkan tetap jadi bagian AWAL `setelah`.
      expect(sebelum, 'Al-Baqarah -');
      expect(setelah, ' Ali \'Imran');
    });

    test('dash TIDAK terpisah kalau dash itu memang bagian nama surah '
        '(mis. "Al-Baqarah" tunggal, tanpa spasi di sekitar strip '
        'internal)', () {
      final (sebelum, setelah) = MushafConstants.pisahRentangSurah(
        'At-Taubah',
      );
      expect(
        sebelum,
        isEmpty,
        reason:
            'Strip internal "At-Taubah" tidak boleh dikira tanda rentang '
            'karena tidak diapit spasi di kedua sisi.',
      );
      expect(setelah, 'At-Taubah');
    });

    test('kata penghubung "s.d." dikenali sebagai tanda rentang', () {
      final (sebelum, setelah) = MushafConstants.pisahRentangSurah(
        'Al-Anfal s.d. At-Taubah',
      );
      expect(sebelum, 'Al-Anfal s.d.');
      expect(setelah, ' At-Taubah');
    });

    test('kata penghubung "sampai" dan "hingga" dikenali', () {
      final (sebelum1, setelah1) = MushafConstants.pisahRentangSurah(
        'Al-Anfal sampai At-Taubah',
      );
      expect(sebelum1, 'Al-Anfal sampai');
      expect(setelah1, ' At-Taubah');

      final (sebelum2, setelah2) = MushafConstants.pisahRentangSurah(
        'Al-Anfal hingga At-Taubah',
      );
      expect(sebelum2, 'Al-Anfal hingga');
      expect(setelah2, ' At-Taubah');
    });

    test('memisah pada kemunculan TERAKHIR dari tanda rentang', () {
      // Skenario tidak lazim (dua tanda rentang dalam satu teks), tapi
      // fungsi harus tetap deterministik: ambil kemunculan terakhir.
      final (sebelum, setelah) = MushafConstants.pisahRentangSurah(
        'Al-Anfal - At-Taubah - Yunus',
      );
      expect(sebelum, 'Al-Anfal - At-Taubah -');
      expect(setelah, ' Yunus');
    });

    test('dash tanpa spasi sama sekali di sekitarnya (dua surah nempel) '
        'tidak terdeteksi sebagai rentang — gagal-diam sesuai desain', () {
      final (sebelum, setelah) = MushafConstants.pisahRentangSurah(
        'Al-Anfal-At-Taubah',
      );
      expect(sebelum, isEmpty);
      expect(setelah, 'Al-Anfal-At-Taubah');
    });

    // Regresi bug: pola lama untuk singkatan "s.d." (`s\.?d\.?` tanpa
    // word-boundary) cocok dengan huruf "s" diikuti langsung "d" di
    // MANA SAJA, termasuk di tengah nama surah. Nama surah "Sad" (QS.
    // 38) memicu ini secara nyata — begitu pencatat mengetik rentang
    // lintas-surah "As-Saffat - Sad", regex lama salah mendeteksi "sd"
    // di dalam "Sad" sebagai tanda rentang baru, memecah teks di
    // tengah nama surah kedua yang sedang diketik dan menyebabkan saran
    // autocomplete salah/hilang. Fix: pola "s.d." sekarang WAJIB
    // diapit word-boundary (didahului awal-string/spasi, diikuti
    // spasi/akhir-string) — lihat rangeMarkerSurah.
    test('nama surah "Sad" di posisi surah kedua TIDAK memicu deteksi '
        'rentang palsu dari singkatan "s.d." (regresi bug autocomplete)',
        () {
      final (sebelum, setelah) = MushafConstants.pisahRentangSurah(
        'As-Saffat - Sad',
      );
      expect(
        sebelum,
        'As-Saffat -',
        reason:
            'Tanda rentang yang benar (dash diapit spasi) tetap harus '
            'terdeteksi di posisi yang sama seperti sebelumnya.',
      );
      expect(
        setelah,
        ' Sad',
        reason:
            'Nama surah "Sad" harus tetap UTUH di bagian "setelah" — '
            'tidak boleh terpotong oleh false-positive deteksi "s.d." '
            'di dalam kata "Sad" itu sendiri.',
      );
    });

    test('surah "Sad" tunggal (field baru diketik, belum ada rentang) '
        'tidak salah terdeteksi sebagai memiliki tanda rentang', () {
      final (sebelum, setelah) = MushafConstants.pisahRentangSurah('Sad');
      expect(sebelum, isEmpty);
      expect(setelah, 'Sad');
    });

    test('singkatan "s.d." tanpa titik ("sd") tetap terdeteksi sebagai '
        'tanda rentang selama berdiri sebagai token terpisah (diapit '
        'spasi), bukan menempel ke huruf lain', () {
      final (sebelum, setelah) = MushafConstants.pisahRentangSurah(
        'Al-Anfal sd At-Taubah',
      );
      expect(sebelum, 'Al-Anfal sd');
      expect(setelah, ' At-Taubah');
    });
  });

  group('surahNoDariTeks', () {
    test('satu surah baku, tanpa rentang', () {
      final (dari, sampai) = MushafConstants.surahNoDariTeks('Al-Baqarah');
      expect(dari, 2);
      expect(sampai, isNull);
    });

    test('rentang dua surah dengan dash', () {
      final (dari, sampai) = MushafConstants.surahNoDariTeks(
        'Al-Anfal - At-Taubah',
      );
      expect(dari, 8);
      expect(sampai, 9);
    });

    test('rentang dua surah dengan kata "sampai"', () {
      final (dari, sampai) = MushafConstants.surahNoDariTeks(
        'Yunus sampai Yusuf',
      );
      expect(dari, 10);
      expect(sampai, 12);
    });

    test('rentang dengan alias ejaan informal di kedua sisi', () {
      final (dari, sampai) = MushafConstants.surahNoDariTeks(
        'Al-Imran - Thaha',
      );
      expect(dari, 3);
      expect(sampai, 20);
    });

    test('surah pertama pada rentang tidak dikenal -> (null, null), '
        'bukan (null, sampai)', () {
      final (dari, sampai) = MushafConstants.surahNoDariTeks(
        'Surah Ngasal - At-Taubah',
      );
      expect(dari, isNull);
      expect(sampai, isNull);
    });

    test('surah pertama dikenal tapi surah kedua tidak dikenal -> '
        'dari terisi, sampai null (bukan ikut null-kan dari)', () {
      final (dari, sampai) = MushafConstants.surahNoDariTeks(
        'Al-Anfal - Surah Ngasal',
      );
      expect(dari, 8);
      expect(sampai, isNull);
    });

    test('teks kosong -> (null, null)', () {
      final (dari, sampai) = MushafConstants.surahNoDariTeks('');
      expect(dari, isNull);
      expect(sampai, isNull);
    });

    test('satu surah dengan strip internal (bukan rentang) tetap '
        'cocok exact ke surah itu sendiri', () {
      final (dari, sampai) = MushafConstants.surahNoDariTeks('At-Taubah');
      expect(dari, 9);
      expect(sampai, isNull);
    });

    test('rentang di mana surah dari == surah sampai (jarang, tapi '
        'harus tetap konsisten): sampai tetap terisi apa adanya, '
        'BUKAN dipaksa null', () {
      final (dari, sampai) = MushafConstants.surahNoDariTeks(
        'Al-Baqarah - Al-Baqarah',
      );
      expect(dari, 2);
      expect(sampai, 2);
    });
  });
}
