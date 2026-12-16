import 'package:drift/drift.dart';

import '../local/daos/santri_dao.dart';
import '../local/database.dart';
import '../../utils/app_logger.dart';
import '../../utils/id_generator.dart';
import '../../utils/photo_storage_helper.dart';
import '../../utils/timestamp.dart';
import 'halaqoh_repository.dart';
import 'repository_exceptions.dart';

class SantriRepository {
  SantriRepository(this._db) : _santriDao = _db.santriDao;

  final AppDatabase _db;
  final SantriDao _santriDao;

  Stream<List<SantriData>> streamByHalaqoh(String halaqohId) =>
      _santriDao.streamByHalaqoh(halaqohId);

  /// Sekali ambil (bukan stream) — dipakai query rekap kertas
  /// per-halaqoh. Lihat [SantriDao.getByHalaqoh].
  Future<List<SantriData>> getByHalaqoh(String halaqohId) =>
      _santriDao.getByHalaqoh(halaqohId);

  /// Daftar santri terarsip dalam satu halaqoh — dipakai tab "Terarsip"
  /// di Daftar Santri.
  Stream<List<SantriData>> streamArchivedSantri(String halaqohId) =>
      _santriDao.streamArchivedSantri(halaqohId);

  /// Daftar santri di Sampah secara independen (dihapus sendiri, bukan
  /// ikut karena halaqohnya dihapus) — dipakai di halaman Sampah.
  Stream<List<SantriData>> streamSampahSantri() =>
      _santriDao.streamSampahSantri();

  Stream<List<SantriData>> searchByNama(String halaqohId, String query) {
    if (query.trim().isEmpty) {
      return _santriDao.streamByHalaqoh(halaqohId);
    }
    return _santriDao.searchByNama(halaqohId, query.trim());
  }

  Future<SantriData?> getById(String id) => _santriDao.getById(id);

  Stream<SantriData?> streamById(String id) => _santriDao.streamById(id);

  /// Tambah santri baru — hanya [nama] yang wajib. Lihat catatan
  /// nullability di [SantriProvider.tambahSantri].
  Future<SantriData> tambahSantri({
    required String halaqohId,
    required String nama,
    String? kelas,
    String? noWaWali,
    String? namaWali,
    String? fotoPath,
  }) async {
    final now = AppTimestamp.now();
    final id = IdGenerator.newId();

    await _santriDao.insertSantri(
      SantriCompanion.insert(
        id: id,
        halaqohId: halaqohId,
        nama: nama,
        kelas: Value(kelas),
        noWaWali: Value(noWaWali),
        namaWali: Value(namaWali),
        fotoPath: Value(fotoPath),
        createdAt: now,
        updatedAt: now,
      ),
    );

    final created = await _santriDao.getById(id);
    if (created == null) {
      throw const RecordNotFoundException(
        'Santri gagal disimpan, silakan coba lagi.',
      );
    }
    return created;
  }

  Future<void> ubahDataSantri({
    required String id,
    String? nama,
    String? kelas,
    String? noWaWali,
    String? namaWali,
    String? fotoPath,
  }) async {
    final existing = await _santriDao.getById(id);
    if (existing == null) {
      throw const RecordNotFoundException('Santri tidak ditemukan.');
    }

    // Penting: jangan kirim `Value.absent()` eksplisit ke copyWith untuk
    // field yang tidak ingin diubah. `copyWith` hasil generate drift
    // membedakan "parameter tidak diberikan" vs "parameter diberikan
    // dengan Value.absent()" — memberi Value.absent() secara eksplisit
    // tetap MENIMPA nilai lama dari `existing.toCompanion(true)` menjadi
    // kosong. Solusinya: hanya sertakan named parameter kalau nilainya
    // memang ingin diubah.
    var companion = existing.toCompanion(true);
    if (nama != null) companion = companion.copyWith(nama: Value(nama));
    if (kelas != null) companion = companion.copyWith(kelas: Value(kelas));
    if (noWaWali != null) {
      companion = companion.copyWith(noWaWali: Value(noWaWali));
    }
    if (namaWali != null) {
      companion = companion.copyWith(namaWali: Value(namaWali));
    }
    if (fotoPath != null) {
      companion = companion.copyWith(fotoPath: Value(fotoPath));
    }
    companion = companion.copyWith(updatedAt: Value(AppTimestamp.now()));

    await _santriDao.updateSantri(companion);
  }

  /// Santri lulus/pindah — arsip tanpa hapus riwayat setoran.
  Future<void> arsipkanSantri(String id) async {
    await _santriDao.setArchived(id, true, AppTimestamp.now());
  }

  Future<void> aktifkanKembaliSantri(String id) async {
    await _santriDao.setArchived(id, false, AppTimestamp.now());
  }

  /// Pindahkan santri ke Sampah — menggantikan `hapusPermanenSantri`
  /// lama yang instan. Dipakai untuk santri yang dihapus sendiri
  /// (independen, bukan lewat penghapusan halaqoh induknya — lihat
  /// [HalaqohRepository.pindahkanKeSampahHalaqoh] untuk kasus itu).
  /// Riwayat setoran/kehadiran/ujian TIDAK disentuh sama sekali di sini
  /// — tetap ada di DB apa adanya, cukup tersembunyi karena santrinya
  /// sendiri sudah isDeleted.
  Future<void> pindahkanKeSampah(String id) async {
    await _santriDao.tandaiDihapus(id, AppTimestamp.now());
  }

  /// Pulihkan satu santri dari Sampah (kasus dihapus sendiri, independen
  /// dari halaqoh — lihat [HalaqohRepository.pulihkanDariSampahHalaqoh]
  /// untuk kasus santri yang ikut Sampah bersama halaqohnya).
  Future<void> pulihkanDariSampah(String id) async {
    await _santriDao.pulihkanDariSampah(id, AppTimestamp.now());
  }

  /// Hapus permanen sungguhan dari halaman Sampah (manual, sebelum masa
  /// tenggang 30 hari habis) — TIDAK BISA dibatalkan. Karena
  /// `setoran_entry` punya `FOREIGN KEY ... ON DELETE CASCADE` ke santri
  /// (lihat SetoranEntry table), seluruh riwayat setoran santri ini ikut
  /// terhapus otomatis oleh SQLite di titik ini.
  ///
  /// Foto profil santri (file fisik di `<AppDocuments>/santri_photos/`)
  /// TIDAK ikut ter-CASCADE oleh SQLite — itu murni operasi database,
  /// tidak pernah menyentuh file system. Kalau tidak dibersihkan secara
  /// eksplisit di sini, file foto akan menjadi yatim permanen (tidak
  /// bisa dijangkau lagi karena `santriId`-nya sudah tidak ada referensi
  /// di mana pun) — lihat dokumentasi [PhotoStorageHelper.hapusFotoSantri].
  Future<void> hapusPermanenDariSampah(String id) async {
    await _santriDao.deleteSantri(id);
    await PhotoStorageHelper.hapusFotoSantri(id);
  }

  /// Auto-purge: hapus permanen sungguhan semua santri independen (bukan
  /// ikut halaqoh) yang sudah lewat masa tenggang 30 hari di Sampah.
  /// Santri yang ikut Sampah bersama halaqohnya sudah ter-cover oleh
  /// [HalaqohRepository.purgeSampahKedaluwarsa] lewat CASCADE — method
  /// ini hanya perlu menjaga santri yang benar-benar independen supaya
  /// tidak lolos dari purge (baris ini tidak akan ikut ter-DELETE oleh
  /// CASCADE apa pun karena halaqoh induknya tidak dihapus).
  ///
  /// Foto profil masing-masing santri ikut dibersihkan di sini — lihat
  /// catatan lengkap di [hapusPermanenDariSampah] kenapa ini wajib.
  ///
  /// PENGAMAN GANDA (konsisten dengan
  /// [HalaqohRepository.purgeSampahKedaluwarsa]): dipanggil saat app
  /// start (lihat main.dart), jadi exception yang lolos dari sini
  /// bisa membuat APLIKASI GAGAL START untuk semua pengguna, di setiap
  /// cold start berikutnya. Karena itu setiap item di loop ini
  /// dibungkus try/catch individual — satu santri yang gagal dihapus
  /// fotonya (mis. file terkunci proses lain, permission error) HANYA
  /// dilewati (baris DB-nya sudah terlanjur terhapus, tapi sisa item
  /// kedaluwarsa lain dalam batch yang sama tetap ikut ter-purge),
  /// tidak boleh menggagalkan purge item lain maupun startup app.
  /// `main.dart` tetap membungkus pemanggilan method ini dengan
  /// try/catch juga sebagai lapis kedua, untuk jenis kegagalan lain
  /// yang belum teridentifikasi.
  Future<void> purgeSampahKedaluwarsa() async {
    const masaTenggangHari = HalaqohRepository.masaTenggangSampahHari;
    final batasWaktu = AppTimestamp.now() - (masaTenggangHari * 86400);
    final kedaluwarsa = await _santriDao.getSampahKedaluwarsa(batasWaktu);
    for (final item in kedaluwarsa) {
      try {
        await _santriDao.deleteSantri(item.id);
        await PhotoStorageHelper.hapusFotoSantri(item.id);
      } catch (e) {
        // Santri ini dilewati — lihat catatan lengkap di atas method
        // ini kenapa loop TIDAK BOLEH berhenti atau melempar ulang di
        // sini.
        AppLogger.log('Auto-purge: santri ${item.id} dilewati ($e)');
      }
    }
  }

  /// Pindahkan santri ke halaqoh lain, sekaligus mengikutkan seluruh
  /// riwayat setoran (kolom `halaqoh_id` di `setoran_entry` didenormalisasi
  /// dari santri — lihat catatan desain di SetoranEntry table). Dibungkus
  /// transaction agar kedua update (santri + semua baris setoran terkait)
  /// atomik: kalau salah satu gagal, tidak ada perubahan setengah jalan
  /// yang bikin data santri dan riwayat setorannya "kesasar" beda halaqoh.
  /// Pindahkan santri ke halaqoh lain beserta seluruh riwayat terkait.
  ///
  /// halaqohId di SetoranEntry, Kehadiran, dan UjianKenaikan adalah
  /// DENORMALISASI (lihat catatan desain di masing-masing tabel) —
  /// dipakai query rekap per-halaqoh tanpa join ke Santri. Kalau salah
  /// satu tabel ini tidak ikut di-update di sini, rekap halaqoh LAMA
  /// akan tetap menampilkan data santri yang sudah pindah (seharusnya
  /// tidak lagi), dan rekap halaqoh BARU tidak akan menampilkan riwayat
  /// lamanya (seharusnya ikut, sesuai catatan di [pindahkanSantri]
  /// versi sebelumnya). Ketiganya harus selalu dipindahkan bersamaan
  /// dalam transaksi yang sama, sinkron dengan Santri.halaqohId.
  Future<void> pindahkanSantri({
    required String santriId,
    required String halaqohIdBaru,
  }) async {
    final existing = await _santriDao.getById(santriId);
    if (existing == null) {
      throw const RecordNotFoundException('Santri tidak ditemukan.');
    }
    if (existing.halaqohId == halaqohIdBaru) return;

    await _db.transaction(() async {
      final now = AppTimestamp.now();
      await _santriDao.setHalaqoh(santriId, halaqohIdBaru, now);
      await _db.setoranEntryDao.pindahkanHalaqohSantri(
        santriId,
        halaqohIdBaru,
        now,
      );
      await _db.kehadiranDao.pindahkanHalaqohSantri(
        santriId,
        halaqohIdBaru,
        now,
      );
      await _db.ujianKenaikanDao.pindahkanHalaqohSantri(
        santriId,
        halaqohIdBaru,
        now,
      );
      // Libur PERSONAL santri ini (santri_id terisi) ikut pindah ke
      // halaqoh baru, sama seperti setoran/kehadiran/ujian di atas —
      // lihat catatan desain di LiburDao.pindahkanHalaqohSantri. Libur
      // GLOBAL halaqoh lama sengaja TIDAK ikut (bukan milik santri
      // ini), method DAO ini hanya menyentuh baris dengan santri_id
      // terisi.
      await _db.liburDao.pindahkanHalaqohSantri(santriId, halaqohIdBaru, now);
    });
  }
}