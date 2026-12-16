import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/data/repositories/pencatat_repository.dart';
import 'package:maqra/data/repositories/repository_exceptions.dart';
import 'package:maqra/data/repositories/santri_repository.dart';
import 'package:maqra/data/repositories/setoran_repository.dart';
import 'package:maqra/utils/timestamp.dart';

import '../../helpers/mock_path_provider.dart';
import '../../helpers/test_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late HalaqohRepository halaqohRepo;
  late PencatatRepository pencatatRepo;

  // HalaqohRepository.hapusPermanenDariSampah memanggil
  // PhotoStorageHelper.hapusFotoSantri TANPA `baseDir` eksplisit — lihat
  // catatan yang sama di santri_repository_test.dart.
  setUpAll(() async {
    await mockPathProvider();
  });

  setUp(() {
    db = createTestDatabase();
    halaqohRepo = HalaqohRepository(db);
    pencatatRepo = PencatatRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('HalaqohRepository.buatHalaqohBaru', () {
    test('membuat halaqoh dan pencatat utama sekaligus (atomik)', () async {
      final halaqoh = await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Ar-Rahman',
        pondok: 'Pondok Al-Amin',
        namaPencatatUtama: 'Ustadz Ahmad',
      );

      expect(halaqoh.nama, 'Halaqoh Ar-Rahman');
      expect(halaqoh.pondok, 'Pondok Al-Amin');
      // dibuatOlehPencatatId harus terisi setelah proses 3 langkah selesai,
      // bukan null seperti kondisi sesaat di tengah transaction.
      expect(halaqoh.dibuatOlehPencatatId, isNotNull);

      final pencatat = await pencatatRepo.getById(
        halaqoh.dibuatOlehPencatatId!,
      );
      expect(pencatat, isNotNull);
      expect(pencatat!.nama, 'Ustadz Ahmad');
      expect(pencatat.peran, 'utama');
      expect(pencatat.halaqohId, halaqoh.id);
    });

    test('halaqoh baru muncul di streamActiveHalaqoh', () async {
      await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Al-Fath',
        namaPencatatUtama: 'Ustadz Bilal',
      );

      final list = await halaqohRepo.streamActiveHalaqoh().first;
      expect(list, hasLength(1));
      expect(list.first.nama, 'Halaqoh Al-Fath');
    });
  });

  group('HalaqohRepository arsip', () {
    test(
      'arsipkanHalaqoh memindahkan dari active ke archived stream',
      () async {
        final halaqoh = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Al-Kahfi',
          namaPencatatUtama: 'Ustadz Fauzi',
        );

        await halaqohRepo.arsipkanHalaqoh(halaqoh.id);

        final active = await halaqohRepo.streamActiveHalaqoh().first;
        final archived = await halaqohRepo.streamArchivedHalaqoh().first;

        expect(active, isEmpty);
        expect(archived, hasLength(1));
        expect(archived.first.id, halaqoh.id);
      },
    );

    test('aktifkanKembaliHalaqoh mengembalikan ke active stream', () async {
      final halaqoh = await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Al-Mulk',
        namaPencatatUtama: 'Ustadz Zaid',
      );
      await halaqohRepo.arsipkanHalaqoh(halaqoh.id);

      await halaqohRepo.aktifkanKembaliHalaqoh(halaqoh.id);

      final active = await halaqohRepo.streamActiveHalaqoh().first;
      expect(active, hasLength(1));
    });
  });

  group('HalaqohRepository — fitur Sampah', () {
    test(
      'pindahkanKeSampahHalaqoh menandai isDeleted, tidak menghapus record',
      () async {
        final halaqoh = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Al-Kahfi',
          namaPencatatUtama: 'Ustadz Fauzi',
        );

        await halaqohRepo.pindahkanKeSampahHalaqoh(halaqoh.id);

        final result = await halaqohRepo.getById(halaqoh.id);
        expect(result, isNotNull);
        expect(result!.isDeleted, isTrue);
        expect(result.deletedAt, isNotNull);
      },
    );

    test(
      'halaqoh yang di-Sampah hilang dari streamActiveHalaqoh & streamArchivedHalaqoh',
      () async {
        final halaqoh = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Al-Kahfi',
          namaPencatatUtama: 'Ustadz Fauzi',
        );

        await halaqohRepo.pindahkanKeSampahHalaqoh(halaqoh.id);

        final active = await halaqohRepo.streamActiveHalaqoh().first;
        final archived = await halaqohRepo.streamArchivedHalaqoh().first;
        expect(active, isEmpty);
        expect(archived, isEmpty);
      },
    );

    test(
      'santri di dalamnya ikut masuk Sampah satu paket (bukan CASCADE delete)',
      () async {
        final halaqoh = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Al-Kahfi',
          namaPencatatUtama: 'Ustadz Fauzi',
        );
        final santriRepo = SantriRepository(db);
        final santri = await santriRepo.tambahSantri(
          halaqohId: halaqoh.id,
          nama: 'Ahmad Fauzan',
          kelas: 'Kelas 3',
          noWaWali: '6281234560000',
          namaWali: 'Bu Nur Aini',
        );

        await halaqohRepo.pindahkanKeSampahHalaqoh(halaqoh.id);

        final result = await santriRepo.getById(santri.id);
        expect(result, isNotNull, reason: 'record santri tidak boleh hilang');
        expect(result!.isDeleted, isTrue);
      },
    );

    test('hitungSantriDiSampah menghitung badge (+N santri)', () async {
      final halaqoh = await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Al-Kahfi',
        namaPencatatUtama: 'Ustadz Fauzi',
      );
      final santriRepo = SantriRepository(db);
      await santriRepo.tambahSantri(halaqohId: halaqoh.id, nama: 'Ahmad');
      await santriRepo.tambahSantri(halaqohId: halaqoh.id, nama: 'Budi');

      await halaqohRepo.pindahkanKeSampahHalaqoh(halaqoh.id);

      final jumlah = await halaqohRepo.hitungSantriDiSampah(halaqoh.id);
      expect(jumlah, 2);
    });

    test(
      'pulihkanDariSampahHalaqoh mengembalikan halaqoh dan santri yang ikut terhapus bersamaan',
      () async {
        final halaqoh = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Al-Kahfi',
          namaPencatatUtama: 'Ustadz Fauzi',
        );
        final santriRepo = SantriRepository(db);
        final santri = await santriRepo.tambahSantri(
          halaqohId: halaqoh.id,
          nama: 'Ahmad Fauzan',
        );
        await halaqohRepo.pindahkanKeSampahHalaqoh(halaqoh.id);

        await halaqohRepo.pulihkanDariSampahHalaqoh(halaqoh.id);

        final halaqohResult = await halaqohRepo.getById(halaqoh.id);
        final santriResult = await santriRepo.getById(santri.id);
        expect(halaqohResult!.isDeleted, isFalse);
        expect(santriResult!.isDeleted, isFalse);

        final active = await halaqohRepo.streamActiveHalaqoh().first;
        expect(active, hasLength(1));
      },
    );

    test(
      'pulihkanDariSampahHalaqoh TIDAK ikut memulihkan santri yang dihapus sendiri terpisah',
      () async {
        final halaqoh = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Al-Kahfi',
          namaPencatatUtama: 'Ustadz Fauzi',
        );
        final santriRepo = SantriRepository(db);
        final santriTerpisah = await santriRepo.tambahSantri(
          halaqohId: halaqoh.id,
          nama: 'Santri Dihapus Sendiri',
        );
        // Santri ini dihapus SENDIRI dulu, sebelum halaqoh dihapus.
        await santriRepo.pindahkanKeSampah(santriTerpisah.id);

        await halaqohRepo.pindahkanKeSampahHalaqoh(halaqoh.id);
        await halaqohRepo.pulihkanDariSampahHalaqoh(halaqoh.id);

        final result = await santriRepo.getById(santriTerpisah.id);
        expect(
          result!.isDeleted,
          isTrue,
          reason:
              'santri yang dihapus sendiri sebelum halaqoh dihapus tidak '
              'boleh ikut pulih otomatis',
        );
      },
    );

    test(
      'hapusPermanenDariSampah benar-benar menghapus record halaqoh',
      () async {
        final halaqoh = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Al-Kahfi',
          namaPencatatUtama: 'Ustadz Fauzi',
        );
        await halaqohRepo.pindahkanKeSampahHalaqoh(halaqoh.id);

        await halaqohRepo.hapusPermanenDariSampah(halaqoh.id);

        final result = await halaqohRepo.getById(halaqoh.id);
        expect(result, isNull);
      },
    );

    test(
      'hapusPermanenDariSampah — santri di dalamnya ikut terhapus (ON DELETE CASCADE)',
      () async {
        final halaqoh = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Al-Kahfi',
          namaPencatatUtama: 'Ustadz Fauzi',
        );
        final santriRepo = SantriRepository(db);
        final santri = await santriRepo.tambahSantri(
          halaqohId: halaqoh.id,
          nama: 'Ahmad Fauzan',
          kelas: 'Kelas 3',
          noWaWali: '6281234560000',
          namaWali: 'Bu Nur Aini',
        );
        await halaqohRepo.pindahkanKeSampahHalaqoh(halaqoh.id);

        await halaqohRepo.hapusPermanenDariSampah(halaqoh.id);

        final result = await santriRepo.getById(santri.id);
        expect(result, isNull);
      },
    );
  });

  group(
    'HalaqohRepository.hapusPermanenDariSampah — FK restrict guard '
    'lewat pencatat (regresi bug purge-brick)',
    () {
      test(
        'menolak hapus kalau pencatatnya masih dirujuk setoran di '
        'halaqoh lain (santri sudah pindah) dengan DomainConstraintException',
        () async {
          final halaqohLama = await halaqohRepo.buatHalaqohBaru(
            namaHalaqoh: 'Halaqoh Pagi',
            namaPencatatUtama: 'Ustadz Fauzi',
          );
          final halaqohBaru = await halaqohRepo.buatHalaqohBaru(
            namaHalaqoh: 'Halaqoh Sore',
            namaPencatatUtama: 'Ustadz Zaid',
          );
          final pencatatLamaId = halaqohLama.dibuatOlehPencatatId!;

          final santriRepo = SantriRepository(db);
          final santri = await santriRepo.tambahSantri(
            halaqohId: halaqohLama.id,
            nama: 'Ahmad Fauzan',
          );

          final setoranRepo = SetoranRepository(db);
          await setoranRepo.catatSetoran(
            santriId: santri.id,
            halaqohId: halaqohLama.id,
            dicatatOlehPencatatId: pencatatLamaId,
            jenis: JenisSetoran.ziyadah,
            cakupan: CakupanSetoran.surah,
            tipeInput: TipeInputSetoran.perAyat,
            surah: 'Al-Baqarah',
            ayatDari: 1,
            ayatSampai: 5,
            penilaian: PenilaianSetoran.lancar,
            tanggal: DateTime(2026, 7, 22),
          );

          // Santri pindah ke halaqoh baru — riwayat setoran ikut pindah
          // (halaqohId), TAPI dicatatOlehPencatatId TETAP menunjuk
          // pencatat di halaqoh lama (atribusi historis, lihat catatan
          // desain di SantriRepository.pindahkanSantri).
          await santriRepo.pindahkanSantri(
            santriId: santri.id,
            halaqohIdBaru: halaqohBaru.id,
          );

          // Halaqoh lama (tempat santri sudah tidak ada lagi) dihapus
          // ke Sampah lalu dipurge permanen — ini TIDAK BOLEH crash
          // dengan SqliteException mentah (lihat bug purge-brick).
          await halaqohRepo.pindahkanKeSampahHalaqoh(halaqohLama.id);

          expect(
            () => halaqohRepo.hapusPermanenDariSampah(halaqohLama.id),
            throwsA(isA<DomainConstraintException>()),
          );

          // Halaqoh lama harus TETAP ADA (delete ditolak sebelum
          // CASCADE menyentuh apa pun) — bukan setengah terhapus.
          final halaqohLamaResult = await halaqohRepo.getById(halaqohLama.id);
          expect(halaqohLamaResult, isNotNull);
        },
      );

      test(
        'purgeSampahKedaluwarsa TIDAK melempar exception walau ada '
        'halaqoh kedaluwarsa yang pencatatnya masih dirujuk halaqoh lain '
        '(safety-net loop)',
        () async {
          final halaqohLama = await halaqohRepo.buatHalaqohBaru(
            namaHalaqoh: 'Halaqoh Pagi',
            namaPencatatUtama: 'Ustadz Fauzi',
          );
          final halaqohBaru = await halaqohRepo.buatHalaqohBaru(
            namaHalaqoh: 'Halaqoh Sore',
            namaPencatatUtama: 'Ustadz Zaid',
          );
          final pencatatLamaId = halaqohLama.dibuatOlehPencatatId!;

          final santriRepo = SantriRepository(db);
          final santri = await santriRepo.tambahSantri(
            halaqohId: halaqohLama.id,
            nama: 'Ahmad Fauzan',
          );

          final setoranRepo = SetoranRepository(db);
          await setoranRepo.catatSetoran(
            santriId: santri.id,
            halaqohId: halaqohLama.id,
            dicatatOlehPencatatId: pencatatLamaId,
            jenis: JenisSetoran.ziyadah,
            cakupan: CakupanSetoran.surah,
            tipeInput: TipeInputSetoran.perAyat,
            surah: 'Al-Baqarah',
            ayatDari: 1,
            ayatSampai: 5,
            penilaian: PenilaianSetoran.lancar,
            tanggal: DateTime(2026, 7, 22),
          );

          await santriRepo.pindahkanSantri(
            santriId: santri.id,
            halaqohIdBaru: halaqohBaru.id,
          );

          await halaqohRepo.pindahkanKeSampahHalaqoh(halaqohLama.id);

          // Simulasikan halaqoh sudah lewat masa tenggang 30 hari
          // dengan menulis deletedAt jauh di masa lalu langsung lewat
          // DAO (tandaiDihapus lagi dengan timestamp lama).
          await db.halaqohDao.tandaiDihapus(
            halaqohLama.id,
            AppTimestamp.now() -
                (HalaqohRepository.masaTenggangSampahHari + 1) * 86400,
          );

          // Ini adalah inti regresi: purgeSampahKedaluwarsa TIDAK BOLEH
          // melempar exception ke pemanggil (lihat main.dart — dipanggil
          // sebelum runApp, exception di sini = app gagal start total).
          await halaqohRepo.purgeSampahKedaluwarsa();

          // Halaqoh yang bermasalah dilewati (tetap di Sampah), BUKAN
          // ikut ter-delete setengah jalan.
          final halaqohLamaResult = await halaqohRepo.getById(halaqohLama.id);
          expect(
            halaqohLamaResult,
            isNotNull,
            reason:
                'halaqoh yang gagal dihapus aman harus tetap ada di '
                'Sampah, bukan hilang/rusak',
          );
          expect(halaqohLamaResult!.isDeleted, isTrue);
        },
      );

      test(
        'BOLEH hapus kalau tidak ada rujukan silang (kasus normal, '
        'santri dan pencatatnya tetap di halaqoh yang sama)',
        () async {
          final halaqoh = await halaqohRepo.buatHalaqohBaru(
            namaHalaqoh: 'Halaqoh Pagi',
            namaPencatatUtama: 'Ustadz Fauzi',
          );
          final pencatatId = halaqoh.dibuatOlehPencatatId!;

          final santriRepo = SantriRepository(db);
          final santri = await santriRepo.tambahSantri(
            halaqohId: halaqoh.id,
            nama: 'Ahmad Fauzan',
          );

          final setoranRepo = SetoranRepository(db);
          await setoranRepo.catatSetoran(
            santriId: santri.id,
            halaqohId: halaqoh.id,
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

          await halaqohRepo.pindahkanKeSampahHalaqoh(halaqoh.id);

          // Kasus normal (mayoritas kasus): santri + pencatat + setoran
          // semuanya masih dalam satu halaqoh yang sama — CASCADE aman
          // sepenuhnya, tidak boleh ditolak oleh guard baru ini.
          await halaqohRepo.hapusPermanenDariSampah(halaqoh.id);

          final result = await halaqohRepo.getById(halaqoh.id);
          expect(result, isNull);
        },
      );
    },
  );

  group('HalaqohRepository.ubahNamaHalaqoh', () {
    test('throws RecordNotFoundException kalau id tidak ada', () async {
      expect(
        () => halaqohRepo.ubahNamaHalaqoh(id: 'tidak-ada', nama: 'X'),
        throwsA(isA<RecordNotFoundException>()),
      );
    });
  });

  group('PencatatRepository.tambahPencatat', () {
    test('tambah badal ke halaqoh yang sudah ada', () async {
      final halaqoh = await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Ar-Rahman',
        namaPencatatUtama: 'Ustadz Ahmad',
      );

      final badal = await pencatatRepo.tambahPencatat(
        halaqohId: halaqoh.id,
        nama: 'Ustadz Bilal',
        peran: PeranPencatat.badal,
      );

      final list = await pencatatRepo.streamByHalaqoh(halaqoh.id).first;
      expect(list, hasLength(2));
      expect(
        list.map((p) => p.nama),
        containsAll(['Ustadz Ahmad', 'Ustadz Bilal']),
      );
      expect(badal.peran, 'badal');
    });
  });

  group('PencatatRepository.hapusPencatat — FK restrict guard', () {
    test('berhasil hapus pencatat yang belum punya riwayat setoran', () async {
      final halaqoh = await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Ar-Rahman',
        namaPencatatUtama: 'Ustadz Ahmad',
      );
      final badal = await pencatatRepo.tambahPencatat(
        halaqohId: halaqoh.id,
        nama: 'Ustadz Bilal',
        peran: PeranPencatat.badal,
      );

      await pencatatRepo.hapusPencatat(badal.id);

      final list = await pencatatRepo.streamByHalaqoh(halaqoh.id).first;
      expect(list, hasLength(1));
    });

    test('menolak hapus pencatat yang masih punya riwayat setoran dengan '
        'DomainConstraintException', () async {
      final halaqoh = await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Ar-Rahman',
        namaPencatatUtama: 'Ustadz Ahmad',
      );
      final pencatatUtamaId = halaqoh.dibuatOlehPencatatId!;

      final santriRepo = SantriRepository(db);
      final santri = await santriRepo.tambahSantri(
        halaqohId: halaqoh.id,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );

      final setoranRepo = SetoranRepository(db);
      await setoranRepo.catatSetoran(
        santriId: santri.id,
        halaqohId: halaqoh.id,
        dicatatOlehPencatatId: pencatatUtamaId,
        jenis: JenisSetoran.ziyadah,
        cakupan: CakupanSetoran.surah,
        tipeInput: TipeInputSetoran.perAyat,
        surah: 'Al-Baqarah',
        ayatDari: 1,
        ayatSampai: 5,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 22),
      );

      expect(
        () => pencatatRepo.hapusPencatat(pencatatUtamaId),
        throwsA(isA<DomainConstraintException>()),
      );
    });

    test(
      'throws RecordNotFoundException kalau id pencatat tidak ada',
      () async {
        expect(
          () => pencatatRepo.hapusPencatat('tidak-ada'),
          throwsA(isA<RecordNotFoundException>()),
        );
      },
    );
  });
}
