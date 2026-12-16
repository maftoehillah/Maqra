// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'setoran_entry_dao.dart';

// ignore_for_file: type=lint
mixin _$SetoranEntryDaoMixin on DatabaseAccessor<AppDatabase> {
  $HalaqohTable get halaqoh => attachedDatabase.halaqoh;
  $SantriTable get santri => attachedDatabase.santri;
  $PencatatTable get pencatat => attachedDatabase.pencatat;
  $SetoranEntryTable get setoranEntry => attachedDatabase.setoranEntry;
  SetoranEntryDaoManager get managers => SetoranEntryDaoManager(this);
}

class SetoranEntryDaoManager {
  final _$SetoranEntryDaoMixin _db;
  SetoranEntryDaoManager(this._db);
  $$HalaqohTableTableManager get halaqoh =>
      $$HalaqohTableTableManager(_db.attachedDatabase, _db.halaqoh);
  $$SantriTableTableManager get santri =>
      $$SantriTableTableManager(_db.attachedDatabase, _db.santri);
  $$PencatatTableTableManager get pencatat =>
      $$PencatatTableTableManager(_db.attachedDatabase, _db.pencatat);
  $$SetoranEntryTableTableManager get setoranEntry =>
      $$SetoranEntryTableTableManager(_db.attachedDatabase, _db.setoranEntry);
}
