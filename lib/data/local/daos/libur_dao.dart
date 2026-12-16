import 'package:drift/drift.dart';

import '../../../utils/timestamp.dart';
import '../database.dart';
import '../tables/libur_table.dart';

part 'libur_dao.g.dart';

@DriftAccessor(tables: [Libur])
class LiburDao extends DatabaseAccessor<AppDatabase> with _$LiburDaoMixin {
  LiburDao(super.db);

  /// Semua libur (global + personal) dalam satu halaqoh yang
  /// overlap dengan rentang [dari, sampai] — dipakai layar kelola
  /// jadwal halaqoh untuk menampilkan daftar/kalender libur.
  ///
  /// Baris tipe=1 (mingguan) TIDAK dicocokkan per-weekday di sini —
  /// hanya overlap LONGGAR di level interval (baris tanpa batas akhir
  /// dianggap overlap rentang query manapun setelah tanggalMulai-nya).
  /// Alasan: consumer method ini butuh daftar BARIS (untuk ditampilkan
  /// di layar Kelola Libur), bukan jawaban ya/tidak untuk satu tanggal
  /// spesifik — ekspansi ke tanggal individual per hari cocok terjadi
  /// di layer pemanggil (lihat RekapKertasRepository._liburByTanggal),
  /// bukan di sini. Beda dengan [adaLiburPadaTanggal] dan
  /// [streamAdaLiburGlobalPadaTanggal] yang memang menjawab untuk SATU
  /// tanggal, sehingga weekday-matching presisi wajib dilakukan.
  Stream<List<LiburData>> streamByHalaqohDalamRentang(
    String halaqohId,
    int dari,
    int sampai,
  ) {
    return (select(libur)..where(
          (t) =>
              t.halaqohId.equals(halaqohId) &
              (
                // tipe=0: rentang tanggal eksplisit, overlap biasa.
                (t.tipe.equals(0) &
                    t.tanggalMulai.isSmallerOrEqualValue(sampai) &
                    t.tanggalSelesai.isBiggerOrEqualValue(dari)) |
                // tipe=1: mingguan, overlap longgar di level interval
                // (tanpa batas akhir = NULL dianggap overlap apa saja
                // setelah tanggalMulai).
                (t.tipe.equals(1) &
                    t.tanggalMulai.isSmallerOrEqualValue(sampai) &
                    (t.tanggalSelesai.isNull() |
                        t.tanggalSelesai.isBiggerOrEqualValue(dari)))
              ),
        ))
        .watch();
  }

  /// Cek apakah [tanggal] (awal hari, Unix timestamp detik) adalah
  /// hari libur untuk [santriId] — mencakup libur global halaqoh
  /// (santri_id NULL) maupun libur personal santri ini. Dipakai form
  /// setoran untuk menonaktifkan/memperingatkan input pada hari libur,
  /// dan rekap untuk menandai baris "LIBUR" alih-alih kolom kosong.
  /// Apakah halaqoh ini punya libur GLOBAL (santri_id NULL, berlaku
  /// untuk seluruh halaqoh — bukan libur personal satu santri) yang
  /// mencakup [tanggal] — dipakai kartu halaqoh di Home untuk badge
  /// status "Libur" (menggantikan "Aktif") saat hari ini masuk
  /// rentang libur. Sengaja TIDAK ikutan libur personal santri
  /// (beda dari [adaLiburPadaTanggal]) karena status ini levelnya
  /// halaqoh, bukan santri tertentu — satu santri libur personal
  /// tidak seharusnya membuat seluruh kartu halaqoh terlihat libur.
  Stream<bool> streamAdaLiburGlobalPadaTanggal(String halaqohId, int tanggal) {
    final hariDalamMingguDariTanggal =
        AppTimestamp.toDateTime(tanggal).weekday;
    final query = select(libur)
      ..where(
        (t) =>
            t.halaqohId.equals(halaqohId) &
            t.santriId.isNull() &
            (
              // tipe=0: rentang tanggal eksplisit (perilaku lama).
              (t.tipe.equals(0) &
                  t.tanggalMulai.isSmallerOrEqualValue(tanggal) &
                  t.tanggalSelesai.isBiggerOrEqualValue(tanggal)) |
              // tipe=1: mingguan — weekday tanggal yang dicek harus
              // cocok dengan hari_dalam_minggu baris, DAN tanggal itu
              // sudah masuk rentang aktif aturan (>= tanggalMulai,
              // dan <= tanggalSelesai kalau ada batas akhir).
              (t.tipe.equals(1) &
                  t.hariDalamMinggu.equals(hariDalamMingguDariTanggal) &
                  t.tanggalMulai.isSmallerOrEqualValue(tanggal) &
                  (t.tanggalSelesai.isNull() |
                      t.tanggalSelesai.isBiggerOrEqualValue(tanggal)))
            ),
      );
    return query.watch().map((rows) => rows.isNotEmpty);
  }

  Future<bool> adaLiburPadaTanggal(
    String halaqohId,
    String santriId,
    int tanggal,
  ) async {
    final hariDalamMingguDariTanggal =
        AppTimestamp.toDateTime(tanggal).weekday;
    final hasil =
        await (select(libur)..where(
              (t) =>
                  t.halaqohId.equals(halaqohId) &
                  (t.santriId.equals(santriId) | t.santriId.isNull()) &
                  (
                    // tipe=0: rentang tanggal eksplisit (perilaku lama).
                    (t.tipe.equals(0) &
                        t.tanggalMulai.isSmallerOrEqualValue(tanggal) &
                        t.tanggalSelesai.isBiggerOrEqualValue(tanggal)) |
                    // tipe=1: mingguan — weekday tanggal yang dicek
                    // harus cocok dengan hari_dalam_minggu baris, DAN
                    // tanggal itu masuk rentang aktif aturan.
                    (t.tipe.equals(1) &
                        t.hariDalamMinggu.equals(hariDalamMingguDariTanggal) &
                        t.tanggalMulai.isSmallerOrEqualValue(tanggal) &
                        (t.tanggalSelesai.isNull() |
                            t.tanggalSelesai.isBiggerOrEqualValue(tanggal)))
                  ),
            ))
            .get();
    return hasil.isNotEmpty;
  }

  /// Libur (global + personal santri ini) dalam rentang tanggal —
  /// dipakai rekap per santri untuk menandai baris "LIBUR" pada
  /// tanggal yang overlap, mirip KehadiranDao.getBySantriDalamRentang.
  ///
  /// Baris tipe=1 (mingguan) TIDAK dicocokkan per-weekday di query
  /// ini — lihat catatan lengkap di [streamByHalaqohDalamRentang];
  /// pemanggil method ini (rekap) yang bertanggung jawab mengekspansi
  /// baris mingguan ke tanggal-tanggal individual.
  Future<List<LiburData>> getBySantriDalamRentang(
    String halaqohId,
    String santriId,
    int dari,
    int sampai,
  ) {
    return (select(libur)..where(
          (t) =>
              t.halaqohId.equals(halaqohId) &
              (t.santriId.equals(santriId) | t.santriId.isNull()) &
              (
                (t.tipe.equals(0) &
                    t.tanggalMulai.isSmallerOrEqualValue(sampai) &
                    t.tanggalSelesai.isBiggerOrEqualValue(dari)) |
                (t.tipe.equals(1) &
                    t.tanggalMulai.isSmallerOrEqualValue(sampai) &
                    (t.tanggalSelesai.isNull() |
                        t.tanggalSelesai.isBiggerOrEqualValue(dari)))
              ),
        ))
        .get();
  }

  /// Semua libur (global + personal) dalam satu halaqoh yang overlap
  /// dengan rentang [dari, sampai] — snapshot sekali-ambil (bukan
  /// Stream), dipakai [SetoranRepository.rekapKertasHalaqoh] untuk
  /// mengambil seluruh libur halaqoh sekali saja lalu dikelompokkan
  /// per santri di memori, sama pola dengan
  /// SetoranEntryDao/KehadiranDao.getByHalaqohDalamRentang. Query sama
  /// persis dengan [streamByHalaqohDalamRentang] — method itu tetap
  /// dipertahankan terpisah untuk layar kelola jadwal yang butuh
  /// reaktif (watch), method ini untuk pemanggil yang cukup snapshot.
  ///
  /// Sama seperti [streamByHalaqohDalamRentang]: baris tipe=1
  /// (mingguan) TIDAK dicocokkan per-weekday di sini, hanya overlap
  /// longgar di level interval — ekspansi ke tanggal individual
  /// terjadi di pemanggil (RekapKertasRepository._liburByTanggal).
  Future<List<LiburData>> getByHalaqohDalamRentang(
    String halaqohId,
    int dari,
    int sampai,
  ) {
    return (select(libur)..where(
          (t) =>
              t.halaqohId.equals(halaqohId) &
              (
                (t.tipe.equals(0) &
                    t.tanggalMulai.isSmallerOrEqualValue(sampai) &
                    t.tanggalSelesai.isBiggerOrEqualValue(dari)) |
                (t.tipe.equals(1) &
                    t.tanggalMulai.isSmallerOrEqualValue(sampai) &
                    (t.tanggalSelesai.isNull() |
                        t.tanggalSelesai.isBiggerOrEqualValue(dari)))
              ),
        ))
        .get();
  }

  Future<LiburData?> getById(String id) {
    return (select(libur)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<int> insertLibur(LiburCompanion entry) {
    return into(libur).insert(entry);
  }

  Future<bool> updateLibur(LiburCompanion entry) {
    return update(libur).replace(entry);
  }

  Future<int> deleteLibur(String id) {
    return (delete(libur)..where((t) => t.id.equals(id))).go();
  }

  /// Pindahkan seluruh libur personal satu santri ke halaqoh baru —
  /// dipanggil dari SantriRepository.pindahkanSantri dalam transaksi
  /// yang sama dengan SetoranEntry/Kehadiran. Hanya menyentuh baris
  /// dengan santri_id terisi (libur personal); libur global halaqoh
  /// lama TIDAK ikut pindah karena memang bukan milik santri ini.
  Future<int> pindahkanHalaqohSantri(
    String santriId,
    String halaqohIdBaru,
    int updatedAt,
  ) {
    return (update(libur)..where((t) => t.santriId.equals(santriId))).write(
      LiburCompanion(halaqohId: Value(halaqohIdBaru), updatedAt: Value(updatedAt)),
    );
  }
}
