// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'kehadiran_dao.dart';

// ignore_for_file: type=lint
mixin _$KehadiranDaoMixin on DatabaseAccessor<AppDatabase> {
  $HalaqohTable get halaqoh => attachedDatabase.halaqoh;
  $SantriTable get santri => attachedDatabase.santri;
  $KehadiranTable get kehadiran => attachedDatabase.kehadiran;
  KehadiranDaoManager get managers => KehadiranDaoManager(this);
}

class KehadiranDaoManager {
  final _$KehadiranDaoMixin _db;
  KehadiranDaoManager(this._db);
  $$HalaqohTableTableManager get halaqoh =>
      $$HalaqohTableTableManager(_db.attachedDatabase, _db.halaqoh);
  $$SantriTableTableManager get santri =>
      $$SantriTableTableManager(_db.attachedDatabase, _db.santri);
  $$KehadiranTableTableManager get kehadiran =>
      $$KehadiranTableTableManager(_db.attachedDatabase, _db.kehadiran);
}
