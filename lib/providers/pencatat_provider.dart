import 'package:flutter/foundation.dart';

import '../data/local/database.dart';
import '../data/repositories/pencatat_repository.dart';

class PencatatProvider extends ChangeNotifier {
  PencatatProvider(this._repository);

  final PencatatRepository _repository;

  bool isSaving = false;
  String? errorMessage;

  Stream<List<PencatatData>> streamByHalaqoh(String halaqohId) =>
      _repository.streamByHalaqoh(halaqohId);

  Future<PencatatData> tambahPencatat({
    required String halaqohId,
    required String nama,
    required PeranPencatat peran,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      return await _repository.tambahPencatat(
        halaqohId: halaqohId,
        nama: nama,
        peran: peran,
      );
    } on Exception catch (error) {
      errorMessage = error.toString();
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<void> hapusPencatat(String id) => _repository.hapusPencatat(id);
}
