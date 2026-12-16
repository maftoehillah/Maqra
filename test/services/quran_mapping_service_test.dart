import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/services/quran_mapping_service.dart';
import 'package:maqra/utils/mushaf_constants.dart';

/// Test [QuranMappingService] lewat `testWidgets`, BUKAN `test()` biasa
/// — `init()` memanggil `rootBundle.loadString` yang butuh binding aset
/// Flutter nyata (path `assets/quran/quran_pages.json` dideklarasikan di
/// pubspec.yaml), dan `flutter_test` hanya menyediakan akses `rootBundle`
/// yang benar-benar terisi di dalam `testWidgets` (lewat
/// `TestWidgetsFlutterBinding`) — sama seperti pola yang sudah dipakai
/// `widget_test.dart` di proyek ini untuk memuat aset lain (logo/icon).
/// Tidak ada widget yang benar-benar di-`pumpWidget` di sini karena
/// service ini murni logic (bukan widget) — `testWidgets` dipakai
/// semata-mata untuk binding-nya, bukan untuk merender apa pun.
///
/// PERFORMA: `init()` membaca + decode + sort 6236 baris JSON
/// (~186KB) dari asset setiap kali dipanggil pada instance BARU.
/// Supaya suite ini tidak memparsing ulang file yang sama puluhan
/// kali (lambat, terutama di Windows), SATU instance [sharedService]
/// di-`init()` sekali lewat `setUpAll` dan dipakai bersama oleh semua
/// test yang hanya butuh service yang sudah `isReady` — aman karena
/// [QuranMappingService] murni read-only setelah `init()` selesai
/// (di-cache di memori, tidak ada state yang berubah antar pemanggilan
/// method lookup). Test yang menguji state SEBELUM init() (instance
/// baru belum di-init) tetap membuat instance baru sendiri tanpa
/// memanggil init() fisik lagi — cukup untuk membuktikan isReady
/// mulai dari false. Test yang menguji PERILAKU init() KEDUA (no-op)
/// justru sengaja memakai [sharedService] yang sudah ready, BUKAN
/// instance baru — supaya tidak pernah memanggil `rootBundle.loadString`
/// dua kali untuk asset path yang sama dalam satu test run (lihat
/// catatan flutter/flutter#96123 di grup 'lifecycle' di bawah).
///
/// Nilai harapan di bawah adalah fakta mushaf Madinah 604 halaman yang
/// sudah dikonfirmasi terhadap isi `assets/quran/quran_pages.json`
/// (6236 baris, satu baris per ayat) — BUKAN angka rata-rata/estimasi:
/// - Al-Fatihah (surah 1) seluruhnya (7 ayat) ada di halaman 1, juz 1.
/// - Al-Baqarah (surah 2) ayat 1 adalah ayat pertama di halaman 2.
/// - Batas Juz 1 -> Juz 2 jatuh di antara 2:141 (juz 1, hal. 21) dan
///   2:142 (juz 2, hal. 22) — konsisten dengan
///   `MushafConstants._halamanAwalJuz` (Juz 1 = hal. 1-21).
/// - An-Nas (surah 114) ayat 6 adalah ayat TERAKHIR mushaf, di halaman
///   604, juz 30.
/// - Halaman 604 memuat AKHIR 3 surah pendek berturutan: Al-Ikhlas
///   (112, 4 ayat), Al-Falaq (113, 5 ayat), An-Nas (114, 6 ayat) —
///   satu halaman lintas 3 surah sekaligus, kasus baik untuk
///   [QuranPageRange.satuSurah] == false.
void main() {
  final sharedService = QuranMappingService();

  setUpAll(() async {
    // WAJIB dipanggil di sini, SEBELUM `sharedService.init()` —
    // `init()` butuh `rootBundle` yang nyata (lewat
    // `TestWidgetsFlutterBinding`), dan binding itu TIDAK otomatis
    // terpasang saat `setUpAll` berjalan (baru terpasang saat
    // `testWidgets` pertama benar-benar dieksekusi). Tanpa baris ini,
    // `rootBundle.loadString` di `setUpAll` berjalan sebelum binding
    // siap dan efeknya "menempel" (loading sangat lama) di test
    // `testWidgets` pertama yang jalan, bukan di `setUpAll` itu
    // sendiri — kelihatan seperti test itu yang lambat, padahal bukan.
    TestWidgetsFlutterBinding.ensureInitialized();
    await sharedService.init();
  });

  group('QuranMappingService.init — lifecycle', () {
    // 3 test di grup ini SENGAJA tidak memakai [sharedService] untuk
    // BAGIAN STATE-nya (instance baru yang belum di-init) — tapi juga
    // SENGAJA TIDAK memanggil `service.init()` fisik lagi.
    //
    // CATATAN PENTING kenapa tidak ada init() kedua di sini lagi:
    // `rootBundle` (dipakai `QuranMappingService.init`) adalah
    // `CachingAssetBundle` dengan cache STRING dan cache BINARY yang
    // terpisah. `rootBundle.evict(path)` hanya membersihkan cache
    // string-nya, bukan cache binary — jadi panggilan `loadString`
    // kedua pada path yang sama (setelah [sharedService] sudah memuat
    // path itu duluan di `setUpAll`) bisa menunggu Future lama yang
    // orphaned dan HANG SELAMANYA. Ini bug/limitasi resmi Flutter
    // sendiri (lihat flutter/flutter#96123), dan terbukti reproducible
    // di suite ini (evict() saja tidak cukup mencegahnya secara
    // deterministik). Test "isReady false sebelum init" di bawah
    // sengaja HANYA menguji state sebelum init() dipanggil — tidak
    // pernah benar-benar memanggil init() fisik lagi, supaya tidak
    // pernah menyentuh rootBundle.loadString untuk path yang sama.
    testWidgets('isReady false sebelum instance baru di-init', (
      tester,
    ) async {
      final service = QuranMappingService();
      expect(
        service.isReady,
        isFalse,
        reason:
            'Instance baru harus mulai dari isReady == false. Bukti '
            'bahwa init() benar-benar membuat isReady == true dicek '
            'lewat sharedService di setUpAll (dipanggil sekali per '
            'suite ini), bukan di sini — supaya tidak perlu memanggil '
            'rootBundle.loadString untuk path yang sama dua kali.',
      );
    });

    testWidgets(
      'method lookup mengembalikan null/kosong (bukan throw) sebelum '
      'init dipanggil',
      (tester) async {
        final service = QuranMappingService();

        expect(service.cariAyat(1, 1), isNull);
        expect(service.halamanDariSurahAyat(1, 1), isNull);
        expect(service.juzDariSurahAyat(1, 1), isNull);
        expect(service.ayatDiHalaman(1), isEmpty);
        expect(service.surahAyatDariHalaman(1), isNull);
        expect(service.surahAyatDariRentangHalaman(1, 2), isNull);
        expect(
          service.halamanDariRentangSurahAyat(
            surahDari: 1,
            ayahDari: 1,
            surahSampai: 1,
            ayahSampai: 7,
          ),
          isNull,
        );
      },
    );

    testWidgets(
      'panggilan init() kedua adalah no-op (tidak reload/berubah '
      'perilaku)',
      (tester) async {
        // Pakai [sharedService] yang SUDAH isReady (dari setUpAll) —
        // yang mau dibuktikan cuma "init() pada instance yang sudah
        // ready tidak throw/berubah perilaku", bukan "asset benar-
        // benar dibaca ulang". Karena `_initialized` sudah true,
        // `QuranMappingService.init()` return awal (lihat baris
        // `if (_initialized) return;` di kode servicenya) — TIDAK
        // pernah menyentuh rootBundle.loadString lagi, jadi aman dari
        // bug cache flutter/flutter#96123 (lihat catatan di atas).
        expect(sharedService.isReady, isTrue);

        await sharedService.init();
        expect(sharedService.isReady, isTrue);
        expect(sharedService.halamanDariSurahAyat(1, 1), 1);
      },
    );
  });

  group('cariAyat / halamanDariSurahAyat / juzDariSurahAyat', () {
    testWidgets('ayat pertama mushaf (Al-Fatihah 1:1) -> halaman 1, juz 1', (
      tester,
    ) async {
      final ayat = sharedService.cariAyat(1, 1);
      expect(ayat, isNotNull);
      expect(ayat!.surah, 1);
      expect(ayat.ayah, 1);
      expect(ayat.juz, 1);
      expect(ayat.page, 1);

      expect(sharedService.halamanDariSurahAyat(1, 1), 1);
      expect(sharedService.juzDariSurahAyat(1, 1), 1);
    });

    testWidgets(
      'ayat terakhir mushaf (An-Nas 114:6) -> halaman 604, juz 30',
      (tester) async {
        final ayat = sharedService.cariAyat(114, 6);
        expect(ayat, isNotNull);
        expect(ayat!.page, 604);
        expect(ayat.juz, 30);

        expect(sharedService.halamanDariSurahAyat(114, 6), 604);
        expect(sharedService.juzDariSurahAyat(114, 6), 30);
      },
    );

    testWidgets(
      'Al-Baqarah 2:1 (ayat pertama setelah Al-Fatihah) -> halaman 2',
      (tester) async {
        expect(sharedService.halamanDariSurahAyat(2, 1), 2);
      },
    );

    testWidgets(
      'batas Juz 1 -> Juz 2 jatuh persis di 2:141 (juz 1) vs 2:142 '
      '(juz 2), bukan pembagian halaman rata',
      (tester) async {
        expect(sharedService.juzDariSurahAyat(2, 141), 1);
        expect(sharedService.juzDariSurahAyat(2, 142), 2);
        expect(sharedService.halamanDariSurahAyat(2, 141), 21);
        expect(sharedService.halamanDariSurahAyat(2, 142), 22);
      },
    );

    testWidgets(
      'surah/ayah di luar jangkauan mushaf -> null, bukan throw',
      (tester) async {
        expect(
          sharedService.cariAyat(115, 1),
          isNull,
          reason: 'surah 115 tidak ada',
        );
        expect(
          sharedService.cariAyat(1, 8),
          isNull,
          reason: 'Al-Fatihah cuma 7 ayat, ayat ke-8 tidak ada',
        );
        expect(sharedService.halamanDariSurahAyat(0, 1), isNull);
        expect(sharedService.juzDariSurahAyat(115, 1), isNull);
      },
    );
  });

  group('ayatDiHalaman / surahAyatDariHalaman', () {
    testWidgets(
      'halaman 1 memuat persis 7 ayat (seluruh Al-Fatihah), terurut',
      (tester) async {
        final ayat = sharedService.ayatDiHalaman(1);
        expect(ayat, hasLength(7));
        expect(ayat.first.surah, 1);
        expect(ayat.first.ayah, 1);
        expect(ayat.last.surah, 1);
        expect(ayat.last.ayah, 7);
      },
    );

    testWidgets(
      'halaman di luar 1-604 mengembalikan list kosong, bukan null/throw',
      (tester) async {
        expect(sharedService.ayatDiHalaman(0), isEmpty);
        expect(sharedService.ayatDiHalaman(605), isEmpty);
      },
    );

    testWidgets(
      'surahAyatDariHalaman(1): satu surah penuh (Al-Fatihah) -> '
      'satuSurah true, ayat awal 1 ayat akhir 7',
      (tester) async {
        final range = sharedService.surahAyatDariHalaman(1);
        expect(range, isNotNull);
        expect(range!.surahAwal, 1);
        expect(range.ayahAwal, 1);
        expect(range.surahAkhir, 1);
        expect(range.ayahAkhir, 7);
        expect(range.satuSurah, isTrue);
        expect(range.satuJuz, isTrue);
      },
    );

    testWidgets(
      'surahAyatDariHalaman(604): lintas 3 surah pendek (Al-Ikhlas, '
      'Al-Falaq, An-Nas) -> satuSurah false, awal dari Al-Ikhlas '
      'akhir di An-Nas',
      (tester) async {
        final range = sharedService.surahAyatDariHalaman(604);
        expect(range, isNotNull);
        expect(range!.surahAwal, 112, reason: 'Al-Ikhlas');
        expect(range.ayahAwal, 1);
        expect(range.surahAkhir, 114, reason: 'An-Nas');
        expect(range.ayahAkhir, 6);
        expect(
          range.satuSurah,
          isFalse,
          reason: 'Halaman ini memuat 3 surah berbeda, bukan 1.',
        );
        expect(range.satuJuz, isTrue, reason: 'Ketiganya sama-sama Juz 30.');
      },
    );

    testWidgets(
      'halaman di luar 1-604 -> null (bukan range kosong/default)',
      (tester) async {
        expect(sharedService.surahAyatDariHalaman(0), isNull);
        expect(sharedService.surahAyatDariHalaman(605), isNull);
      },
    );
  });

  group('surahAyatDariRentangHalaman', () {
    testWidgets(
      'rentang halaman 20-22 (lintas batas Juz 1/2): ayat awal dari '
      'halaman 20, ayat akhir dari halaman 22, satuJuz false',
      (tester) async {
        final range = sharedService.surahAyatDariRentangHalaman(20, 22);
        expect(range, isNotNull);
        expect(range!.halamanAwal, 20);
        expect(range.halamanAkhir, 22);
        expect(range.surahAwal, 2);
        expect(range.ayahAwal, 127, reason: 'Ayat pertama pada halaman 20.');
        expect(range.surahAkhir, 2);
        expect(range.ayahAkhir, 145, reason: 'Ayat terakhir pada halaman 22.');
        expect(range.juzAwal, 1);
        expect(range.juzAkhir, 2);
        expect(range.satuJuz, isFalse);
      },
    );

    testWidgets(
      'rentang 1 halaman saja (dari == sampai) -> sama dengan '
      'surahAyatDariHalaman untuk halaman itu',
      (tester) async {
        final rentang = sharedService.surahAyatDariRentangHalaman(1, 1);
        final tunggal = sharedService.surahAyatDariHalaman(1);

        expect(rentang, isNotNull);
        expect(rentang!.surahAwal, tunggal!.surahAwal);
        expect(rentang.ayahAwal, tunggal.ayahAwal);
        expect(rentang.surahAkhir, tunggal.surahAkhir);
        expect(rentang.ayahAkhir, tunggal.ayahAkhir);
      },
    );

    testWidgets(
      'halamanDari > halamanSampai -> null, tidak dibalik otomatis',
      (tester) async {
        expect(sharedService.surahAyatDariRentangHalaman(22, 20), isNull);
      },
    );

    testWidgets(
      'salah satu ujung halaman di luar 1-604 -> null',
      (tester) async {
        expect(sharedService.surahAyatDariRentangHalaman(600, 605), isNull);
        expect(sharedService.surahAyatDariRentangHalaman(0, 5), isNull);
      },
    );
  });

  group('halamanDariRentangSurahAyat', () {
    testWidgets(
      'seluruh Al-Fatihah (1:1 - 1:7) -> halaman awal=akhir=1, '
      'juz awal=akhir=1',
      (tester) async {
        final hasil = sharedService.halamanDariRentangSurahAyat(
          surahDari: 1,
          ayahDari: 1,
          surahSampai: 1,
          ayahSampai: 7,
        );

        expect(hasil, isNotNull);
        expect(hasil!.halamanAwal, 1);
        expect(hasil.halamanAkhir, 1);
        expect(hasil.juzAwal, 1);
        expect(hasil.juzAkhir, 1);
      },
    );

    testWidgets(
      'rentang lintas Juz 1 ke Juz 2 (2:141 - 2:142) -> halaman 21 '
      'ke 22, juz 1 ke 2',
      (tester) async {
        final hasil = sharedService.halamanDariRentangSurahAyat(
          surahDari: 2,
          ayahDari: 141,
          surahSampai: 2,
          ayahSampai: 142,
        );

        expect(hasil, isNotNull);
        expect(hasil!.halamanAwal, 21);
        expect(hasil.halamanAkhir, 22);
        expect(hasil.juzAwal, 1);
        expect(hasil.juzAkhir, 2);
      },
    );

    testWidgets(
      'salah satu ujung ayat tidak ditemukan (surah/ayah tidak valid) '
      '-> null',
      (tester) async {
        expect(
          sharedService.halamanDariRentangSurahAyat(
            surahDari: 1,
            ayahDari: 1,
            surahSampai: 1,
            ayahSampai: 8, // Al-Fatihah cuma 7 ayat
          ),
          isNull,
        );
        expect(
          sharedService.halamanDariRentangSurahAyat(
            surahDari: 115,
            ayahDari: 1,
            surahSampai: 1,
            ayahSampai: 7,
          ),
          isNull,
        );
      },
    );
  });

  group('namaSurahDariNomor / formatSurahAyat (static helpers)', () {
    testWidgets('namaSurahDariNomor mengembalikan nama sesuai MushafConstants', (
      tester,
    ) async {
      expect(QuranMappingService.namaSurahDariNomor(1), 'Al-Fatihah');
      expect(QuranMappingService.namaSurahDariNomor(114), 'An-Nas');
    });

    testWidgets(
      'namaSurahDariNomor di luar jangkauan (0 atau >114) -> null',
      (tester) async {
        expect(QuranMappingService.namaSurahDariNomor(0), isNull);
        expect(QuranMappingService.namaSurahDariNomor(115), isNull);
      },
    );

    testWidgets(
      'formatSurahAyat: satu surah, satu ayat -> "Nama X" tanpa rentang',
      (tester) async {
        final rangeTujuhAyat = sharedService.surahAyatDariRentangHalaman(
          1,
          1,
        )!;
        expect(
          QuranMappingService.formatSurahAyat(rangeTujuhAyat),
          'Al-Fatihah 1-7',
          reason: 'Rentang >1 ayat dalam 1 surah pakai format "Nama X-Y".',
        );

        // Bangun range 1 ayat manual via cariAyat untuk uji format
        // "Nama X" (tanpa dash rentang ayat) — QuranMappingService
        // sendiri tidak punya method lookup 1-ayat yang mengembalikan
        // QuranPageRange langsung.
        final ayat = sharedService.cariAyat(1, 1)!;
        final rangeSatuAyat = QuranPageRange(
          halamanAwal: ayat.page,
          halamanAkhir: ayat.page,
          surahAwal: ayat.surah,
          ayahAwal: ayat.ayah,
          surahAkhir: ayat.surah,
          ayahAkhir: ayat.ayah,
          juzAwal: ayat.juz,
          juzAkhir: ayat.juz,
        );
        expect(
          QuranMappingService.formatSurahAyat(rangeSatuAyat),
          'Al-Fatihah 1',
        );
      },
    );

    testWidgets(
      'formatSurahAyat: rentang lintas surah -> "Nama Awal X - Nama '
      'Akhir Y"',
      (tester) async {
        final range = sharedService.surahAyatDariHalaman(604)!;
        expect(
          QuranMappingService.formatSurahAyat(range),
          "Al-Ikhlas 1 - An-Nas 6",
        );
      },
    );
  });

  // -----------------------------------------------------------------
  // API BARU — domain Juz/PageInfo (juzBoundary, juzRangeBoundary,
  // isPageRangeInsideJuzRange, pageToInfo, pageRangeToInfo).
  //
  // Kontraknya BEDA dari API lama di atas: method-method ini BOLEH
  // throw StateError kalau dipanggil sebelum init(). Grup terakhir
  // ('kontrak API baru sebelum init') membuktikan pemisahan itu.
  // -----------------------------------------------------------------

  group('boundary juz konsisten antara dataset granular dan MushafConstants', () {
    testWidgets(
      'untuk juz 1-30, firstPage/lastPage hasil hitung dari '
      'quran_pages.json (lewat sharedService) HARUS sama persis '
      'dengan MushafConstants — PALING PENTING: test ini menangkap '
      'ketidakcocokan sebelum jadi bug produksi',
      (tester) async {
        for (var juz = 1; juz <= MushafConstants.totalJuz; juz++) {
          // Hitung firstPage/lastPage LANGSUNG dari dataset granular,
          // TANPA lewat juzBoundary() (yang justru mendelegasikan ke
          // MushafConstants) — supaya perbandingan ini independen dari
          // implementasi yang sedang diuji.
          int? firstPageDataset;
          int? lastPageDataset;
          for (var halaman = 1; halaman <= MushafConstants.totalHalaman; halaman++) {
            final ayat = sharedService.ayatDiHalaman(halaman);
            if (ayat.isEmpty) continue;
            if (ayat.any((a) => a.juz == juz)) {
              firstPageDataset ??= halaman;
              lastPageDataset = halaman;
            }
          }

          expect(
            firstPageDataset,
            isNotNull,
            reason: 'Juz $juz harus punya minimal 1 halaman di dataset.',
          );

          final batasConstants = sharedService.juzBoundary(juz);
          expect(
            batasConstants.firstPage,
            firstPageDataset,
            reason:
                'Juz $juz: firstPage MushafConstants harus sama dengan '
                'halaman pertama juz itu di quran_pages.json.',
          );
          expect(
            batasConstants.lastPage,
            lastPageDataset,
            reason:
                'Juz $juz: lastPage MushafConstants harus sama dengan '
                'halaman terakhir juz itu di quran_pages.json.',
          );
        }
      },
    );
  });

  group('checkDuplicateAyat — deteksi duplikasi surah:ayah', () {
    test('fixture tanpa duplikasi -> tidak throw', () {
      final fixture = [
        const QuranAyah(surah: 1, ayah: 1, juz: 1, page: 1),
        const QuranAyah(surah: 1, ayah: 2, juz: 1, page: 1),
        const QuranAyah(surah: 2, ayah: 1, juz: 1, page: 2),
      ];
      expect(() => checkDuplicateAyat(fixture), returnsNormally);
    });

    test(
      'fixture dengan 2 entri surah:ayah sama persis -> throw StateError '
      'yang menyebutkan surah/ayah duplikat',
      () {
        final fixture = [
          const QuranAyah(surah: 1, ayah: 1, juz: 1, page: 1),
          const QuranAyah(surah: 2, ayah: 5, juz: 1, page: 2),
          // Duplikat: surah 2, ayah 5 muncul lagi (page beda pun tetap
          // dianggap duplikat karena kunci deteksi adalah surah+ayah).
          const QuranAyah(surah: 2, ayah: 5, juz: 1, page: 3),
        ];
        expect(
          () => checkDuplicateAyat(fixture),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              allOf(contains('2'), contains('5')),
            ),
          ),
        );
      },
    );
  });

  group('juzBoundary', () {
    testWidgets('Juz 1 -> halaman 1-21 (21 halaman)', (tester) async {
      final batas = sharedService.juzBoundary(1);
      expect(batas.firstPage, 1);
      expect(batas.lastPage, 21);
    });

    testWidgets('Juz 30 -> halaman 582-604 (23 halaman)', (tester) async {
      final batas = sharedService.juzBoundary(30);
      expect(batas.firstPage, 582);
      expect(batas.lastPage, 604);
    });

    testWidgets('Juz 2 (kasus tengah biasa) -> halaman 22-41', (
      tester,
    ) async {
      final batas = sharedService.juzBoundary(2);
      expect(batas.firstPage, 22);
      expect(batas.lastPage, 41);
    });

    testWidgets('juz di luar 1-30 -> throw RangeError', (tester) async {
      expect(() => sharedService.juzBoundary(0), throwsRangeError);
      expect(() => sharedService.juzBoundary(31), throwsRangeError);
    });
  });

  group('juzRangeBoundary', () {
    testWidgets(
      'Juz 5-7 -> firstPage dari Juz 5 (82), lastPage dari Juz 7 (141)',
      (tester) async {
        final batas = sharedService.juzRangeBoundary(5, 7);
        expect(batas.firstPage, 82);
        expect(batas.lastPage, 141);
      },
    );

    testWidgets(
      'Juz 28-30 (rentang menyentuh akhir mushaf) -> 542-604',
      (tester) async {
        final batas = sharedService.juzRangeBoundary(28, 30);
        expect(batas.firstPage, 542);
        expect(batas.lastPage, 604);
      },
    );

    testWidgets(
      'juzFrom == juzTo (rentang 1 juz) -> sama dengan juzBoundary juz itu',
      (tester) async {
        final rentang = sharedService.juzRangeBoundary(5, 5);
        final tunggal = sharedService.juzBoundary(5);
        expect(rentang.firstPage, tunggal.firstPage);
        expect(rentang.lastPage, tunggal.lastPage);
      },
    );

    testWidgets('juzFrom > juzTo -> throw ArgumentError', (tester) async {
      expect(
        () => sharedService.juzRangeBoundary(7, 5),
        throwsArgumentError,
      );
    });
  });

  group('isPageRangeInsideJuzRange', () {
    // Juz 5-7 boundary = 82-141 (lihat grup juzRangeBoundary).
    testWidgets('halaman 90-135 (di dalam 82-141) -> true', (tester) async {
      expect(
        sharedService.isPageRangeInsideJuzRange(90, 135, 5, 7),
        isTrue,
      );
    });

    testWidgets(
      'halaman 70-135 (melewati batas BAWAH 82) -> false',
      (tester) async {
        expect(
          sharedService.isPageRangeInsideJuzRange(70, 135, 5, 7),
          isFalse,
        );
      },
    );

    testWidgets(
      'halaman 90-150 (melewati batas ATAS 141) -> false',
      (tester) async {
        expect(
          sharedService.isPageRangeInsideJuzRange(90, 150, 5, 7),
          isFalse,
        );
      },
    );

    testWidgets(
      'rentang persis sama dengan boundary (82-141) -> true',
      (tester) async {
        expect(
          sharedService.isPageRangeInsideJuzRange(82, 141, 5, 7),
          isTrue,
        );
      },
    );
  });

  // Grup PARALEL dengan juzBoundary/juzRangeBoundary/
  // isPageRangeInsideJuzRange di atas — menguji padanannya untuk
  // cakupan Surah (dipakai jalur Penuh yang digeneralisasi dari
  // sebelumnya khusus Juz, lihat SetoranRepository.catatSetoran).
  group('surahBoundary', () {
    testWidgets(
      'Al-Fatihah (surah 1) -> firstPage 1 (surah pertama mushaf '
      'SELALU mulai di halaman 1)',
      (tester) async {
        final batas = sharedService.surahBoundary(1);
        expect(batas.firstPage, 1);
      },
    );

    testWidgets(
      'An-Nas (surah 114, surah TERAKHIR mushaf) -> lastPage 604 '
      '(akhir mushaf 604 halaman)',
      (tester) async {
        final batas = sharedService.surahBoundary(114);
        expect(batas.lastPage, 604);
      },
    );

    testWidgets(
      'surah berurutan: lastPage surah N + 1 == firstPage surah N+1 '
      '(tidak ada celah/tumpang tindih di batas antar-surah)',
      (tester) async {
        // Diuji untuk beberapa pasangan surah berurutan sebagai sampel
        // (bukan seluruh 114 surah) — cukup untuk menangkap regresi
        // pada logic offsetAwalBerikutnya tanpa membuat test terlalu
        // lambat.
        for (final n in [1, 2, 17, 18, 77, 78, 113, 114 - 1]) {
          final batasIni = sharedService.surahBoundary(n);
          final batasBerikutnya = sharedService.surahBoundary(n + 1);
          expect(
            batasBerikutnya.firstPage,
            anyOf(
              equals(batasIni.lastPage),
              equals(batasIni.lastPage + 1),
            ),
            reason:
                'Surah $n dan ${n + 1}: firstPage surah berikutnya '
                'harus sama dengan ATAU tepat setelah lastPage surah '
                'ini (dua surah boleh berbagi 1 halaman yang sama, '
                'tapi tidak boleh ada celah).',
          );
        }
      },
    );

    testWidgets('surah di luar 1-114 -> throw RangeError', (tester) async {
      expect(() => sharedService.surahBoundary(0), throwsRangeError);
      expect(() => sharedService.surahBoundary(115), throwsRangeError);
    });
  });

  group('surahRangeBoundary', () {
    testWidgets(
      'surahFrom == surahTo (rentang 1 surah) -> sama dengan '
      'surahBoundary surah itu',
      (tester) async {
        final rentang = sharedService.surahRangeBoundary(18, 18);
        final tunggal = sharedService.surahBoundary(18);
        expect(rentang.firstPage, tunggal.firstPage);
        expect(rentang.lastPage, tunggal.lastPage);
      },
    );

    testWidgets(
      'rentang lintas-surah (An-Naba 78 - An-Nas 114): firstPage dari '
      'surah 78, lastPage dari surah 114 (akhir mushaf)',
      (tester) async {
        final batas = sharedService.surahRangeBoundary(78, 114);
        final batasAwal = sharedService.surahBoundary(78);
        final batasAkhir = sharedService.surahBoundary(114);
        expect(batas.firstPage, batasAwal.firstPage);
        expect(batas.lastPage, batasAkhir.lastPage);
        expect(batas.lastPage, 604);
      },
    );

    testWidgets('surahFrom > surahTo -> throw ArgumentError', (
      tester,
    ) async {
      expect(
        () => sharedService.surahRangeBoundary(18, 5),
        throwsArgumentError,
      );
    });
  });

  group('isPageRangeInsideSurahRange', () {
    testWidgets(
      'rentang persis sama dengan boundary surah -> true',
      (tester) async {
        final batas = sharedService.surahBoundary(18);
        expect(
          sharedService.isPageRangeInsideSurahRange(
            batas.firstPage,
            batas.lastPage,
            18,
            18,
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'halaman melewati batas BAWAH surah -> false',
      (tester) async {
        final batas = sharedService.surahBoundary(18);
        expect(
          sharedService.isPageRangeInsideSurahRange(
            batas.firstPage - 1,
            batas.lastPage,
            18,
            18,
          ),
          isFalse,
        );
      },
    );

    testWidgets(
      'halaman melewati batas ATAS surah -> false',
      (tester) async {
        final batas = sharedService.surahBoundary(18);
        expect(
          sharedService.isPageRangeInsideSurahRange(
            batas.firstPage,
            batas.lastPage + 1,
            18,
            18,
          ),
          isFalse,
        );
      },
    );
  });

  group('pageToInfo / pageRangeToInfo — lintas-surah', () {
    testWidgets(
      'pageToInfo(604): 1 halaman, lintas 3 surah pendek, tetap 1 juz '
      '(Juz 30)',
      (tester) async {
        final info = sharedService.pageToInfo(604);
        expect(info.surahAwal, 112, reason: 'Al-Ikhlas');
        expect(info.surahAkhir, 114, reason: 'An-Nas');
        expect(info.satuSurah, isFalse);
        expect(info.satuJuz, isTrue);
        expect(info.juzAwal, 30);
        expect(info.juzAkhir, 30);
      },
    );

    testWidgets(
      'pageRangeToInfo(49, 50): lintas Al-Baqarah -> Ali \'Imran — '
      'ayahAwal dari AYAT PERTAMA halaman 49 (2:283), ayahAkhir dari '
      'AYAT TERAKHIR halaman 50 (3:9, karena halaman 50 memuat Ali '
      '\'Imran ayat 1-9 utuh) — kontrak method ini (sama seperti '
      'surahAyatDariRentangHalaman versi API lama, lihat test '
      '"rentang halaman 20-22" di atas) selalu mengambil ayat AWAL '
      'dari halaman AWAL rentang dan ayat AKHIR dari halaman AKHIR '
      'rentang',
      (tester) async {
        final info = sharedService.pageRangeToInfo(49, 50);
        expect(info.surahAwal, 2, reason: 'Al-Baqarah');
        expect(info.ayahAwal, 283);
        expect(info.surahAkhir, 3, reason: "Ali 'Imran");
        expect(info.ayahAkhir, 9);
        expect(
          QuranMappingService.formatSurahAyat(info),
          "Al-Baqarah 283 - Ali 'Imran 9",
        );
      },
    );

    testWidgets(
      'pageRangeToInfo(20, 22): lintas batas Juz 1 -> Juz 2, juzAwal != '
      'juzAkhir',
      (tester) async {
        final info = sharedService.pageRangeToInfo(20, 22);
        expect(info.juzAwal, 1);
        expect(info.juzAkhir, 2);
        expect(info.satuJuz, isFalse);
      },
    );

    testWidgets('page di luar 1-604 -> throw RangeError', (tester) async {
      expect(() => sharedService.pageToInfo(0), throwsRangeError);
      expect(() => sharedService.pageToInfo(605), throwsRangeError);
    });

    testWidgets('pageRangeToInfo dengan from > to -> throw ArgumentError', (
      tester,
    ) async {
      expect(
        () => sharedService.pageRangeToInfo(50, 49),
        throwsArgumentError,
      );
    });
  });

  group('kontrak API baru sebelum init — harus throw StateError', () {
    // Instance BARU yang SENGAJA tidak di-init() — lihat catatan
    // flutter/flutter#96123 di grup 'lifecycle' di atas soal kenapa
    // instance ini tidak boleh init() fisik dipanggil di sini.
    testWidgets(
      'juzBoundary/juzRangeBoundary/isPageRangeInsideJuzRange/'
      'surahBoundary/surahRangeBoundary/isPageRangeInsideSurahRange/'
      'pageToInfo/pageRangeToInfo semua throw StateError sebelum init',
      (tester) async {
        final service = QuranMappingService();
        expect(service.isReady, isFalse);

        expect(() => service.juzBoundary(1), throwsStateError);
        expect(() => service.juzRangeBoundary(1, 2), throwsStateError);
        expect(
          () => service.isPageRangeInsideJuzRange(1, 2, 1, 1),
          throwsStateError,
        );
        expect(() => service.surahBoundary(1), throwsStateError);
        expect(() => service.surahRangeBoundary(1, 2), throwsStateError);
        expect(
          () => service.isPageRangeInsideSurahRange(1, 2, 1, 1),
          throwsStateError,
        );
        expect(() => service.pageToInfo(1), throwsStateError);
        expect(() => service.pageRangeToInfo(1, 2), throwsStateError);
      },
    );
  });
}