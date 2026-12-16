import 'package:drift/drift.dart';

// ignore: unused_import
import 'halaqoh_table.dart';
// ignore: unused_import
import 'santri_table.dart';

/// Satu baris = satu catatan ketidakhadiran santri pada satu tanggal
/// (izin/sakit/alpa). Sengaja dipisah dari [SetoranEntry], bukan
/// menambah kolom nullable di sana — kalau santri tidak setor, tidak
/// ada baris setoran yang terjadi sama sekali; ini butuh entitas
/// sendiri yang menandai "kenapa kosong pada tanggal ini", bukan
/// baris setoran kosong. Lihat catatan desain di
/// Gaspus_Rencana_Perbaikan.docx / diskusi fitur rekap kertas.
class Kehadiran extends Table {
  TextColumn get id => text()();

  TextColumn get santriId => text()();

  /// Denormalisasi sengaja — sama seperti SetoranEntry.halaqohId,
  /// mempercepat query rekap per halaqoh tanpa join.
  TextColumn get halaqohId => text()();

  /// Unix timestamp (detik) — tanggal ketidakhadiran, bukan tanggal
  /// input (lihat AppTimestamp).
  IntColumn get tanggal => integer()();

  /// 'izin', 'sakit', atau 'alpa'
  TextColumn get status => text().customConstraint(
    "NOT NULL CHECK (status IN ('izin', 'sakit', 'alpa'))",
  )();

  /// Catatan tambahan, opsional (mis. alasan izin).
  TextColumn get catatan => text().nullable()();

  /// Unix timestamp
  IntColumn get createdAt => integer()();

  /// Unix timestamp — dasar resolve konflik saat merge
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (santri_id) REFERENCES santri(id) ON DELETE CASCADE',
    'FOREIGN KEY (halaqoh_id) REFERENCES halaqoh(id) ON DELETE CASCADE',
  ];
}
