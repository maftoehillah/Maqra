import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/ujian_kenaikan_table.dart';

part 'ujian_kenaikan_dao.g.dart';

@DriftAccessor(tables: [UjianKenaikan])
class UjianKenaikanDao extends DatabaseAccessor<AppDatabase>
    with _$UjianKenaikanDaoMixin {
  UjianKenaikanDao(super.db);

  /// Riwayat percobaan ujian satu santri, terbaru dulu — dipakai tab
  /// Pencapaian untuk menampilkan daftar histori percobaan (termasuk
  /// yang tidak lulus, supaya pencatat bisa melihat riwayat lengkap
  /// sebelum tes ulang).
  Stream<List<UjianKenaikanData>> streamBySantri(String santriId) {
    return (select(ujianKenaikan)
          ..where((t) => t.santriId.equals(santriId))
          ..orderBy([(t) => OrderingTerm.desc(t.tanggal)]))
        .watch();
  }

  /// Percobaan ujian TERBARU satu santri (berdasarkan tanggal, bukan
  /// createdAt — supaya backdated entry tetap dianggap "terbaru" sesuai
  /// tanggal kejadiannya, konsisten dengan pola AppTimestamp di seluruh
  /// app) — dipakai badge peringatan "percobaan terakhir belum lulus"
  /// di tab Pencapaian. Null kalau santri belum pernah dicatat ujian
  /// sama sekali.
  Future<UjianKenaikanData?> getTerakhirBySantri(String santriId) {
    return (select(ujianKenaikan)
          ..where((t) => t.santriId.equals(santriId))
          ..orderBy([(t) => OrderingTerm.desc(t.tanggal)])
          ..limit(1))
        .getSingleOrNull();
  }

  /// Percobaan ujian satu santri dalam rentang tanggal [dari]–[sampai]
  /// (inklusif) — dipakai untuk menyusun baris rekap kertas
  /// ([susunBarisRekapKertas]), sama pola dengan
  /// [KehadiranDao.getBySantriDalamRentang].
  Future<List<UjianKenaikanData>> getBySantriDalamRentang(
    String santriId,
    int dari,
    int sampai,
  ) {
    return (select(ujianKenaikan)..where(
          (t) =>
              t.santriId.equals(santriId) &
              t.tanggal.isBiggerOrEqualValue(dari) &
              t.tanggal.isSmallerOrEqualValue(sampai),
        ))
        .get();
  }

  /// Percobaan ujian satu halaqoh (seluruh santri) dalam rentang
  /// tanggal [dari]–[sampai] (inklusif) — dipakai untuk menyusun rekap
  /// kertas per-halaqoh, sama pola dengan
  /// [KehadiranDao.getByHalaqohDalamRentang].
  Future<List<UjianKenaikanData>> getByHalaqohDalamRentang(
    String halaqohId,
    int dari,
    int sampai,
  ) {
    return (select(ujianKenaikan)..where(
          (t) =>
              t.halaqohId.equals(halaqohId) &
              t.tanggal.isBiggerOrEqualValue(dari) &
              t.tanggal.isSmallerOrEqualValue(sampai),
        ))
        .get();
  }

  Future<UjianKenaikanData?> getById(String id) {
    return (select(
      ujianKenaikan,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<int> insertUjian(UjianKenaikanCompanion entry) {
    return into(ujianKenaikan).insert(entry);
  }

  Future<bool> updateUjian(UjianKenaikanCompanion entry) {
    return update(ujianKenaikan).replace(entry);
  }

  Future<int> deleteUjian(String id) {
    return (delete(ujianKenaikan)..where((t) => t.id.equals(id))).go();
  }

  /// Pindahkan seluruh riwayat ujian kenaikan satu santri ke halaqoh
  /// baru — dipanggil dari SantriRepository.pindahkanSantri dalam satu
  /// transaksi bersama SetoranEntry dan Kehadiran, supaya ketiga
  /// tabel yang mendenormalisasi halaqohId (lihat catatan di
  /// [UjianKenaikan.halaqohId]) tetap konsisten dengan Santri.halaqohId
  /// setelah pindah.
  Future<int> pindahkanHalaqohSantri(
    String santriId,
    String halaqohIdBaru,
    int updatedAt,
  ) {
    return (update(ujianKenaikan)..where((t) => t.santriId.equals(santriId)))
        .write(
          UjianKenaikanCompanion(
            halaqohId: Value(halaqohIdBaru),
            updatedAt: Value(updatedAt),
          ),
        );
  }
}