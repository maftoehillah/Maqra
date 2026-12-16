import 'package:flutter/foundation.dart';

import '../data/local/database.dart';
import '../data/repositories/kehadiran_repository.dart';

class KehadiranProvider extends ChangeNotifier {
  KehadiranProvider(this._repository);

  final KehadiranRepository _repository;

  bool isSaving = false;
  String? errorMessage;

  Stream<List<KehadiranData>> streamBySantri(String santriId) =>
      _repository.streamBySantri(santriId);

  Future<List<KehadiranData>> getBySantriDalamRentang({
    required String santriId,
    required DateTime dari,
    required DateTime sampai,
  }) {
    return _repository.getBySantriDalamRentang(
      santriId: santriId,
      dari: dari,
      sampai: sampai,
    );
  }

  Future<List<KehadiranData>> getByHalaqohDalamRentang({
    required String halaqohId,
    required DateTime dari,
    required DateTime sampai,
  }) {
    return _repository.getByHalaqohDalamRentang(
      halaqohId: halaqohId,
      dari: dari,
      sampai: sampai,
    );
  }

  Future<KehadiranData> catatKehadiran({
    required String santriId,
    required String halaqohId,
    required DateTime tanggal,
    required StatusKehadiran status,
    String? catatan,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      return await _repository.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: tanggal,
        status: status,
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

  /// Catat izin/sakit/alpa untuk SETIAP tanggal kalender dari [dari]
  /// sampai [sampai] (inklusif kedua ujung) — dipakai form saat mode
  /// "Rentang" dipilih (mis. santri izin pulang beberapa hari).
  ///
  /// Satu baris Kehadiran tetap dibuat PER TANGGAL (bukan satu baris
  /// merentang) — konsisten dengan desain tabel Kehadiran (satu baris =
  /// satu kejadian pada satu tanggal), supaya rekap harian & query
  /// rentang yang sudah ada (`getBySantriDalamRentang`, dst.) tidak perlu
  /// berubah sama sekali.
  ///
  /// Pengecekan bentrok terhadap Setoran TIDAK dilakukan di sini —
  /// caller (FormSetoranScreen) yang menentukan tanggal mana saja yang
  /// boleh dilewatkan ke method ini, supaya kebijakan "setoran yang
  /// menang" tetap satu tempat (lihat `_simpanKehadiranRentang` di form).
  Future<List<KehadiranData>> catatKehadiranRentang({
    required String santriId,
    required String halaqohId,
    required DateTime dari,
    required DateTime sampai,
    required StatusKehadiran status,
    String? catatan,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      final hasil = <KehadiranData>[];
      var tanggal = DateTime(dari.year, dari.month, dari.day);
      final akhir = DateTime(sampai.year, sampai.month, sampai.day);
      while (!tanggal.isAfter(akhir)) {
        hasil.add(
          await _repository.catatKehadiran(
            santriId: santriId,
            halaqohId: halaqohId,
            tanggal: tanggal,
            status: status,
            catatan: catatan,
          ),
        );
        tanggal = tanggal.add(const Duration(days: 1));
      }
      return hasil;
    } on Exception catch (error) {
      errorMessage = error.toString();
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<void> hapusKehadiran(String id) => _repository.hapusKehadiran(id);

  /// Ubah status dan/atau catatan kehadiran yang sudah tercatat (mis.
  /// salah pilih status). Tanggal tidak bisa diedit lewat method ini —
  /// lihat catatan desain di [KehadiranRepository.ubahKehadiran].
  Future<KehadiranData> ubahKehadiran({
    required String id,
    required StatusKehadiran status,
    String? catatan,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      return await _repository.ubahKehadiran(
        id: id,
        status: status,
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

  /// Cek apakah santri sudah punya catatan kehadiran pada tanggal
  /// kalender [tanggal] — dipakai `FormSetoranScreen` sebelum menyimpan
  /// SetoranEntry, supaya pencatat diperingatkan kalau tanggal itu
  /// ternyata sudah tercatat izin/sakit/alpa.
  Future<bool> adaKehadiranPadaTanggal(
    String santriId,
    DateTime tanggal, {
    String? kecualiId,
  }) => _repository.adaKehadiranPadaTanggal(
    santriId,
    tanggal,
    kecualiId: kecualiId,
  );
}
