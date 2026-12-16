import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/backup_log_table.dart';

part 'backup_log_dao.g.dart';

@DriftAccessor(tables: [BackupLog])
class BackupLogDao extends DatabaseAccessor<AppDatabase>
    with _$BackupLogDaoMixin {
  BackupLogDao(super.db);

  /// Riwayat backup terbaru dulu — dipakai di layar "Riwayat Backup".
  Stream<List<BackupLogData>> streamAll() {
    return (select(
      backupLog,
    )..orderBy([(t) => OrderingTerm.desc(t.timestamp)])).watch();
  }

  Future<BackupLogData?> getLatest() {
    return (select(backupLog)
          ..orderBy([(t) => OrderingTerm.desc(t.timestamp)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<int> insertLog(BackupLogCompanion entry) {
    return into(backupLog).insert(entry);
  }
}
