import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/data/repositories/libur_repository.dart';
import 'package:maqra/data/repositories/repository_exceptions.dart';
import 'package:maqra/data/repositories/santri_repository.dart';
import 'package:maqra/providers/libur_provider.dart';

import '../helpers/test_database.dart';

void main() {
  late AppDatabase db;
  late HalaqohRepository halaqohRepo;
  late SantriRepository santriRepo;
  late LiburProvider provider;
  late String halaqohId;
  late String santriId;

  setUp(() async {
    db = createTestDatabase();
    halaqohRepo = HalaqohRepository(db);
    santriRepo = SantriRepository(db);
    provider = LiburProvider(LiburRepository(db));

    final halaqoh = await halaqohRepo.buatHalaqohBaru(
      namaHalaqoh: 'Halaqoh Ar-Rahman',
      namaPencatatUtama: 'Ustadz Ahmad',
    );
    halaqohId = halaqoh.id;

    // libur.santri_id punya FK constraint dan foreign_keys aktif di
    // test database, jadi santri harus benar-benar ada.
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

  group('LiburProvider.catatLibur', () {
    test('menyimpan libur global lewat repository dan mengembalikan hasilnya', () async {
      final libur = await provider.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 24),
        tanggalSelesai: DateTime(2026, 7, 24),
        label: 'Libur Jumat',
      );

      expect(libur.santriId, isNull);
      expect(libur.label, 'Libur Jumat');
    });

    test('menyimpan libur personal saat santriId diberikan', () async {
      final libur = await provider.catatLibur(
        halaqohId: halaqohId,
        santriId: santriId,
        tanggalMulai: DateTime(2026, 7, 20),
        tanggalSelesai: DateTime(2026, 7, 22),
        label: 'Pulang kampung',
      );

      expect(libur.santriId, santriId);
    });

    test('isSaving true selama proses, kembali false setelah selesai', () async {
      expect(provider.isSaving, isFalse);

      final future = provider.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 24),
        tanggalSelesai: DateTime(2026, 7, 24),
        label: 'Libur Jumat',
      );

      // Segera setelah dipanggil (sebelum await selesai), isSaving sudah
      // di-flip ke true secara sinkron di awal method.
      expect(provider.isSaving, isTrue);

      await future;
      expect(provider.isSaving, isFalse);
    });

    test('memberi tahu listener saat mulai dan selesai menyimpan', () async {
      var notifyCount = 0;
      provider.addListener(() => notifyCount++);

      await provider.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 24),
        tanggalSelesai: DateTime(2026, 7, 24),
        label: 'Libur Jumat',
      );

      // Minimal 2 kali: sekali saat isSaving jadi true, sekali saat
      // selesai (isSaving kembali false).
      expect(notifyCount, greaterThanOrEqualTo(2));
    });

    test('errorMessage null di jalur sukses', () async {
      await provider.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 24),
        tanggalSelesai: DateTime(2026, 7, 24),
        label: 'Libur Jumat',
      );

      expect(provider.errorMessage, isNull);
    });

    test(
      'errorMessage terisi dan exception di-rethrow kalau rentang tanggal '
      'tidak valid',
      () async {
        await expectLater(
          provider.catatLibur(
            halaqohId: halaqohId,
            tanggalMulai: DateTime(2026, 7, 24),
            tanggalSelesai: DateTime(2026, 7, 20),
            label: 'Rentang Salah',
          ),
          throwsA(isA<DomainConstraintException>()),
        );

        expect(provider.errorMessage, isNotNull);
        expect(provider.isSaving, isFalse);
      },
    );

    test(
      'meneruskan tipe dan hariDalamMinggu apa adanya ke repository',
      () async {
        final libur = await provider.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 1, 1),
          label: 'Libur Jumat',
          tipe: 1,
          hariDalamMinggu: 5,
        );

        expect(libur.tipe, 1);
        expect(libur.hariDalamMinggu, 5);
        expect(libur.tanggalSelesai, isNull);
      },
    );
  });

  group('LiburProvider.ubahLibur', () {
    test('mengubah label dan rentang via repository', () async {
      final libur = await provider.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 24),
        tanggalSelesai: DateTime(2026, 7, 24),
        label: 'Label Lama',
      );

      final updated = await provider.ubahLibur(
        id: libur.id,
        tanggalMulai: DateTime(2026, 7, 25),
        tanggalSelesai: DateTime(2026, 7, 26),
        label: 'Label Baru',
      );

      expect(updated.label, 'Label Baru');
    });

    test('errorMessage terisi dan exception di-rethrow kalau id tidak ada', () async {
      await expectLater(
        provider.ubahLibur(
          id: 'tidak-ada',
          tanggalMulai: DateTime(2026, 7, 24),
          tanggalSelesai: DateTime(2026, 7, 24),
          label: 'Libur',
        ),
        throwsA(isA<RecordNotFoundException>()),
      );

      expect(provider.errorMessage, isNotNull);
      expect(provider.isSaving, isFalse);
    });

    test(
      'meneruskan tipe dan hariDalamMinggu apa adanya ke repository',
      () async {
        final libur = await provider.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 7, 24),
          tanggalSelesai: DateTime(2026, 7, 24),
          label: 'Label Lama',
        );

        final updated = await provider.ubahLibur(
          id: libur.id,
          tanggalMulai: DateTime(2026, 1, 1),
          label: 'Libur Jumat',
          tipe: 1,
          hariDalamMinggu: 5,
        );

        expect(updated.tipe, 1);
        expect(updated.hariDalamMinggu, 5);
        expect(updated.tanggalSelesai, isNull);
      },
    );
  });

  group('LiburProvider.hapusLibur', () {
    test('menghapus libur lewat repository', () async {
      final libur = await provider.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 24),
        tanggalSelesai: DateTime(2026, 7, 24),
        label: 'Libur Jumat',
      );

      await provider.hapusLibur(libur.id);

      final list = await provider
          .streamByHalaqohDalamRentang(
            halaqohId: halaqohId,
            dari: DateTime(2026, 7, 1),
            sampai: DateTime(2026, 7, 31, 23, 59, 59),
          )
          .first;
      expect(list, isEmpty);
    });
  });

  group('LiburProvider.adaLiburPadaTanggal', () {
    test('true kalau ada libur (global atau personal) pada tanggal itu', () async {
      await provider.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 24),
        tanggalSelesai: DateTime(2026, 7, 24),
        label: 'Libur Jumat',
      );

      final ada = await provider.adaLiburPadaTanggal(
        halaqohId: halaqohId,
        santriId: santriId,
        tanggal: DateTime(2026, 7, 24),
      );

      expect(ada, isTrue);
    });

    test('false kalau tidak ada libur pada tanggal itu', () async {
      final ada = await provider.adaLiburPadaTanggal(
        halaqohId: halaqohId,
        santriId: santriId,
        tanggal: DateTime(2026, 7, 24),
      );

      expect(ada, isFalse);
    });
  });

  group(
    'LiburProvider.streamByHalaqohDalamRentang / getBySantriDalamRentang',
    () {
      test('meneruskan hasil query repository apa adanya', () async {
        await provider.catatLibur(
          halaqohId: halaqohId,
          tanggalMulai: DateTime(2026, 7, 15),
          tanggalSelesai: DateTime(2026, 7, 15),
          label: 'Libur Halaqoh',
        );
        await provider.catatLibur(
          halaqohId: halaqohId,
          santriId: santriId,
          tanggalMulai: DateTime(2026, 7, 20),
          tanggalSelesai: DateTime(2026, 7, 20),
          label: 'Libur Personal',
        );

        final byHalaqoh = await provider
            .streamByHalaqohDalamRentang(
              halaqohId: halaqohId,
              dari: DateTime(2026, 7, 1),
              sampai: DateTime(2026, 7, 31, 23, 59, 59),
            )
            .first;
        final bySantri = await provider.getBySantriDalamRentang(
          halaqohId: halaqohId,
          santriId: santriId,
          dari: DateTime(2026, 7, 1),
          sampai: DateTime(2026, 7, 31, 23, 59, 59),
        );

        expect(byHalaqoh, hasLength(2));
        expect(bySantri, hasLength(2));
      });
    },
  );
}
