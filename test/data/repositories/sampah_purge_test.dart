import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/data/repositories/santri_repository.dart';
import 'package:maqra/utils/timestamp.dart';

import '../../helpers/mock_path_provider.dart';
import '../../helpers/test_database.dart';

/// Test untuk auto-purge Sampah — [HalaqohRepository.purgeSampahKedaluwarsa]
/// dan [SantriRepository.purgeSampahKedaluwarsa]. Method-method ini
/// sebelumnya sudah ada tapi tidak pernah dipanggil dari `main()`, jadi
/// belum ada test yang memverifikasi perilakunya sama sekali.
///
/// [HalaqohDao.tandaiDihapus]/[SantriDao.tandaiDihapus] dipakai langsung
/// di sini (bukan lewat [HalaqohRepository.pindahkanKeSampahHalaqoh]/
/// [SantriRepository.pindahkanKeSampah]) supaya `deletedAt` bisa diatur ke
/// waktu mundur secara eksplisit ("31 hari lalu"), tanpa perlu memanipulasi
/// jam sistem — kedua method itu selalu memakai [AppTimestamp.now()] apa
/// adanya, tidak menerima timestamp custom.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late HalaqohRepository halaqohRepo;
  late SantriRepository santriRepo;

  const masaTenggangHari = HalaqohRepository.masaTenggangSampahHari;

  // purgeSampahKedaluwarsa (Halaqoh & Santri) sama-sama berujung memanggil
  // PhotoStorageHelper.hapusFotoSantri TANPA `baseDir` eksplisit — lihat
  // catatan yang sama di santri_repository_test.dart.
  setUpAll(() async {
    await mockPathProvider();
  });
  final now = AppTimestamp.now();
  final kedaluwarsa = now - ((masaTenggangHari + 1) * 86400); // 31 hari lalu
  final belumKedaluwarsa = now - ((masaTenggangHari - 1) * 86400); // 29 hari

  setUp(() {
    db = createTestDatabase();
    halaqohRepo = HalaqohRepository(db);
    santriRepo = SantriRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('HalaqohRepository.purgeSampahKedaluwarsa', () {
    test(
      'halaqoh yang deletedAt-nya lebih dari 30 hari lalu benar-benar '
      'terhapus permanen',
      () async {
        final halaqoh = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Kedaluwarsa',
          namaPencatatUtama: 'Ustadz Fauzi',
        );
        await db.halaqohDao.tandaiDihapus(halaqoh.id, kedaluwarsa);

        await halaqohRepo.purgeSampahKedaluwarsa();

        final result = await halaqohRepo.getById(halaqoh.id);
        expect(result, isNull);
      },
    );

    test(
      'halaqoh yang belum lewat 30 hari TIDAK ikut terhapus',
      () async {
        final halaqoh = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Masih Tenggang',
          namaPencatatUtama: 'Ustadz Fauzi',
        );
        await db.halaqohDao.tandaiDihapus(halaqoh.id, belumKedaluwarsa);

        await halaqohRepo.purgeSampahKedaluwarsa();

        final result = await halaqohRepo.getById(halaqoh.id);
        expect(
          result,
          isNotNull,
          reason: 'belum 30 hari, harus tetap ada di Sampah',
        );
      },
    );

    test(
      'santri di dalam halaqoh kedaluwarsa ikut terhapus lewat CASCADE',
      () async {
        final halaqoh = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Kedaluwarsa',
          namaPencatatUtama: 'Ustadz Fauzi',
        );
        final santri = await santriRepo.tambahSantri(
          halaqohId: halaqoh.id,
          nama: 'Ahmad Fauzan',
        );
        await db.halaqohDao.tandaiDihapus(halaqoh.id, kedaluwarsa);
        await db.santriDao.tandaiDihapus(santri.id, kedaluwarsa);

        await halaqohRepo.purgeSampahKedaluwarsa();

        final result = await santriRepo.getById(santri.id);
        expect(
          result,
          isNull,
          reason:
              'santri ikut terhapus permanen lewat ON DELETE CASCADE '
              'saat halaqoh induknya di-purge',
        );
      },
    );

    test('halaqoh yang belum di-Sampah sama sekali tidak tersentuh', () async {
      final halaqoh = await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Aktif',
        namaPencatatUtama: 'Ustadz Fauzi',
      );

      await halaqohRepo.purgeSampahKedaluwarsa();

      final result = await halaqohRepo.getById(halaqoh.id);
      expect(result, isNotNull);
    });
  });

  group('SantriRepository.purgeSampahKedaluwarsa', () {
    test(
      'santri independen (bukan ikut halaqoh) yang kedaluwarsa terhapus '
      'permanen',
      () async {
        final halaqoh = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Aktif',
          namaPencatatUtama: 'Ustadz Fauzi',
        );
        final santri = await santriRepo.tambahSantri(
          halaqohId: halaqoh.id,
          nama: 'Santri Dihapus Sendiri',
        );
        await db.santriDao.tandaiDihapus(santri.id, kedaluwarsa);

        await santriRepo.purgeSampahKedaluwarsa();

        final result = await santriRepo.getById(santri.id);
        expect(result, isNull);

        // Halaqoh induknya sendiri masih aktif — tidak boleh ikut
        // terhapus, karena hanya santrinya yang dihapus, bukan halaqoh.
        final halaqohResult = await halaqohRepo.getById(halaqoh.id);
        expect(halaqohResult, isNotNull);
      },
    );

    test(
      'santri independen yang belum lewat 30 hari TIDAK ikut terhapus',
      () async {
        final halaqoh = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Aktif',
          namaPencatatUtama: 'Ustadz Fauzi',
        );
        final santri = await santriRepo.tambahSantri(
          halaqohId: halaqoh.id,
          nama: 'Santri Masih Tenggang',
        );
        await db.santriDao.tandaiDihapus(santri.id, belumKedaluwarsa);

        await santriRepo.purgeSampahKedaluwarsa();

        final result = await santriRepo.getById(santri.id);
        expect(result, isNotNull);
      },
    );

    test(
      'santri aktif (tidak sedang di Sampah) tidak tersentuh',
      () async {
        final halaqoh = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Aktif',
          namaPencatatUtama: 'Ustadz Fauzi',
        );
        final santri = await santriRepo.tambahSantri(
          halaqohId: halaqoh.id,
          nama: 'Santri Aktif',
        );

        await santriRepo.purgeSampahKedaluwarsa();

        final result = await santriRepo.getById(santri.id);
        expect(result, isNotNull);
      },
    );
  });

  group('Auto-purge gabungan (urutan startup: Halaqoh dulu, baru Santri)', () {
    test(
      'halaqoh kedaluwarsa + santri independen kedaluwarsa terpisah, '
      'keduanya bersih terhapus tanpa error walau dipanggil berurutan',
      () async {
        final halaqohLama = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Lama',
          namaPencatatUtama: 'Ustadz Fauzi',
        );
        final santriDalamHalaqoh = await santriRepo.tambahSantri(
          halaqohId: halaqohLama.id,
          nama: 'Ikut Halaqoh',
        );
        await db.halaqohDao.tandaiDihapus(halaqohLama.id, kedaluwarsa);
        await db.santriDao.tandaiDihapus(santriDalamHalaqoh.id, kedaluwarsa);

        final halaqohAktif = await halaqohRepo.buatHalaqohBaru(
          namaHalaqoh: 'Halaqoh Aktif',
          namaPencatatUtama: 'Ustadz Zaid',
        );
        final santriIndependen = await santriRepo.tambahSantri(
          halaqohId: halaqohAktif.id,
          nama: 'Santri Independen',
        );
        await db.santriDao.tandaiDihapus(santriIndependen.id, kedaluwarsa);

        // Urutan sama seperti di main(): Halaqoh dulu, baru Santri.
        await halaqohRepo.purgeSampahKedaluwarsa();
        await santriRepo.purgeSampahKedaluwarsa();

        expect(await halaqohRepo.getById(halaqohLama.id), isNull);
        expect(await santriRepo.getById(santriDalamHalaqoh.id), isNull);
        expect(await santriRepo.getById(santriIndependen.id), isNull);
        expect(await halaqohRepo.getById(halaqohAktif.id), isNotNull);
      },
    );
  });
}
