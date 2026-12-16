import '../local/daos/setoran_entry_dao.dart';
import '../local/database.dart';
import '../../services/quran_mapping_service.dart';
import 'rekap_kertas.dart';
import 'setoran/setoran_rekap_repository.dart';
import 'setoran/setoran_write_repository.dart';

// Re-export supaya seluruh pemanggil existing (providers/screens/tests)
// yang mengimpor `setoran_repository.dart` tidak perlu mengubah import
// apa pun setelah pemecahan file ini (lihat Audit Menyeluruh — Temuan
// 12). Enum/extension penulisan (JenisSetoran, CakupanSetoran,
// TipeInputSetoran, PenilaianSetoran) sekarang didefinisikan di
// `setoran/setoran_write_repository.dart`, tapi tetap bisa diakses
// lewat `import 'setoran_repository.dart'` seperti sebelumnya.
export 'setoran/setoran_write_repository.dart'
    show
        JenisSetoran,
        JenisSetoranValue,
        CakupanSetoran,
        CakupanSetoranValue,
        TipeInputSetoran,
        TipeInputSetoranValue,
        PenilaianSetoran,
        PenilaianSetoranValue,
        SetoranWriteRepository;
export 'setoran/setoran_rekap_repository.dart' show SetoranRekapRepository;

/// Facade publik untuk seluruh operasi SetoranEntry (tulis + rekap).
///
/// **Riwayat pemecahan file (lihat Audit Menyeluruh — Temuan 12):**
/// File ini sebelumnya berukuran 1156 baris, menggabungkan 4 tanggung
/// jawab berbeda dalam satu class besar: (1) validasi & penulisan
/// setoran, (2) query rekap per-santri, (3) query rekap per-halaqoh,
/// (4) query rekap santri terpilih, plus helper segmentasi wrap-around
/// yang murni computational. Sekarang dipecah jadi:
///
/// - `setoran/setoran_write_repository.dart` — [SetoranWriteRepository]:
///   `catatSetoran()`, `hapusSetoran()`, dan enum penulisan
///   (`JenisSetoran`, `CakupanSetoran`, `TipeInputSetoran`,
///   `PenilaianSetoran`).
/// - `setoran/setoran_rekap_repository.dart` — [SetoranRekapRepository]:
///   `rekapKertasSantri()`, `rekapKertasHalaqoh()`,
///   `rekapKertasSantriTerpilih()`, `rekapSantri()`,
///   `rekapProgresSantri()`, `streamBySantri()`,
///   `streamLatestSetoranTimestamp()`, `adaSetoranPadaTanggal()`.
/// - `setoran/setoran_segmentasi.dart` — [SetoranSegmentasi]: helper
///   pure function pemecah rentang wrap-around (`segmenTeksSurahWrap`,
///   `segmenHalamanSebagian`, `labelJuzUntukPesan`) — tidak butuh akses
///   database sama sekali, jadi dites independen dari repository.
///
/// Class `SetoranRepository` ini sendiri MURNI facade/composition —
/// tidak ada logika bisnis apa pun di sini, hanya delegasi ke kedua
/// repository di atas. Ini murni refactor struktural: seluruh method
/// publik, parameter, tipe kembalian, dan perilaku PERSIS sama seperti
/// sebelum pemecahan — tidak ada perubahan API atau perilaku.
/// `SetoranRepository(database)` di `main.dart` (dan seluruh
/// provider/screen/test lain yang sudah ada) tetap jalan tanpa
/// perubahan apa pun.
class SetoranRepository {
  SetoranRepository(AppDatabase db)
    : _write = SetoranWriteRepository(db),
      _rekap = SetoranRekapRepository(db);

  final SetoranWriteRepository _write;
  final SetoranRekapRepository _rekap;

  // ---------------------------------------------------------------------
  // Delegasi ke SetoranWriteRepository
  // ---------------------------------------------------------------------

  /// Lihat dokumentasi lengkap di [SetoranWriteRepository.catatSetoran].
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
  }) {
    return _write.catatSetoran(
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
  }

  Future<void> hapusSetoran(String id) => _write.hapusSetoran(id);

  // ---------------------------------------------------------------------
  // Delegasi ke SetoranRekapRepository
  // ---------------------------------------------------------------------

  Stream<List<SetoranEntryData>> streamBySantri(
    String santriId, {
    JenisSetoran? jenis,
  }) {
    return _rekap.streamBySantri(santriId, jenis: jenis);
  }

  Future<RekapSantri> rekapSantri({
    required String santriId,
    required DateTime dari,
    required DateTime sampai,
  }) {
    return _rekap.rekapSantri(santriId: santriId, dari: dari, sampai: sampai);
  }

  Future<RekapProgresSantri> rekapProgresSantri(String santriId) {
    return _rekap.rekapProgresSantri(santriId);
  }

  Stream<int?> streamLatestSetoranTimestamp(String halaqohId) {
    return _rekap.streamLatestSetoranTimestamp(halaqohId);
  }

  Future<bool> adaSetoranPadaTanggal(String santriId, DateTime tanggal) {
    return _rekap.adaSetoranPadaTanggal(santriId, tanggal);
  }

  Future<RekapKertasSantriTunggal> rekapKertasSantri({
    required String santriId,
    required DateTime dari,
    required DateTime sampai,
    ModeRekapKertas mode = ModeRekapKertas.keduanya,
    QuranMappingService? quranMapping,
  }) {
    return _rekap.rekapKertasSantri(
      santriId: santriId,
      dari: dari,
      sampai: sampai,
      mode: mode,
      quranMapping: quranMapping,
    );
  }

  Future<List<RekapKertasSantri>> rekapKertasHalaqoh({
    required String halaqohId,
    required DateTime dari,
    required DateTime sampai,
    ModeRekapKertas mode = ModeRekapKertas.keduanya,
    QuranMappingService? quranMapping,
  }) {
    return _rekap.rekapKertasHalaqoh(
      halaqohId: halaqohId,
      dari: dari,
      sampai: sampai,
      mode: mode,
      quranMapping: quranMapping,
    );
  }

  Future<List<RekapKertasSantri>> rekapKertasSantriTerpilih({
    required List<String> santriIds,
    required DateTime dari,
    required DateTime sampai,
    ModeRekapKertas mode = ModeRekapKertas.keduanya,
    QuranMappingService? quranMapping,
  }) {
    return _rekap.rekapKertasSantriTerpilih(
      santriIds: santriIds,
      dari: dari,
      sampai: sampai,
      mode: mode,
      quranMapping: quranMapping,
    );
  }
}
