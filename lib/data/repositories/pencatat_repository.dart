import 'package:drift/drift.dart';

import '../local/daos/pencatat_dao.dart';
import '../local/database.dart';
import '../../utils/id_generator.dart';
import '../../utils/timestamp.dart';
import 'repository_exceptions.dart';

/// Peran pencatat — dipakai supaya nilai 'utama'/'badal' tidak ditulis
/// sebagai string literal berulang-ulang di layer atas.
enum PeranPencatat { utama, badal }

extension PeranPencatatValue on PeranPencatat {
  String get value => this == PeranPencatat.utama ? 'utama' : 'badal';
}

class PencatatRepository {
  PencatatRepository(this._db) : _pencatatDao = _db.pencatatDao;

  final AppDatabase _db;
  final PencatatDao _pencatatDao;

  Stream<List<PencatatData>> streamByHalaqoh(String halaqohId) {
    return _pencatatDao.streamByHalaqoh(halaqohId);
  }

  Future<PencatatData?> getById(String id) => _pencatatDao.getById(id);

  /// Tambah pencatat baru (ustadz utama atau badal) ke sebuah halaqoh.
  Future<PencatatData> tambahPencatat({
    required String halaqohId,
    required String nama,
    required PeranPencatat peran,
  }) async {
    final now = AppTimestamp.now();
    final id = IdGenerator.newId();

    await _pencatatDao.insertPencatat(
      PencatatCompanion.insert(
        id: id,
        halaqohId: halaqohId,
        nama: nama,
        peran: peran.value,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final created = await _pencatatDao.getById(id);
    if (created == null) {
      throw const RecordNotFoundException(
        'Pencatat gagal disimpan, silakan coba lagi.',
      );
    }
    return created;
  }

  Future<void> ubahNamaPencatat({
    required String id,
    required String nama,
  }) async {
    final existing = await _pencatatDao.getById(id);
    if (existing == null) {
      throw const RecordNotFoundException('Pencatat tidak ditemukan.');
    }
    await _pencatatDao.updatePencatat(
      existing
          .toCompanion(true)
          .copyWith(nama: Value(nama), updatedAt: Value(AppTimestamp.now())),
    );
  }

  /// Hapus pencatat dari daftar. FK `dicatat_oleh_pencatat_id` di
  /// `setoran_entry` sengaja `restrict` (bukan cascade/setNull) —
  /// riwayat hafalan santri adalah milik santri, tidak boleh ikut
  /// terhapus atau kehilangan jejak siapa pencatatnya hanya karena
  /// pencatat itu dihapus dari daftar (mis. badal yang sudah tidak
  /// aktif lagi).
  ///
  /// Repository ini mengecek dulu apakah pencatat masih punya riwayat
  /// setoran sebelum mencoba hapus, dan melempar
  /// [DomainConstraintException] dengan pesan siap-tampil kalau ada —
  /// supaya UI tinggal `catch` dan tampilkan dialog, tidak perlu urus
  /// SqliteException mentah.
  Future<void> hapusPencatat(String id) async {
    final pencatat = await _pencatatDao.getById(id);
    if (pencatat == null) {
      throw const RecordNotFoundException('Pencatat tidak ditemukan.');
    }

    // Hitung entry yang dicatat oleh pencatat ini, untuk beri pesan
    // yang informatif sebelum FK restrict menolak DELETE.
    final count =
        await (_db.selectOnly(_db.setoranEntry)
              ..addColumns([_db.setoranEntry.id.count()])
              ..where(_db.setoranEntry.dicatatOlehPencatatId.equals(id)))
            .map((row) => row.read(_db.setoranEntry.id.count()) ?? 0)
            .getSingle();

    if (count > 0) {
      throw DomainConstraintException(
        'Tidak bisa hapus, ${pencatat.nama} masih tercatat di $count '
        'setoran. Riwayat setoran santri tidak boleh hilang — pindahkan '
        'atau biarkan pencatat ini tetap ada di daftar.',
      );
    }

    try {
      await _pencatatDao.deletePencatat(id);
    } on Exception {
      // Pengaman kedua: kalau FK restrict tetap terpicu di level SQLite
      // (mis. race condition antara cek count di atas dan DELETE ini),
      // jangan biarkan SqliteException mentah bocor ke UI.
      throw DomainConstraintException(
        'Tidak bisa hapus ${pencatat.nama} karena masih memiliki riwayat '
        'setoran tersimpan.',
      );
    }
  }
}
