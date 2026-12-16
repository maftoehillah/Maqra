import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/data/repositories/kehadiran_repository.dart';
import 'package:maqra/data/repositories/repository_exceptions.dart';
import 'package:maqra/data/repositories/santri_repository.dart';

import '../../helpers/test_database.dart';

void main() {
  late AppDatabase db;
  late HalaqohRepository halaqohRepo;
  late SantriRepository santriRepo;
  late KehadiranRepository kehadiranRepo;
  late String halaqohId;
  late String santriId;

  setUp(() async {
    db = createTestDatabase();
    halaqohRepo = HalaqohRepository(db);
    santriRepo = SantriRepository(db);
    kehadiranRepo = KehadiranRepository(db);

    final halaqoh = await halaqohRepo.buatHalaqohBaru(
      namaHalaqoh: 'Halaqoh Ar-Rahman',
      namaPencatatUtama: 'Ustadz Ahmad',
    );
    halaqohId = halaqoh.id;

    // kehadiran.santri_id punya FK constraint (ON DELETE CASCADE) ke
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

  group('StatusKehadiran value/label', () {
    test('value mapping sesuai enum', () {
      expect(StatusKehadiran.izin.value, 'izin');
      expect(StatusKehadiran.sakit.value, 'sakit');
      expect(StatusKehadiran.alpa.value, 'alpa');
    });

    test('label mapping untuk tampilan UI', () {
      expect(StatusKehadiran.izin.label, 'Izin');
      expect(StatusKehadiran.sakit.label, 'Sakit');
      expect(StatusKehadiran.alpa.label, 'Alpa');
    });

    test('statusKehadiranFromValue mengembalikan enum yang benar', () {
      expect(statusKehadiranFromValue('izin'), StatusKehadiran.izin);
      expect(statusKehadiranFromValue('sakit'), StatusKehadiran.sakit);
      expect(statusKehadiranFromValue('alpa'), StatusKehadiran.alpa);
    });

    test('statusKehadiranFromValue throws kalau value tidak dikenal', () {
      expect(
        () => statusKehadiranFromValue('tidak-valid'),
        throwsStateError,
      );
    });
  });

  group('KehadiranRepository.catatKehadiran', () {
    test('menyimpan data kehadiran lengkap dengan catatan', () async {
      final kehadiran = await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.sakit,
        catatan: 'Demam, ada surat izin dari orang tua',
      );

      expect(kehadiran.santriId, santriId);
      expect(kehadiran.halaqohId, halaqohId);
      expect(kehadiran.status, 'sakit');
      expect(kehadiran.catatan, 'Demam, ada surat izin dari orang tua');
    });

    test('catatan opsional bisa null', () async {
      final kehadiran = await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.alpa,
      );

      expect(kehadiran.catatan, isNull);
    });

    test('kehadiran baru muncul di streamBySantri', () async {
      await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.izin,
      );

      final list = await kehadiranRepo.streamBySantri(santriId).first;
      expect(list, hasLength(1));
      expect(list.first.status, 'izin');
    });

    test('streamBySantri terurut tanggal terbaru dulu', () async {
      await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 10),
        status: StatusKehadiran.izin,
      );
      await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.sakit,
      );

      final list = await kehadiranRepo.streamBySantri(santriId).first;
      expect(list, hasLength(2));
      // Terbaru (20 Juli) muncul duluan.
      expect(list.first.status, 'sakit');
      expect(list.last.status, 'izin');
    });
  });

  group('KehadiranRepository.getBySantriDalamRentang', () {
    test('hanya mengembalikan kehadiran dalam rentang tanggal inklusif', () async {
      await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 1),
        status: StatusKehadiran.izin,
      );
      await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 15),
        status: StatusKehadiran.sakit,
      );
      await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 8, 1),
        status: StatusKehadiran.alpa,
      );

      final result = await kehadiranRepo.getBySantriDalamRentang(
        santriId: santriId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 31, 23, 59, 59),
      );

      expect(result, hasLength(2));
      expect(result.map((k) => k.status), containsAll(['izin', 'sakit']));
    });

    test('kehadiran santri lain tidak ikut terhitung', () async {
      final santriLain = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Bilal Musa',
        kelas: 'Kelas 3',
        noWaWali: '6281234560001',
        namaWali: 'Pak Musa',
      );

      await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 15),
        status: StatusKehadiran.sakit,
      );
      await kehadiranRepo.catatKehadiran(
        santriId: santriLain.id,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 15),
        status: StatusKehadiran.alpa,
      );

      final result = await kehadiranRepo.getBySantriDalamRentang(
        santriId: santriId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 31, 23, 59, 59),
      );

      expect(result, hasLength(1));
      expect(result.first.santriId, santriId);
    });
  });

  group('KehadiranRepository.getByHalaqohDalamRentang', () {
    test('menggabungkan kehadiran semua santri dalam satu halaqoh', () async {
      final santriB = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Bilal Musa',
        kelas: 'Kelas 3',
        noWaWali: '6281234560001',
        namaWali: 'Pak Musa',
      );

      await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 15),
        status: StatusKehadiran.izin,
      );
      await kehadiranRepo.catatKehadiran(
        santriId: santriB.id,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 16),
        status: StatusKehadiran.sakit,
      );

      final result = await kehadiranRepo.getByHalaqohDalamRentang(
        halaqohId: halaqohId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 31, 23, 59, 59),
      );

      expect(result, hasLength(2));
    });

    test('kehadiran dari halaqoh lain tidak ikut terhitung', () async {
      final halaqohLain = await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Al-Kahfi',
        namaPencatatUtama: 'Ustadz Fauzi',
      );
      final santriDiHalaqohLain = await santriRepo.tambahSantri(
        halaqohId: halaqohLain.id,
        nama: 'Bilal Musa',
        kelas: 'Kelas 3',
        noWaWali: '6281234560001',
        namaWali: 'Pak Musa',
      );

      await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 15),
        status: StatusKehadiran.izin,
      );
      await kehadiranRepo.catatKehadiran(
        santriId: santriDiHalaqohLain.id,
        halaqohId: halaqohLain.id,
        tanggal: DateTime(2026, 7, 15),
        status: StatusKehadiran.sakit,
      );

      final result = await kehadiranRepo.getByHalaqohDalamRentang(
        halaqohId: halaqohId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 31, 23, 59, 59),
      );

      expect(result, hasLength(1));
      expect(result.first.santriId, santriId);
    });
  });

  group('KehadiranRepository.ubahKehadiran', () {
    test('mengubah status dan catatan, tanggal tetap sama', () async {
      final kehadiran = await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.izin,
      );

      final updated = await kehadiranRepo.ubahKehadiran(
        id: kehadiran.id,
        status: StatusKehadiran.sakit,
        catatan: 'Ternyata sakit, bukan izin biasa',
      );

      expect(updated.status, 'sakit');
      expect(updated.catatan, 'Ternyata sakit, bukan izin biasa');
      expect(updated.tanggal, kehadiran.tanggal);
    });

    test('throws RecordNotFoundException kalau id tidak ada', () async {
      expect(
        () => kehadiranRepo.ubahKehadiran(
          id: 'tidak-ada',
          status: StatusKehadiran.sakit,
        ),
        throwsA(isA<RecordNotFoundException>()),
      );
    });
  });

  group('KehadiranRepository.hapusKehadiran', () {
    test('record benar-benar hilang setelah dihapus', () async {
      final kehadiran = await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.izin,
      );

      await kehadiranRepo.hapusKehadiran(kehadiran.id);

      final list = await kehadiranRepo.streamBySantri(santriId).first;
      expect(list, isEmpty);
    });
  });

  group('KehadiranRepository.adaKehadiranPadaTanggal', () {
    test('true kalau sudah ada kehadiran pada tanggal itu', () async {
      await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.izin,
      );

      final ada = await kehadiranRepo.adaKehadiranPadaTanggal(
        santriId,
        DateTime(2026, 7, 20),
      );

      expect(ada, isTrue);
    });

    test('false kalau tidak ada kehadiran pada tanggal itu', () async {
      final ada = await kehadiranRepo.adaKehadiranPadaTanggal(
        santriId,
        DateTime(2026, 7, 20),
      );

      expect(ada, isFalse);
    });

    test('mendeteksi bentrok walau jam DateTime yang dicek berbeda '
        '(dibandingkan per tanggal kalender, bukan exact timestamp)', () async {
      await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20, 8, 0),
        status: StatusKehadiran.izin,
      );

      final ada = await kehadiranRepo.adaKehadiranPadaTanggal(
        santriId,
        DateTime(2026, 7, 20, 23, 0),
      );

      expect(ada, isTrue);
    });

    test('false kalau tanggal beda satu hari saja', () async {
      await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.izin,
      );

      final ada = await kehadiranRepo.adaKehadiranPadaTanggal(
        santriId,
        DateTime(2026, 7, 21),
      );

      expect(ada, isFalse);
    });

    test('kecualiId mengecualikan baris itu sendiri dari pengecekan '
        '(dipakai saat mengedit kehadiran yang sudah ada)', () async {
      final kehadiran = await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.izin,
      );

      final ada = await kehadiranRepo.adaKehadiranPadaTanggal(
        santriId,
        DateTime(2026, 7, 20),
        kecualiId: kehadiran.id,
      );

      expect(ada, isFalse);
    });

    test('santri lain pada tanggal sama tidak dianggap bentrok', () async {
      final santriLain = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Bilal Musa',
        kelas: 'Kelas 3',
        noWaWali: '6281234560001',
        namaWali: 'Pak Musa',
      );

      await kehadiranRepo.catatKehadiran(
        santriId: santriLain.id,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 20),
        status: StatusKehadiran.izin,
      );

      final ada = await kehadiranRepo.adaKehadiranPadaTanggal(
        santriId,
        DateTime(2026, 7, 20),
      );

      expect(ada, isFalse);
    });
  });
}
