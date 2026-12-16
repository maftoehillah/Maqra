import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/data/repositories/pencatat_repository.dart';
import 'package:maqra/data/repositories/repository_exceptions.dart';
import 'package:maqra/data/repositories/santri_repository.dart';
import 'package:maqra/data/repositories/ujian_kenaikan_repository.dart';
import 'package:maqra/providers/ujian_kenaikan_provider.dart';

import '../helpers/test_database.dart';

void main() {
  late AppDatabase db;
  late HalaqohRepository halaqohRepo;
  late SantriRepository santriRepo;
  late PencatatRepository pencatatRepo;
  late UjianKenaikanProvider provider;
  late String halaqohId;
  late String santriId;
  late String pencatatId;

  setUp(() async {
    db = createTestDatabase();
    halaqohRepo = HalaqohRepository(db);
    santriRepo = SantriRepository(db);
    pencatatRepo = PencatatRepository(db);
    provider = UjianKenaikanProvider(UjianKenaikanRepository(db));

    final halaqoh = await halaqohRepo.buatHalaqohBaru(
      namaHalaqoh: 'Halaqoh Ar-Rahman',
      namaPencatatUtama: 'Ustadz Ahmad',
    );
    halaqohId = halaqoh.id;

    // ujian_kenaikan.santri_id dan .dicatat_oleh_pencatat_id punya FK
    // constraint dan foreign_keys aktif di test database, jadi keduanya
    // harus benar-benar ada.
    final santri = await santriRepo.tambahSantri(
      halaqohId: halaqohId,
      nama: 'Ahmad Fauzan',
      kelas: 'Kelas 3',
      noWaWali: '6281234560000',
      namaWali: 'Bu Nur Aini',
    );
    santriId = santri.id;

    final pencatat = await pencatatRepo.tambahPencatat(
      halaqohId: halaqohId,
      nama: 'Ustadz Ahmad',
      peran: PeranPencatat.utama,
    );
    pencatatId = pencatat.id;
  });

  tearDown(() async {
    await db.close();
  });

  group('UjianKenaikanProvider.catatUjian', () {
    test('menyimpan ujian lewat repository dan mengembalikan hasilnya', () async {
      final ujian = await provider.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.lulus,
        tanggal: DateTime(2026, 7, 20),
        catatan: 'Bacaan lancar',
      );

      expect(ujian.hasil, 'lulus');
      expect(ujian.catatan, 'Bacaan lancar');
    });

    test('isSaving true selama proses, kembali false setelah selesai', () async {
      expect(provider.isSaving, isFalse);

      final future = provider.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.lulus,
        tanggal: DateTime(2026, 7, 20),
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

      await provider.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.lulus,
        tanggal: DateTime(2026, 7, 20),
      );

      // Minimal 2 kali: sekali saat isSaving jadi true, sekali saat
      // selesai (isSaving kembali false).
      expect(notifyCount, greaterThanOrEqualTo(2));
    });

    test('errorMessage null di jalur sukses', () async {
      await provider.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.lulus,
        tanggal: DateTime(2026, 7, 20),
      );

      expect(provider.errorMessage, isNull);
    });
  });

  group('UjianKenaikanProvider.ubahUjian', () {
    test('mengubah hasil via repository', () async {
      final ujian = await provider.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.tidakLulus,
        tanggal: DateTime(2026, 7, 20),
      );

      final updated = await provider.ubahUjian(
        id: ujian.id,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.lulus,
      );

      expect(updated.hasil, 'lulus');
    });

    test('errorMessage terisi dan exception di-rethrow kalau id tidak ada', () async {
      await expectLater(
        provider.ubahUjian(
          id: 'tidak-ada',
          cakupan: 'Juz 5',
          jenisTes: "Tasmi'",
          hasil: HasilUjian.lulus,
        ),
        throwsA(isA<RecordNotFoundException>()),
      );

      expect(provider.errorMessage, isNotNull);
      expect(provider.isSaving, isFalse);
    });
  });

  group('UjianKenaikanProvider.hapusUjian', () {
    test('menghapus ujian lewat repository', () async {
      final ujian = await provider.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.lulus,
        tanggal: DateTime(2026, 7, 20),
      );

      await provider.hapusUjian(ujian.id);

      final list = await provider.streamBySantri(santriId).first;
      expect(list, isEmpty);
    });
  });

  group('UjianKenaikanProvider.getTerakhirBySantri', () {
    test('meneruskan hasil query repository apa adanya', () async {
      await provider.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.lulus,
        tanggal: DateTime(2026, 7, 20),
      );

      final terakhir = await provider.getTerakhirBySantri(santriId);

      expect(terakhir, isNotNull);
      expect(terakhir!.cakupan, 'Juz 5');
    });

    test('null kalau santri belum pernah dicatat ujian', () async {
      final terakhir = await provider.getTerakhirBySantri(santriId);
      expect(terakhir, isNull);
    });
  });
}
