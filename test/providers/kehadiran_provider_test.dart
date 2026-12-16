import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/data/repositories/kehadiran_repository.dart';
import 'package:maqra/data/repositories/repository_exceptions.dart';
import 'package:maqra/data/repositories/santri_repository.dart';
import 'package:maqra/providers/kehadiran_provider.dart';

import '../helpers/test_database.dart';

void main() {
  late AppDatabase db;
  late HalaqohRepository halaqohRepo;
  late SantriRepository santriRepo;
  late KehadiranProvider provider;
  late String halaqohId;
  late String santriId;

  setUp(() async {
    db = createTestDatabase();
    halaqohRepo = HalaqohRepository(db);
    santriRepo = SantriRepository(db);
    provider = KehadiranProvider(KehadiranRepository(db));

    final halaqoh = await halaqohRepo.buatHalaqohBaru(
      namaHalaqoh: 'Halaqoh Ar-Rahman',
      namaPencatatUtama: 'Ustadz Ahmad',
    );
    halaqohId = halaqoh.id;

    // kehadiran.santri_id punya FK constraint dan foreign_keys aktif
    // di test database, jadi santri harus benar-benar ada.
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

  group('KehadiranProvider.catatKehadiran', () {
    test('menyimpan kehadiran lewat repository dan mengembalikan hasilnya', () async {
      final kehadiran = await provider.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.sakit,
        catatan: 'Demam',
      );

      expect(kehadiran.status, 'sakit');
      expect(kehadiran.catatan, 'Demam');
    });

    test('isSaving true selama proses, kembali false setelah selesai', () async {
      expect(provider.isSaving, isFalse);

      final future = provider.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.izin,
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

      await provider.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.izin,
      );

      // Minimal 2 kali: sekali saat isSaving jadi true, sekali saat
      // selesai (isSaving kembali false).
      expect(notifyCount, greaterThanOrEqualTo(2));
    });

    test('errorMessage null di jalur sukses', () async {
      await provider.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.izin,
      );

      expect(provider.errorMessage, isNull);
    });
  });

  group('KehadiranProvider.ubahKehadiran', () {
    test('mengubah status via repository', () async {
      final kehadiran = await provider.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.izin,
      );

      final updated = await provider.ubahKehadiran(
        id: kehadiran.id,
        status: StatusKehadiran.sakit,
      );

      expect(updated.status, 'sakit');
    });

    test('errorMessage terisi dan exception di-rethrow kalau id tidak ada', () async {
      await expectLater(
        provider.ubahKehadiran(id: 'tidak-ada', status: StatusKehadiran.sakit),
        throwsA(isA<RecordNotFoundException>()),
      );

      expect(provider.errorMessage, isNotNull);
      expect(provider.isSaving, isFalse);
    });
  });

  group('KehadiranProvider.hapusKehadiran', () {
    test('menghapus kehadiran lewat repository', () async {
      final kehadiran = await provider.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.izin,
      );

      await provider.hapusKehadiran(kehadiran.id);

      final list = await provider.streamBySantri(santriId).first;
      expect(list, isEmpty);
    });
  });

  group('KehadiranProvider.adaKehadiranPadaTanggal', () {
    test('true kalau sudah ada kehadiran pada tanggal itu', () async {
      await provider.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.izin,
      );

      final ada = await provider.adaKehadiranPadaTanggal(
        santriId,
        DateTime(2026, 7, 20),
      );

      expect(ada, isTrue);
    });

    test('false kalau tanggal berbeda', () async {
      await provider.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.izin,
      );

      final ada = await provider.adaKehadiranPadaTanggal(
        santriId,
        DateTime(2026, 7, 21),
      );

      expect(ada, isFalse);
    });
  });

  group('KehadiranProvider.getBySantriDalamRentang / getByHalaqohDalamRentang', () {
    test('meneruskan hasil query repository apa adanya', () async {
      await provider.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 15),
        status: StatusKehadiran.sakit,
      );

      final bySantri = await provider.getBySantriDalamRentang(
        santriId: santriId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 31, 23, 59, 59),
      );
      final byHalaqoh = await provider.getByHalaqohDalamRentang(
        halaqohId: halaqohId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 31, 23, 59, 59),
      );

      expect(bySantri, hasLength(1));
      expect(byHalaqoh, hasLength(1));
    });
  });
}
