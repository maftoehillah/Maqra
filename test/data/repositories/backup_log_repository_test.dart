import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/backup_log_repository.dart';

import '../../helpers/test_database.dart';

void main() {
  late AppDatabase db;
  late BackupLogRepository backupRepo;

  setUp(() {
    db = createTestDatabase();
    backupRepo = BackupLogRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('BackupLogRepository.catatBackup', () {
    test('mencatat backup sukses dengan driveFileId', () async {
      await backupRepo.catatBackup(
        status: BackupStatus.sukses,
        jumlahRecord: 42,
        driveFileId: 'drive-file-abc123',
      );

      final latest = await backupRepo.getLatest();
      expect(latest, isNotNull);
      expect(latest!.status, 'sukses');
      expect(latest.jumlahRecord, 42);
      expect(latest.driveFileId, 'drive-file-abc123');
    });

    test('mencatat backup gagal tanpa driveFileId', () async {
      await backupRepo.catatBackup(status: BackupStatus.gagal, jumlahRecord: 0);

      final latest = await backupRepo.getLatest();
      expect(latest!.status, 'gagal');
      expect(latest.driveFileId, isNull);
    });

    // Temuan 11 (audit): durasiMs & ukuranBytes — parameter opsional
    // baru di catatBackup/catatRestore, lihat juga
    // migration_v13_v14_test.dart untuk pembuktian di level schema.
    test('mencatat durasiMs dan ukuranBytes ketika diberikan', () async {
      await backupRepo.catatBackup(
        status: BackupStatus.sukses,
        jumlahRecord: 7,
        driveFileId: 'drive-file-xyz',
        durasiMs: 4521,
        ukuranBytes: 153600,
      );

      final latest = await backupRepo.getLatest();
      expect(latest!.durasiMs, 4521);
      expect(latest.ukuranBytes, 153600);
    });

    test('durasiMs dan ukuranBytes tetap null kalau tidak diberikan '
        '(mis. dipanggil dari kode lama yang belum diupdate)', () async {
      await backupRepo.catatBackup(
        status: BackupStatus.sukses,
        jumlahRecord: 7,
      );

      final latest = await backupRepo.getLatest();
      expect(latest!.durasiMs, isNull);
      expect(latest.ukuranBytes, isNull);
    });

    test('durasiMs tetap tercatat walau ukuranBytes null (kasus gagal — '
        'durasi tetap terukur tapi belum sempat tahu ukuran)', () async {
      await backupRepo.catatBackup(
        status: BackupStatus.gagal,
        jumlahRecord: 0,
        durasiMs: 12000,
      );

      final latest = await backupRepo.getLatest();
      expect(latest!.durasiMs, 12000);
      expect(latest.ukuranBytes, isNull);
    });
  });

  group('BackupLogRepository.catatRestore', () {
    test('mencatat durasiMs dan ukuranBytes ketika diberikan', () async {
      await backupRepo.catatRestore(
        status: BackupStatus.sukses,
        jumlahRecord: 15,
        driveFileId: 'drive-file-restore',
        durasiMs: 8300,
        ukuranBytes: 204800,
      );

      final latest = await backupRepo.getLatest();
      expect(latest!.jenis, 'restore');
      expect(latest.durasiMs, 8300);
      expect(latest.ukuranBytes, 204800);
    });

    test('durasiMs dan ukuranBytes tetap null kalau tidak diberikan',
        () async {
      await backupRepo.catatRestore(
        status: BackupStatus.gagal,
        jumlahRecord: 0,
      );

      final latest = await backupRepo.getLatest();
      expect(latest!.jenis, 'restore');
      expect(latest.durasiMs, isNull);
      expect(latest.ukuranBytes, isNull);
    });
  });

  group('BackupLogRepository.streamAll / getLatest ordering', () {
    test('streamAll dan getLatest urut dari yang paling baru', () async {
      await backupRepo.catatBackup(
        status: BackupStatus.sukses,
        jumlahRecord: 10,
      );
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await backupRepo.catatBackup(
        status: BackupStatus.sukses,
        jumlahRecord: 20,
      );

      final all = await backupRepo.streamAll().first;
      expect(all, hasLength(2));
      expect(all.first.jumlahRecord, 20); // yang terbaru duluan

      final latest = await backupRepo.getLatest();
      expect(latest!.jumlahRecord, 20);
    });

    test('getLatest null kalau belum pernah ada backup', () async {
      final latest = await backupRepo.getLatest();
      expect(latest, isNull);
    });
  });
}
