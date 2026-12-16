import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/data/repositories/libur_repository.dart';
import 'package:maqra/data/repositories/repository_exceptions.dart';
import 'package:maqra/data/repositories/santri_repository.dart';

import '../../helpers/test_database.dart';

void main() {
  late AppDatabase db;
  late HalaqohRepository halaqohRepo;
  late SantriRepository santriRepo;
  late LiburRepository liburRepo;
  late String halaqohId;
  late String santriId;

  setUp(() async {
    db = createTestDatabase();
    halaqohRepo = HalaqohRepository(db);
    santriRepo = SantriRepository(db);
    liburRepo = LiburRepository(db);

    final halaqoh = await halaqohRepo.buatHalaqohBaru(
      namaHalaqoh: 'Halaqoh Ar-Rahman',
      namaPencatatUtama: 'Ustadz Ahmad',
    );
    halaqohId = halaqoh.id;

    // libur.santri_id punya FK constraint (ON DELETE CASCADE) ke
    // santri(id) dan foreign_keys diaktifkan di test database, jadi
    // santri harus benar-benar ada, tidak bisa pakai id fiktif.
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

  group('LiburRepository.catatLibur', () {
    test('santriId null menghasilkan libur GLOBAL', () async {
      final libur = await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 24),
        tanggalSelesai: DateTime(2026, 7, 24),
        label: 'Libur Jumat',
      );

      expect(libur.halaqohId, halaqohId);
      expect(libur.santriId, isNull);
      expect(libur.label, 'Libur Jumat');
    });

    test('santriId terisi menghasilkan libur PERSONAL', () async {
      final libur = await liburRepo.catatLibur(
        halaqohId: halaqohId,
        santriId: santriId,
        tanggalMulai: DateTime(2026, 7, 20),
        tanggalSelesai: DateTime(2026, 7, 22),
        label: 'Pulang kampung',
      );

      expect(libur.santriId, santriId);
    });

    test('rentang satu hari: tanggalMulai == tanggalSelesai', () async {
      final libur = await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 24),
        tanggalSelesai: DateTime(2026, 7, 24),
        label: 'Libur Jumat',
      );

      expect(libur.tanggalMulai, libur.tanggalSelesai);
    });

    test(
      'throws DomainConstraintException kalau tanggalSelesai sebelum '
      'tanggalMulai',
      () async {
        expect(
          () => liburRepo.catatLibur(
            halaqohId: halaqohId,
            tanggalMulai: DateTime(2026, 7, 24),
            tanggalSelesai: DateTime(2026, 7, 20),
            label: 'Rentang Salah',
          ),
          throwsA(isA<DomainConstraintException>()),
        );
      },
    );

    test('libur baru muncul di streamByHalaqohDalamRentang', () async {
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 24),
        tanggalSelesai: DateTime(2026, 7, 24),
        label: 'Libur Jumat',
      );

      final list = await liburRepo
          .streamByHalaqohDalamRentang(
            halaqohId: halaqohId,
            dari: DateTime(2026, 7, 1),
            sampai: DateTime(2026, 7, 31, 23, 59, 59),
          )
          .first;

      expect(list, hasLength(1));
      expect(list.first.label, 'Libur Jumat');
    });
  });

  group('LiburRepository.streamByHalaqohDalamRentang', () {
    test('mengembalikan libur global DAN personal dalam satu halaqoh', () async {
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 24),
        tanggalSelesai: DateTime(2026, 7, 24),
        label: 'Libur Jumat',
      );
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        santriId: santriId,
        tanggalMulai: DateTime(2026, 7, 20),
        tanggalSelesai: DateTime(2026, 7, 22),
        label: 'Pulang kampung',
      );

      final list = await liburRepo
          .streamByHalaqohDalamRentang(
            halaqohId: halaqohId,
            dari: DateTime(2026, 7, 1),
            sampai: DateTime(2026, 7, 31, 23, 59, 59),
          )
          .first;

      expect(list, hasLength(2));
    });

    test('hanya mengembalikan libur yang OVERLAP dengan rentang query', () async {
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 15),
        tanggalSelesai: DateTime(2026, 7, 15),
        label: 'Di dalam rentang',
      );
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 8, 15),
        tanggalSelesai: DateTime(2026, 8, 15),
        label: 'Di luar rentang',
      );

      final list = await liburRepo
          .streamByHalaqohDalamRentang(
            halaqohId: halaqohId,
            dari: DateTime(2026, 7, 1),
            sampai: DateTime(2026, 7, 31, 23, 59, 59),
          )
          .first;

      expect(list, hasLength(1));
      expect(list.first.label, 'Di dalam rentang');
    });

    test(
      'libur yang rentangnya MELINTASI batas query tetap ikut '
      '(overlap parsial, bukan harus tercakup penuh)',
      () async {
        await liburRepo.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 6, 28),
          tanggalSelesai: DateTime(2026, 7, 3),
          label: 'Libur Lintas Bulan',
        );

        final list = await liburRepo
            .streamByHalaqohDalamRentang(
              halaqohId: halaqohId,
              dari: DateTime(2026, 7, 1),
              sampai: DateTime(2026, 7, 31, 23, 59, 59),
            )
            .first;

        expect(list, hasLength(1));
      },
    );

    test('libur dari halaqoh lain tidak ikut terhitung', () async {
      final halaqohLain = await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Al-Kahfi',
        namaPencatatUtama: 'Ustadz Fauzi',
      );
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 15),
        tanggalSelesai: DateTime(2026, 7, 15),
        label: 'Halaqoh Ar-Rahman',
      );
      await liburRepo.catatLibur(
        halaqohId: halaqohLain.id,
        tanggalMulai: DateTime(2026, 7, 15),
        tanggalSelesai: DateTime(2026, 7, 15),
        label: 'Halaqoh Al-Kahfi',
      );

      final list = await liburRepo
          .streamByHalaqohDalamRentang(
            halaqohId: halaqohId,
            dari: DateTime(2026, 7, 1),
            sampai: DateTime(2026, 7, 31, 23, 59, 59),
          )
          .first;

      expect(list, hasLength(1));
      expect(list.first.label, 'Halaqoh Ar-Rahman');
    });
  });

  group('LiburRepository.getBySantriDalamRentang', () {
    test('mencakup libur GLOBAL halaqoh (santriId null)', () async {
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 24),
        tanggalSelesai: DateTime(2026, 7, 24),
        label: 'Libur Jumat',
      );

      final list = await liburRepo.getBySantriDalamRentang(
        halaqohId: halaqohId,
        santriId: santriId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 31, 23, 59, 59),
      );

      expect(list, hasLength(1));
      expect(list.first.santriId, isNull);
    });

    test('mencakup libur PERSONAL santri ini', () async {
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        santriId: santriId,
        tanggalMulai: DateTime(2026, 7, 20),
        tanggalSelesai: DateTime(2026, 7, 22),
        label: 'Pulang kampung',
      );

      final list = await liburRepo.getBySantriDalamRentang(
        halaqohId: halaqohId,
        santriId: santriId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 31, 23, 59, 59),
      );

      expect(list, hasLength(1));
      expect(list.first.santriId, santriId);
    });

    test('TIDAK mencakup libur personal milik santri lain', () async {
      final santriLain = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Bilal Musa',
        kelas: 'Kelas 3',
        noWaWali: '6281234560001',
        namaWali: 'Pak Musa',
      );
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        santriId: santriLain.id,
        tanggalMulai: DateTime(2026, 7, 20),
        tanggalSelesai: DateTime(2026, 7, 22),
        label: 'Libur santri lain',
      );

      final list = await liburRepo.getBySantriDalamRentang(
        halaqohId: halaqohId,
        santriId: santriId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 31, 23, 59, 59),
      );

      expect(list, isEmpty);
    });

    test('menggabungkan libur global dan personal santri ini sekaligus', () async {
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 24),
        tanggalSelesai: DateTime(2026, 7, 24),
        label: 'Libur Jumat',
      );
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        santriId: santriId,
        tanggalMulai: DateTime(2026, 7, 20),
        tanggalSelesai: DateTime(2026, 7, 22),
        label: 'Pulang kampung',
      );

      final list = await liburRepo.getBySantriDalamRentang(
        halaqohId: halaqohId,
        santriId: santriId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 31, 23, 59, 59),
      );

      expect(list, hasLength(2));
    });
  });

  group('LiburRepository.adaLiburPadaTanggal', () {
    test('true kalau tanggal jatuh dalam libur GLOBAL halaqoh', () async {
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 24),
        tanggalSelesai: DateTime(2026, 7, 24),
        label: 'Libur Jumat',
      );

      final ada = await liburRepo.adaLiburPadaTanggal(
        halaqohId: halaqohId,
        santriId: santriId,
        tanggal: DateTime(2026, 7, 24),
      );

      expect(ada, isTrue);
    });

    test('true kalau tanggal jatuh dalam libur PERSONAL santri ini', () async {
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        santriId: santriId,
        tanggalMulai: DateTime(2026, 7, 20),
        tanggalSelesai: DateTime(2026, 7, 22),
        label: 'Pulang kampung',
      );

      final ada = await liburRepo.adaLiburPadaTanggal(
        halaqohId: halaqohId,
        santriId: santriId,
        tanggal: DateTime(2026, 7, 21),
      );

      expect(ada, isTrue);
    });

    test(
      'false kalau tanggal jatuh dalam libur PERSONAL milik santri lain',
      () async {
        final santriLain = await santriRepo.tambahSantri(
          halaqohId: halaqohId,
          nama: 'Bilal Musa',
          kelas: 'Kelas 3',
          noWaWali: '6281234560001',
          namaWali: 'Pak Musa',
        );
        await liburRepo.catatLibur(
          halaqohId: halaqohId,
          santriId: santriLain.id,
          tanggalMulai: DateTime(2026, 7, 20),
          tanggalSelesai: DateTime(2026, 7, 22),
          label: 'Libur santri lain',
        );

        final ada = await liburRepo.adaLiburPadaTanggal(
          halaqohId: halaqohId,
          santriId: santriId,
          tanggal: DateTime(2026, 7, 21),
        );

        expect(ada, isFalse);
      },
    );

    test('false kalau tanggal di luar semua rentang libur', () async {
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 24),
        tanggalSelesai: DateTime(2026, 7, 24),
        label: 'Libur Jumat',
      );

      final ada = await liburRepo.adaLiburPadaTanggal(
        halaqohId: halaqohId,
        santriId: santriId,
        tanggal: DateTime(2026, 7, 25),
      );

      expect(ada, isFalse);
    });

    test(
      'batas rentang inklusif — tanggal tepat di tanggalMulai/tanggalSelesai '
      'dihitung sebagai libur',
      () async {
        await liburRepo.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 7, 20),
          tanggalSelesai: DateTime(2026, 7, 22),
          label: 'Libur Rentang',
        );

        final adaAwal = await liburRepo.adaLiburPadaTanggal(
          halaqohId: halaqohId,
          santriId: santriId,
          tanggal: DateTime(2026, 7, 20),
        );
        final adaAkhir = await liburRepo.adaLiburPadaTanggal(
          halaqohId: halaqohId,
          santriId: santriId,
          tanggal: DateTime(2026, 7, 22),
        );

        expect(adaAwal, isTrue);
        expect(adaAkhir, isTrue);
      },
    );
  });

  group('LiburRepository.catatLibur — tipe mingguan', () {
    test(
      'tipe:1, hariDalamMinggu:5, tanggalSelesai:null tersimpan benar',
      () async {
        final libur = await liburRepo.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 1, 2),
          label: 'Libur Jumat',
          tipe: 1,
          hariDalamMinggu: 5,
        );

        expect(libur.tipe, 1);
        expect(libur.hariDalamMinggu, 5);
        expect(libur.tanggalSelesai, isNull);
      },
    );

    test(
      'tipe:1 tanpa hariDalamMinggu melempar DomainConstraintException',
      () async {
        expect(
          () => liburRepo.catatLibur(
            halaqohId: halaqohId,
            tanggalMulai: DateTime(2026, 1, 2),
            label: 'Libur Mingguan',
            tipe: 1,
          ),
          throwsA(isA<DomainConstraintException>()),
        );
      },
    );

    test(
      'tipe:1, hariDalamMinggu:8 (invalid, di luar 1-7) melempar '
      'DomainConstraintException',
      () async {
        expect(
          () => liburRepo.catatLibur(
            halaqohId: halaqohId,
            tanggalMulai: DateTime(2026, 1, 2),
            label: 'Libur Mingguan',
            tipe: 1,
            hariDalamMinggu: 8,
          ),
          throwsA(isA<DomainConstraintException>()),
        );
      },
    );

    test(
      'tipe:1, tanggalSelesai diisi tapi < tanggalMulai melempar '
      'DomainConstraintException (pesan error sama seperti tipe:0)',
      () async {
        expect(
          () => liburRepo.catatLibur(
            halaqohId: halaqohId,
            tanggalMulai: DateTime(2026, 7, 24),
            tanggalSelesai: DateTime(2026, 7, 20),
            label: 'Libur Mingguan',
            tipe: 1,
            hariDalamMinggu: 5,
          ),
          throwsA(isA<DomainConstraintException>()),
        );
      },
    );

    // Regresi — pastikan seluruh test group lama (tipe:0 default)
    // tetap hijau tanpa modifikasi. Ditulis ulang di sini sebagai
    // sanity check tambahan, BUKAN pengganti group
    // 'LiburRepository.catatLibur' di atas yang sudah menutupi kasus
    // ini secara lebih lengkap.
    test(
      'tipe:0 (default, tidak diisi) tetap berperilaku seperti sebelumnya',
      () async {
        final libur = await liburRepo.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 7, 24),
          tanggalSelesai: DateTime(2026, 7, 24),
          label: 'Libur Jumat',
        );

        expect(libur.tipe, 0);
        expect(libur.hariDalamMinggu, isNull);
        expect(libur.tanggalSelesai, isNotNull);
      },
    );
  });

  group('LiburRepository — cek tanggal libur (tipe mingguan)', () {
    test(
      'baris tipe:1 Jumat mulai 1 Jan 2026 tanpa batas → true untuk Jumat '
      'jauh ke depan, false untuk Kamis minggu yang sama',
      () async {
        await liburRepo.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 1, 1),
          label: 'Libur Jumat',
          tipe: 1,
          hariDalamMinggu: DateTime.friday,
        );

        // 24 Jul 2026 adalah hari Jumat.
        final adaJumat = await liburRepo.adaLiburPadaTanggal(
          halaqohId: halaqohId,
          santriId: santriId,
          tanggal: DateTime(2026, 7, 24),
        );
        // 23 Jul 2026 adalah hari Kamis (minggu yang sama).
        final adaKamis = await liburRepo.adaLiburPadaTanggal(
          halaqohId: halaqohId,
          santriId: santriId,
          tanggal: DateTime(2026, 7, 23),
        );

        expect(adaJumat, isTrue);
        expect(adaKamis, isFalse);
      },
    );

    test(
      'tanggalSelesai diisi (mis. 30 Jun 2026) → tanggal setelah itu '
      'false meski weekday cocok',
      () async {
        await liburRepo.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 1, 1),
          tanggalSelesai: DateTime(2026, 6, 30),
          label: 'Libur Jumat (berakhir Juni)',
          tipe: 1,
          hariDalamMinggu: DateTime.friday,
        );

        // 26 Jun 2026 (Jumat) masih dalam batas.
        final sebelumBatas = await liburRepo.adaLiburPadaTanggal(
          halaqohId: halaqohId,
          santriId: santriId,
          tanggal: DateTime(2026, 6, 26),
        );
        // 3 Jul 2026 (Jumat) sudah lewat tanggalSelesai.
        final setelahBatas = await liburRepo.adaLiburPadaTanggal(
          halaqohId: halaqohId,
          santriId: santriId,
          tanggal: DateTime(2026, 7, 3),
        );

        expect(sebelumBatas, isTrue);
        expect(setelahBatas, isFalse);
      },
    );

    test(
      'tanggal SEBELUM tanggalMulai aturan mingguan → false meski weekday '
      'cocok',
      () async {
        await liburRepo.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 7, 1),
          label: 'Libur Jumat (mulai Juli)',
          tipe: 1,
          hariDalamMinggu: DateTime.friday,
        );

        // 26 Jun 2026 (Jumat) sebelum tanggalMulai 1 Jul 2026.
        final sebelumMulai = await liburRepo.adaLiburPadaTanggal(
          halaqohId: halaqohId,
          santriId: santriId,
          tanggal: DateTime(2026, 6, 26),
        );

        expect(sebelumMulai, isFalse);
      },
    );

    test(
      'baris tipe:0 dan tipe:1 aktif bersamaan di halaqoh sama → keduanya '
      'terdeteksi benar independen',
      () async {
        await liburRepo.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 7, 1),
          tanggalSelesai: DateTime(2026, 7, 1),
          label: 'Libur Rentang',
        );
        await liburRepo.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 1, 1),
          label: 'Libur Jumat',
          tipe: 1,
          hariDalamMinggu: DateTime.friday,
        );

        // 1 Jul 2026 adalah hari Rabu — dicakup baris tipe:0 saja.
        final adaRentang = await liburRepo.adaLiburPadaTanggal(
          halaqohId: halaqohId,
          santriId: santriId,
          tanggal: DateTime(2026, 7, 1),
        );
        // 3 Jul 2026 adalah hari Jumat — dicakup baris tipe:1 saja.
        final adaMingguan = await liburRepo.adaLiburPadaTanggal(
          halaqohId: halaqohId,
          santriId: santriId,
          tanggal: DateTime(2026, 7, 3),
        );
        // 2 Jul 2026 (Kamis) tidak dicakup baris manapun.
        final tidakAda = await liburRepo.adaLiburPadaTanggal(
          halaqohId: halaqohId,
          santriId: santriId,
          tanggal: DateTime(2026, 7, 2),
        );

        expect(adaRentang, isTrue);
        expect(adaMingguan, isTrue);
        expect(tidakAda, isFalse);
      },
    );
  });

  group('LiburRepository — query rentang tipe mingguan', () {
    test(
      'getByHalaqohDalamRentang dengan baris tipe:1 tanpa batas → muncul '
      'untuk rentang query manapun setelah tanggalMulai',
      () async {
        await liburRepo.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 1, 1),
          label: 'Libur Jumat',
          tipe: 1,
          hariDalamMinggu: DateTime.friday,
        );

        final list = await liburRepo.getBySantriDalamRentang(
          halaqohId: halaqohId,
          santriId: santriId,
          dari: DateTime(2026, 12, 1),
          sampai: DateTime(2026, 12, 31, 23, 59, 59),
        );

        expect(list, hasLength(1));
        expect(list.first.tipe, 1);
      },
    );

    test(
      'baris tipe:1 yang tanggalMulai > sampai (rentang query) tidak muncul',
      () async {
        await liburRepo.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 12, 1),
          label: 'Libur Jumat (mulai Desember)',
          tipe: 1,
          hariDalamMinggu: DateTime.friday,
        );

        final list = await liburRepo.getBySantriDalamRentang(
          halaqohId: halaqohId,
          santriId: santriId,
          dari: DateTime(2026, 7, 1),
          sampai: DateTime(2026, 7, 31, 23, 59, 59),
        );

        expect(list, isEmpty);
      },
    );

    test(
      'baris tipe:1 yang tanggalSelesai < dari (rentang query) tidak muncul',
      () async {
        await liburRepo.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 1, 1),
          tanggalSelesai: DateTime(2026, 6, 30),
          label: 'Libur Jumat (berakhir Juni)',
          tipe: 1,
          hariDalamMinggu: DateTime.friday,
        );

        final list = await liburRepo.getBySantriDalamRentang(
          halaqohId: halaqohId,
          santriId: santriId,
          dari: DateTime(2026, 7, 1),
          sampai: DateTime(2026, 7, 31, 23, 59, 59),
        );

        expect(list, isEmpty);
      },
    );
  });

  group('LiburRepository.ubahLibur', () {
    test('mengubah rentang tanggal dan label', () async {
      final libur = await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 20),
        tanggalSelesai: DateTime(2026, 7, 20),
        label: 'Label Lama',
      );

      final updated = await liburRepo.ubahLibur(
        id: libur.id,
        tanggalMulai: DateTime(2026, 7, 21),
        tanggalSelesai: DateTime(2026, 7, 23),
        label: 'Label Baru',
      );

      expect(updated.label, 'Label Baru');
      expect(
        updated.tanggalMulai,
        DateTime(2026, 7, 21).millisecondsSinceEpoch ~/ 1000,
      );
    });

    test('cakupan global/personal (santriId) tidak berubah lewat ubahLibur', () async {
      final libur = await liburRepo.catatLibur(
        halaqohId: halaqohId,
        santriId: santriId,
        tanggalMulai: DateTime(2026, 7, 20),
        tanggalSelesai: DateTime(2026, 7, 20),
        label: 'Pulang kampung',
      );

      final updated = await liburRepo.ubahLibur(
        id: libur.id,
        tanggalMulai: DateTime(2026, 7, 21),
        tanggalSelesai: DateTime(2026, 7, 21),
        label: 'Pulang kampung (revisi)',
      );

      expect(updated.santriId, santriId);
    });

    test(
      'throws DomainConstraintException kalau tanggalSelesai baru sebelum '
      'tanggalMulai baru',
      () async {
        final libur = await liburRepo.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 7, 20),
          tanggalSelesai: DateTime(2026, 7, 20),
          label: 'Libur',
        );

        expect(
          () => liburRepo.ubahLibur(
            id: libur.id,
            tanggalMulai: DateTime(2026, 7, 25),
            tanggalSelesai: DateTime(2026, 7, 20),
            label: 'Libur',
          ),
          throwsA(isA<DomainConstraintException>()),
        );
      },
    );

    test('throws RecordNotFoundException kalau id tidak ada', () async {
      expect(
        () => liburRepo.ubahLibur(
          id: 'tidak-ada',
          tanggalMulai: DateTime(2026, 7, 20),
          tanggalSelesai: DateTime(2026, 7, 20),
          label: 'Libur',
        ),
        throwsA(isA<RecordNotFoundException>()),
      );
    });
  });

  group('LiburRepository.hapusLibur', () {
    test('record benar-benar hilang setelah dihapus', () async {
      final libur = await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 20),
        tanggalSelesai: DateTime(2026, 7, 20),
        label: 'Libur Jumat',
      );

      await liburRepo.hapusLibur(libur.id);

      final list = await liburRepo
          .streamByHalaqohDalamRentang(
            halaqohId: halaqohId,
            dari: DateTime(2026, 7, 1),
            sampai: DateTime(2026, 7, 31, 23, 59, 59),
          )
          .first;
      expect(list, isEmpty);
    });

    test('menghapus satu libur tidak memengaruhi libur lain', () async {
      final liburDihapus = await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 20),
        tanggalSelesai: DateTime(2026, 7, 20),
        label: 'Dihapus',
      );
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 24),
        tanggalSelesai: DateTime(2026, 7, 24),
        label: 'Tetap Ada',
      );

      await liburRepo.hapusLibur(liburDihapus.id);

      final list = await liburRepo
          .streamByHalaqohDalamRentang(
            halaqohId: halaqohId,
            dari: DateTime(2026, 7, 1),
            sampai: DateTime(2026, 7, 31, 23, 59, 59),
          )
          .first;
      expect(list, hasLength(1));
      expect(list.first.label, 'Tetap Ada');
    });
  });
}
