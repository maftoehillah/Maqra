import 'package:drift/drift.dart';

class Halaqoh extends Table {
  TextColumn get id => text()();

  TextColumn get nama => text()();

  /// Nama pondok (opsional), untuk konteks di kartu share
  TextColumn get pondok => text().nullable()();

  /// FK ke pencatat.id — siapa pemilik/pembuat halaqoh ini.
  /// Nullable di level tabel karena pencatat baru dibuat setelah halaqoh
  /// (lihat urutan insert di HalaqohRepository); FK sebenarnya divalidasi
  /// di layer repository, bukan lewat .references() di sini, untuk
  /// menghindari circular reference dengan tabel Pencatat.
  TextColumn get dibuatOlehPencatatId => text().nullable()();

  /// Unix timestamp
  IntColumn get createdAt => integer()();

  /// Unix timestamp
  IntColumn get updatedAt => integer()();

  /// Untuk arsipkan halaqoh lama tanpa hapus data
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();

  /// v7 -> v8: soft-delete (fitur "Sampah"). Beda dari [isArchived] —
  /// isArchived untuk halaqoh yang memang tidak aktif lagi tapi tetap
  /// mau ditampilkan permanen di tab "Terarsip"; isDeleted untuk
  /// halaqoh yang dihapus user dan menunggu di "Sampah" sebelum
  /// auto-purge (lihat [deletedAt]). Baris dengan isDeleted=true harus
  /// selalu di-exclude dari query aktif MAUPUN arsip — Sampah adalah
  /// state ketiga, bukan bagian dari isArchived.
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();

  /// Unix timestamp saat masuk Sampah — null berarti tidak sedang
  /// dihapus. Dipakai untuk hitung mundur 30 hari masa tenggang
  /// sebelum auto-purge (hapus permanen sungguhan lewat CASCADE).
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
