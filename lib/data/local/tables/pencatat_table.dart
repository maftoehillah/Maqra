import 'package:drift/drift.dart';

// ignore: unused_import
import 'halaqoh_table.dart';

/// Menyimpan siapa saja yang boleh mencatat setoran di suatu halaqoh
/// (ustadz utama + badal). Primary key UUID v4 — lihat catatan di
/// skema-database-maqra.md bagian "Kenapa UUID".
class Pencatat extends Table {
  TextColumn get id => text()();

  TextColumn get halaqohId => text()();

  TextColumn get nama => text()();

  /// 'utama' atau 'badal'
  TextColumn get peran => text()();

  /// Unix timestamp
  IntColumn get createdAt => integer()();

  /// Unix timestamp — dasar resolve konflik saat merge (last-write-wins)
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (halaqoh_id) REFERENCES halaqoh(id) ON DELETE CASCADE',
  ];
}
