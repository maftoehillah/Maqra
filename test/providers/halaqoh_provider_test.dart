import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/providers/halaqoh_provider.dart';

import '../helpers/mock_path_provider.dart';
import '../helpers/test_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late HalaqohProvider provider;

  // Provider ini mendelegasikan ke HalaqohRepository.hapusPermanenDariSampah,
  // yang memanggil PhotoStorageHelper.hapusFotoSantri TANPA `baseDir`
  // eksplisit — lihat catatan yang sama di santri_repository_test.dart.
  setUpAll(() async {
    await mockPathProvider();
  });

  setUp(() {
    db = createTestDatabase();
    provider = HalaqohProvider(HalaqohRepository(db));
  });

  tearDown(() async {
    await db.close();
  });

  group('HalaqohProvider.buatHalaqohBaru', () {
    test('menyimpan halaqoh lewat repository dan mengembalikan hasilnya', () async {
      final halaqoh = await provider.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Ar-Rahman',
        namaPencatatUtama: 'Ustadz Ahmad',
      );

      expect(halaqoh.nama, 'Halaqoh Ar-Rahman');
      expect(halaqoh.isArchived, isFalse);
    });

    test('pondok kosong/whitespace dinormalisasi jadi null', () async {
      final halaqoh = await provider.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Ar-Rahman',
        pondok: '   ',
        namaPencatatUtama: 'Ustadz Ahmad',
      );

      expect(halaqoh.pondok, isNull);
    });

    test('pondok terisi ikut di-trim sebelum disimpan', () async {
      final halaqoh = await provider.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Ar-Rahman',
        pondok: '  Pondok Al-Falah  ',
        namaPencatatUtama: 'Ustadz Ahmad',
      );

      expect(halaqoh.pondok, 'Pondok Al-Falah');
    });

    test('pondok null tetap null (bukan dipaksa string kosong)', () async {
      final halaqoh = await provider.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Ar-Rahman',
        namaPencatatUtama: 'Ustadz Ahmad',
      );

      expect(halaqoh.pondok, isNull);
    });

    test('isSaving true selama proses, false setelah selesai', () async {
      expect(provider.isSaving, isFalse);

      final future = provider.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Ar-Rahman',
        namaPencatatUtama: 'Ustadz Ahmad',
      );

      expect(provider.isSaving, isTrue);
      await future;
      expect(provider.isSaving, isFalse);
    });

    test('notifyListeners dipanggil saat mulai dan selesai', () async {
      var notifyCount = 0;
      provider.addListener(() => notifyCount++);

      await provider.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Ar-Rahman',
        namaPencatatUtama: 'Ustadz Ahmad',
      );

      expect(notifyCount, greaterThanOrEqualTo(2));
    });

    test('halaqoh baru muncul di streamActiveHalaqoh', () async {
      await provider.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Ar-Rahman',
        namaPencatatUtama: 'Ustadz Ahmad',
      );

      final list = await provider.streamActiveHalaqoh().first;
      expect(list, hasLength(1));
      expect(list.first.nama, 'Halaqoh Ar-Rahman');
    });
  });

  group('HalaqohProvider arsip', () {
    test('arsipkanHalaqoh memindahkan halaqoh keluar dari daftar aktif', () async {
      final halaqoh = await provider.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Ar-Rahman',
        namaPencatatUtama: 'Ustadz Ahmad',
      );

      await provider.arsipkanHalaqoh(halaqoh.id);

      final active = await provider.streamActiveHalaqoh().first;
      expect(active, isEmpty);

      final archived = await provider.streamArchivedHalaqoh().first;
      expect(archived, hasLength(1));
      expect(archived.first.id, halaqoh.id);
    });

    test('aktifkanKembaliHalaqoh mengembalikan ke daftar aktif', () async {
      final halaqoh = await provider.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Ar-Rahman',
        namaPencatatUtama: 'Ustadz Ahmad',
      );
      await provider.arsipkanHalaqoh(halaqoh.id);

      await provider.aktifkanKembaliHalaqoh(halaqoh.id);

      final active = await provider.streamActiveHalaqoh().first;
      expect(active, hasLength(1));
    });
  });

  group('HalaqohProvider — fitur Sampah', () {
    test(
      'pindahkanKeSampahHalaqoh menghilangkan halaqoh dari streamActiveHalaqoh',
      () async {
        final halaqoh = await provider.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Ar-Rahman',
          namaPencatatUtama: 'Ustadz Ahmad',
        );

        await provider.pindahkanKeSampahHalaqoh(halaqoh.id);

        final active = await provider.streamActiveHalaqoh().first;
        expect(active, isEmpty);
        final sampah = await provider.streamSampahHalaqoh().first;
        expect(sampah, hasLength(1));
      },
    );

    test(
      'pulihkanDariSampahHalaqoh mengembalikan halaqoh ke daftar aktif',
      () async {
        final halaqoh = await provider.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Ar-Rahman',
          namaPencatatUtama: 'Ustadz Ahmad',
        );
        await provider.pindahkanKeSampahHalaqoh(halaqoh.id);

        await provider.pulihkanDariSampahHalaqoh(halaqoh.id);

        final active = await provider.streamActiveHalaqoh().first;
        expect(active, hasLength(1));
      },
    );

    test(
      'hapusPermanenDariSampah — halaqoh benar-benar hilang setelah dihapus',
      () async {
        final halaqoh = await provider.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Ar-Rahman',
          namaPencatatUtama: 'Ustadz Ahmad',
        );
        await provider.pindahkanKeSampahHalaqoh(halaqoh.id);

        await provider.hapusPermanenDariSampah(halaqoh.id);

        final result = await provider.streamById(halaqoh.id).first;
        expect(result, isNull);
      },
    );
  });

  group('HalaqohProvider.streamById', () {
    test('mengembalikan null kalau id tidak ada', () async {
      final result = await provider.streamById('tidak-ada').first;
      expect(result, isNull);
    });
  });
}
