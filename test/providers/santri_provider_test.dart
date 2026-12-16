import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/data/repositories/santri_repository.dart';
import 'package:maqra/providers/santri_provider.dart';

import '../helpers/mock_path_provider.dart';
import '../helpers/test_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late HalaqohRepository halaqohRepo;
  late SantriProvider provider;
  late String halaqohId;

  // Provider ini mendelegasikan ke SantriRepository.hapusPermanenDariSampah,
  // yang memanggil PhotoStorageHelper.hapusFotoSantri TANPA `baseDir`
  // eksplisit — lihat catatan yang sama di santri_repository_test.dart.
  setUpAll(() async {
    await mockPathProvider();
  });

  setUp(() async {
    db = createTestDatabase();
    halaqohRepo = HalaqohRepository(db);
    provider = SantriProvider(SantriRepository(db));

    final halaqoh = await halaqohRepo.buatHalaqohBaru(
      namaHalaqoh: 'Halaqoh Ar-Rahman',
      namaPencatatUtama: 'Ustadz Ahmad',
    );
    halaqohId = halaqoh.id;
  });

  tearDown(() async {
    await db.close();
  });

  group('SantriProvider.tambahSantri', () {
    test('menyimpan data santri lengkap lewat repository', () async {
      final santri = await provider.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );

      expect(santri.nama, 'Ahmad Fauzan');
      expect(santri.isArchived, isFalse);
    });

    test('isSaving true selama proses, false setelah selesai', () async {
      expect(provider.isSaving, isFalse);

      final future = provider.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );

      expect(provider.isSaving, isTrue);
      await future;
      expect(provider.isSaving, isFalse);
    });

    test('notifyListeners dipanggil saat mulai dan selesai', () async {
      var notifyCount = 0;
      provider.addListener(() => notifyCount++);

      await provider.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );

      expect(notifyCount, greaterThanOrEqualTo(2));
    });

    test('santri baru muncul di streamByHalaqoh', () async {
      await provider.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );

      final list = await provider.streamByHalaqoh(halaqohId).first;
      expect(list, hasLength(1));
    });
  });

  group('SantriProvider.searchByNama', () {
    test('filter partial match diteruskan ke repository', () async {
      await provider.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );
      await provider.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Bilal Musa',
        kelas: 'Kelas 3',
        noWaWali: '6281234560001',
        namaWali: 'Pak Musa',
      );

      final result = await provider.searchByNama(halaqohId, 'Ahmad').first;
      expect(result, hasLength(1));
      expect(result.first.nama, 'Ahmad Fauzan');
    });
  });

  group('SantriProvider arsip', () {
    test('arsipkanSantri memindahkan santri ke daftar terarsip', () async {
      final santri = await provider.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );

      await provider.arsipkanSantri(santri.id);

      final active = await provider.streamByHalaqoh(halaqohId).first;
      expect(active, isEmpty);

      final archived = await provider.streamArchivedSantri(halaqohId).first;
      expect(archived, hasLength(1));
    });

    test('aktifkanKembaliSantri mengembalikan ke daftar aktif', () async {
      final santri = await provider.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );
      await provider.arsipkanSantri(santri.id);

      await provider.aktifkanKembaliSantri(santri.id);

      final active = await provider.streamByHalaqoh(halaqohId).first;
      expect(active, hasLength(1));
    });
  });

  group('SantriProvider.ubahDataSantri', () {
    test('partial update — hanya field yang diberikan yang berubah', () async {
      final santri = await provider.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );

      await provider.ubahDataSantri(id: santri.id, kelas: 'Kelas 4');

      final updated = await provider.getById(santri.id);
      expect(updated!.kelas, 'Kelas 4');
      expect(updated.nama, 'Ahmad Fauzan');
    });
  });

  group('SantriProvider.pindahkanSantri', () {
    test('halaqohId santri berubah ke halaqoh tujuan', () async {
      final halaqohTujuan = await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Al-Kahfi',
        namaPencatatUtama: 'Ustadz Fauzi',
      );
      final santri = await provider.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );

      await provider.pindahkanSantri(
        santriId: santri.id,
        halaqohIdBaru: halaqohTujuan.id,
      );

      final updated = await provider.getById(santri.id);
      expect(updated!.halaqohId, halaqohTujuan.id);
    });
  });

  group('SantriProvider — fitur Sampah', () {
    test(
      'pindahkanKeSampah menghilangkan santri dari streamByHalaqoh',
      () async {
        final santri = await provider.tambahSantri(
          halaqohId: halaqohId,
          nama: 'Ahmad Fauzan',
          kelas: 'Kelas 3',
          noWaWali: '6281234560000',
          namaWali: 'Bu Nur Aini',
        );

        await provider.pindahkanKeSampah(santri.id);

        final active = await provider.streamByHalaqoh(halaqohId).first;
        expect(active, isEmpty);
        final sampah = await provider.streamSampahSantri().first;
        expect(sampah, hasLength(1));
      },
    );

    test('pulihkanDariSampah mengembalikan santri ke daftar aktif', () async {
      final santri = await provider.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
      );
      await provider.pindahkanKeSampah(santri.id);

      await provider.pulihkanDariSampah(santri.id);

      final active = await provider.streamByHalaqoh(halaqohId).first;
      expect(active, hasLength(1));
    });

    test(
      'hapusPermanenDariSampah — record benar-benar hilang setelah dihapus',
      () async {
        final santri = await provider.tambahSantri(
          halaqohId: halaqohId,
          nama: 'Ahmad Fauzan',
          kelas: 'Kelas 3',
          noWaWali: '6281234560000',
          namaWali: 'Bu Nur Aini',
        );
        await provider.pindahkanKeSampah(santri.id);

        await provider.hapusPermanenDariSampah(santri.id);

        final result = await provider.getById(santri.id);
        expect(result, isNull);
      },
    );
  });

  group('SantriProvider.streamById', () {
    test('mengembalikan null kalau id tidak ada', () async {
      final result = await provider.streamById('tidak-ada').first;
      expect(result, isNull);
    });
  });
}
