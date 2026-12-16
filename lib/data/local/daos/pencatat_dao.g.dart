// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pencatat_dao.dart';

// ignore_for_file: type=lint
mixin _$PencatatDaoMixin on DatabaseAccessor<AppDatabase> {
  $HalaqohTable get halaqoh => attachedDatabase.halaqoh;
  $PencatatTable get pencatat => attachedDatabase.pencatat;
  PencatatDaoManager get managers => PencatatDaoManager(this);
}

class PencatatDaoManager {
  final _$PencatatDaoMixin _db;
  PencatatDaoManager(this._db);
  $$HalaqohTableTableManager get halaqoh =>
      $$HalaqohTableTableManager(_db.attachedDatabase, _db.halaqoh);
  $$PencatatTableTableManager get pencatat =>
      $$PencatatTableTableManager(_db.attachedDatabase, _db.pencatat);
}
