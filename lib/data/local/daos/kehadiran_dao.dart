import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/kehadiran_table.dart';

part 'kehadiran_dao.g.dart';

@DriftAccessor(tables: [Kehadiran])
class KehadiranDao extends DatabaseAccessor<AppDatabase>
    with _$KehadiranDaoMixin {
  KehadiranDao(super.db);

  /// Riwayat kehadiran satu santri, terbaru dulu — dipakai saat
  /// menyusun rekap gabungan (setoran + kehadiran) per santri.
  Stream<List<KehadiranData>> streamBySantri(String santriId) {
    return (select(kehadiran)
          ..where((t) => t.santriId.equals(santriId))
          ..orderBy([(t) => OrderingTerm.desc(t.tanggal)]))
        .watch();
  }

  /// Kehadiran satu santri dalam rentang tanggal [dari, sampai] inklusif
  /// (Unix timestamp detik) — dipakai query rekap per santri per
  /// periode (Mingguan/Bulanan), digabung dengan SetoranEntry pada
  /// tanggal yang sama untuk membentuk baris "IZIN/SAKIT/ALPA" yang
  /// menembus dua kolom Murajaah/Ziyadah.
  Future<List<KehadiranData>> getBySantriDalamRentang(
    String santriId,
    int dari,
    int sampai,
  ) {
    return (select(kehadiran)..where(
          (t) =>
              t.santriId.equals(santriId) &
              t.tanggal.isBiggerOrEqualValue(dari) &
              t.tanggal.isSmallerOrEqualValue(sampai),
        ))
        .get();
  }

  /// Semua kehadiran dalam satu halaqoh pada rentang tanggal — dipakai
  /// rekap per-halaqoh (blok per santri berturutan) supaya tidak perlu
  /// query berulang per santri.
  Future<List<KehadiranData>> getByHalaqohDalamRentang(
    String halaqohId,
    int dari,
    int sampai,
  ) {
    return (select(kehadiran)..where(
          (t) =>
              t.halaqohId.equals(halaqohId) &
              t.tanggal.isBiggerOrEqualValue(dari) &
              t.tanggal.isSmallerOrEqualValue(sampai),
        ))
        .get();
  }

  /// Pindahkan seluruh riwayat kehadiran satu santri ke halaqoh baru —
  /// dipanggil dari SantriRepository.pindahkanSantri dalam satu
  /// transaksi bersama SetoranEntry. halaqohId di sini DENORMALISASI
  /// (lihat catatan di [Kehadiran.halaqohId]), jadi kalau santri
  /// pindah halaqoh tapi baris ini tidak ikut di-update, rekap halaqoh
  /// lama akan tetap menampilkan kehadiran santri yang sudah pindah,
  /// sementara rekap halaqoh baru tidak menampilkannya sama sekali —
  /// keduanya "salah" karena sumber query rekap per-halaqoh
  /// (getByHalaqohDalamRentang) filter dari kolom ini, bukan dari
  /// join ke Santri.halaqohId yang sudah benar.
  Future<int> pindahkanHalaqohSantri(
    String santriId,
    String halaqohIdBaru,
    int updatedAt,
  ) {
    return (update(kehadiran)..where((t) => t.santriId.equals(santriId)))
        .write(
          KehadiranCompanion(
            halaqohId: Value(halaqohIdBaru),
            updatedAt: Value(updatedAt),
          ),
        );
  }

  Future<KehadiranData?> getById(String id) {
    return (select(
      kehadiran,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<int> insertKehadiran(KehadiranCompanion entry) {
    return into(kehadiran).insert(entry);
  }

  Future<bool> updateKehadiran(KehadiranCompanion entry) {
    return update(kehadiran).replace(entry);
  }

  Future<int> deleteKehadiran(String id) {
    return (delete(kehadiran)..where((t) => t.id.equals(id))).go();
  }

  /// Cek apakah santri [santriId] sudah punya catatan kehadiran pada
  /// tanggal kalender [tanggal] (Unix timestamp detik, awal hari) —
  /// dipakai validasi silang saat menyimpan SetoranEntry, supaya
  /// pencatat diperingatkan kalau tanggal yang sama sudah tercatat
  /// izin/sakit/alpa. [kecualiId] dikecualikan dari pengecekan (dipakai
  /// saat mengedit kehadiran yang sudah ada, supaya tidak mendeteksi
  /// dirinya sendiri sebagai bentrok).
  Future<bool> adaKehadiranPadaTanggal(
    String santriId,
    int awalHari,
    int akhirHari, {
    String? kecualiId,
  }) async {
    var query = select(kehadiran)
      ..where(
        (t) =>
            t.santriId.equals(santriId) &
            t.tanggal.isBiggerOrEqualValue(awalHari) &
            t.tanggal.isSmallerOrEqualValue(akhirHari),
      );
    if (kecualiId != null) {
      query = query..where((t) => t.id.equals(kecualiId).not());
    }
    final hasil = await query.get();
    return hasil.isNotEmpty;
  }
}