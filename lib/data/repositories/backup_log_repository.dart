import 'package:drift/drift.dart';

import '../local/daos/backup_log_dao.dart';
import '../local/database.dart';
import '../../utils/id_generator.dart';
import '../../utils/timestamp.dart';

enum BackupStatus { sukses, gagal }

extension BackupStatusValue on BackupStatus {
  String get value => this == BackupStatus.sukses ? 'sukses' : 'gagal';
}

class BackupLogRepository {
  BackupLogRepository(AppDatabase db) : _backupLogDao = db.backupLogDao;

  final BackupLogDao _backupLogDao;

  /// Riwayat backup, dipakai di layar Settings → "Riwayat Backup".
  Stream<List<BackupLogData>> streamAll() => _backupLogDao.streamAll();

  Future<BackupLogData?> getLatest() => _backupLogDao.getLatest();

  /// Dipanggil oleh service backup (di luar scope fondasi ini) setelah
  /// proses backup ke Google Drive App Folder selesai, sukses maupun
  /// gagal — supaya "Riwayat Backup" dan label "Terakhir: ..." di
  /// Settings selalu akurat.
  ///
  /// [durasiMs] dan [ukuranBytes] opsional (Temuan 11, audit) — diisi
  /// oleh pemanggil yang mengukur durasi proses (mis. `Stopwatch`) dan
  /// ukuran file yang diunggah, dibiarkan null kalau pemanggil belum/
  /// tidak sempat mengukurnya (mis. gagal sebelum sempat menghitung
  /// ukuran).
  Future<void> catatBackup({
    required BackupStatus status,
    required int jumlahRecord,
    String? driveFileId,
    int? durasiMs,
    int? ukuranBytes,
  }) async {
    await _backupLogDao.insertLog(
      BackupLogCompanion.insert(
        id: IdGenerator.newId(),
        timestamp: AppTimestamp.now(),
        jenis: const Value('backup'),
        status: status.value,
        jumlahRecord: jumlahRecord,
        driveFileId: Value(driveFileId),
        durasiMs: Value(durasiMs),
        ukuranBytes: Value(ukuranBytes),
      ),
    );
  }

  /// Dipanggil oleh [SettingsProvider.restoreDariBackup] setelah proses
  /// restore dari Google Drive App Folder selesai, sukses maupun gagal.
  ///
  /// Restore adalah operasi paling berisiko di seluruh fitur backup ini
  /// — menghapus SEMUA data lokal lalu menggantinya dengan data dari
  /// Drive — jadi riwayat "kapan restore terakhir + berapa record"
  /// sama pentingnya dengan riwayat backup untuk kebutuhan debugging
  /// dukungan pengguna nantinya (lihat catatan audit Bagian 2, temuan
  /// Medium "restore() tidak mencatat riwayat ke BackupLog").
  ///
  /// [durasiMs] dan [ukuranBytes] opsional — lihat dokumentasi yang
  /// sama di [catatBackup].
  Future<void> catatRestore({
    required BackupStatus status,
    required int jumlahRecord,
    String? driveFileId,
    int? durasiMs,
    int? ukuranBytes,
  }) async {
    await _backupLogDao.insertLog(
      BackupLogCompanion.insert(
        id: IdGenerator.newId(),
        timestamp: AppTimestamp.now(),
        jenis: const Value('restore'),
        status: status.value,
        jumlahRecord: jumlahRecord,
        driveFileId: Value(driveFileId),
        durasiMs: Value(durasiMs),
        ukuranBytes: Value(ukuranBytes),
      ),
    );
  }
}
