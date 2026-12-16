import 'package:flutter/foundation.dart';

import '../data/local/database.dart';
import '../data/repositories/ujian_kenaikan_repository.dart';

class UjianKenaikanProvider extends ChangeNotifier {
  UjianKenaikanProvider(this._repository);

  final UjianKenaikanRepository _repository;

  bool isSaving = false;
  String? errorMessage;

  Stream<List<UjianKenaikanData>> streamBySantri(String santriId) =>
      _repository.streamBySantri(santriId);

  /// Percobaan ujian terbaru satu santri — dipakai badge peringatan di
  /// tab Pencapaian.
  Future<UjianKenaikanData?> getTerakhirBySantri(String santriId) {
    return _repository.getTerakhirBySantri(santriId);
  }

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
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      return await _repository.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: dicatatOlehPencatatId,
        cakupan: cakupan,
        jenisTes: jenisTes,
        hasil: hasil,
        tanggal: tanggal,
        catatan: catatan,
      );
    } on Exception catch (error) {
      errorMessage = error.toString();
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  /// Ubah data percobaan ujian yang sudah tercatat (mis. salah pilih
  /// hasil). Tanggal tidak bisa diedit lewat method ini — lihat catatan
  /// desain di [UjianKenaikanRepository.ubahUjian].
  Future<UjianKenaikanData> ubahUjian({
    required String id,
    required String cakupan,
    required String jenisTes,
    required HasilUjian hasil,
    String? catatan,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      return await _repository.ubahUjian(
        id: id,
        cakupan: cakupan,
        jenisTes: jenisTes,
        hasil: hasil,
        catatan: catatan,
      );
    } on Exception catch (error) {
      errorMessage = error.toString();
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<void> hapusUjian(String id) => _repository.hapusUjian(id);
}
