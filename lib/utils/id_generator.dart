import 'package:uuid/uuid.dart';

/// Generator UUID v4 untuk primary key semua tabel.
///
/// Kenapa UUID, bukan auto-increment integer: dua device berbeda akan
/// sama-sama mulai dari ID 1, 2, 3, ... Begitu data dari dua device
/// digabung (Fase 2 — merge multi-ustadz, Fase 3 — mode koordinator),
/// ID akan bentrok. UUID v4 dibuat acak dan praktis tidak mungkin
/// bentrok antar device, sehingga skema dari awal sudah "siap gabung"
/// tanpa migrasi apapun nanti. Lihat skema-database-maqra.md.
class IdGenerator {
  IdGenerator._();

  static const _uuid = Uuid();

  static String newId() => _uuid.v4();
}
