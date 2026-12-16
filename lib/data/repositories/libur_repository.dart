import 'package:drift/drift.dart';

import '../local/daos/libur_dao.dart';
import '../local/database.dart';
import '../../utils/id_generator.dart';
import '../../utils/timestamp.dart';
import 'repository_exceptions.dart';

class LiburRepository {
  LiburRepository(AppDatabase db) : _liburDao = db.liburDao;

  final LiburDao _liburDao;

  Stream<List<LiburData>> streamByHalaqohDalamRentang({
    required String halaqohId,
    required DateTime dari,
    required DateTime sampai,
  }) {
    return _liburDao.streamByHalaqohDalamRentang(
      halaqohId,
      AppTimestamp.awalHari(dari),
      AppTimestamp.akhirHari(sampai),
    );
  }

  Future<List<LiburData>> getBySantriDalamRentang({
    required String halaqohId,
    required String santriId,
    required DateTime dari,
    required DateTime sampai,
  }) {
    return _liburDao.getBySantriDalamRentang(
      halaqohId,
      santriId,
      AppTimestamp.awalHari(dari),
      AppTimestamp.akhirHari(sampai),
    );
  }

  /// Cek apakah [tanggal] adalah hari libur (global halaqoh atau
  /// personal santri ini) — dipakai FormSetoranScreen sebelum
  /// menyimpan Setoran/Kehadiran, sama seperti pola
  /// `adaKehadiranPadaTanggal`.
  /// Lihat [LiburDao.streamAdaLiburGlobalPadaTanggal] — dipakai kartu
  /// halaqoh di Home untuk badge status "Libur".
  Stream<bool> streamAdaLiburGlobalPadaTanggal({
    required String halaqohId,
    required DateTime tanggal,
  }) {
    return _liburDao.streamAdaLiburGlobalPadaTanggal(
      halaqohId,
      AppTimestamp.awalHari(tanggal),
    );
  }

  Future<bool> adaLiburPadaTanggal({
    required String halaqohId,
    required String santriId,
    required DateTime tanggal,
  }) {
    return _liburDao.adaLiburPadaTanggal(
      halaqohId,
      santriId,
      AppTimestamp.awalHari(tanggal),
    );
  }

  /// Catat libur baru — [santriId] null berarti libur GLOBAL (seluruh
  /// halaqoh), diisi berarti libur PERSONAL (satu santri saja). Lihat
  /// catatan desain di Libur table untuk kenapa satu tabel dipakai
  /// untuk dua kasus ini.
  ///
  /// [tipe] 0 (default) = rentang tanggal eksplisit — [tanggalSelesai]
  /// WAJIB diisi (divalidasi di sini, bukan skema, karena SQLite tidak
  /// punya NOT NULL bersyarat per-nilai kolom lain). [tipe] 1 =
  /// berulang mingguan — [hariDalamMinggu] WAJIB 1-7 (1=Senin s.d.
  /// 7=Minggu, sama konvensi `DateTime.weekday`), dan [tanggalSelesai]
  /// BOLEH null (berarti aturan tanpa batas akhir, terus berulang
  /// sampai baris dihapus/diedit manual — lihat dok kolom di Libur
  /// table). [tanggalSelesai] jadi nullable (bukan lagi `required
  /// DateTime`) supaya bisa mengakomodasi kasus tipe=1 tanpa batas
  /// ini; validasi "wajib untuk tipe=0" dipindah jadi runtime check
  /// di bawah — signature berubah tapi seluruh call site existing
  /// (yang selalu tipe=0 dan selalu kirim tanggalSelesai non-null)
  /// tetap kompil tanpa perubahan perilaku.
  Future<LiburData> catatLibur({
    required String halaqohId,
    String? santriId,
    required DateTime tanggalMulai,
    DateTime? tanggalSelesai,
    required String label,
    int tipe = 0,
    int? hariDalamMinggu,
  }) async {
    _validasiTipeLibur(
      tipe: tipe,
      tanggalMulai: tanggalMulai,
      tanggalSelesai: tanggalSelesai,
      hariDalamMinggu: hariDalamMinggu,
    );

    final now = AppTimestamp.now();
    final id = IdGenerator.newId();

    await _liburDao.insertLibur(
      LiburCompanion.insert(
        id: id,
        halaqohId: halaqohId,
        santriId: Value(santriId),
        tipe: Value(tipe),
        hariDalamMinggu: Value(hariDalamMinggu),
        tanggalMulai: AppTimestamp.awalHari(tanggalMulai),
        tanggalSelesai: Value(
          tanggalSelesai == null ? null : AppTimestamp.awalHari(tanggalSelesai),
        ),
        label: label,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final created = await _liburDao.getById(id);
    if (created == null) {
      throw const RecordNotFoundException(
        'Libur gagal disimpan, silakan coba lagi.',
      );
    }
    return created;
  }

  /// Ubah rentang tanggal dan/atau label libur yang sudah tercatat.
  /// Tidak bisa mengubah cakupan global/personal (santriId) lewat
  /// method ini — kalau cakupannya salah, hapus lalu catat ulang lewat
  /// [catatLibur], sama seperti pola di KehadiranRepository.ubahKehadiran
  /// untuk field identitas (tanggal).
  ///
  /// [tipe]/[hariDalamMinggu]/[tanggalSelesai] nullable mengikuti
  /// aturan validasi yang sama seperti [catatLibur] — lihat dok di
  /// sana. Method ini BISA mengubah tipe libur (mis. dari rentang ke
  /// mingguan atau sebaliknya) karena secara skema keduanya sama-sama
  /// disimpan sebagai baris Libur biasa, hanya beda diskriminator.
  Future<LiburData> ubahLibur({
    required String id,
    required DateTime tanggalMulai,
    DateTime? tanggalSelesai,
    required String label,
    int tipe = 0,
    int? hariDalamMinggu,
  }) async {
    _validasiTipeLibur(
      tipe: tipe,
      tanggalMulai: tanggalMulai,
      tanggalSelesai: tanggalSelesai,
      hariDalamMinggu: hariDalamMinggu,
    );

    final existing = await _liburDao.getById(id);
    if (existing == null) {
      throw const RecordNotFoundException('Libur tidak ditemukan.');
    }

    await _liburDao.updateLibur(
      existing
          .toCompanion(false)
          .copyWith(
            tipe: Value(tipe),
            hariDalamMinggu: Value(hariDalamMinggu),
            tanggalMulai: Value(AppTimestamp.awalHari(tanggalMulai)),
            tanggalSelesai: Value(
              tanggalSelesai == null
                  ? null
                  : AppTimestamp.awalHari(tanggalSelesai),
            ),
            label: Value(label),
            updatedAt: Value(AppTimestamp.now()),
          ),
    );

    final updated = await _liburDao.getById(id);
    if (updated == null) {
      throw const RecordNotFoundException(
        'Libur gagal diperbarui, silakan coba lagi.',
      );
    }
    return updated;
  }

  Future<void> hapusLibur(String id) => _liburDao.deleteLibur(id);

  /// Validasi bersama [catatLibur] dan [ubahLibur] — dipisah supaya
  /// pesan error dan aturan tipe=0 vs tipe=1 konsisten persis di kedua
  /// method (create dan update), tidak diam-diam berbeda kalau salah
  /// satu diedit di masa depan tanpa mengedit yang satunya.
  void _validasiTipeLibur({
    required int tipe,
    required DateTime tanggalMulai,
    required DateTime? tanggalSelesai,
    required int? hariDalamMinggu,
  }) {
    if (tipe == 0) {
      if (tanggalSelesai == null) {
        throw const DomainConstraintException(
          'Tanggal selesai wajib diisi untuk libur rentang tanggal.',
        );
      }
      if (tanggalSelesai.isBefore(tanggalMulai)) {
        throw const DomainConstraintException(
          'Tanggal selesai tidak boleh sebelum tanggal mulai.',
        );
      }
      return;
    }

    // tipe == 1 (berulang mingguan).
    if (hariDalamMinggu == null || hariDalamMinggu < 1 || hariDalamMinggu > 7) {
      throw const DomainConstraintException(
        'Hari dalam minggu wajib dipilih untuk libur berulang mingguan.',
      );
    }
    if (tanggalSelesai != null && tanggalSelesai.isBefore(tanggalMulai)) {
      throw const DomainConstraintException(
        'Tanggal selesai tidak boleh sebelum tanggal mulai.',
      );
    }
  }
}
