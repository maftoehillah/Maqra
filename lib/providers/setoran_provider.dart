import 'package:flutter/foundation.dart';

import '../data/local/daos/setoran_entry_dao.dart';
import '../data/local/database.dart';
import '../data/repositories/rekap_kertas.dart';
import '../data/repositories/setoran_repository.dart';
import '../services/quran_mapping_service.dart';

class SetoranProvider extends ChangeNotifier {
  SetoranProvider(this._repository);

  final SetoranRepository _repository;

  bool isSaving = false;
  String? errorMessage;

  Stream<List<SetoranEntryData>> streamBySantri(
    String santriId, {
    JenisSetoran? jenis,
  }) {
    return _repository.streamBySantri(santriId, jenis: jenis);
  }

  Stream<int?> streamLatestSetoranTimestamp(String halaqohId) =>
      _repository.streamLatestSetoranTimestamp(halaqohId);

  Future<RekapSantri> rekapSantri({
    required String santriId,
    required DateTime dari,
    required DateTime sampai,
  }) {
    return _repository.rekapSantri(
      santriId: santriId,
      dari: dari,
      sampai: sampai,
    );
  }

  /// Progres hafalan ziyadah all-time satu santri — lihat CATATAN
  /// STATUS di [RekapProgresSantri] (setoran_entry_dao.dart): SAAT INI
  /// TIDAK DIPANGGIL dari screen/widget mana pun, sudah digantikan
  /// kartu "Posisi Terakhir" di Tab Rekap. Dipertahankan untuk jaga-jaga
  /// kalau dibutuhkan lagi — jangan dianggap sumber data kartu manapun
  /// yang aktif saat ini.
  Future<RekapProgresSantri> rekapProgresSantri(String santriId) {
    return _repository.rekapProgresSantri(santriId);
  }

  /// Rekap kertas satu santri (tabel Murajaah/Ziyadah + baris
  /// kehadiran) — dipakai layar Rekap per-santri bergaya kertas.
  Future<RekapKertasSantriTunggal> rekapKertasSantri({
    required String santriId,
    required DateTime dari,
    required DateTime sampai,
    ModeRekapKertas mode = ModeRekapKertas.keduanya,
    QuranMappingService? quranMapping,
  }) {
    return _repository.rekapKertasSantri(
      santriId: santriId,
      dari: dari,
      sampai: sampai,
      mode: mode,
      quranMapping: quranMapping,
    );
  }

  /// Rekap kertas satu halaqoh (blok per santri berturutan) — dipakai
  /// layar Rekap per-halaqoh bergaya kertas.
  Future<List<RekapKertasSantri>> rekapKertasHalaqoh({
    required String halaqohId,
    required DateTime dari,
    required DateTime sampai,
    ModeRekapKertas mode = ModeRekapKertas.keduanya,
    QuranMappingService? quranMapping,
  }) {
    return _repository.rekapKertasHalaqoh(
      halaqohId: halaqohId,
      dari: dari,
      sampai: sampai,
      mode: mode,
      quranMapping: quranMapping,
    );
  }

  /// Rekap kertas untuk daftar santri terpilih (bukan seluruh halaqoh)
  /// — dipakai alur "Kirim" pada Rekap Murojaah / Rekap Ziyadah / Rekap
  /// Murojaah & Ziyadah setelah user mencentang satu/beberapa santri.
  Future<List<RekapKertasSantri>> rekapKertasSantriTerpilih({
    required List<String> santriIds,
    required DateTime dari,
    required DateTime sampai,
    ModeRekapKertas mode = ModeRekapKertas.keduanya,
    QuranMappingService? quranMapping,
  }) {
    return _repository.rekapKertasSantriTerpilih(
      santriIds: santriIds,
      dari: dari,
      sampai: sampai,
      mode: mode,
      quranMapping: quranMapping,
    );
  }

  /// [penuh]/[quranMapping] diteruskan apa adanya ke
  /// [SetoranRepository.catatSetoran] -- lihat dokumentasi lengkap di
  /// sana untuk dua jalur Juz+Halaman (Penuh vs Sebagian). Provider ini
  /// sengaja tidak mengambil/membuat [QuranMappingService] sendiri,
  /// sama seperti pola quranMapping opsional di rekapKertasSantri dkk
  /// di bawah -- widget layer (FormSetoranScreen, lewat
  /// `context.watch<QuranMappingService>()`) yang memilikinya.
  Future<List<SetoranEntryData>> catatSetoran({
    required String santriId,
    required String halaqohId,
    required String dicatatOlehPencatatId,
    required JenisSetoran jenis,
    required CakupanSetoran cakupan,
    required TipeInputSetoran tipeInput,
    String? surah,
    int? ayatDari,
    int? ayatSampai,
    int? juz,
    int? juzSampai,
    int? halamanDari,
    int? halamanSampai,
    bool? penuh,
    QuranMappingService? quranMapping,
    required PenilaianSetoran penilaian,
    String? catatan,
    required DateTime tanggal,
    String? mediaPath,
    String? mediaType,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      return await _repository.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: dicatatOlehPencatatId,
        jenis: jenis,
        cakupan: cakupan,
        tipeInput: tipeInput,
        surah: surah,
        ayatDari: ayatDari,
        ayatSampai: ayatSampai,
        juz: juz,
        juzSampai: juzSampai,
        halamanDari: halamanDari,
        halamanSampai: halamanSampai,
        penuh: penuh,
        quranMapping: quranMapping,
        penilaian: penilaian,
        catatan: catatan,
        tanggal: tanggal,
        mediaPath: mediaPath,
        mediaType: mediaType,
      );
    } on Exception catch (error) {
      errorMessage = error.toString();
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  /// Hapus satu entri setoran (mis. salah input) — permanen, bukan arsip,
  /// karena setoran adalah catatan transaksi harian, bukan entitas
  /// bernama seperti santri/halaqoh yang punya nilai historis untuk
  /// tetap "ada tapi tidak aktif".
  Future<void> hapusSetoran(String id) => _repository.hapusSetoran(id);

  /// Cek apakah santri sudah punya SetoranEntry pada tanggal kalender
  /// [tanggal] — dipakai `FormSetoranScreen` sebelum menyimpan Kehadiran,
  /// supaya pencatat diperingatkan kalau tanggal itu ternyata sudah ada
  /// setoran (lihat juga [KehadiranProvider.adaKehadiranPadaTanggal]).
  Future<bool> adaSetoranPadaTanggal(String santriId, DateTime tanggal) =>
      _repository.adaSetoranPadaTanggal(santriId, tanggal);
}