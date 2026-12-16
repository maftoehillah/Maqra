import 'package:drift/drift.dart';

import '../local/daos/halaqoh_dao.dart';
import '../local/database.dart';
import '../../utils/app_logger.dart';
import '../../utils/id_generator.dart';
import '../../utils/photo_storage_helper.dart';
import '../../utils/timestamp.dart';
import 'pencatat_repository.dart';
import 'repository_exceptions.dart';

class HalaqohRepository {
  HalaqohRepository(this._db) : _halaqohDao = _db.halaqohDao;

  final AppDatabase _db;
  final HalaqohDao _halaqohDao;

  /// Masa tenggang Sampah sebelum auto-purge — 30 hari, cukup panjang
  /// untuk "keliru pencet" disadari, tidak terlalu lama sampai Sampah
  /// menumpuk (lihat keputusan desain di ringkasan chat).
  static const int masaTenggangSampahHari = 30;

  Stream<List<HalaqohData>> streamActiveHalaqoh() =>
      _halaqohDao.streamActiveHalaqoh();

  Stream<List<HalaqohData>> streamArchivedHalaqoh() =>
      _halaqohDao.streamArchivedHalaqoh();

  /// Daftar halaqoh yang sedang di Sampah, untuk halaman Sampah.
  Stream<List<HalaqohData>> streamSampahHalaqoh() =>
      _halaqohDao.streamSampahHalaqoh();

  /// Jumlah santri yang ikut ke Sampah bersama halaqoh ini — badge
  /// "(+N santri)" pada baris Sampah.
  Future<int> hitungSantriDiSampah(String halaqohId) =>
      _halaqohDao.hitungSantriDiSampah(halaqohId);

  Stream<HalaqohData?> streamById(String id) => _halaqohDao.streamById(id);

  Future<HalaqohData?> getById(String id) => _halaqohDao.getById(id);

  /// Buat halaqoh baru sekaligus pencatat utamanya (nama ustadz yang
  /// mengisi form onboarding / tombol "+" di Halaqoh Saya).
  ///
  /// Urutan insert: tabel `halaqoh` dan `pencatat` saling merujuk
  /// (`halaqoh.dibuat_oleh_pencatat_id` → `pencatat.id`, dan
  /// `pencatat.halaqoh_id` → `halaqoh.id`), jadi tidak bisa insert
  /// keduanya sekaligus dengan FK terisi penuh dari awal. Solusinya:
  /// 1) insert halaqoh dulu dengan `dibuat_oleh_pencatat_id` kosong,
  /// 2) insert pencatat utama (sudah bisa merujuk halaqoh_id),
  /// 3) update halaqoh dengan `dibuat_oleh_pencatat_id` yang baru dibuat.
  /// Seluruh proses dibungkus transaction agar atomik — kalau salah
  /// satu langkah gagal, semuanya rollback.
  Future<HalaqohData> buatHalaqohBaru({
    required String namaHalaqoh,
    String? pondok,
    required String namaPencatatUtama,
  }) async {
    return _db.transaction(() async {
      final now = AppTimestamp.now();
      final halaqohId = IdGenerator.newId();

      await _halaqohDao.insertHalaqoh(
        HalaqohCompanion.insert(
          id: halaqohId,
          nama: namaHalaqoh,
          pondok: Value(pondok),
          createdAt: now,
          updatedAt: now,
        ),
      );

      final pencatatRepo = PencatatRepository(_db);
      final pencatatUtama = await pencatatRepo.tambahPencatat(
        halaqohId: halaqohId,
        nama: namaPencatatUtama,
        peran: PeranPencatat.utama,
      );

      await _halaqohDao.setDibuatOlehPencatat(
        halaqohId,
        pencatatUtama.id,
        AppTimestamp.now(),
      );

      final result = await _halaqohDao.getById(halaqohId);
      if (result == null) {
        throw const RecordNotFoundException(
          'Halaqoh gagal disimpan, silakan coba lagi.',
        );
      }
      return result;
    });
  }

  Future<void> ubahNamaHalaqoh({
    required String id,
    required String nama,
    String? pondok,
  }) async {
    final existing = await _halaqohDao.getById(id);
    if (existing == null) {
      throw const RecordNotFoundException('Halaqoh tidak ditemukan.');
    }
    await _halaqohDao.updateHalaqoh(
      existing
          .toCompanion(true)
          .copyWith(
            nama: Value(nama),
            pondok: Value(pondok),
            updatedAt: Value(AppTimestamp.now()),
          ),
    );
  }

  Future<void> arsipkanHalaqoh(String id) async {
    await _halaqohDao.setArchived(id, true, AppTimestamp.now());
  }

  Future<void> aktifkanKembaliHalaqoh(String id) async {
    await _halaqohDao.setArchived(id, false, AppTimestamp.now());
  }

  /// Pindahkan halaqoh ke Sampah — menggantikan `hapusPermanenHalaqoh`
  /// lama yang instan. Santri di dalamnya ikut masuk Sampah dalam satu
  /// paket (satu transaction), supaya nanti bisa dipulihkan bersamaan.
  /// TIDAK menyentuh setoran_entry/kehadiran/ujian_kenaikan/libur/
  /// pencatat sama sekali — itu tetap ada di DB apa adanya, cukup
  /// "tersembunyi" karena santri & halaqoh induknya sendiri sudah
  /// isDeleted (lihat catatan desain lengkap di komentar migrasi v8 pada
  /// database.dart).
  ///
  /// Batch santri yang ikut halaqoh ini ditandai dengan UUID acak
  /// ([IdGenerator.newId]), BUKAN `deletedAt` — supaya
  /// [pulihkanDariSampahHalaqoh] nanti bisa membedakan santri "satu
  /// paket" dari santri yang dihapus sendiri terpisah tanpa bergantung
  /// resolusi clock (lihat [Santri.deletedBatchId]).
  Future<void> pindahkanKeSampahHalaqoh(String id) async {
    await _db.transaction(() async {
      final now = AppTimestamp.now();
      final batchId = IdGenerator.newId();
      await _halaqohDao.tandaiDihapus(id, now);
      await _db.santriDao.tandaiDihapusByHalaqoh(id, now, batchId);
    });
  }

  /// Pulihkan halaqoh dari Sampah. Santri yang ikut masuk Sampah
  /// bersamaan (karena halaqohnya dihapus) otomatis ikut pulih juga,
  /// dalam transaction yang sama — sesuai keputusan desain "satu paket".
  /// Santri yang dihapus sendiri secara terpisah (independen dari
  /// penghapusan halaqoh ini) TIDAK ikut pulih di sini; itu tetap harus
  /// dipulihkan satu-satu lewat [SantriRepository.pulihkanDariSampah].
  ///
  /// `deletedBatchId` yang sedang aktif untuk halaqoh ini diambil dulu
  /// lewat [SantriDao.getBatchIdAktifByHalaqoh] dan diteruskan ke
  /// [SantriDao.pulihkanDariSampahByHalaqoh] — itu satu-satunya cara
  /// membedakan santri yang "ikut satu paket" (deletedBatchId sama
  /// persis) dari santri yang "dihapus sendiri duluan" (lihat catatan
  /// lengkap di [Santri.deletedBatchId],
  /// [SantriDao.tandaiDihapusByHalaqoh], dan
  /// [SantriDao.pulihkanDariSampahByHalaqoh]).
  Future<void> pulihkanDariSampahHalaqoh(String id) async {
    await _db.transaction(() async {
      final existing = await _halaqohDao.getById(id);
      if (existing == null) {
        throw const RecordNotFoundException('Halaqoh tidak ditemukan.');
      }
      final batchId = await _db.santriDao.getBatchIdAktifByHalaqoh(id);

      final now = AppTimestamp.now();
      await _halaqohDao.pulihkanDariSampah(id, now);
      if (batchId != null) {
        await _db.santriDao.pulihkanDariSampahByHalaqoh(id, batchId, now);
      }
    });
  }

  /// Hapus permanen sungguhan dari halaman Sampah (manual, sebelum masa
  /// tenggang 30 hari habis) — TIDAK BISA dibatalkan. `santri` dan
  /// `setoran_entry` sama-sama punya `ON DELETE CASCADE` ke halaqoh, jadi
  /// seluruh santri di dalamnya (beserta seluruh riwayat setoran mereka)
  /// ikut terhapus otomatis oleh SQLite di titik ini.
  ///
  /// PENGAMAN PENTING (lihat [_pastikanAmanDihapus]): `pencatat` di
  /// halaqoh ini juga ikut ter-CASCADE. Kalau ADA pencatat dari halaqoh
  /// ini yang masih dirujuk `setoran_entry`/`ujian_kenaikan` milik
  /// santri yang SUDAH PINDAH ke halaqoh lain (lihat
  /// [SantriRepository.pindahkanSantri] — `dicatatOlehPencatatId`
  /// SENGAJA tidak ikut pindah, demi menjaga atribusi historis siapa
  /// yang sesungguhnya mencatat), CASCADE ke pencatat itu akan ditolak
  /// oleh FK RESTRICT di kedua tabel tersebut (riwayat setoran tidak
  /// boleh kehilangan jejak pencatatnya — lihat
  /// [PencatatRepository.hapusPencatat] untuk pola pengecekan yang
  /// sama). Tanpa pengecekan ini, `deleteHalaqoh` akan melempar
  /// `SqliteException` mentah di tengah CASCADE.
  ///
  /// Method ini mengecek dulu sebelum DELETE dan melempar
  /// [DomainConstraintException] dengan pesan siap-tampil kalau
  /// halaqoh belum aman dihapus — UI tinggal `catch` dan tampilkan
  /// dialog, sama seperti pola [PencatatRepository.hapusPencatat].
  ///
  /// Foto profil setiap santri dalam halaqoh ini (file fisik di
  /// `<AppDocuments>/santri_photos/`) TIDAK ikut ter-CASCADE oleh SQLite
  /// — CASCADE murni operasi database, tidak pernah menyentuh file
  /// system. Karena itu daftar `santriId` WAJIB diambil SEBELUM
  /// `deleteHalaqoh` dipanggil (setelah CASCADE, baris santrinya sudah
  /// tidak bisa di-query lagi untuk tahu ID mana saja yang perlu
  /// dibersihkan fotonya) — lihat dokumentasi
  /// [PhotoStorageHelper.hapusFotoSantri].
  Future<void> hapusPermanenDariSampah(String id) async {
    await _pastikanAmanDihapus(id);
    final santriIds = await _db.santriDao.getIdsByHalaqoh(id);
    await _halaqohDao.deleteHalaqoh(id);
    for (final santriId in santriIds) {
      await PhotoStorageHelper.hapusFotoSantri(santriId);
    }
  }

  /// Cek apakah halaqoh [id] aman dihapus permanen — yaitu, tidak ada
  /// pencatat milik halaqoh ini yang masih dirujuk riwayat setoran/ujian
  /// milik santri yang sudah pindah ke halaqoh lain. Lempar
  /// [DomainConstraintException] kalau tidak aman.
  ///
  /// SENGAJA tidak mencoba "memperbaiki" (mis. memindahkan pencatat itu
  /// ke halaqoh baru) — pencatat yang tiba-tiba muncul di daftar
  /// pencatat halaqoh lain (lihat `PencatatDao.streamByHalaqoh`, dipakai
  /// form setoran & kelola pencatat) padahal ustadz itu tidak pernah
  /// benar-benar mengajar di sana adalah efek samping yang membingungkan
  /// untuk operasi purge yang seharusnya senyap. Lebih aman menahan
  /// penghapusan dan meminta pengguna menanganinya secara sadar (mis.
  /// pindahkan riwayat itu dulu, atau biarkan halaqoh ini tetap ada)
  /// daripada mengubah data pencatat diam-diam.
  Future<void> _pastikanAmanDihapus(String id) async {
    final jumlahRujukanLuar = await _halaqohDao.hitungPencatatDirujukLuar(id);
    if (jumlahRujukanLuar > 0) {
      throw DomainConstraintException(
        'Tidak bisa hapus permanen — ada $jumlahRujukanLuar riwayat '
        'setoran/ujian di halaqoh lain yang masih tercatat oleh pencatat '
        'dari halaqoh ini (biasanya karena santri pernah dipindahkan ke '
        'halaqoh lain). Riwayat tersebut tidak boleh kehilangan jejak '
        'pencatatnya. Halaqoh ini tidak bisa dihapus permanen selama '
        'rujukan itu masih ada.',
      );
    }
  }

  /// Auto-purge: hapus permanen sungguhan semua halaqoh yang sudah lewat
  /// masa tenggang [masaTenggangSampahHari] hari di Sampah. Dipanggil
  /// saat app start (lihat pemanggilan di main.dart / startup routine).
  /// Santri independen yang di-Sampah sendiri (bukan ikut halaqoh) tidak
  /// ikut ter-purge di sini — itu ditangani terpisah oleh
  /// [SantriRepository.purgeSampahKedaluwarsa], supaya kedua entitas
  /// tetap punya masa tenggang masing-masing walau sama-sama 30 hari.
  ///
  /// PENGAMAN GANDA (lihat juga [hapusPermanenDariSampah] dan
  /// [_pastikanAmanDihapus]): dipanggil SEBELUM `runApp()` di
  /// main.dart, jadi exception yang lolos dari sini akan membuat
  /// APLIKASI GAGAL START SAMA SEKALI untuk semua pengguna, permanen,
  /// di setiap cold start berikutnya. Karena itu setiap item di loop
  /// ini dibungkus try/catch individual — satu halaqoh yang belum aman
  /// dihapus (lihat kasus di [_pastikanAmanDihapus]) HANYA dilewati
  /// (tetap di Sampah, dicoba lagi di purge berikutnya), tidak boleh
  /// menggagalkan purge item lain maupun startup app. `main.dart` tetap
  /// membungkus pemanggilan method ini dengan try/catch juga sebagai
  /// lapis kedua, untuk jenis kegagalan lain yang belum teridentifikasi.
  Future<void> purgeSampahKedaluwarsa() async {
    final batasWaktu = AppTimestamp.now() - (masaTenggangSampahHari * 86400);
    final kedaluwarsa = await _halaqohDao.getSampahKedaluwarsa(batasWaktu);
    for (final item in kedaluwarsa) {
      try {
        await hapusPermanenDariSampah(item.id);
      } catch (e) {
        // Halaqoh ini dilewati (tetap di Sampah) — lihat catatan
        // lengkap di atas method ini kenapa loop TIDAK BOLEH berhenti
        // atau melempar ulang di sini.
        AppLogger.log('Auto-purge: halaqoh ${item.id} dilewati ($e)');
      }
    }
  }
}
