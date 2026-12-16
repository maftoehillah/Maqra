// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ujian_kenaikan_dao.dart';

// ignore_for_file: type=lint
mixin _$UjianKenaikanDaoMixin on DatabaseAccessor<AppDatabase> {
  $HalaqohTable get halaqoh => attachedDatabase.halaqoh;
  $SantriTable get santri => attachedDatabase.santri;
  $PencatatTable get pencatat => attachedDatabase.pencatat;
  $UjianKenaikanTable get ujianKenaikan => attachedDatabase.ujianKenaikan;
  UjianKenaikanDaoManager get managers => UjianKenaikanDaoManager(this);
}

class UjianKenaikanDaoManager {
  final _$UjianKenaikanDaoMixin _db;
  UjianKenaikanDaoManager(this._db);
  $$HalaqohTableTableManager get halaqoh =>
      $$HalaqohTableTableManager(_db.attachedDatabase, _db.halaqoh);
  $$SantriTableTableManager get santri =>
      $$SantriTableTableManager(_db.attachedDatabase, _db.santri);
  $$PencatatTableTableManager get pencatat =>
      $$PencatatTableTableManager(_db.attachedDatabase, _db.pencatat);
  $$UjianKenaikanTableTableManager get ujianKenaikan =>
      $$UjianKenaikanTableTableManager(_db.attachedDatabase, _db.ujianKenaikan);
}
