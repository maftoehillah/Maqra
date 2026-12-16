import 'package:flutter/foundation.dart';

import '../data/local/database.dart';
import '../data/repositories/santri_repository.dart';

class SantriProvider extends ChangeNotifier {
  SantriProvider(this._repository);

  final SantriRepository _repository;

  bool isSaving = false;
  String? errorMessage;

  Stream<List<SantriData>> streamByHalaqoh(String halaqohId) =>
      _repository.streamByHalaqoh(halaqohId);

  /// Daftar santri terarsip dalam satu halaqoh — dipakai tab "Terarsip"
  /// di Daftar Santri.
  Stream<List<SantriData>> streamArchivedSantri(String halaqohId) =>
      _repository.streamArchivedSantri(halaqohId);

  /// Daftar santri di Sampah secara independen (dihapus sendiri, bukan
  /// ikut karena halaqohnya dihapus) — dipakai di halaman Sampah.
  Stream<List<SantriData>> streamSampahSantri() =>
      _repository.streamSampahSantri();

  Stream<List<SantriData>> searchByNama(String halaqohId, String query) =>
      _repository.searchByNama(halaqohId, query);

  Stream<SantriData?> streamById(String id) => _repository.streamById(id);

  Future<SantriData?> getById(String id) => _repository.getById(id);

  /// Tambah santri baru — hanya [nama] yang wajib. [kelas], [noWaWali],
  /// [namaWali] boleh kosong/null (redesign "minimal user input" —
  /// data wali sering belum lengkap saat pertama kali input santri di
  /// lapangan) dan bisa dilengkapi belakangan lewat Edit Profil Santri.
  Future<SantriData> tambahSantri({
    required String halaqohId,
    required String nama,
    String? kelas,
    String? noWaWali,
    String? namaWali,
    String? fotoPath,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      return await _repository.tambahSantri(
        halaqohId: halaqohId,
        nama: nama,
        kelas: kelas,
        noWaWali: noWaWali,
        namaWali: namaWali,
        fotoPath: fotoPath,
      );
    } on Exception catch (error) {
      errorMessage = error.toString();
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  /// Arsipkan santri (lulus/pindah) — riwayat setoran tetap tersimpan
  /// utuh, hanya tidak lagi muncul di Daftar Santri aktif.
  Future<void> arsipkanSantri(String id) => _repository.arsipkanSantri(id);

  /// Ubah data santri (nama, kelas, no WA wali, nama wali, foto) — hanya
  /// field yang diberikan (non-null) yang diubah, sisanya tetap.
  Future<void> ubahDataSantri({
    required String id,
    String? nama,
    String? kelas,
    String? noWaWali,
    String? namaWali,
    String? fotoPath,
  }) => _repository.ubahDataSantri(
    id: id,
    nama: nama,
    kelas: kelas,
    noWaWali: noWaWali,
    namaWali: namaWali,
    fotoPath: fotoPath,
  );

  /// Aktifkan kembali santri yang sebelumnya diarsipkan — dipakai tombol
  /// "Aktifkan Kembali" di tab Terarsip.
  Future<void> aktifkanKembaliSantri(String id) =>
      _repository.aktifkanKembaliSantri(id);

  /// Pindahkan santri ke Sampah (menggantikan hapus permanen instan
  /// lama) — bisa dipulihkan lewat [pulihkanDariSampah] dalam 30 hari
  /// sebelum auto-purge. Lihat [SantriRepository.pindahkanKeSampah].
  Future<void> pindahkanKeSampah(String id) =>
      _repository.pindahkanKeSampah(id);

  /// Pulihkan santri dari Sampah (kasus dihapus sendiri, independen dari
  /// halaqoh). Lihat [SantriRepository.pulihkanDariSampah].
  Future<void> pulihkanDariSampah(String id) =>
      _repository.pulihkanDariSampah(id);

  /// Hapus permanen dari halaman Sampah — TIDAK BISA dibatalkan. Riwayat
  /// setoran ikut terhapus. Lihat
  /// [SantriRepository.hapusPermanenDariSampah].
  Future<void> hapusPermanenDariSampah(String id) =>
      _repository.hapusPermanenDariSampah(id);

  /// Pindahkan santri ke halaqoh lain beserta seluruh riwayat setorannya.
  Future<void> pindahkanSantri({
    required String santriId,
    required String halaqohIdBaru,
  }) => _repository.pindahkanSantri(
    santriId: santriId,
    halaqohIdBaru: halaqohIdBaru,
  );
}
