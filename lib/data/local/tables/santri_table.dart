import 'package:drift/drift.dart';

// ignore: unused_import
import 'halaqoh_table.dart';

class Santri extends Table {
  TextColumn get id => text()();

  TextColumn get halaqohId => text()();

  TextColumn get nama => text()();

  // v6 -> v7: kelas, noWaWali, namaWali dijadikan nullable (redesign
  // "minimal user input" — lihat catatan migrasi di database.dart).
  // Di lapangan, data wali santri sering belum lengkap saat ustadz
  // pertama kali input santri baru; mewajibkan field ini di form
  // mendorong isian asal-asalan hanya demi lolos validasi. Field-field
  // ini sekarang boleh kosong dan dilengkapi belakangan lewat Edit
  // Profil Santri. Nama santri tetap satu-satunya field wajib.
  TextColumn get kelas => text().nullable()();

  /// Path lokal file foto profil
  TextColumn get fotoPath => text().nullable()();

  /// Nomor WA wali santri (format 62812xxxxxxx) — nullable, lihat
  /// catatan di atas kolom [kelas].
  TextColumn get noWaWali => text().nullable()();

  /// Nama wali, untuk personalisasi pesan share — nullable, lihat
  /// catatan di atas kolom [kelas].
  TextColumn get namaWali => text().nullable()();

  /// Unix timestamp
  IntColumn get createdAt => integer()();

  /// Unix timestamp
  IntColumn get updatedAt => integer()();

  /// Santri lulus/pindah, arsip tanpa hapus riwayat
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();

  /// v7 -> v8: soft-delete (fitur "Sampah") — lihat catatan lengkap di
  /// [Halaqoh.isDeleted]. Untuk santri, isDeleted juga otomatis
  /// bernilai true saat halaqoh induknya masuk Sampah (satu paket) —
  /// lihat HalaqohRepository.pindahkanKeSampah. Query list santri (aktif
  /// maupun arsip) harus selalu exclude isDeleted=true.
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();

  /// Unix timestamp saat masuk Sampah — null berarti tidak sedang
  /// dihapus.
  IntColumn get deletedAt => integer().nullable()();

  /// v8 -> v9: penanda "satu paket" saat santri ikut ter-Sampah
  /// BERSAMAAN dengan halaqoh induknya (satu UUID acak dibuat sekali per
  /// operasi [HalaqohDao.tandaiDihapus], ditulis ke semua santri yang
  /// ikut ter-update dalam operasi itu) — null berarti santri ini
  /// dihapus sendiri (independen dari halaqoh).
  ///
  /// Sebelumnya "satu paket" dideteksi dari `deletedAt` yang kebetulan
  /// sama persis dengan `deletedAt` halaqoh — TAPI `AppTimestamp.now()`
  /// beresolusi 1 detik, jadi dua operasi hapus terpisah (mis. santri
  /// dihapus sendiri, lalu halaqohnya dihapus sepersekian detik
  /// kemudian) bisa menghasilkan `deletedAt` yang SAMA secara kebetulan,
  /// membuat santri independen ikut salah terpulihkan saat halaqoh
  /// dipulihkan. UUID acak di sini tidak bergantung resolusi clock sama
  /// sekali, jadi tidak bisa collide secara kebetulan. Lihat
  /// [SantriDao.tandaiDihapusByHalaqoh] dan
  /// [SantriDao.pulihkanDariSampahByHalaqoh].
  TextColumn get deletedBatchId => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (halaqoh_id) REFERENCES halaqoh(id) ON DELETE CASCADE',
  ];
}
