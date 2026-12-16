import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/data/repositories/pencatat_repository.dart';
import 'package:maqra/data/repositories/repository_exceptions.dart';
import 'package:maqra/data/repositories/santri_repository.dart';
import 'package:maqra/data/repositories/ujian_kenaikan_repository.dart';

import '../../helpers/test_database.dart';

void main() {
  late AppDatabase db;
  late HalaqohRepository halaqohRepo;
  late SantriRepository santriRepo;
  late PencatatRepository pencatatRepo;
  late UjianKenaikanRepository ujianRepo;
  late String halaqohId;
  late String santriId;
  late String pencatatId;

  setUp(() async {
    db = createTestDatabase();
    halaqohRepo = HalaqohRepository(db);
    santriRepo = SantriRepository(db);
    pencatatRepo = PencatatRepository(db);
    ujianRepo = UjianKenaikanRepository(db);

    final halaqoh = await halaqohRepo.buatHalaqohBaru(
      namaHalaqoh: 'Halaqoh Ar-Rahman',
      namaPencatatUtama: 'Ustadz Ahmad',
    );
    halaqohId = halaqoh.id;

    // ujian_kenaikan.santri_id dan .dicatat_oleh_pencatat_id punya FK
    // constraint dan foreign_keys aktif di test database, jadi keduanya
    // harus benar-benar ada, tidak bisa pakai id fiktif.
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

  group('HasilUjian value/label', () {
    test('value mapping sesuai enum', () {
      expect(HasilUjian.lulus.value, 'lulus');
      expect(HasilUjian.tidakLulus.value, 'tidak_lulus');
    });

    test('label mapping untuk tampilan UI', () {
      expect(HasilUjian.lulus.label, 'Lulus');
      expect(HasilUjian.tidakLulus.label, 'Tidak Lulus');
    });

    test('hasilUjianFromValue mengembalikan enum yang benar', () {
      expect(hasilUjianFromValue('lulus'), HasilUjian.lulus);
      expect(hasilUjianFromValue('tidak_lulus'), HasilUjian.tidakLulus);
    });

    test('hasilUjianFromValue throws kalau value tidak dikenal', () {
      expect(() => hasilUjianFromValue('tidak-valid'), throwsStateError);
    });
  });

  group('UjianKenaikanRepository.catatUjian', () {
    test('menyimpan percobaan ujian lengkap dengan catatan', () async {
      final ujian = await ujianRepo.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.lulus,
        tanggal: DateTime(2026, 7, 20),
        catatan: 'Bacaan lancar, tajwid baik',
      );

      expect(ujian.santriId, santriId);
      expect(ujian.halaqohId, halaqohId);
      expect(ujian.dicatatOlehPencatatId, pencatatId);
      expect(ujian.cakupan, 'Juz 5');
      expect(ujian.jenisTes, "Tasmi'");
      expect(ujian.hasil, 'lulus');
      expect(ujian.catatan, 'Bacaan lancar, tajwid baik');
    });

    test('catatan opsional bisa null', () async {
      final ujian = await ujianRepo.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: 'Tanya Jawab',
        hasil: HasilUjian.tidakLulus,
        tanggal: DateTime(2026, 7, 20),
      );

      expect(ujian.catatan, isNull);
    });

    test('percobaan baru muncul di streamBySantri', () async {
      await ujianRepo.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.lulus,
        tanggal: DateTime(2026, 7, 20),
      );

      final list = await ujianRepo.streamBySantri(santriId).first;
      expect(list, hasLength(1));
      expect(list.first.hasil, 'lulus');
    });

    test(
      'percobaan yang tidak lulus tetap tersimpan sebagai histori, '
      'bukan ditimpa oleh percobaan berikutnya',
      () async {
        await ujianRepo.catatUjian(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          cakupan: 'Juz 5',
          jenisTes: "Tasmi'",
          hasil: HasilUjian.tidakLulus,
          tanggal: DateTime(2026, 7, 10),
        );
        await ujianRepo.catatUjian(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          cakupan: 'Juz 5',
          jenisTes: "Tasmi'",
          hasil: HasilUjian.lulus,
          tanggal: DateTime(2026, 7, 20),
        );

        final list = await ujianRepo.streamBySantri(santriId).first;
        expect(list, hasLength(2));
      },
    );

    test('streamBySantri terurut tanggal terbaru dulu', () async {
      await ujianRepo.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.tidakLulus,
        tanggal: DateTime(2026, 7, 10),
      );
      await ujianRepo.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.lulus,
        tanggal: DateTime(2026, 7, 20),
      );

      final list = await ujianRepo.streamBySantri(santriId).first;
      expect(list, hasLength(2));
      // Terbaru (20 Juli) muncul duluan.
      expect(list.first.hasil, 'lulus');
      expect(list.last.hasil, 'tidak_lulus');
    });
  });

  group('UjianKenaikanRepository.getTerakhirBySantri', () {
    test('null kalau santri belum pernah dicatat ujian', () async {
      final terakhir = await ujianRepo.getTerakhirBySantri(santriId);
      expect(terakhir, isNull);
    });

    test('mengembalikan percobaan dengan tanggal terbaru, bukan yang '
        'paling terakhir dicatat (createdAt)', () async {
      await ujianRepo.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.lulus,
        tanggal: DateTime(2026, 7, 20),
      );
      // Dicatat belakangan, tapi tanggal ujiannya justru lebih lama
      // (backdated entry) — harus tetap dianggap bukan "terakhir".
      await ujianRepo.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 4',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.tidakLulus,
        tanggal: DateTime(2026, 7, 1),
      );

      final terakhir = await ujianRepo.getTerakhirBySantri(santriId);
      expect(terakhir, isNotNull);
      expect(terakhir!.cakupan, 'Juz 5');
      expect(terakhir.hasil, 'lulus');
    });

    test('santri lain tidak ikut terhitung', () async {
      final santriLain = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Bilal Musa',
        kelas: 'Kelas 3',
        noWaWali: '6281234560001',
        namaWali: 'Pak Musa',
      );

      await ujianRepo.catatUjian(
        santriId: santriLain.id,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.tidakLulus,
        tanggal: DateTime(2026, 7, 20),
      );

      final terakhir = await ujianRepo.getTerakhirBySantri(santriId);
      expect(terakhir, isNull);
    });
  });

  group('UjianKenaikanRepository.ubahUjian', () {
    test('mengubah cakupan/jenis tes/hasil/catatan, tanggal tetap sama', () async {
      final ujian = await ujianRepo.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.tidakLulus,
        tanggal: DateTime(2026, 7, 20),
      );

      final updated = await ujianRepo.ubahUjian(
        id: ujian.id,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.lulus,
        catatan: 'Setelah dites ulang, lulus',
      );

      expect(updated.hasil, 'lulus');
      expect(updated.catatan, 'Setelah dites ulang, lulus');
      expect(updated.tanggal, ujian.tanggal);
    });

    test('throws RecordNotFoundException kalau id tidak ada', () async {
      expect(
        () => ujianRepo.ubahUjian(
          id: 'tidak-ada',
          cakupan: 'Juz 5',
          jenisTes: "Tasmi'",
          hasil: HasilUjian.lulus,
        ),
        throwsA(isA<RecordNotFoundException>()),
      );
    });
  });

  group('UjianKenaikanRepository.hapusUjian', () {
    test('record benar-benar hilang setelah dihapus', () async {
      final ujian = await ujianRepo.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.lulus,
        tanggal: DateTime(2026, 7, 20),
      );

      await ujianRepo.hapusUjian(ujian.id);

      final list = await ujianRepo.streamBySantri(santriId).first;
      expect(list, isEmpty);
    });
  });
}
