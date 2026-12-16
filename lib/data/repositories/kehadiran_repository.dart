import 'package:drift/drift.dart';

import '../local/daos/kehadiran_dao.dart';
import '../local/database.dart';
import '../../utils/id_generator.dart';
import '../../utils/timestamp.dart';
import 'repository_exceptions.dart';

enum StatusKehadiran { izin, sakit, alpa }

extension StatusKehadiranValue on StatusKehadiran {
  String get value => switch (this) {
    StatusKehadiran.izin => 'izin',
    StatusKehadiran.sakit => 'sakit',
    StatusKehadiran.alpa => 'alpa',
  };

  String get label => switch (this) {
    StatusKehadiran.izin => 'Izin',
    StatusKehadiran.sakit => 'Sakit',
    StatusKehadiran.alpa => 'Alpa',
  };
}

StatusKehadiran statusKehadiranFromValue(String value) =>
    StatusKehadiran.values.firstWhere((s) => s.value == value);

class KehadiranRepository {
  KehadiranRepository(AppDatabase db) : _kehadiranDao = db.kehadiranDao;

  final KehadiranDao _kehadiranDao;

  Stream<List<KehadiranData>> streamBySantri(String santriId) =>
      _kehadiranDao.streamBySantri(santriId);

  Future<List<KehadiranData>> getBySantriDalamRentang({
    required String santriId,
    required DateTime dari,
    required DateTime sampai,
  }) {
    return _kehadiranDao.getBySantriDalamRentang(
      santriId,
      AppTimestamp.fromDateTime(dari),
      AppTimestamp.fromDateTime(sampai),
    );
  }

  Future<List<KehadiranData>> getByHalaqohDalamRentang({
    required String halaqohId,
    required DateTime dari,
    required DateTime sampai,
  }) {
    return _kehadiranDao.getByHalaqohDalamRentang(
      halaqohId,
      AppTimestamp.fromDateTime(dari),
      AppTimestamp.fromDateTime(sampai),
    );
  }

  /// Catat izin/sakit/alpa satu santri pada satu tanggal. `catatan`
  /// opsional (mis. alasan izin) — lihat catatan desain di
  /// Kehadiran table: tidak ada baris SetoranEntry yang dibuat sama
  /// sekali untuk tanggal ini, sengaja terpisah.
  Future<KehadiranData> catatKehadiran({
    required String santriId,
    required String halaqohId,
    required DateTime tanggal,
    required StatusKehadiran status,
    String? catatan,
  }) async {
    final now = AppTimestamp.now();
    final id = IdGenerator.newId();

    await _kehadiranDao.insertKehadiran(
      KehadiranCompanion.insert(
        id: id,
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: AppTimestamp.fromDateTime(tanggal),
        status: status.value,
        catatan: Value(catatan),
        createdAt: now,
        updatedAt: now,
      ),
    );

    final created = await _kehadiranDao.getById(id);
    if (created == null) {
      throw const RecordNotFoundException(
        'Kehadiran gagal disimpan, silakan coba lagi.',
      );
    }
    return created;
  }

  /// Ubah status dan/atau catatan kehadiran yang sudah tercatat — dipakai
  /// saat pencatat salah pilih status (mis. "Izin" seharusnya "Sakit").
  /// Tanggal sengaja tidak bisa diedit lewat method ini: tanggal adalah
  /// identitas baris kehadiran (satu tanggal = satu kejadian), jadi kalau
  /// tanggalnya yang salah, cara yang benar adalah hapus baris ini lalu
  /// catat ulang lewat [catatKehadiran] pada tanggal yang benar.
  Future<KehadiranData> ubahKehadiran({
    required String id,
    required StatusKehadiran status,
    String? catatan,
  }) async {
    final existing = await _kehadiranDao.getById(id);
    if (existing == null) {
      throw const RecordNotFoundException('Kehadiran tidak ditemukan.');
    }

    await _kehadiranDao.updateKehadiran(
      existing
          .toCompanion(false)
          .copyWith(
            status: Value(status.value),
            catatan: Value(catatan),
            updatedAt: Value(AppTimestamp.now()),
          ),
    );

    final updated = await _kehadiranDao.getById(id);
    if (updated == null) {
      throw const RecordNotFoundException(
        'Kehadiran gagal diperbarui, silakan coba lagi.',
      );
    }
    return updated;
  }

  Future<void> hapusKehadiran(String id) => _kehadiranDao.deleteKehadiran(id);

  /// Cek apakah santri [santriId] sudah punya catatan kehadiran pada
  /// tanggal kalender [tanggal] — dipakai validasi silang saat menyimpan
  /// SetoranEntry (lihat [SetoranRepository.catatSetoran]). [kecualiId]
  /// dikecualikan dari pengecekan (dipakai saat mengedit kehadiran yang
  /// sudah ada, lihat [ubahKehadiran]).
  Future<bool> adaKehadiranPadaTanggal(
    String santriId,
    DateTime tanggal, {
    String? kecualiId,
  }) {
    return _kehadiranDao.adaKehadiranPadaTanggal(
      santriId,
      AppTimestamp.awalHari(tanggal),
      AppTimestamp.akhirHari(tanggal),
      kecualiId: kecualiId,
    );
  }
}
