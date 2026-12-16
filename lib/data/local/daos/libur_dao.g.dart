// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'libur_dao.dart';

// ignore_for_file: type=lint
mixin _$LiburDaoMixin on DatabaseAccessor<AppDatabase> {
  $HalaqohTable get halaqoh => attachedDatabase.halaqoh;
  $SantriTable get santri => attachedDatabase.santri;
  $LiburTable get libur => attachedDatabase.libur;
  LiburDaoManager get managers => LiburDaoManager(this);
}

class LiburDaoManager {
  final _$LiburDaoMixin _db;
  LiburDaoManager(this._db);
  $$HalaqohTableTableManager get halaqoh =>
      $$HalaqohTableTableManager(_db.attachedDatabase, _db.halaqoh);
  $$SantriTableTableManager get santri =>
      $$SantriTableTableManager(_db.attachedDatabase, _db.santri);
  $$LiburTableTableManager get libur =>
      $$LiburTableTableManager(_db.attachedDatabase, _db.libur);
}
