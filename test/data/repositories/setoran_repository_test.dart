import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/data/repositories/repository_exceptions.dart';
import 'package:maqra/data/repositories/santri_repository.dart';
import 'package:maqra/data/repositories/setoran_repository.dart';
import 'package:maqra/services/quran_mapping_service.dart';

import '../../helpers/test_database.dart';

void main() {
  late AppDatabase db;
  late HalaqohRepository halaqohRepo;
  late SantriRepository santriRepo;
  late SetoranRepository setoranRepo;
  late String halaqohId;
  late String pencatatId;
  late String santriId;

  setUp(() async {
    db = createTestDatabase();
    halaqohRepo = HalaqohRepository(db);
    santriRepo = SantriRepository(db);
    setoranRepo = SetoranRepository(db);

    final halaqoh = await halaqohRepo.buatHalaqohBaru(
      namaHalaqoh: 'Halaqoh Ar-Rahman',
      namaPencatatUtama: 'Ustadz Ahmad',
    );
    halaqohId = halaqoh.id;
    pencatatId = halaqoh.dibuatOlehPencatatId!;

    final santri = await santriRepo.tambahSantri(
      halaqohId: halaqohId,
      nama: 'Ahmad Fauzan',
      kelas: 'Kelas 3',
      noWaWali: '6281234560000',
      namaWali: 'Bu Nur Aini',
    );
    santriId = santri.id;
  });

  tearDown(() async {
    await db.close();
  });

  group('SetoranRepository.catatSetoran — mode Per Ayat', () {
    test('berhasil mencatat, field per_halaman dipaksa null', () async {
      final entry = (await setoranRepo.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.ziyadah,
        cakupan: CakupanSetoran.surah,
        tipeInput: TipeInputSetoran.perAyat,
        surah: 'Al-Baqarah',
        ayatDari: 40,
        ayatSampai: 55,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 22),
      )).single;

      expect(entry.surah, 'Al-Baqarah');
      expect(entry.ayatDari, 40);
      expect(entry.ayatSampai, 55);
      expect(entry.juz, isNull);
      expect(entry.halamanDari, isNull);
      expect(entry.halamanSampai, isNull);
      expect(entry.jenis, 'ziyadah');
      expect(entry.tipeInput, 'per_ayat');
      expect(entry.penilaian, 'lancar');
    });

    test('throws kalau ayatSampai tidak lengkap', () async {
      expect(
        () => setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perAyat,
          surah: 'Al-Baqarah',
          ayatDari: 40,
          ayatSampai: null,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        ),
        throwsA(isA<DomainConstraintException>()),
      );
    });

    test('throws kalau ayatSampai < ayatDari', () async {
      expect(
        () => setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perAyat,
          surah: 'Al-Baqarah',
          ayatDari: 55,
          ayatSampai: 40,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        ),
        throwsA(isA<DomainConstraintException>()),
      );
    });

    test('throws kalau cakupan surah tapi surah kosong', () async {
      expect(
        () => setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perAyat,
          surah: null,
          ayatDari: 1,
          ayatSampai: 5,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        ),
        throwsA(isA<DomainConstraintException>()),
      );
    });
  });

  group('SetoranRepository.catatSetoran — kombinasi cakupan × satuan '
      'independen', () {
    test('berhasil mencatat Juz + Ayat (dulu mustahil sebelum cakupan '
        'dan tipeInput dipisah)', () async {
      final entry = (await setoranRepo.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.ziyadah,
        cakupan: CakupanSetoran.juz,
        tipeInput: TipeInputSetoran.perAyat,
        juz: 5,
        ayatDari: 1,
        ayatSampai: 10,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 22),
      )).single;

      expect(entry.juz, 5);
      expect(entry.ayatDari, 1);
      expect(entry.ayatSampai, 10);
      // Field tidak relevan dipaksa null: surah (bukan cakupan surah)
      // dan halamanDari/halamanSampai (bukan satuan halaman).
      expect(entry.surah, isNull);
      expect(entry.halamanDari, isNull);
      expect(entry.halamanSampai, isNull);
    });

    test('berhasil mencatat Surah + Halaman (dulu mustahil sebelum '
        'cakupan dan tipeInput dipisah)', () async {
      final entry = (await setoranRepo.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.murojaah,
        cakupan: CakupanSetoran.surah,
        tipeInput: TipeInputSetoran.perHalaman,
        surah: 'Al-Kahfi',
        halamanDari: 3,
        halamanSampai: 4,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 22),
      )).single;

      expect(entry.surah, 'Al-Kahfi');
      expect(entry.halamanDari, 3);
      expect(entry.halamanSampai, 4);
      // Field tidak relevan dipaksa null: juz/juzSampai (bukan cakupan
      // juz) dan ayatDari/ayatSampai (bukan satuan ayat).
      expect(entry.juz, isNull);
      expect(entry.juzSampai, isNull);
      expect(entry.ayatDari, isNull);
      expect(entry.ayatSampai, isNull);
    });

    test('throws kalau cakupan juz tapi juz kosong', () async {
      expect(
        () => setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: null,
          halamanDari: 1,
          halamanSampai: 5,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        ),
        throwsA(isA<DomainConstraintException>()),
      );
    });
  });

  group('SetoranRepository.catatSetoran — mode Per Halaman', () {
    test('berhasil mencatat, field per_ayat dipaksa null', () async {
      final entry = (await setoranRepo.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.murojaah,
        cakupan: CakupanSetoran.juz,
        tipeInput: TipeInputSetoran.perHalaman,
        juz: 1,
        halamanDari: 1,
        halamanSampai: 3,
        penilaian: PenilaianSetoran.adaDiulang,
        tanggal: DateTime(2026, 7, 22),
      )).single;

      expect(entry.juz, 1);
      expect(entry.halamanDari, 1);
      expect(entry.halamanSampai, 3);
      expect(entry.surah, isNull);
      expect(entry.ayatDari, isNull);
      expect(entry.ayatSampai, isNull);
      expect(entry.jenis, 'murojaah');
      expect(entry.penilaian, 'ada_diulang');
      // penuh tidak diberikan (default null di parameter) -> Juz+Halaman
      // tetap dipaksa false (jalur Sebagian default), bukan NULL — lihat
      // SetoranRepository.catatSetoran: `Value(isJuzHalaman ? (penuh ??
      // false) : null)`.
      expect(entry.penuh, false);
    });

    test('throws kalau halamanSampai < halamanDari', () async {
      expect(
        () => setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.murojaah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 1,
          halamanDari: 5,
          halamanSampai: 2,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        ),
        throwsA(isA<DomainConstraintException>()),
      );
    });
  });

  group('SetoranRepository.catatSetoran — Juz+Halaman, jalur penuh/sebagian '
      '(butuh QuranMappingService)', () {
    // Dua jalur eksplisit — lihat dokumentasi lengkap di
    // SetoranRepository.catatSetoran. Butuh service yang benar-benar
    // `isReady` (asset dimuat), sama pola dengan
    // `quran_mapping_service_test.dart`/`rekap_kertas_test.dart`: SATU
    // instance [sharedMapping] di-`init()` sekali lewat `setUpAll`
    // (perlu `TestWidgetsFlutterBinding` untuk binding `rootBundle`-nya,
    // tapi TIDAK ada widget yang dirender), dipakai bersama semua test
    // di bawah yang butuh service sudah `isReady`.
    //
    // Batas juz dikonfirmasi terhadap `MushafConstants._halamanAwalJuz`:
    // Juz 1 = hal. 1-21, Juz 5-7 = hal. 82-141 (Juz 5 mulai 82, Juz 8
    // mulai 142).
    late QuranMappingService sharedMapping;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      sharedMapping = QuranMappingService();
      await sharedMapping.init();
    });

    test(
      'Penuh: halaman dikirim pemanggil DIABAIKAN, di-overwrite dengan '
      'batas resmi juz dari QuranMappingService.juzRangeBoundary',
      () async {
        final entry = (await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.murojaah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 1,
          // Sengaja dikirim nilai "salah"/asal untuk membuktikan bahwa
          // jalur Penuh benar-benar mengabaikan input mentah ini, bukan
          // menggabung atau memvalidasinya.
          halamanDari: 999,
          halamanSampai: 999,
          penuh: true,
          quranMapping: sharedMapping,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        )).single;

        expect(entry.juz, 1);
        expect(entry.penuh, true);
        expect(entry.halamanDari, 1);
        expect(entry.halamanSampai, 21);
      },
    );

    test(
      'Penuh dengan rentang juz (juzSampai): halaman turunan dari '
      'juzRangeBoundary(juzFrom, juzTo), bukan juz tunggal',
      () async {
        final entry = (await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.murojaah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 5,
          juzSampai: 7,
          // Sengaja dikirim nilai "salah"/asal (sama pola dengan test
          // Penuh juz tunggal di atas) — repository MENSYARATKAN kedua
          // field ini non-null untuk satuan Halaman SEBELUM mengecek
          // jalur Penuh sama sekali (validasi "wajib diisi" di
          // catatSetoran), tapi begitu masuk jalur Penuh nilainya
          // diabaikan sepenuhnya dan di-overwrite.
          halamanDari: 999,
          halamanSampai: 999,
          penuh: true,
          quranMapping: sharedMapping,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        )).single;

        expect(entry.juz, 5);
        expect(entry.juzSampai, 7);
        expect(entry.penuh, true);
        expect(entry.halamanDari, 82);
        expect(entry.halamanSampai, 141);
      },
    );

    test(
      'Penuh: throws DomainConstraintException kalau quranMapping tidak '
      'diberikan (fail-closed, beda dari jalur Sebagian)',
      () async {
        expect(
          () => setoranRepo.catatSetoran(
            santriId: santriId,
            halaqohId: halaqohId,
            dicatatOlehPencatatId: pencatatId,
            jenis: JenisSetoran.murojaah,
            cakupan: CakupanSetoran.juz,
            tipeInput: TipeInputSetoran.perHalaman,
            juz: 1,
            // halamanDari/halamanSampai WAJIB dikirim (validasi
            // required di catatSetoran berjalan sebelum jalur Penuh
            // dicek sama sekali) — placeholder di sini supaya test ini
            // benar-benar menguji throw dari KETIADAAN quranMapping,
            // bukan dari field halaman yang belum diisi.
            halamanDari: 1,
            halamanSampai: 1,
            penuh: true,
            // quranMapping sengaja tidak diberikan.
            penilaian: PenilaianSetoran.lancar,
            tanggal: DateTime(2026, 7, 22),
          ),
          throwsA(isA<DomainConstraintException>()),
        );
      },
    );

    test(
      'Penuh: throws DomainConstraintException kalau quranMapping '
      'diberikan tapi belum isReady',
      () async {
        final mappingBelumInit = QuranMappingService();
        expect(
          () => setoranRepo.catatSetoran(
            santriId: santriId,
            halaqohId: halaqohId,
            dicatatOlehPencatatId: pencatatId,
            jenis: JenisSetoran.murojaah,
            cakupan: CakupanSetoran.juz,
            tipeInput: TipeInputSetoran.perHalaman,
            juz: 1,
            // Sama alasannya dengan test di atas — placeholder wajib
            // supaya throw yang tertangkap benar-benar berasal dari
            // quranMapping belum isReady, bukan dari field halaman.
            halamanDari: 1,
            halamanSampai: 1,
            penuh: true,
            quranMapping: mappingBelumInit,
            penilaian: PenilaianSetoran.lancar,
            tanggal: DateTime(2026, 7, 22),
          ),
          throwsA(isA<DomainConstraintException>()),
        );
      },
    );

    test(
      'Sebagian: halaman APA ADANYA dari pencatat, tidak di-overwrite '
      '(beda dari jalur Penuh)',
      () async {
        final entry = (await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.murojaah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 5,
          juzSampai: 7,
          halamanDari: 90,
          halamanSampai: 135,
          penuh: false,
          quranMapping: sharedMapping,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        )).single;

        expect(entry.penuh, false);
        expect(entry.halamanDari, 90);
        expect(entry.halamanSampai, 135);
      },
    );

    test(
      'Sebagian: throws DomainConstraintException kalau halaman di luar '
      'batas juz/rentang juz yang dipilih',
      () async {
        expect(
          () => setoranRepo.catatSetoran(
            santriId: santriId,
            halaqohId: halaqohId,
            dicatatOlehPencatatId: pencatatId,
            jenis: JenisSetoran.murojaah,
            cakupan: CakupanSetoran.juz,
            tipeInput: TipeInputSetoran.perHalaman,
            juz: 5,
            juzSampai: 7,
            // Di luar batas dari BAWAH (batas asli mulai 82).
            halamanDari: 70,
            halamanSampai: 135,
            penuh: false,
            quranMapping: sharedMapping,
            penilaian: PenilaianSetoran.lancar,
            tanggal: DateTime(2026, 7, 22),
          ),
          throwsA(isA<DomainConstraintException>()),
        );
      },
    );

    test(
      'Sebagian: throws DomainConstraintException kalau halaman melewati '
      'batas juz/rentang juz dari ATAS',
      () async {
        expect(
          () => setoranRepo.catatSetoran(
            santriId: santriId,
            halaqohId: halaqohId,
            dicatatOlehPencatatId: pencatatId,
            jenis: JenisSetoran.murojaah,
            cakupan: CakupanSetoran.juz,
            tipeInput: TipeInputSetoran.perHalaman,
            juz: 5,
            juzSampai: 7,
            halamanDari: 90,
            // Di luar batas dari ATAS (batas asli sampai 141).
            halamanSampai: 150,
            penuh: false,
            quranMapping: sharedMapping,
            penilaian: PenilaianSetoran.lancar,
            tanggal: DateTime(2026, 7, 22),
          ),
          throwsA(isA<DomainConstraintException>()),
        );
      },
    );

    test(
      'Sebagian: quranMapping tidak diberikan -> validasi silang '
      'dilewati (fail-open), setoran tetap tersimpan',
      () async {
        final entry = (await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.murojaah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 5,
          juzSampai: 7,
          // Di luar batas asli (82-141), TAPI quranMapping tidak
          // diberikan -> validasi silang dilewati, bukan throw.
          halamanDari: 1,
          halamanSampai: 5,
          penuh: false,
          // quranMapping sengaja tidak diberikan.
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        )).single;

        expect(entry.halamanDari, 1);
        expect(entry.halamanSampai, 5);
      },
    );

    test(
      'penuh dipaksa NULL untuk kombinasi selain Juz+Halaman (mis. '
      'Juz+Ayat), meskipun penuh: true dikirim',
      () async {
        final entry = (await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perAyat,
          juz: 5,
          ayatDari: 1,
          ayatSampai: 5,
          // Tidak relevan untuk Juz+Ayat -> harus dipaksa NULL di
          // database terlepas dari nilai yang dikirim di sini.
          penuh: true,
          quranMapping: sharedMapping,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        )).single;

        expect(entry.penuh, isNull);
      },
    );
  });

  group('SetoranRepository.catatSetoran — atomicity wrap-around multi-segmen '
      '(Temuan 5, AUDIT_MAQRA.md)', () {
    // Method ini SUDAH dibungkus _db.transaction() (lihat komentar
    // "SELURUH loop segmen di bawah ini dibungkus satu transaction" di
    // catatSetoran) -- test di bawah ini BUKAN untuk memverifikasi ada
    // tidaknya transaction (itu sudah terbaca jelas dari source), tapi
    // untuk MEMBUKTIKAN secara empiris lewat database sungguhan (SQLite
    // in-memory, bukan mock) bahwa transaction itu benar-benar rollback
    // total ketika segmen KEDUA dari satu rentang wrap-around gagal --
    // bukan cuma "kelihatannya benar dari membaca kode".
    //
    // Skenario dipilih supaya exception murni terjadi PADA segmen kedua
    // (bukan tervalidasi lebih dulu sebelum loop mulai): cakupan Juz
    // wrap "30 - 1" via jalur Sebagian (bukan Penuh) dengan halaman
    // manual yang PAS di batas resmi Juz 30 (582-604) untuk segmen
    // pertama, tapi SENGAJA melebihi batas resmi Juz 1 (1-21) untuk
    // segmen kedua:
    //   splitJuzWrap(30, 1)          -> [(30,30), (1,1)]
    //   splitHalamanWrap(582, 25)    -> [(582,604), (1,25)]
    // Segmen 1 (Juz 30, hal. 582-604): valid, persis batas resmi Juz 30
    //   -> insertSetoran untuk segmen ini akan SUKSES dieksekusi lebih
    //   dulu (baris sempat masuk ke dalam transaction).
    // Segmen 2 (Juz 1, hal. 1-25): 25 > 21 (batas resmi Juz 1) ->
    //   isPageRangeInsideJuzRange menolak -> DomainConstraintException
    //   dilempar SETELAH segmen 1 sempat ter-insert.
    // Kalau transaction bekerja benar: seluruh operasi (termasuk
    // segmen 1 yang sempat sukses) di-rollback, hasil akhirnya NOL
    // baris SetoranEntry baru -- bukan 1 baris (yang akan terjadi kalau
    // bug Temuan 5 ini regresi/hilang lagi di masa depan).
    late QuranMappingService sharedMapping;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      sharedMapping = QuranMappingService();
      await sharedMapping.init();
    });

    test(
      'exception di segmen kedua me-rollback SELURUH segmen (termasuk '
      'segmen pertama yang sempat sukses ter-insert) -- tidak ada baris '
      'tersisa sama sekali',
      () async {
        final jumlahSebelum =
            (await setoranRepo.streamBySantri(santriId).first).length;

        await expectLater(
          () => setoranRepo.catatSetoran(
            santriId: santriId,
            halaqohId: halaqohId,
            dicatatOlehPencatatId: pencatatId,
            jenis: JenisSetoran.ziyadah,
            cakupan: CakupanSetoran.juz,
            tipeInput: TipeInputSetoran.perHalaman,
            juz: 30,
            juzSampai: 1,
            halamanDari: 582,
            halamanSampai: 25,
            penuh: false,
            quranMapping: sharedMapping,
            penilaian: PenilaianSetoran.lancar,
            tanggal: DateTime(2026, 7, 22),
          ),
          throwsA(isA<DomainConstraintException>()),
        );

        final jumlahSesudah =
            (await setoranRepo.streamBySantri(santriId).first).length;

        // Bukti utama atomicity: TIDAK bertambah sama sekali -- bukan
        // "bertambah 1" (yang berarti hanya segmen pertama bocor lolos
        // ter-commit meski segmen kedua gagal).
        expect(
          jumlahSesudah,
          jumlahSebelum,
          reason:
              'Segmen pertama (Juz 30) semestinya ikut di-rollback '
              'bersama kegagalan segmen kedua (Juz 1), bukan tertinggal '
              'ter-commit sendirian -- lihat Temuan 5 di AUDIT_MAQRA.md.',
        );
      },
    );

    test(
      'setelah rollback, percobaan catatSetoran berikutnya dengan input '
      'valid tetap berhasil normal (rollback tidak merusak state '
      'transaction berikutnya)',
      () async {
        // Percobaan pertama sengaja gagal di segmen kedua (sama kasus
        // di atas) -- diabaikan hasilnya, hanya untuk memicu rollback.
        await expectLater(
          () => setoranRepo.catatSetoran(
            santriId: santriId,
            halaqohId: halaqohId,
            dicatatOlehPencatatId: pencatatId,
            jenis: JenisSetoran.ziyadah,
            cakupan: CakupanSetoran.juz,
            tipeInput: TipeInputSetoran.perHalaman,
            juz: 30,
            juzSampai: 1,
            halamanDari: 582,
            halamanSampai: 25,
            penuh: false,
            quranMapping: sharedMapping,
            penilaian: PenilaianSetoran.lancar,
            tanggal: DateTime(2026, 7, 22),
          ),
          throwsA(isA<DomainConstraintException>()),
        );

        // Percobaan kedua: wrap-around valid penuh (Penuh, bukan
        // Sebagian) -- kedua segmen semestinya sukses tersimpan seperti
        // biasa, membuktikan koneksi/transaction Drift tetap sehat
        // setelah rollback sebelumnya.
        final hasil = await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 30,
          juzSampai: 1,
          halamanDari: 999,
          halamanSampai: 999,
          penuh: true,
          quranMapping: sharedMapping,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        );

        expect(hasil.length, 2);
        expect(hasil[0].juz, 30);
        expect(hasil[0].halamanDari, 582);
        expect(hasil[0].halamanSampai, 604);
        expect(hasil[1].juz, 1);
        expect(hasil[1].halamanDari, 1);
        expect(hasil[1].halamanSampai, 21);
      },
    );
  });

  group('SetoranRepository.catatSetoran — backfill lintas-sumbu Quick/Precise '
      '(butuh QuranMappingService)', () {
    // Sama pola dengan grup "Juz+Halaman, jalur penuh/sebagian" di atas —
    // instance terpisah (bukan reuse variabel grup lain, karena scoped
    // per-`group`) tapi setUpAll yang identik.
    late QuranMappingService sharedMapping;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      sharedMapping = QuranMappingService();
      await sharedMapping.init();
    });

    test(
      'Quick (Juz+Halaman) + quranMapping ready: surah/surahNo/ayat '
      'ikut ter-backfill dari pageRangeToInfo',
      () async {
        // Hal. 82-141 = batas resmi Juz 5-7 (lihat catatan batas juz di
        // grup penuh/sebagian di atas) — dipakai jalur Sebagian di sini
        // supaya halaman yang dibaca backfill persis batas itu tanpa
        // perlu quranMapping.juzRangeBoundary lagi.
        final entry = (await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.murojaah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 5,
          juzSampai: 7,
          halamanDari: 82,
          halamanSampai: 141,
          penuh: true,
          quranMapping: sharedMapping,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        )).single;

        // Source of truth (juz/halaman) tetap seperti sebelumnya.
        expect(entry.juz, 5);
        expect(entry.juzSampai, 7);
        expect(entry.halamanDari, 82);
        expect(entry.halamanSampai, 141);
        // Field pelengkap (cache/query) sekarang ikut terisi — TIDAK lagi
        // null seperti sebelum backfill ditambahkan.
        expect(entry.surah, isNotNull);
        expect(entry.surahNoDari, isNotNull);
        expect(entry.surahNoSampai, isNotNull);
        expect(entry.ayatDari, isNotNull);
        expect(entry.ayatSampai, isNotNull);
      },
    );

    test(
      'Quick (Juz+Halaman) TANPA quranMapping: field pelengkap tetap '
      'null (fail-open, tidak throw) — behavior lama tidak berubah',
      () async {
        final entry = (await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.murojaah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 5,
          juzSampai: 7,
          halamanDari: 90,
          halamanSampai: 135,
          penuh: false,
          // quranMapping sengaja tidak diberikan.
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        )).single;

        expect(entry.halamanDari, 90);
        expect(entry.halamanSampai, 135);
        expect(entry.surah, isNull);
        expect(entry.surahNoDari, isNull);
        expect(entry.surahNoSampai, isNull);
        expect(entry.ayatDari, isNull);
        expect(entry.ayatSampai, isNull);
      },
    );

    test(
      'Precise (Surah+Ayat, satu surah tunggal) + quranMapping ready: '
      'juz/halaman ikut ter-backfill dari halamanDariRentangSurahAyat',
      () async {
        final entry = (await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perAyat,
          surah: 'Al-Mulk',
          ayatDari: 1,
          ayatSampai: 5,
          quranMapping: sharedMapping,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        )).single;

        // Source of truth (surah/ayat) tetap seperti sebelumnya.
        expect(entry.surah, 'Al-Mulk');
        expect(entry.ayatDari, 1);
        expect(entry.ayatSampai, 5);
        // Field pelengkap (cache/query) sekarang ikut terisi.
        expect(entry.juz, isNotNull);
        expect(entry.halamanDari, isNotNull);
        expect(entry.halamanSampai, isNotNull);
      },
    );

    test(
      'Precise (Surah+Ayat) TANPA quranMapping: juz/halaman tetap null '
      '(fail-open, tidak throw) — behavior lama tidak berubah',
      () async {
        final entry = (await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perAyat,
          surah: 'Al-Mulk',
          ayatDari: 1,
          ayatSampai: 5,
          // quranMapping sengaja tidak diberikan.
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        )).single;

        expect(entry.surah, 'Al-Mulk');
        expect(entry.ayatDari, 1);
        expect(entry.ayatSampai, 5);
        expect(entry.juz, isNull);
        expect(entry.halamanDari, isNull);
        expect(entry.halamanSampai, isNull);
      },
    );
  });

  group('SetoranRepository.catatSetoran — media', () {
    test('throws kalau mediaPath ada tapi mediaType null', () async {
      expect(
        () => setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perAyat,
          surah: 'Al-Baqarah',
          ayatDari: 1,
          ayatSampai: 5,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
          mediaPath: '/local/path/video.mp4',
        ),
        throwsA(isA<DomainConstraintException>()),
      );
    });

    test('berhasil kalau mediaPath dan mediaType lengkap', () async {
      final entry = (await setoranRepo.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.ziyadah,
        cakupan: CakupanSetoran.surah,
        tipeInput: TipeInputSetoran.perAyat,
        surah: 'Al-Baqarah',
        ayatDari: 1,
        ayatSampai: 5,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 22),
        mediaPath: '/local/path/video.mp4',
        mediaType: 'video',
      )).single;

      expect(entry.mediaPath, '/local/path/video.mp4');
      expect(entry.mediaType, 'video');
    });
  });

  group('SetoranRepository rekap', () {
    test(
      'rekapSantri menjumlahkan ziyadah dan murojaah SECARA TERPISAH '
      'dalam rentang tanggal',
      () async {
        // Dalam rentang: 2 entry ziyadah per_ayat + 1 entry murojaah
        // per_halaman, di hari berbeda supaya hariSetoran bisa
        // diverifikasi. Ziyadah dan murojaah sengaja tidak dijumlahkan
        // jadi satu angka — lihat catatan desain di RekapSantri.
        await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perAyat,
          surah: 'Al-Baqarah',
          ayatDari: 1,
          ayatSampai: 10, // 10 ayat ziyadah
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 20),
        );
        await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perAyat,
          surah: 'Al-Baqarah',
          ayatDari: 11,
          ayatSampai: 15, // 5 ayat ziyadah
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 21),
        );
        await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.murojaah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 1,
          halamanDari: 1,
          halamanSampai: 2, // 2 halaman murojaah
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        );
        // Di luar rentang — tidak boleh ikut terhitung.
        await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perAyat,
          surah: 'Al-Imran',
          ayatDari: 1,
          ayatSampai: 100,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 6, 1),
        );

        final rekap = await setoranRepo.rekapSantri(
          santriId: santriId,
          dari: DateTime(2026, 7, 14),
          sampai: DateTime(2026, 7, 22, 23, 59, 59),
        );

        expect(rekap.ziyadahAyat, 15); // 10 + 5, ziyadah saja
        expect(rekap.ziyadahHalaman, 0); // tidak ada ziyadah per_halaman
        expect(rekap.murojaahAyat, 0); // tidak ada murojaah per_ayat
        expect(rekap.murojaahHalaman, 2); // dari entry murojaah
        expect(rekap.hariSetoran, 3); // 3 hari berbeda

        // Getter lama (totalAyat/totalHalaman) dipertahankan sebagai
        // alias ke ziyadah saja, untuk kompatibilitas layar Kartu
        // Share/PDF yang secara desain memang menampilkan progres
        // ziyadah — lihat catatan di RekapSantri.totalAyat.
        expect(rekap.totalAyat, 15);
        expect(rekap.totalHalaman, 0);
      },
    );

    test(
      'rekapProgresSantri mengakumulasi ziyadah SEPANJANG WAKTU (bukan '
      'dibatasi periode) dan mengabaikan murojaah',
      () async {
        // Ziyadah lama (jauh di luar minggu/bulan manapun yang wajar)
        // harus tetap ikut terhitung karena ini all-time, bukan
        // per-periode seperti rekapSantri.
        await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perAyat,
          surah: 'Al-Fatihah',
          ayatDari: 1,
          ayatSampai: 7, // 7 ayat
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 1, 1),
        );
        await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perAyat,
          surah: 'Al-Baqarah',
          ayatDari: 1,
          ayatSampai: 20, // 20 ayat
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        );
        // Murojaah TIDAK boleh ikut ke progres hafalan (ini pengulangan,
        // bukan hafalan baru).
        await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.murojaah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perAyat,
          surah: 'Al-Fatihah',
          ayatDari: 1,
          ayatSampai: 7,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 23),
        );

        final progres = await setoranRepo.rekapProgresSantri(santriId);

        expect(progres.totalAyat, 27); // 7 + 20, murojaah dikecualikan
        expect(progres.totalHalaman, 0);
        expect(progres.tipeDominan, 'per_ayat');
      },
    );

    test(
      'rekapProgresSantri mengembalikan tipeDominan null kalau belum ada '
      'setoran ziyadah sama sekali',
      () async {
        final progres = await setoranRepo.rekapProgresSantri(santriId);

        expect(progres.totalAyat, 0);
        expect(progres.totalHalaman, 0);
        expect(progres.tipeDominan, isNull);
      },
    );

    test(
      'rekapProgresSantri memilih tipeDominan dari JUMLAH BARIS '
      'terbanyak, bukan jumlah ayat/halaman terbanyak',
      () async {
        // 1 entry per_halaman dengan rentang besar (10 halaman)...
        await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 1,
          halamanDari: 1,
          halamanSampai: 10, // 10 halaman dari 1 baris
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 1),
        );
        // ...dibanding 2 entry per_ayat kecil (2 baris, cuma 3 ayat
        // total) — tipeDominan harus tetap per_ayat karena jumlah
        // BARIS-nya lebih banyak, meski totalnya (ayat) jauh lebih
        // kecil dari halaman di atas.
        await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perAyat,
          surah: 'Al-Fatihah',
          ayatDari: 1,
          ayatSampai: 2,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 2),
        );
        await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perAyat,
          surah: 'Al-Fatihah',
          ayatDari: 3,
          ayatSampai: 3,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 3),
        );

        final progres = await setoranRepo.rekapProgresSantri(santriId);

        expect(progres.tipeDominan, 'per_ayat');
      },
    );
  });

  group('SetoranRepository.hapusSetoran', () {
    test('menghapus entry, tidak lagi muncul di streamBySantri', () async {
      final entry = (await setoranRepo.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.ziyadah,
        cakupan: CakupanSetoran.surah,
        tipeInput: TipeInputSetoran.perAyat,
        surah: 'Al-Baqarah',
        ayatDari: 1,
        ayatSampai: 5,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 22),
      )).single;

      await setoranRepo.hapusSetoran(entry.id);

      final list = await setoranRepo.streamBySantri(santriId).first;
      expect(list, isEmpty);
    });
  });

  group('SetoranRepository.streamBySantri filter jenis', () {
    test('filter jenis ziyadah hanya mengembalikan entry ziyadah', () async {
      await setoranRepo.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.ziyadah,
        cakupan: CakupanSetoran.surah,
        tipeInput: TipeInputSetoran.perAyat,
        surah: 'Al-Baqarah',
        ayatDari: 1,
        ayatSampai: 5,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 22),
      );
      await setoranRepo.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.murojaah,
        cakupan: CakupanSetoran.surah,
        tipeInput: TipeInputSetoran.perAyat,
        surah: 'Al-Fatihah',
        ayatDari: 1,
        ayatSampai: 7,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 22),
      );

      final ziyadahOnly = await setoranRepo
          .streamBySantri(santriId, jenis: JenisSetoran.ziyadah)
          .first;

      expect(ziyadahOnly, hasLength(1));
      expect(ziyadahOnly.first.jenis, 'ziyadah');
    });
  });

  group('SetoranRepository.catatSetoran — Surah+Halaman, jalur '
      'penuh/sebagian (butuh QuranMappingService)', () {
    // Grup PARALEL dengan "Juz+Halaman, jalur penuh/sebagian" di atas —
    // menguji generalisasi field [penuh] ke cakupan Surah (lihat
    // catatan desain SetoranEntry.penuh & SetoranRepository.catatSetoran
    // untuk dua jalur lengkap, digeneralisasi dari sebelumnya yang
    // khusus Juz+Halaman).
    //
    // Batas halaman diambil DINAMIS dari
    // `sharedMapping.surahRangeBoundary` (bukan angka hardcode) — beda
    // dari grup Juz+Halaman yang batas juznya sudah diverifikasi
    // terhadap MushafConstants secara terpisah. Pendekatan ini
    // memvalidasi bahwa catatSetoran memakai sumber yang SAMA PERSIS
    // dengan surahRangeBoundary (regresi tertangkap kalau salah satu
    // diedit sendirian tanpa yang lain), sekaligus tidak rapuh
    // terhadap perubahan dataset asset di masa depan.
    late QuranMappingService sharedMapping;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      sharedMapping = QuranMappingService();
      await sharedMapping.init();
    });

    test(
      'Penuh: halaman dikirim pemanggil DIABAIKAN, di-overwrite dengan '
      'batas resmi surah dari QuranMappingService.surahRangeBoundary',
      () async {
        // Al-Kahfi = surah nomor 18.
        final batasResmi = sharedMapping.surahRangeBoundary(18, 18);

        final entry = (await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.murojaah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perHalaman,
          surah: 'Al-Kahfi',
          // Sengaja dikirim nilai "salah"/asal untuk membuktikan bahwa
          // jalur Penuh benar-benar mengabaikan input mentah ini, bukan
          // menggabung atau memvalidasinya — sama pola dengan test
          // padanan di grup Juz+Halaman.
          halamanDari: 999,
          halamanSampai: 999,
          penuh: true,
          quranMapping: sharedMapping,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        )).single;

        expect(entry.surah, 'Al-Kahfi');
        expect(entry.penuh, true);
        expect(entry.halamanDari, batasResmi.firstPage);
        expect(entry.halamanSampai, batasResmi.lastPage);
      },
    );

    test(
      'Penuh dengan rentang lintas-surah: halaman turunan dari '
      'surahRangeBoundary(surahFrom, surahTo), bukan surah tunggal',
      () async {
        // An-Naba (78) - An-Nas (114): rentang Juz Amma penuh.
        final batasResmi = sharedMapping.surahRangeBoundary(78, 114);

        final entry = (await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.murojaah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perHalaman,
          surah: 'An-Naba - An-Nas',
          halamanDari: 999,
          halamanSampai: 999,
          penuh: true,
          quranMapping: sharedMapping,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        )).single;

        expect(entry.penuh, true);
        expect(entry.halamanDari, batasResmi.firstPage);
        expect(entry.halamanSampai, batasResmi.lastPage);
      },
    );

    test(
      'Penuh: throws DomainConstraintException kalau nama surah tidak '
      'dikenali (tidak ada batas yang bisa dihitung)',
      () async {
        expect(
          () => setoranRepo.catatSetoran(
            santriId: santriId,
            halaqohId: halaqohId,
            dicatatOlehPencatatId: pencatatId,
            jenis: JenisSetoran.murojaah,
            cakupan: CakupanSetoran.surah,
            tipeInput: TipeInputSetoran.perHalaman,
            surah: 'Nama Surah Yang Tidak Ada',
            halamanDari: 1,
            halamanSampai: 1,
            penuh: true,
            quranMapping: sharedMapping,
            penilaian: PenilaianSetoran.lancar,
            tanggal: DateTime(2026, 7, 22),
          ),
          throwsA(isA<DomainConstraintException>()),
        );
      },
    );

    test(
      'Penuh: throws DomainConstraintException kalau quranMapping tidak '
      'diberikan (fail-closed, sama pola dengan cakupan Juz)',
      () async {
        expect(
          () => setoranRepo.catatSetoran(
            santriId: santriId,
            halaqohId: halaqohId,
            dicatatOlehPencatatId: pencatatId,
            jenis: JenisSetoran.murojaah,
            cakupan: CakupanSetoran.surah,
            tipeInput: TipeInputSetoran.perHalaman,
            surah: 'Al-Kahfi',
            halamanDari: 1,
            halamanSampai: 1,
            penuh: true,
            // quranMapping sengaja tidak diberikan.
            penilaian: PenilaianSetoran.lancar,
            tanggal: DateTime(2026, 7, 22),
          ),
          throwsA(isA<DomainConstraintException>()),
        );
      },
    );

    test(
      'Sebagian: halaman APA ADANYA dari pencatat, tidak di-overwrite '
      '(beda dari jalur Penuh)',
      () async {
        final batasResmi = sharedMapping.surahRangeBoundary(18, 18);
        // Rentang di dalam batas Al-Kahfi tapi tidak sampai penuh.
        final halamanDari = batasResmi.firstPage;
        final halamanSampai = batasResmi.firstPage + 1;

        final entry = (await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.murojaah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perHalaman,
          surah: 'Al-Kahfi',
          halamanDari: halamanDari,
          halamanSampai: halamanSampai,
          penuh: false,
          quranMapping: sharedMapping,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        )).single;

        expect(entry.penuh, false);
        expect(entry.halamanDari, halamanDari);
        expect(entry.halamanSampai, halamanSampai);
      },
    );

    test(
      'Sebagian: throws DomainConstraintException kalau halaman di luar '
      'batas surah yang dipilih',
      () async {
        final batasResmi = sharedMapping.surahRangeBoundary(18, 18);

        expect(
          () => setoranRepo.catatSetoran(
            santriId: santriId,
            halaqohId: halaqohId,
            dicatatOlehPencatatId: pencatatId,
            jenis: JenisSetoran.murojaah,
            cakupan: CakupanSetoran.surah,
            tipeInput: TipeInputSetoran.perHalaman,
            surah: 'Al-Kahfi',
            // Di luar batas dari BAWAH secara sengaja.
            halamanDari: batasResmi.firstPage - 1,
            halamanSampai: batasResmi.lastPage,
            penuh: false,
            quranMapping: sharedMapping,
            penilaian: PenilaianSetoran.lancar,
            tanggal: DateTime(2026, 7, 22),
          ),
          throwsA(isA<DomainConstraintException>()),
        );
      },
    );

    test(
      'Sebagian: quranMapping tidak diberikan -> validasi silang '
      'dilewati (fail-open), setoran tetap tersimpan',
      () async {
        final entry = (await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.murojaah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perHalaman,
          surah: 'Al-Kahfi',
          // Halaman asal sembarang — tanpa quranMapping, validasi
          // silang dilewati, bukan throw.
          halamanDari: 1,
          halamanSampai: 1,
          penuh: false,
          // quranMapping sengaja tidak diberikan.
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        )).single;

        expect(entry.halamanDari, 1);
        expect(entry.halamanSampai, 1);
      },
    );
  });
}
