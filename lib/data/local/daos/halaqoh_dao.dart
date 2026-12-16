import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/halaqoh_table.dart';

part 'halaqoh_dao.g.dart';

@DriftAccessor(tables: [Halaqoh])
class HalaqohDao extends DatabaseAccessor<AppDatabase> with _$HalaqohDaoMixin {
  HalaqohDao(super.db);

  /// Daftar halaqoh aktif, dipakai di layar "Halaqoh Saya". isDeleted
  /// di-exclude — Sampah adalah state ketiga, terpisah dari aktif/arsip
  /// (lihat catatan desain di kolom [Halaqoh.isDeleted]).
  Stream<List<HalaqohData>> streamActiveHalaqoh() {
    return (select(halaqoh)
          ..where(
            (t) => t.isArchived.equals(false) & t.isDeleted.equals(false),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch();
  }

  Stream<List<HalaqohData>> streamArchivedHalaqoh() {
    return (select(halaqoh)
          ..where(
            (t) => t.isArchived.equals(true) & t.isDeleted.equals(false),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch();
  }

  /// Daftar halaqoh yang sedang di Sampah, dipakai di halaman Sampah.
  Stream<List<HalaqohData>> streamSampahHalaqoh() {
    return (select(halaqoh)
          ..where((t) => t.isDeleted.equals(true))
          ..orderBy([(t) => OrderingTerm.desc(t.deletedAt)]))
        .watch();
  }

  /// Jumlah santri yang ikut ke Sampah bersama halaqoh ini (badge
  /// "(+N santri)" di baris Sampah). Dihitung dari santri isDeleted=true
  /// dengan halaqohId ini — karena santri yang ikut terhapus bersama
  /// halaqohnya SELALU isDeleted=true (lihat
  /// [HalaqohRepository.pindahkanKeSampahHalaqoh]).
  Future<int> hitungSantriDiSampah(String halaqohId) async {
    final query = selectOnly(db.santri)
      ..addColumns([db.santri.id.count()])
      ..where(
        db.santri.halaqohId.equals(halaqohId) &
            db.santri.isDeleted.equals(true),
      );
    final row = await query.getSingle();
    return row.read(db.santri.id.count()) ?? 0;
  }

  /// Tandai halaqoh sebagai masuk Sampah. TIDAK menyentuh santri di
  /// dalamnya — pemanggilan cascade ke santri dilakukan di layer
  /// repository dalam satu transaction (lihat
  /// [HalaqohRepository.pindahkanKeSampahHalaqoh]), supaya DAO ini tetap
  /// hanya bertanggung jawab atas tabel Halaqoh sendiri.
  Future<int> tandaiDihapus(String id, int deletedAt) {
    return (update(halaqoh)..where((t) => t.id.equals(id))).write(
      HalaqohCompanion(
        isDeleted: const Value(true),
        deletedAt: Value(deletedAt),
        updatedAt: Value(deletedAt),
      ),
    );
  }

  /// Pulihkan halaqoh dari Sampah. Tidak mengubah [isArchived] — halaqoh
  /// kembali ke status arsip/aktif apa adanya sebelum dihapus.
  Future<int> pulihkanDariSampah(String id, int updatedAt) {
    return (update(halaqoh)..where((t) => t.id.equals(id))).write(
      HalaqohCompanion(
        isDeleted: const Value(false),
        deletedAt: const Value(null),
        updatedAt: Value(updatedAt),
      ),
    );
  }

  /// Semua halaqoh dengan deletedAt lebih lama dari [batasWaktu] — dipakai
  /// auto-purge saat app start (lihat
  /// [HalaqohRepository.purgeSampahKedaluwarsa]).
  Future<List<HalaqohData>> getSampahKedaluwarsa(int batasWaktu) {
    return (select(halaqoh)
          ..where(
            (t) =>
                t.isDeleted.equals(true) & t.deletedAt.isSmallerThanValue(batasWaktu),
          ))
        .get();
  }

  Future<HalaqohData?> getById(String id) {
    return (select(halaqoh)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Stream<HalaqohData?> streamById(String id) {
    return (select(halaqoh)..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<int> insertHalaqoh(HalaqohCompanion entry) {
    return into(halaqoh).insert(entry);
  }

  Future<bool> updateHalaqoh(HalaqohCompanion entry) {
    return update(halaqoh).replace(entry);
  }

  Future<int> setArchived(String id, bool archived, int updatedAt) {
    return (update(halaqoh)..where((t) => t.id.equals(id))).write(
      HalaqohCompanion(
        isArchived: Value(archived),
        updatedAt: Value(updatedAt),
      ),
    );
  }

  /// Partial update — hanya kolom `dibuatOlehPencatatId` dan `updatedAt`.
  /// Dipakai di langkah ke-3 [HalaqohRepository.buatHalaqohBaru]. Sengaja
  /// pakai `write()` (bukan `.replace()`) karena companion di sini cuma
  /// punya sebagian kolom terisi — `.replace()` menganggap field yang
  /// `Value.absent()` sebagai error validasi, bukan "biarkan apa adanya".
  Future<int> setDibuatOlehPencatat(
    String id,
    String pencatatId,
    int updatedAt,
  ) {
    return (update(halaqoh)..where((t) => t.id.equals(id))).write(
      HalaqohCompanion(
        dibuatOlehPencatatId: Value(pencatatId),
        updatedAt: Value(updatedAt),
      ),
    );
  }

  /// DELETE sungguhan (bukan soft-delete) — memicu CASCADE SQLite ke
  /// santri, pencatat, libur, setoran_entry, kehadiran, ujian_kenaikan.
  /// Hanya boleh dipanggil dari [HalaqohRepository.hapusPermanenDariSampah]
  /// (manual dari halaman Sampah) atau auto-purge, TIDAK PERNAH langsung
  /// dari tombol "Hapus" biasa lagi — itu sekarang memanggil
  /// [tandaiDihapus].
  ///
  /// PENTING: pemanggil WAJIB memastikan dulu lewat
  /// [hitungPencatatDirujukLuar] bahwa hasilnya 0 sebelum memanggil
  /// method ini — lihat [HalaqohRepository.hapusPermanenDariSampah] /
  /// [HalaqohRepository._pastikanAmanDihapus] untuk alasan lengkap
  /// (FK RESTRICT dari setoran_entry/ujian_kenaikan ke pencatat bisa
  /// menggagalkan CASCADE ini kalau tidak dicek dulu).
  Future<int> deleteHalaqoh(String id) {
    return (delete(halaqoh)..where((t) => t.id.equals(id))).go();
  }

  /// Jumlah baris `setoran_entry` + `ujian_kenaikan` yang masih
  /// dirujuk oleh pencatat MILIK halaqoh [id], TAPI baris itu sendiri
  /// sekarang berada di halaqoh LAIN (`halaqoh_id != id`) — kondisi ini
  /// hanya bisa terjadi lewat [SantriRepository.pindahkanSantri], yang
  /// sengaja memindahkan `halaqoh_id` riwayat setoran/ujian tapi TIDAK
  /// memindahkan `dicatatOlehPencatatId`, demi menjaga atribusi
  /// historis siapa yang sesungguhnya mencatat (lihat catatan desain di
  /// [SantriRepository.pindahkanSantri]).
  ///
  /// Hasil > 0 berarti halaqoh [id] TIDAK aman dihapus permanen — CASCADE
  /// SQLite akan mencoba menghapus pencatat tersebut (karena
  /// `pencatat.halaqoh_id → halaqoh.id ON DELETE CASCADE`), tapi baris
  /// yang dihitung di sini akan menolaknya lewat FK RESTRICT
  /// (`dicatat_oleh_pencatat_id`), membuat seluruh `DELETE FROM halaqoh`
  /// gagal dengan `SqliteException` mentah kalau tidak dicek dulu.
  ///
  /// Lihat [HalaqohRepository.hapusPermanenDariSampah] /
  /// [HalaqohRepository._pastikanAmanDihapus] untuk pemakaian.
  Future<int> hitungPencatatDirujukLuar(String id) async {
    final setoranQuery = selectOnly(db.setoranEntry)
      ..addColumns([db.setoranEntry.id.count()])
      ..join([
        innerJoin(
          db.pencatat,
          db.pencatat.id.equalsExp(db.setoranEntry.dicatatOlehPencatatId),
        ),
      ])
      ..where(
        db.pencatat.halaqohId.equals(id) &
            db.setoranEntry.halaqohId.equals(id).not(),
      );
    final setoranRow = await setoranQuery.getSingle();
    final jumlahSetoran = setoranRow.read(db.setoranEntry.id.count()) ?? 0;

    final ujianQuery = selectOnly(db.ujianKenaikan)
      ..addColumns([db.ujianKenaikan.id.count()])
      ..join([
        innerJoin(
          db.pencatat,
          db.pencatat.id.equalsExp(db.ujianKenaikan.dicatatOlehPencatatId),
        ),
      ])
      ..where(
        db.pencatat.halaqohId.equals(id) &
            db.ujianKenaikan.halaqohId.equals(id).not(),
      );
    final ujianRow = await ujianQuery.getSingle();
    final jumlahUjian = ujianRow.read(db.ujianKenaikan.id.count()) ?? 0;

    return jumlahSetoran + jumlahUjian;
  }
}
