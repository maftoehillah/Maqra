import 'package:flutter/foundation.dart';

import '../data/local/database.dart';
import '../data/repositories/halaqoh_repository.dart';

class HalaqohProvider extends ChangeNotifier {
  HalaqohProvider(this._repository);

  final HalaqohRepository _repository;

  bool isSaving = false;
  String? errorMessage;

  Stream<List<HalaqohData>> streamActiveHalaqoh() =>
      _repository.streamActiveHalaqoh();

  /// Daftar halaqoh terarsip — dipakai tab "Terarsip" di layar Beranda
  /// (Halaqoh Saya), bersebelahan dengan tab Aktif (lihat
  /// `_HalaqohTerarsipTab` di home_screen.dart).
  Stream<List<HalaqohData>> streamArchivedHalaqoh() =>
      _repository.streamArchivedHalaqoh();

  Stream<HalaqohData?> streamById(String id) => _repository.streamById(id);

  Future<HalaqohData> buatHalaqohBaru({
    required String namaHalaqoh,
    String? pondok,
    required String namaPencatatUtama,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      return await _repository.buatHalaqohBaru(
        namaHalaqoh: namaHalaqoh,
        pondok: pondok?.trim().isEmpty ?? true ? null : pondok!.trim(),
        namaPencatatUtama: namaPencatatUtama,
      );
    } on Exception catch (error) {
      errorMessage = error.toString();
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  /// Arsipkan halaqoh — tidak hapus data, cuma hilang dari daftar aktif
  /// di Home (santri & riwayat setoran di dalamnya tetap tersimpan utuh
  /// untuk keperluan rekap historis).
  Future<void> arsipkanHalaqoh(String id) => _repository.arsipkanHalaqoh(id);

  /// Ubah nama dan/atau nama pondok halaqoh — dipakai menu "Edit
  /// Halaqoh" di kartu Home. Nama membungkus
  /// [HalaqohRepository.ubahNamaHalaqoh] yang sudah lebih dulu ada di
  /// repository (dipakai skenario lain), sekarang diekspos ke UI lewat
  /// provider ini, konsisten dengan pola `ubahDataSantri` di
  /// SantriProvider.
  Future<void> ubahDataHalaqoh({
    required String id,
    required String nama,
    String? pondok,
  }) => _repository.ubahNamaHalaqoh(id: id, nama: nama, pondok: pondok);

  /// Aktifkan kembali halaqoh yang sebelumnya diarsipkan.
  Future<void> aktifkanKembaliHalaqoh(String id) =>
      _repository.aktifkanKembaliHalaqoh(id);

  /// Daftar halaqoh yang sedang di Sampah — dipakai halaman Sampah.
  Stream<List<HalaqohData>> streamSampahHalaqoh() =>
      _repository.streamSampahHalaqoh();

  /// Jumlah santri yang ikut ke Sampah bersama halaqoh ini (badge
  /// "(+N santri)" di baris Sampah).
  Future<int> hitungSantriDiSampah(String halaqohId) =>
      _repository.hitungSantriDiSampah(halaqohId);

  /// Pindahkan halaqoh ke Sampah (menggantikan hapus permanen instan
  /// lama) — santri di dalamnya ikut satu paket. Bisa dipulihkan lewat
  /// [pulihkanDariSampahHalaqoh] dalam 30 hari sebelum auto-purge. Lihat
  /// [HalaqohRepository.pindahkanKeSampahHalaqoh].
  Future<void> pindahkanKeSampahHalaqoh(String id) =>
      _repository.pindahkanKeSampahHalaqoh(id);

  /// Pulihkan halaqoh dari Sampah — santri yang ikut terhapus bersamaan
  /// otomatis ikut pulih. Lihat
  /// [HalaqohRepository.pulihkanDariSampahHalaqoh].
  Future<void> pulihkanDariSampahHalaqoh(String id) =>
      _repository.pulihkanDariSampahHalaqoh(id);

  /// Hapus permanen dari halaman Sampah — TIDAK BISA dibatalkan. Seluruh
  /// santri & riwayat setoran di dalamnya ikut terhapus. Lihat
  /// [HalaqohRepository.hapusPermanenDariSampah].
  Future<void> hapusPermanenDariSampah(String id) =>
      _repository.hapusPermanenDariSampah(id);
}