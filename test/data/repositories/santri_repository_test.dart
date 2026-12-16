import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/data/repositories/kehadiran_repository.dart';
import 'package:maqra/data/repositories/libur_repository.dart';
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
  late SantriRepository santriRepo;
  late String halaqohId;

  // hapusPermanenDariSampah/purgeSampahKedaluwarsa memanggil
  // PhotoStorageHelper.hapusFotoSantri TANPA `baseDir` eksplisit (jalur
  // produksi, lihat SantriRepository/HalaqohRepository) — method itu jatuh
  // ke getApplicationDocumentsDirectory() dari path_provider, yang butuh
  // platform channel asli. Mock di sini supaya test bisa menjalankan jalur
  // produksi apa adanya, bukan mengganti asersi cuma karena efek samping
  // file system-nya tidak testable secara langsung.
  setUpAll(() async {
    await mockPathProvider();
  });

  setUp(() async {
    db = createTestDatabase();
    halaqohRepo = HalaqohRepository(db);
    santriRepo = SantriRepository(db);

    final halaqoh = await halaqohRepo.buatHalaqohBaru(
      namaHalaqoh: 'Halaqoh Ar-Rahman',
      namaPencatatUtama: 'Ustadz Ahmad',
    );
    halaqohId = halaqoh.id;
  });

  tearDown(() async {
    await db.close();
  });

  group('SantriRepository.tambahSantri', () {
    test('menyimpan data santri lengkap', () async {
      final santri = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );

      expect(santri.nama, 'Ahmad Fauzan');
      expect(santri.kelas, 'Kelas 3');
      expect(santri.noWaWali, '6281234560000');
      expect(santri.namaWali, 'Bu Nur Aini');
      expect(santri.isArchived, isFalse);
      expect(santri.fotoPath, isNull);
    });

    test('santri baru muncul di streamByHalaqoh, terurut nama', () async {
      await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Zaid Hamdan',
        kelas: 'Kelas 2',
        noWaWali: '6281111111111',
        namaWali: 'Pak Zaid Sr.',
      );
      await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6282222222222',
        namaWali: 'Bu Nur Aini',
      );

      final list = await santriRepo.streamByHalaqoh(halaqohId).first;
      expect(list, hasLength(2));
      expect(list.map((s) => s.nama).toList(), ['Ahmad Fauzan', 'Zaid Hamdan']);
    });
  });

  group('SantriRepository.searchByNama', () {
    test('filter partial match, case sensitivity SQL LIKE default', () async {
      await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );
      await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Bilal Musa',
        kelas: 'Kelas 3',
        noWaWali: '6281234560001',
        namaWali: 'Pak Musa',
      );

      final result = await santriRepo.searchByNama(halaqohId, 'Ahmad').first;
      expect(result, hasLength(1));
      expect(result.first.nama, 'Ahmad Fauzan');
    });

    test(
      'query kosong balik ke semua santri (fallback streamByHalaqoh)',
      () async {
        await santriRepo.tambahSantri(
          halaqohId: halaqohId,
          nama: 'Ahmad Fauzan',
          kelas: 'Kelas 3',
          noWaWali: '6281234560000',
          namaWali: 'Bu Nur Aini',
        );

        final result = await santriRepo.searchByNama(halaqohId, '   ').first;
        expect(result, hasLength(1));
      },
    );
  });

  group('SantriRepository arsip', () {
    test(
      'santri terarsip tidak muncul di streamByHalaqoh (santri aktif)',
      () async {
        final santri = await santriRepo.tambahSantri(
          halaqohId: halaqohId,
          nama: 'Ahmad Fauzan',
          kelas: 'Kelas 3',
          noWaWali: '6281234560000',
          namaWali: 'Bu Nur Aini',
        );

        await santriRepo.arsipkanSantri(santri.id);

        final list = await santriRepo.streamByHalaqoh(halaqohId).first;
        expect(list, isEmpty);

        // Tapi record tetap ada, hanya di-flag, bukan dihapus.
        final stillExists = await santriRepo.getById(santri.id);
        expect(stillExists, isNotNull);
        expect(stillExists!.isArchived, isTrue);
      },
    );

    test(
      'aktifkanKembaliSantri mengembalikan santri ke daftar aktif',
      () async {
        final santri = await santriRepo.tambahSantri(
          halaqohId: halaqohId,
          nama: 'Ahmad Fauzan',
          kelas: 'Kelas 3',
          noWaWali: '6281234560000',
          namaWali: 'Bu Nur Aini',
        );
        await santriRepo.arsipkanSantri(santri.id);

        await santriRepo.aktifkanKembaliSantri(santri.id);

        final list = await santriRepo.streamByHalaqoh(halaqohId).first;
        expect(list, hasLength(1));
      },
    );
  });

  group('SantriRepository.streamArchivedSantri', () {
    test('hanya berisi santri yang sudah diarsipkan', () async {
      final aktif = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );
      final diarsip = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Bilal Musa',
        kelas: 'Kelas 3',
        noWaWali: '6281234560001',
        namaWali: 'Pak Musa',
      );
      await santriRepo.arsipkanSantri(diarsip.id);

      final archivedList = await santriRepo
          .streamArchivedSantri(halaqohId)
          .first;
      expect(archivedList, hasLength(1));
      expect(archivedList.first.id, diarsip.id);

      final activeList = await santriRepo.streamByHalaqoh(halaqohId).first;
      expect(activeList, hasLength(1));
      expect(activeList.first.id, aktif.id);
    });
  });

  group('SantriRepository — fitur Sampah', () {
    test(
      'pindahkanKeSampah menandai isDeleted, tidak menghapus record',
      () async {
        final santri = await santriRepo.tambahSantri(
          halaqohId: halaqohId,
          nama: 'Ahmad Fauzan',
          kelas: 'Kelas 3',
          noWaWali: '6281234560000',
          namaWali: 'Bu Nur Aini',
        );

        await santriRepo.pindahkanKeSampah(santri.id);

        final result = await santriRepo.getById(santri.id);
        expect(result, isNotNull);
        expect(result!.isDeleted, isTrue);
        expect(result.deletedAt, isNotNull);
      },
    );

    test('santri yang di-Sampah hilang dari streamByHalaqoh', () async {
      final santri = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
      );

      await santriRepo.pindahkanKeSampah(santri.id);

      final activeList = await santriRepo.streamByHalaqoh(halaqohId).first;
      expect(activeList, isEmpty);
    });

    test(
      'riwayat setoran TIDAK ikut terhapus saat masuk Sampah (beda dari hapus permanen)',
      () async {
        final halaqoh = await halaqohRepo.getById(halaqohId);
        final pencatatId = halaqoh!.dibuatOlehPencatatId!;
        final santri = await santriRepo.tambahSantri(
          halaqohId: halaqohId,
          nama: 'Ahmad Fauzan',
          kelas: 'Kelas 3',
          noWaWali: '6281234560000',
          namaWali: 'Bu Nur Aini',
        );
        final setoranRepo = SetoranRepository(db);
        await setoranRepo.catatSetoran(
          santriId: santri.id,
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

        await santriRepo.pindahkanKeSampah(santri.id);

        final riwayat = await setoranRepo.streamBySantri(santri.id).first;
        expect(riwayat, hasLength(1));
      },
    );

    test('pulihkanDariSampah mengembalikan santri ke streamByHalaqoh', () async {
      final santri = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
      );
      await santriRepo.pindahkanKeSampah(santri.id);

      await santriRepo.pulihkanDariSampah(santri.id);

      final result = await santriRepo.getById(santri.id);
      expect(result!.isDeleted, isFalse);
      final activeList = await santriRepo.streamByHalaqoh(halaqohId).first;
      expect(activeList, hasLength(1));
    });

    test(
      'hapusPermanenDariSampah benar-benar menghapus record santri',
      () async {
        final santri = await santriRepo.tambahSantri(
          halaqohId: halaqohId,
          nama: 'Ahmad Fauzan',
          kelas: 'Kelas 3',
          noWaWali: '6281234560000',
          namaWali: 'Bu Nur Aini',
        );
        await santriRepo.pindahkanKeSampah(santri.id);

        await santriRepo.hapusPermanenDariSampah(santri.id);

        final result = await santriRepo.getById(santri.id);
        expect(result, isNull);
      },
    );

    test(
      'hapusPermanenDariSampah — riwayat setoran ikut terhapus (ON DELETE CASCADE)',
      () async {
        final halaqoh = await halaqohRepo.getById(halaqohId);
        final pencatatId = halaqoh!.dibuatOlehPencatatId!;
        final santri = await santriRepo.tambahSantri(
          halaqohId: halaqohId,
          nama: 'Ahmad Fauzan',
          kelas: 'Kelas 3',
          noWaWali: '6281234560000',
          namaWali: 'Bu Nur Aini',
        );
        final setoranRepo = SetoranRepository(db);
        await setoranRepo.catatSetoran(
          santriId: santri.id,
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
        await santriRepo.pindahkanKeSampah(santri.id);

        await santriRepo.hapusPermanenDariSampah(santri.id);

        final riwayat = await setoranRepo.streamBySantri(santri.id).first;
        expect(riwayat, isEmpty);
      },
    );
  });

  group('SantriRepository.pindahkanSantri', () {
    test('halaqohId santri berubah ke halaqoh tujuan', () async {
      final halaqohTujuan = await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Al-Kahfi',
        namaPencatatUtama: 'Ustadz Fauzi',
      );
      final santri = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );

      await santriRepo.pindahkanSantri(
        santriId: santri.id,
        halaqohIdBaru: halaqohTujuan.id,
      );

      final updated = await santriRepo.getById(santri.id);
      expect(updated!.halaqohId, halaqohTujuan.id);

      final listLama = await santriRepo.streamByHalaqoh(halaqohId).first;
      expect(listLama, isEmpty);

      final listBaru = await santriRepo
          .streamByHalaqoh(halaqohTujuan.id)
          .first;
      expect(listBaru, hasLength(1));
    });

    test(
      'riwayat setoran ikut pindah halaqoh_id-nya (rekap halaqoh baru '
      'mencakup histori lama, rekap halaqoh lama tidak lagi '
      'menampilkannya)',
      () async {
        final halaqoh = await halaqohRepo.getById(halaqohId);
        final pencatatId = halaqoh!.dibuatOlehPencatatId!;
        final halaqohTujuan = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Al-Kahfi',
          namaPencatatUtama: 'Ustadz Fauzi',
        );
        final santri = await santriRepo.tambahSantri(
          halaqohId: halaqohId,
          nama: 'Ahmad Fauzan',
          kelas: 'Kelas 3',
          noWaWali: '6281234560000',
          namaWali: 'Bu Nur Aini',
        );
        final setoranRepo = SetoranRepository(db);
        await setoranRepo.catatSetoran(
          santriId: santri.id,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perAyat,
          surah: 'Al-Baqarah',
          ayatDari: 1,
          ayatSampai: 10,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 20),
        );

        await santriRepo.pindahkanSantri(
          santriId: santri.id,
          halaqohIdBaru: halaqohTujuan.id,
        );

        final dariTs = AppTimestamp.fromDateTime(DateTime(2026, 7, 1));
        final sampaiTs = AppTimestamp.fromDateTime(
          DateTime(2026, 7, 31, 23, 59, 59),
        );

        final setoranHalaqohLama = await db.setoranEntryDao
            .getByHalaqohDalamRentang(halaqohId, dariTs, sampaiTs);
        // Santri sudah pindah, jadi tidak lagi muncul di rekap halaqoh
        // lama sama sekali (halaqoh_id ikut di-update saat pindah).
        expect(setoranHalaqohLama, isEmpty);

        final setoranHalaqohBaru = await db.setoranEntryDao
            .getByHalaqohDalamRentang(halaqohTujuan.id, dariTs, sampaiTs);
        // Riwayat lama (dicatat sebelum pindah) ikut terhitung di rekap
        // halaqoh baru.
        expect(setoranHalaqohBaru, hasLength(1));
        expect(setoranHalaqohBaru.first.ayatSampai, 10);
      },
    );

    test(
      'riwayat kehadiran ikut pindah halaqoh_id-nya (rekap halaqoh baru '
      'mencakup histori lama, rekap halaqoh lama tidak lagi '
      'menampilkannya)',
      () async {
        final halaqohTujuan = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Al-Kahfi',
          namaPencatatUtama: 'Ustadz Fauzi',
        );
        final santri = await santriRepo.tambahSantri(
          halaqohId: halaqohId,
          nama: 'Ahmad Fauzan',
          kelas: 'Kelas 3',
          noWaWali: '6281234560000',
          namaWali: 'Bu Nur Aini',
        );
        final kehadiranRepo = KehadiranRepository(db);
        await kehadiranRepo.catatKehadiran(
          santriId: santri.id,
          halaqohId: halaqohId,
          tanggal: DateTime(2026, 7, 20),
          status: StatusKehadiran.izin,
        );

        await santriRepo.pindahkanSantri(
          santriId: santri.id,
          halaqohIdBaru: halaqohTujuan.id,
        );

        final kehadiranHalaqohLama = await kehadiranRepo
            .getByHalaqohDalamRentang(
              halaqohId: halaqohId,
              dari: DateTime(2026, 7, 1),
              sampai: DateTime(2026, 7, 31, 23, 59, 59),
            );
        // Sebelum perbaikan, baris ini masih ikut ke-return di sini
        // karena halaqoh_id kehadiran tidak ikut di-update saat pindah
        // — persis bug "data tidak sinkron" yang dilaporkan.
        expect(kehadiranHalaqohLama, isEmpty);

        final kehadiranHalaqohBaru = await kehadiranRepo
            .getByHalaqohDalamRentang(
              halaqohId: halaqohTujuan.id,
              dari: DateTime(2026, 7, 1),
              sampai: DateTime(2026, 7, 31, 23, 59, 59),
            );
        expect(kehadiranHalaqohBaru, hasLength(1));
      },
    );

    test(
      'libur PERSONAL santri ikut pindah halaqoh_id-nya, libur GLOBAL '
      'halaqoh lama TIDAK ikut (bukan milik santri ini)',
      () async {
        final halaqohTujuan = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Al-Kahfi',
          namaPencatatUtama: 'Ustadz Fauzi',
        );
        final santri = await santriRepo.tambahSantri(
          halaqohId: halaqohId,
          nama: 'Ahmad Fauzan',
          kelas: 'Kelas 3',
          noWaWali: '6281234560000',
          namaWali: 'Bu Nur Aini',
        );
        final liburRepo = LiburRepository(db);
        // Libur personal santri ini di halaqoh lama.
        final liburPersonal = await liburRepo.catatLibur(
          halaqohId: halaqohId,
          santriId: santri.id,
          tanggalMulai: DateTime(2026, 7, 20),
          tanggalSelesai: DateTime(2026, 7, 22),
          label: 'Pulang kampung',
        );
        // Libur global halaqoh lama (santriId null) — harus tetap
        // tinggal di halaqoh lama, bukan ikut satu santri yang pindah.
        await liburRepo.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 7, 25),
          tanggalSelesai: DateTime(2026, 7, 25),
          label: 'Libur Jumat',
        );

        await santriRepo.pindahkanSantri(
          santriId: santri.id,
          halaqohIdBaru: halaqohTujuan.id,
        );

        final liburHalaqohLama = await liburRepo
            .streamByHalaqohDalamRentang(
              halaqohId: halaqohId,
              dari: DateTime(2026, 7, 1),
              sampai: DateTime(2026, 7, 31, 23, 59, 59),
            )
            .first;
        // Hanya libur global yang tersisa di halaqoh lama — libur
        // personal santri yang sudah pindah tidak boleh ketinggalan
        // (sebelum perbaikan, baris ini masih ada di sini karena
        // halaqoh_id-nya tidak ikut di-update saat pindah).
        expect(liburHalaqohLama, hasLength(1));
        expect(liburHalaqohLama.first.label, 'Libur Jumat');

        final liburHalaqohBaru = await liburRepo
            .streamByHalaqohDalamRentang(
              halaqohId: halaqohTujuan.id,
              dari: DateTime(2026, 7, 1),
              sampai: DateTime(2026, 7, 31, 23, 59, 59),
            )
            .first;
        expect(liburHalaqohBaru, hasLength(1));
        expect(liburHalaqohBaru.first.id, liburPersonal.id);
        expect(liburHalaqohBaru.first.santriId, santri.id);
      },
    );

    test('tidak melakukan apa-apa kalau tujuan sama dengan halaqoh asal', () async {
      final santri = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );

      await santriRepo.pindahkanSantri(
        santriId: santri.id,
        halaqohIdBaru: halaqohId,
      );

      final updated = await santriRepo.getById(santri.id);
      expect(updated!.halaqohId, halaqohId);
    });

    test('throws RecordNotFoundException kalau santri tidak ada', () async {
      final halaqohTujuan = await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Al-Kahfi',
        namaPencatatUtama: 'Ustadz Fauzi',
      );

      expect(
        () => santriRepo.pindahkanSantri(
          santriId: 'tidak-ada',
          halaqohIdBaru: halaqohTujuan.id,
        ),
        throwsA(isA<RecordNotFoundException>()),
      );
    });
  });

  group('SantriRepository.ubahDataSantri', () {
    test('partial update — hanya field yang diberikan yang berubah', () async {
      final santri = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );

      await santriRepo.ubahDataSantri(id: santri.id, kelas: 'Kelas 4');

      final updated = await santriRepo.getById(santri.id);
      expect(updated!.kelas, 'Kelas 4');
      // Field lain tidak ikut berubah.
      expect(updated.nama, 'Ahmad Fauzan');
      expect(updated.noWaWali, '6281234560000');
    });

    test('throws RecordNotFoundException kalau id tidak ada', () async {
      expect(
        () => santriRepo.ubahDataSantri(id: 'tidak-ada', nama: 'X'),
        throwsA(isA<RecordNotFoundException>()),
      );
    });
  });
}