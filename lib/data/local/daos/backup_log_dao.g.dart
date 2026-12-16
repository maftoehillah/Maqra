// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backup_log_dao.dart';

// ignore_for_file: type=lint
mixin _$BackupLogDaoMixin on DatabaseAccessor<AppDatabase> {
  $BackupLogTable get backupLog => attachedDatabase.backupLog;
  BackupLogDaoManager get managers => BackupLogDaoManager(this);
}

class BackupLogDaoManager {
  final _$BackupLogDaoMixin _db;
  BackupLogDaoManager(this._db);
  $$BackupLogTableTableManager get backupLog =>
      $$BackupLogTableTableManager(_db.attachedDatabase, _db.backupLog);
}
