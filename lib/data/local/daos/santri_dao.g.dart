// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'santri_dao.dart';

// ignore_for_file: type=lint
mixin _$SantriDaoMixin on DatabaseAccessor<AppDatabase> {
  $HalaqohTable get halaqoh => attachedDatabase.halaqoh;
  $SantriTable get santri => attachedDatabase.santri;
  SantriDaoManager get managers => SantriDaoManager(this);
}

class SantriDaoManager {
  final _$SantriDaoMixin _db;
  SantriDaoManager(this._db);
  $$HalaqohTableTableManager get halaqoh =>
      $$HalaqohTableTableManager(_db.attachedDatabase, _db.halaqoh);
  $$SantriTableTableManager get santri =>
      $$SantriTableTableManager(_db.attachedDatabase, _db.santri);
}
