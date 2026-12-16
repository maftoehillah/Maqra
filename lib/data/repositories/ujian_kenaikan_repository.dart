import 'package:drift/drift.dart';

import '../local/daos/ujian_kenaikan_dao.dart';
import '../local/database.dart';
import '../../utils/id_generator.dart';
import '../../utils/timestamp.dart';
import 'repository_exceptions.dart';

enum HasilUjian { lulus, tidakLulus }

extension HasilUjianValue on HasilUjian {
  String get value => switch (this) {
    HasilUjian.lulus => 'lulus',
    HasilUjian.tidakLulus => 'tidak_lulus',
  };

  String get label => switch (this) {
    HasilUjian.lulus => 'Lulus',
    HasilUjian.tidakLulus => 'Tidak Lulus',
  };
}

HasilUjian hasilUjianFromValue(String value) =>
    HasilUjian.values.firstWhere((h) => h.value == value);

class UjianKenaikanRepository {
  UjianKenaikanRepository(AppDatabase db)
    : _ujianKenaikanDao = db.ujianKenaikanDao;

  final UjianKenaikanDao _ujianKenaikanDao;

  Stream<List<UjianKenaikanData>> streamBySantri(String santriId) =>
      _ujianKenaikanDao.streamBySantri(santriId);

  /// Percobaan ujian terbaru satu santri — dipakai badge peringatan
  /// "percobaan terakhir belum lulus" di tab Pencapaian. Lihat catatan
  /// desain di [UjianKenaikanDao.getTerakhirBySantri]: badge ini
  /// berbasis SANTRI (bukan per-cakupan/juz), karena [cakupan] adalah
  /// teks bebas yang tidak bisa dikelompokkan otomatis oleh app.
  Future<UjianKenaikanData?> getTerakhirBySantri(String santriId) {
    return _ujianKenaikanDao.getTerakhirBySantri(santriId);
  }

  /// Catat satu percobaan ujian kenaikan. Ini SELALU menambah baris baru
  /// (histori percobaan), tidak pernah menimpa percobaan sebelumnya —
  /// lihat catatan desain di tabel [UjianKenaikan].
  Future<UjianKenaikanData> catatUjian({
    required String santriId,
    required String halaqohId,
    required String dicatatOlehPencatatId,
    required String cakupan,
    required String jenisTes,
    required HasilUjian hasil,
    required DateTime tanggal,
    String? catatan,
  }) async {
    final now = AppTimestamp.now();
    final id = IdGenerator.newId();

    await _ujianKenaikanDao.insertUjian(
      UjianKenaikanCompanion.insert(
        id: id,
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: dicatatOlehPencatatId,
        cakupan: cakupan,
        jenisTes: jenisTes,
        hasil: hasil.value,
        catatan: Value(catatan),
        tanggal: AppTimestamp.fromDateTime(tanggal),
        createdAt: now,
        updatedAt: now,
      ),
    );

    final created = await _ujianKenaikanDao.getById(id);
    if (created == null) {
      throw const RecordNotFoundException(
        'Catatan ujian gagal disimpan, silakan coba lagi.',
      );
    }
    return created;
  }

  /// Ubah cakupan/jenis tes/hasil/catatan pada percobaan ujian yang
  /// sudah tercatat — dipakai saat pencatat salah input (mis. salah
  /// pilih hasil). Tanggal sengaja tidak bisa diedit lewat method ini,
  /// konsisten dengan pola [KehadiranRepository.ubahKehadiran]: kalau
  /// tanggalnya yang salah, hapus baris ini dan catat ulang lewat
  /// [catatUjian] pada tanggal yang benar.
  Future<UjianKenaikanData> ubahUjian({
    required String id,
    required String cakupan,
    required String jenisTes,
    required HasilUjian hasil,
    String? catatan,
  }) async {
    final existing = await _ujianKenaikanDao.getById(id);
    if (existing == null) {
      throw const RecordNotFoundException('Catatan ujian tidak ditemukan.');
    }

    await _ujianKenaikanDao.updateUjian(
      existing
          .toCompanion(false)
          .copyWith(
            cakupan: Value(cakupan),
            jenisTes: Value(jenisTes),
            hasil: Value(hasil.value),
            catatan: Value(catatan),
            updatedAt: Value(AppTimestamp.now()),
          ),
    );

    final updated = await _ujianKenaikanDao.getById(id);
    if (updated == null) {
      throw const RecordNotFoundException(
        'Catatan ujian gagal diperbarui, silakan coba lagi.',
      );
    }
    return updated;
  }

  Future<void> hapusUjian(String id) => _ujianKenaikanDao.deleteUjian(id);
}
