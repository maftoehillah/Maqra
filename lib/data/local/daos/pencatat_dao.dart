import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/pencatat_table.dart';

part 'pencatat_dao.g.dart';

@DriftAccessor(tables: [Pencatat])
class PencatatDao extends DatabaseAccessor<AppDatabase>
    with _$PencatatDaoMixin {
  PencatatDao(super.db);

  /// Semua pencatat (ustadz utama + badal) untuk satu halaqoh.
  Future<List<PencatatData>> watchByHalaqoh(String halaqohId) {
    return (select(pencatat)
          ..where((t) => t.halaqohId.equals(halaqohId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  Stream<List<PencatatData>> streamByHalaqoh(String halaqohId) {
    return (select(pencatat)
          ..where((t) => t.halaqohId.equals(halaqohId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch();
  }

  Future<PencatatData?> getById(String id) {
    return (select(pencatat)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<int> insertPencatat(PencatatCompanion entry) {
    return into(pencatat).insert(entry);
  }

  Future<bool> updatePencatat(PencatatCompanion entry) {
    return update(pencatat).replace(entry);
  }

  Future<int> deletePencatat(String id) {
    return (delete(pencatat)..where((t) => t.id.equals(id))).go();
  }
}
