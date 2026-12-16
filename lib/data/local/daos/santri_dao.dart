import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/santri_table.dart';

part 'santri_dao.g.dart';

@DriftAccessor(tables: [Santri])
class SantriDao extends DatabaseAccessor<AppDatabase> with _$SantriDaoMixin {
  SantriDao(super.db);

  /// Daftar santri aktif dalam satu halaqoh, diurutkan nama (untuk layar
  /// daftar santri + fitur cari nama santri). isDeleted di-exclude —
  /// baik santri yang dihapus sendiri maupun yang ikut Sampah bersama
  /// halaqohnya (lihat catatan desain di [Santri.isDeleted]).
  Stream<List<SantriData>> streamByHalaqoh(String halaqohId) {
    return (select(santri)
          ..where(
            (t) =>
                t.halaqohId.equals(halaqohId) &
                t.isArchived.equals(false) &
                t.isDeleted.equals(false),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.nama)]))
        .watch();
  }

  /// Daftar santri aktif dalam satu halaqoh, sekali ambil (bukan
  /// stream) — dipakai query rekap kertas per-halaqoh yang butuh
  /// daftar santri sekali untuk di-loop, bukan didengarkan reaktif.
  Future<List<SantriData>> getByHalaqoh(String halaqohId) {
    return (select(santri)
          ..where(
            (t) =>
                t.halaqohId.equals(halaqohId) &
                t.isArchived.equals(false) &
                t.isDeleted.equals(false),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.nama)]))
        .get();
  }

  Future<SantriData?> getById(String id) {
    return (select(santri)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Stream<SantriData?> streamById(String id) {
    return (select(santri)..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  /// Daftar santri terarsip dalam satu halaqoh, diurutkan nama — dipakai
  /// di tab "Terarsip" pada Daftar Santri, dengan opsi "Aktifkan Kembali".
  Stream<List<SantriData>> streamArchivedSantri(String halaqohId) {
    return (select(santri)
          ..where(
            (t) =>
                t.halaqohId.equals(halaqohId) &
                t.isArchived.equals(true) &
                t.isDeleted.equals(false),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.nama)]))
        .watch();
  }

  /// Cari santri by nama (dipakai di search bar "Cari nama santri...").
  Stream<List<SantriData>> searchByNama(String halaqohId, String query) {
    return (select(santri)
          ..where(
            (t) =>
                t.halaqohId.equals(halaqohId) &
                t.isArchived.equals(false) &
                t.isDeleted.equals(false) &
                t.nama.like('%$query%'),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.nama)]))
        .watch();
  }

  /// Daftar santri yang di Sampah *independen* — dihapus sendiri, bukan
  /// ikut karena halaqohnya dihapus. Santri yang ikut terhapus bersama
  /// halaqohnya sengaja di-exclude di sini (di-join lewat
  /// [db.halaqoh].isDeleted): baris itu sudah terwakili oleh badge
  /// "(+N santri)" pada baris halaqoh di halaman Sampah, tidak perlu
  /// baris sendiri (lihat keputusan desain di ringkasan chat).
  Stream<List<SantriData>> streamSampahSantri() {
    final query = select(santri).join([
      innerJoin(db.halaqoh, db.halaqoh.id.equalsExp(santri.halaqohId)),
    ])
      ..where(
        santri.isDeleted.equals(true) & db.halaqoh.isDeleted.equals(false),
      )
      ..orderBy([OrderingTerm.desc(santri.deletedAt)]);
    return query.watch().map(
      (rows) => rows.map((row) => row.readTable(santri)).toList(),
    );
  }

  /// Tandai satu santri sebagai masuk Sampah (dihapus sendiri, halaqoh
  /// tetap aktif). `deletedBatchId` SENGAJA ditulis null di sini —
  /// santri yang dihapus sendiri bukan bagian dari batch penghapusan
  /// halaqoh manapun, walau sebelumnya (sebelum dihapus) sempat punya
  /// batch id lama dari operasi lain (lihat [Santri.deletedBatchId]).
  Future<int> tandaiDihapus(String id, int deletedAt) {
    return (update(santri)..where((t) => t.id.equals(id))).write(
      SantriCompanion(
        isDeleted: const Value(true),
        deletedAt: Value(deletedAt),
        deletedBatchId: const Value(null),
        updatedAt: Value(deletedAt),
      ),
    );
  }

  /// Tandai santri yang MASIH AKTIF dalam satu halaqoh sebagai masuk
  /// Sampah — dipakai saat halaqoh induknya dihapus (satu paket). Lihat
  /// [HalaqohRepository.pindahkanKeSampahHalaqoh].
  ///
  /// SENGAJA filter `isDeleted.equals(false)` di sini: santri yang SUDAH
  /// isDeleted=true sebelumnya (dihapus sendiri, independen, sebelum
  /// halaqohnya dihapus) tidak boleh ikut ter-update sama sekali —
  /// baik `deletedAt` maupun `deletedBatchId` mereka harus tetap apa
  /// adanya dari saat mereka dihapus sendiri dulu.
  ///
  /// [batchId] adalah UUID acak yang dibuat SEKALI oleh pemanggil
  /// (lihat [HalaqohRepository.pindahkanKeSampahHalaqoh]) dan ditulis ke
  /// SEMUA santri yang ikut ter-update di operasi ini — bukan
  /// `deletedAt`, supaya tidak bergantung resolusi clock (lihat catatan
  /// lengkap kenapa timestamp tidak cukup di [Santri.deletedBatchId]).
  Future<int> tandaiDihapusByHalaqoh(
    String halaqohId,
    int deletedAt,
    String batchId,
  ) {
    return (update(santri)
          ..where(
            (t) => t.halaqohId.equals(halaqohId) & t.isDeleted.equals(false),
          ))
        .write(
      SantriCompanion(
        isDeleted: const Value(true),
        deletedAt: Value(deletedAt),
        deletedBatchId: Value(batchId),
        updatedAt: Value(deletedAt),
      ),
    );
  }

  /// Pulihkan satu santri dari Sampah (kasus dihapus sendiri).
  Future<int> pulihkanDariSampah(String id, int updatedAt) {
    return (update(santri)..where((t) => t.id.equals(id))).write(
      SantriCompanion(
        isDeleted: const Value(false),
        deletedAt: const Value(null),
        updatedAt: Value(updatedAt),
      ),
    );
  }

  /// Pulihkan santri dalam satu halaqoh yang ikut ter-Sampah BERSAMAAN
  /// dengan halaqoh ini (satu paket) — dipakai saat halaqoh induknya
  /// dipulihkan (cascade otomatis).
  ///
  /// [batchId] adalah `deletedBatchId` yang sama dibuat oleh
  /// [tandaiDihapusByHalaqoh] saat halaqoh ini terakhir kali dihapus
  /// (diambil dari baris santri sebelum di-reset) — dipakai untuk
  /// membedakan "santri ikut satu paket" (deletedBatchId sama persis)
  /// vs "santri dihapus sendiri sebelum halaqoh dihapus" (deletedBatchId
  /// null atau beda, dan SENGAJA tidak ikut ditimpa oleh
  /// [tandaiDihapusByHalaqoh] — lihat catatan di method itu). UUID acak
  /// tidak bergantung resolusi clock, jadi tidak seperti kesamaan
  /// `deletedAt` (lihat catatan lengkap kenapa timestamp tidak cukup di
  /// [Santri.deletedBatchId]), tidak mungkin collide secara kebetulan.
  /// Filter `isDeleted.equals(true)` saja TIDAK CUKUP karena kedua kasus
  /// sama-sama isDeleted=true dengan halaqohId yang sama.
  Future<int> pulihkanDariSampahByHalaqoh(
    String halaqohId,
    String batchId,
    int updatedAt,
  ) {
    return (update(santri)
          ..where(
            (t) =>
                t.halaqohId.equals(halaqohId) &
                t.isDeleted.equals(true) &
                t.deletedBatchId.equals(batchId),
          ))
        .write(
      SantriCompanion(
        isDeleted: const Value(false),
        deletedAt: const Value(null),
        deletedBatchId: const Value(null),
        updatedAt: Value(updatedAt),
      ),
    );
  }

  /// Ambil `deletedBatchId` yang sedang dipakai santri-santri dalam satu
  /// halaqoh (kalau ada) — dipakai
  /// [HalaqohRepository.pulihkanDariSampahHalaqoh] untuk tahu batch mana
  /// yang harus dipulihkan bersamaan. Semua santri yang ikut ter-Sampah
  /// bersama halaqoh yang sama pasti berbagi `deletedBatchId` yang
  /// identik (ditulis sekali oleh [tandaiDihapusByHalaqoh]), jadi cukup
  /// ambil satu baris saja — null berarti tidak ada santri yang ikut
  /// ter-Sampah dalam paket ini (mis. halaqoh kosong saat dihapus).
  Future<String?> getBatchIdAktifByHalaqoh(String halaqohId) async {
    final row =
        await (select(santri)
              ..where(
                (t) =>
                    t.halaqohId.equals(halaqohId) &
                    t.isDeleted.equals(true) &
                    t.deletedBatchId.isNotNull(),
              )
              ..limit(1))
            .getSingleOrNull();
    return row?.deletedBatchId;
  }

  /// Semua santri dengan deletedAt lebih lama dari [batasWaktu] — dipakai
  /// auto-purge saat app start. Termasuk santri yang ikut Sampah bersama
  /// halaqohnya (halaqohnya sendiri akan di-purge terpisah oleh
  /// [HalaqohDao.getSampahKedaluwarsa], CASCADE SQLite akan otomatis ikut
  /// menghapus baris santri ini juga — tapi method ini tetap perlu untuk
  /// kasus santri dihapus sendiri, independen dari halaqoh).
  Future<List<SantriData>> getSampahKedaluwarsa(int batasWaktu) {
    return (select(santri)
          ..where(
            (t) =>
                t.isDeleted.equals(true) &
                t.deletedAt.isSmallerThanValue(batasWaktu),
          ))
        .get();
  }

  /// Semua ID santri dalam satu halaqoh, TANPA filter status (aktif,
  /// terarsip, maupun sudah di-Sampah individual sebelumnya) — dipakai
  /// [HalaqohRepository.hapusPermanenDariSampah] untuk mengetahui santri
  /// mana saja yang perlu dibersihkan foto profilnya SEBELUM
  /// `deleteHalaqoh` di-CASCADE. Sengaja tidak pakai [getByHalaqoh] biasa
  /// (yang mengecualikan isArchived/isDeleted) karena santri berstatus
  /// apa pun dalam halaqoh ini tetap ikut ter-CASCADE terhapus dari
  /// database saat halaqoh induknya dihapus permanen — fotonya juga
  /// harus ikut dibersihkan, bukan hanya yang masih aktif.
  Future<List<String>> getIdsByHalaqoh(String halaqohId) async {
    final rows = await (select(santri)
          ..where((t) => t.halaqohId.equals(halaqohId)))
        .get();
    return rows.map((r) => r.id).toList();
  }

  Future<int> insertSantri(SantriCompanion entry) {
    return into(santri).insert(entry);
  }

  Future<bool> updateSantri(SantriCompanion entry) {
    return update(santri).replace(entry);
  }

  Future<int> setArchived(String id, bool archived, int updatedAt) {
    return (update(santri)..where((t) => t.id.equals(id))).write(
      SantriCompanion(isArchived: Value(archived), updatedAt: Value(updatedAt)),
    );
  }

  /// Partial update — hanya kolom `halaqoh_id` dan `updatedAt`. Dipakai
  /// saat pindah santri ke halaqoh lain (lihat
  /// [SantriRepository.pindahkanSantri], yang juga mengikutkan seluruh
  /// riwayat setoran ke halaqoh baru dalam satu transaction).
  Future<int> setHalaqoh(String id, String halaqohIdBaru, int updatedAt) {
    return (update(santri)..where((t) => t.id.equals(id))).write(
      SantriCompanion(
        halaqohId: Value(halaqohIdBaru),
        updatedAt: Value(updatedAt),
      ),
    );
  }

  /// DELETE sungguhan (bukan soft-delete) — memicu CASCADE SQLite ke
  /// setoran_entry, kehadiran, ujian_kenaikan milik santri ini. Hanya
  /// boleh dipanggil dari [SantriRepository.hapusPermanenDariSampah]
  /// (manual dari halaman Sampah) atau auto-purge, TIDAK PERNAH langsung
  /// dari tombol "Hapus" biasa lagi — itu sekarang memanggil
  /// [tandaiDihapus].
  Future<int> deleteSantri(String id) {
    return (delete(santri)..where((t) => t.id.equals(id))).go();
  }
}
