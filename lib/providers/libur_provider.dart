import 'package:flutter/foundation.dart';

import '../data/local/database.dart';
import '../data/repositories/libur_repository.dart';

class LiburProvider extends ChangeNotifier {
  LiburProvider(this._repository);

  final LiburRepository _repository;

  bool isSaving = false;
  String? errorMessage;

  Stream<List<LiburData>> streamByHalaqohDalamRentang({
    required String halaqohId,
    required DateTime dari,
    required DateTime sampai,
  }) {
    return _repository.streamByHalaqohDalamRentang(
      halaqohId: halaqohId,
      dari: dari,
      sampai: sampai,
    );
  }

  Future<List<LiburData>> getBySantriDalamRentang({
    required String halaqohId,
    required String santriId,
    required DateTime dari,
    required DateTime sampai,
  }) {
    return _repository.getBySantriDalamRentang(
      halaqohId: halaqohId,
      santriId: santriId,
      dari: dari,
      sampai: sampai,
    );
  }

  /// Cek apakah [tanggal] hari libur (global halaqoh atau personal
  /// santri ini) — dipanggil `FormSetoranScreen` sebelum menyimpan
  /// Setoran/Kehadiran, sama seperti `KehadiranProvider.adaKehadiranPadaTanggal`.
  /// Lihat [LiburRepository.streamAdaLiburGlobalPadaTanggal] — dipakai
  /// kartu halaqoh di Home untuk badge status "Libur" (menggantikan
  /// "Aktif") saat halaqoh punya libur global yang mencakup hari ini.
  Stream<bool> streamAdaLiburGlobalPadaTanggal({
    required String halaqohId,
    required DateTime tanggal,
  }) {
    return _repository.streamAdaLiburGlobalPadaTanggal(
      halaqohId: halaqohId,
      tanggal: tanggal,
    );
  }

  Future<bool> adaLiburPadaTanggal({
    required String halaqohId,
    required String santriId,
    required DateTime tanggal,
  }) => _repository.adaLiburPadaTanggal(
    halaqohId: halaqohId,
    santriId: santriId,
    tanggal: tanggal,
  );

  /// [santriId] null = libur global (seluruh halaqoh); diisi = libur
  /// personal satu santri. [tipe]/[hariDalamMinggu] diteruskan apa
  /// adanya ke [LiburRepository.catatLibur] — validasi tipe=0 vs
  /// tipe=1 (termasuk keharusan [tanggalSelesai] untuk tipe=0)
  /// sepenuhnya ada di repository, bukan di sini (konsisten dengan
  /// pola pass-through murni yang sudah dipakai method-method lain di
  /// provider ini).
  Future<LiburData> catatLibur({
    required String halaqohId,
    String? santriId,
    required DateTime tanggalMulai,
    DateTime? tanggalSelesai,
    required String label,
    int tipe = 0,
    int? hariDalamMinggu,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      return await _repository.catatLibur(
        halaqohId: halaqohId,
        santriId: santriId,
        tanggalMulai: tanggalMulai,
        tanggalSelesai: tanggalSelesai,
        label: label,
        tipe: tipe,
        hariDalamMinggu: hariDalamMinggu,
      );
    } on Exception catch (error) {
      errorMessage = error.toString();
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<LiburData> ubahLibur({
    required String id,
    required DateTime tanggalMulai,
    DateTime? tanggalSelesai,
    required String label,
    int tipe = 0,
    int? hariDalamMinggu,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      return await _repository.ubahLibur(
        id: id,
        tanggalMulai: tanggalMulai,
        tanggalSelesai: tanggalSelesai,
        label: label,
        tipe: tipe,
        hariDalamMinggu: hariDalamMinggu,
      );
    } on Exception catch (error) {
      errorMessage = error.toString();
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<void> hapusLibur(String id) => _repository.hapusLibur(id);
}
