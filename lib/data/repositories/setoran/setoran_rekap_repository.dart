import '../../local/daos/setoran_entry_dao.dart';
import '../../local/database.dart';
import '../../../services/quran_mapping_service.dart';
import '../../../utils/timestamp.dart';
import '../rekap_kertas.dart';
import 'setoran_write_repository.dart' show JenisSetoran, JenisSetoranValue;

/// Tiga anchor Unix timestamp (AWAL HARI) yang membagi riwayat jadi
/// "bulan ini" (bulan kalender yang memuat [akhirPeriode]) dan "bulan
/// lalu" (bulan sebelumnya) — dipakai [SetoranRekapRepository.rekapKertasSantri]
/// (dan turunannya) sebagai input [hitungHalamanBulanIniLalu].
///
/// SENGAJA anchor ke [akhirPeriode] (`sampai` yang dikirim pemanggil ke
/// `rekapKertasSantri`/dst), BUKAN `DateTime.now()` — beda dari kartu
/// "Posisi Terakhir" in-app ([_KartuPosisiTerakhir] di
/// profil_santri_screen.dart) yang literal "bulan kalender BERJALAN"
/// karena layar itu selalu menampilkan status TERKINI. PDF rekap kertas
/// sebaliknya sering dicetak BELAKANGAN untuk periode yang sudah lewat
/// (mis. ustadz baru sempat cetak rekap bulan Juni di bulan Agustus) —
/// kalau dianchor ke `DateTime.now()`, kartu "Bulan ini"/"Bulan lalu" di
/// PDF itu akan menampilkan Agustus/Juli (0 halaman semua, karena PDF-nya
/// memang tentang Juni), membingungkan pembaca cetakan. Anchor ke
/// `periodeSampai` PDF itu sendiri membuat "bulan ini" pada PDF selalu
/// berarti "bulan kalender terakhir yang dicakup PDF ini" — tetap
/// bermakna informasi meskipun beda konsep dari layar in-app.
typedef _AnchorBulanRekapKertas = ({
  int anchorBulanLalu,
  int anchorBulanIni,
  int anchorSetelahBulanIni,
});

_AnchorBulanRekapKertas _anchorBulanRekapKertas(DateTime akhirPeriode) {
  final bulanIni = DateTime(akhirPeriode.year, akhirPeriode.month);
  final bulanLalu = DateTime(akhirPeriode.year, akhirPeriode.month - 1);
  final setelahBulanIni = DateTime(akhirPeriode.year, akhirPeriode.month + 1);
  return (
    anchorBulanLalu: AppTimestamp.awalHari(bulanLalu),
    anchorBulanIni: AppTimestamp.awalHari(bulanIni),
    anchorSetelahBulanIni: AppTimestamp.awalHari(setelahBulanIni),
  );
}

/// Pembacaan/rekap SetoranEntry — `rekapSantri()`, `rekapProgresSantri()`,
/// `rekapKertasSantri()`, `rekapKertasHalaqoh()`,
/// `rekapKertasSantriTerpilih()`, dan `streamLatestSetoranTimestamp()`.
///
/// Diekstrak dari `setoran_repository.dart` (lihat Audit Menyeluruh —
/// Temuan 12). Class ini HANYA menangani query/rekap (pembacaan) —
/// penulisan setoran (`catatSetoran`/`hapusSetoran`) ada di
/// [SetoranWriteRepository]. `SetoranRepository` (facade publik) 
/// menggabungkan keduanya — lihat `setoran_repository.dart`.
class SetoranRekapRepository {
  SetoranRekapRepository(this._db) : _setoranEntryDao = _db.setoranEntryDao;

  final AppDatabase _db;
  final SetoranEntryDao _setoranEntryDao;

  Stream<List<SetoranEntryData>> streamBySantri(
    String santriId, {
    JenisSetoran? jenis,
  }) {
    return _setoranEntryDao.streamBySantri(santriId, jenis: jenis?.value);
  }

  /// Rekap Mingguan/Bulanan per santri (layar Profil Santri → tab Rekap).
  Future<RekapSantri> rekapSantri({
    required String santriId,
    required DateTime dari,
    required DateTime sampai,
  }) {
    return _setoranEntryDao.rekapSantri(
      santriId: santriId,
      dariTimestamp: AppTimestamp.fromDateTime(dari),
      sampaiTimestamp: AppTimestamp.fromDateTime(sampai),
    );
  }

  /// Progres hafalan ziyadah all-time satu santri — lihat CATATAN
  /// STATUS di [RekapProgresSantri]: TIDAK DIPANGGIL dari screen/widget
  /// mana pun saat ini, sudah digantikan kartu "Posisi Terakhir".
  Future<RekapProgresSantri> rekapProgresSantri(String santriId) {
    return _setoranEntryDao.rekapProgresSantri(santriId);
  }

  /// Timestamp setoran terakhir di satu halaqoh — dipakai HalaqohCard
  /// ("Terakhir diisi"). Null kalau belum pernah ada setoran sama sekali.
  Stream<int?> streamLatestSetoranTimestamp(String halaqohId) {
    return _setoranEntryDao.streamLatestSetoranTimestamp(halaqohId);
  }

  /// Cek apakah santri [santriId] sudah punya SetoranEntry pada tanggal
  /// kalender [tanggal] — dipakai validasi silang saat menyimpan
  /// Kehadiran (lihat [KehadiranRepository.adaKehadiranPadaTanggal] untuk
  /// pasangan arah sebaliknya, dan `FormSetoranScreen` untuk pemanggilan
  /// keduanya sebelum simpan).
  Future<bool> adaSetoranPadaTanggal(String santriId, DateTime tanggal) {
    return _setoranEntryDao.adaSetoranPadaTanggal(
      santriId,
      AppTimestamp.awalHari(tanggal),
      AppTimestamp.akhirHari(tanggal),
    );
  }

  /// Rekap kertas satu santri (tabel Murajaah/Ziyadah + baris ujian
  /// kenaikan + baris kehadiran + baris libur) untuk periode [dari,
  /// sampai] — dipakai layar Rekap per-santri bergaya kertas.
  /// Menggabungkan SetoranEntry, UjianKenaikan, Kehadiran, dan Libur
  /// (global halaqoh + personal santri ini) satu santri, lalu
  /// menyusunnya jadi baris per tanggal kalender lewat
  /// [susunBarisRekapKertas]. Kalau santri tidak ditemukan (mis.
  /// terhapus), libur dilewati (kosong) alih-alih melempar error —
  /// setoran/ujian/kehadiran tetap tersusun seperti biasa.
  ///
  /// [mode] memfilter kolom mana yang disusun ke baris (Murajaah saja /
  /// Ziyadah saja / keduanya, default keduanya) — lihat [ModeRekapKertas].
  ///
  /// [quranMapping] opsional — lihat catatan parameter sama di
  /// [susunBarisRekapKertas] untuk kenapa repository ini (data layer)
  /// tidak membuat/mengambil sendiri [QuranMappingService], hanya
  /// meneruskan yang diberikan pemanggil (widget layer).
  ///
  /// Mengembalikan [RekapKertasSantriTunggal] (BUKAN `List<RekapKertasRow>`
  /// polos seperti sebelumnya) — pembungkus tambahan ini membawa
  /// [RekapKertasSantriTunggal.himpunanHalamanZiyadahSebelumPeriode] dan
  /// [RekapKertasSantriTunggal.juzSebelumPeriode], yang diambil lewat
  /// query TERPISAH ke [SetoranEntryDao.getZiyadahHalamanSebelumTanggal]
  /// (riwayat SEBELUM [dari], DI LUAR rentang [setoranEntries] yang
  /// direkap) — dibutuhkan [hitungTotalRekapKertas] untuk menghitung
  /// total Ziyadah-Halaman lewat selisih ukuran himpunan, dan "Posisi
  /// Juz" lewat entry tanggal paling baru, bukan SUM mentah/posisi
  /// tertinggi. Lihat catatan desain panjang di [hitungTotalRekapKertas].
  Future<RekapKertasSantriTunggal> rekapKertasSantri({
    required String santriId,
    required DateTime dari,
    required DateTime sampai,
    ModeRekapKertas mode = ModeRekapKertas.keduanya,
    QuranMappingService? quranMapping,
  }) async {
    final dariTs = AppTimestamp.awalHari(dari);
    // akhirHari (23:59:59), BUKAN fromDateTime — [sampai] biasanya
    // dikirim sebagai tengah malam awal hari (00:00:00) oleh layar
    // pemanggil (mis. "Mingguan" = hari ini jam 00:00:00). Kalau dipakai
    // langsung, entry yang dicatat siang/sore hari yang sama akan
    // ketinggalan dari batas atas rentang dan hilang dari rekap —
    // persis bug yang terlihat waktu tab "Mingguan" tidak menampilkan
    // setoran yang dicatat hari itu juga, padahal tab "Bulanan" (yang
    // sampai-nya jatuh ke tanggal akhir bulan, bukan hari ini) tidak
    // kena masalah yang sama.
    final sampaiTs = AppTimestamp.akhirHari(sampai);

    final setoranEntries = await _setoranEntryDao.getBySantriDalamRentang(
      santriId,
      dariTs,
      sampaiTs,
    );
    final kehadiranEntries = await _db.kehadiranDao.getBySantriDalamRentang(
      santriId,
      dariTs,
      sampaiTs,
    );
    final ujianKenaikanEntries = await _db.ujianKenaikanDao
        .getBySantriDalamRentang(santriId, dariTs, sampaiTs);
    final santri = await _db.santriDao.getById(santriId);
    final liburEntries = santri == null
        ? const <LiburData>[]
        : await _db.liburDao.getBySantriDalamRentang(
            santri.halaqohId,
            santriId,
            dariTs,
            sampaiTs,
          );
    final ziyadahHalamanSebelumEntries = await _setoranEntryDao
        .getZiyadahHalamanSebelumTanggal(santriId, dariTs);
    final murojaahHalamanSebelumEntries = await _setoranEntryDao
        .getMurojaahHalamanSebelumTanggal(santriId, dariTs);

    // Riwayat Ziyadah-Halaman/Murojaah-Halaman sampai SEBELUM bulan
    // SETELAH "bulan ini" (anchor terluas, lihat [_anchorBulanRekapKertas])
    // — dipakai [hitungHalamanBulanIniLalu] menghitung breakdown "halaman
    // bulan ini"/"bulan lalu". SATU query per jenis (bukan tiga) cukup
    // karena [hitungHalamanBulanIniLalu] memfilter ulang ke 3 anchor
    // sendiri di Dart dari satu list yang sama — lihat catatan desain di
    // sana. Query TERPISAH dari [ziyadahHalamanSebelumEntries]/
    // [murojaahHalamanSebelumEntries] di atas (yang anchor-nya [dariTs],
    // awal periode PDF) karena anchor di sini beda ([anchorSetelahBulanIni],
    // relatif ke [sampai]) — keduanya bisa jauh berbeda kalau periode PDF
    // tidak persis berakhir di akhir bulan kalender.
    final anchorBulan = _anchorBulanRekapKertas(sampai);
    final ziyadahHalamanSebelumSetelahBulanIni = await _setoranEntryDao
        .getZiyadahHalamanSebelumTanggal(
          santriId,
          anchorBulan.anchorSetelahBulanIni,
        );
    final murojaahHalamanSebelumSetelahBulanIni = await _setoranEntryDao
        .getMurojaahHalamanSebelumTanggal(
          santriId,
          anchorBulan.anchorSetelahBulanIni,
        );

    final rows = susunBarisRekapKertas(
      setoranEntries: setoranEntries,
      kehadiranEntries: kehadiranEntries,
      liburEntries: liburEntries,
      ujianKenaikanEntries: ujianKenaikanEntries,
      dari: dari,
      sampai: sampai,
      mode: mode,
      quranMapping: quranMapping,
    );

    final posisiZiyadah = posisiZiyadahTerakhirDariSetoran(
      ziyadahHalamanSebelumEntries,
    );
    final posisiMurojaah = posisiMurojaahTerakhirDariSetoran(
      murojaahHalamanSebelumEntries,
    );

    return RekapKertasSantriTunggal(
      rows: rows,
      himpunanHalamanZiyadahSebelumPeriode: himpunanHalamanZiyadah(
        ziyadahHalamanSebelumEntries,
      ),
      himpunanHalamanMurojaahSebelumPeriode: himpunanHalamanMurojaah(
        murojaahHalamanSebelumEntries,
      ),
      juzSebelumPeriode: posisiZiyadah?.juz,
      posisiZiyadahSebelumPeriode: posisiZiyadah,
      posisiMurojaahSebelumPeriode: posisiMurojaah,
      halamanBulanIniLalu: hitungHalamanBulanIniLalu(
        ziyadahSebelumSetelahBulanIni: ziyadahHalamanSebelumSetelahBulanIni,
        murojaahSebelumSetelahBulanIni: murojaahHalamanSebelumSetelahBulanIni,
        anchorBulanLalu: anchorBulan.anchorBulanLalu,
        anchorBulanIni: anchorBulan.anchorBulanIni,
        anchorSetelahBulanIni: anchorBulan.anchorSetelahBulanIni,
      ),
    );
  }

  /// Rekap kertas satu halaqoh (blok per santri berturutan) untuk
  /// periode [dari, sampai] — dipakai layar Rekap per-halaqoh. Ambil
  /// seluruh SetoranEntry, UjianKenaikan, Kehadiran, dan Libur halaqoh
  /// sekali saja (bukan per-santri berulang), lalu kelompokkan per
  /// santri di memori sebelum disusun jadi baris masing-masing.
  ///
  /// Libur GLOBAL (Libur.santriId null) berlaku untuk SEMUA santri di
  /// halaqoh ini, sedangkan libur PERSONAL hanya masuk ke blok santri
  /// terkait — beda dengan setoran/kehadiran yang selalu murni
  /// per-santri, satu baris libur global perlu disalin ke tiap blok
  /// santri (lihat [_liburEntriesUntukSantri]).
  ///
  /// Setiap blok juga membawa [SantriData.fotoPath] dan
  /// [SantriData.namaWali] santri terkait untuk header identitas
  /// (foto+nama+wali) di atas tabel — lihat [HeaderIdentitasSantri].
  ///
  /// [mode] memfilter kolom mana yang disusun ke baris tiap blok
  /// (Murajaah saja / Ziyadah saja / keduanya, default keduanya).
  ///
  /// [quranMapping] opsional — lihat catatan sama di [rekapKertasSantri].
  Future<List<RekapKertasSantri>> rekapKertasHalaqoh({
    required String halaqohId,
    required DateTime dari,
    required DateTime sampai,
    ModeRekapKertas mode = ModeRekapKertas.keduanya,
    QuranMappingService? quranMapping,
  }) async {
    final dariTs = AppTimestamp.awalHari(dari);
    // akhirHari (23:59:59), BUKAN fromDateTime — lihat catatan yang
    // sama di [rekapKertasSantri] soal kenapa [sampai] harus dibulatkan
    // ke akhir hari, bukan dipakai apa adanya.
    final sampaiTs = AppTimestamp.akhirHari(sampai);

    final santriList = await _db.santriDao.getByHalaqoh(halaqohId);
    final setoranEntries = await _setoranEntryDao.getByHalaqohDalamRentang(
      halaqohId,
      dariTs,
      sampaiTs,
    );
    final kehadiranEntries = await _db.kehadiranDao.getByHalaqohDalamRentang(
      halaqohId,
      dariTs,
      sampaiTs,
    );
    final ujianKenaikanEntries = await _db.ujianKenaikanDao
        .getByHalaqohDalamRentang(halaqohId, dariTs, sampaiTs);
    final liburEntries = await _db.liburDao.getByHalaqohDalamRentang(
      halaqohId,
      dariTs,
      sampaiTs,
    );
    // Riwayat Ziyadah-Halaman SEBELUM periode ini, seluruh halaqoh
    // sekaligus — dikelompokkan per santri di bawah, sama pola dengan
    // setoranEntries/kehadiranEntries/dst di atas (satu query untuk
    // seluruh halaqoh, bukan per-santri berulang). Dibutuhkan
    // [hitungTotalRekapKertas] lewat [RekapKertasSantri.
    // himpunanHalamanZiyadahSebelumPeriode] dan [RekapKertasSantri.
    // juzSebelumPeriode] — lihat catatan desain di [rekapKertasSantri].
    final ziyadahHalamanSebelumEntries = await _setoranEntryDao
        .getZiyadahHalamanHalaqohSebelumTanggal(halaqohId, dariTs);
    // Riwayat Murojaah-Halaman SEBELUM periode ini, seluruh halaqoh
    // sekaligus — padanan [ziyadahHalamanSebelumEntries] untuk
    // Murojaah, dibutuhkan [hitungTotalRekapKertas] lewat
    // [RekapKertasSantri.himpunanHalamanMurojaahSebelumPeriode].
    final murojaahHalamanSebelumEntries = await _setoranEntryDao
        .getMurojaahHalamanHalaqohSebelumTanggal(halaqohId, dariTs);

    // Anchor "bulan ini"/"bulan lalu" + riwayat Ziyadah/Murojaah-Halaman
    // sampai SEBELUM bulan SETELAH "bulan ini", seluruh halaqoh sekaligus
    // — padanan blok yang sama di [rekapKertasSantri], lihat catatan
    // desain di [_anchorBulanRekapKertas] dan [hitungHalamanBulanIniLalu]
    // untuk alasan lengkap kenapa anchor terpisah dari [dariTs] di atas.
    final anchorBulan = _anchorBulanRekapKertas(sampai);
    final ziyadahHalamanSebelumSetelahBulanIniEntries = await _setoranEntryDao
        .getZiyadahHalamanHalaqohSebelumTanggal(
          halaqohId,
          anchorBulan.anchorSetelahBulanIni,
        );
    final murojaahHalamanSebelumSetelahBulanIniEntries = await _setoranEntryDao
        .getMurojaahHalamanHalaqohSebelumTanggal(
          halaqohId,
          anchorBulan.anchorSetelahBulanIni,
        );

    final setoranBySantri = <String, List<SetoranEntryData>>{};
    for (final entry in setoranEntries) {
      setoranBySantri.putIfAbsent(entry.santriId, () => []).add(entry);
    }
    final kehadiranBySantri = <String, List<KehadiranData>>{};
    for (final entry in kehadiranEntries) {
      kehadiranBySantri.putIfAbsent(entry.santriId, () => []).add(entry);
    }
    final ujianKenaikanBySantri = <String, List<UjianKenaikanData>>{};
    for (final entry in ujianKenaikanEntries) {
      ujianKenaikanBySantri.putIfAbsent(entry.santriId, () => []).add(entry);
    }
    final ziyadahHalamanSebelumBySantri = <String, List<SetoranEntryData>>{};
    for (final entry in ziyadahHalamanSebelumEntries) {
      ziyadahHalamanSebelumBySantri
          .putIfAbsent(entry.santriId, () => [])
          .add(entry);
    }
    final murojaahHalamanSebelumBySantri = <String, List<SetoranEntryData>>{};
    for (final entry in murojaahHalamanSebelumEntries) {
      murojaahHalamanSebelumBySantri
          .putIfAbsent(entry.santriId, () => [])
          .add(entry);
    }
    final ziyadahHalamanSebelumSetelahBulanIniBySantri =
        <String, List<SetoranEntryData>>{};
    for (final entry in ziyadahHalamanSebelumSetelahBulanIniEntries) {
      ziyadahHalamanSebelumSetelahBulanIniBySantri
          .putIfAbsent(entry.santriId, () => [])
          .add(entry);
    }
    final murojaahHalamanSebelumSetelahBulanIniBySantri =
        <String, List<SetoranEntryData>>{};
    for (final entry in murojaahHalamanSebelumSetelahBulanIniEntries) {
      murojaahHalamanSebelumSetelahBulanIniBySantri
          .putIfAbsent(entry.santriId, () => [])
          .add(entry);
    }

    // Libur global (santriId null) berlaku ke semua santri, libur
    // personal cuma ke santriId terkait — dipisah sekali di sini
    // supaya tidak perlu filter ulang per santri di dalam .map di bawah.
    final liburGlobal = liburEntries.where((l) => l.santriId == null).toList();
    final liburPersonalBySantri = <String, List<LiburData>>{};
    for (final entry in liburEntries) {
      final santriId = entry.santriId;
      if (santriId == null) continue;
      liburPersonalBySantri.putIfAbsent(santriId, () => []).add(entry);
    }

    return santriList
        .map((santri) {
          final ziyadahSebelumSantri =
              ziyadahHalamanSebelumBySantri[santri.id] ?? const [];
          final murojaahSebelumSantri =
              murojaahHalamanSebelumBySantri[santri.id] ?? const [];
          final posisiZiyadahSebelumSantri = posisiZiyadahTerakhirDariSetoran(
            ziyadahSebelumSantri,
          );
          return RekapKertasSantri(
            santriId: santri.id,
            nama: santri.nama,
            fotoPath: santri.fotoPath,
            namaWali: santri.namaWali,
            himpunanHalamanZiyadahSebelumPeriode: himpunanHalamanZiyadah(
              ziyadahSebelumSantri,
            ),
            himpunanHalamanMurojaahSebelumPeriode: himpunanHalamanMurojaah(
              murojaahSebelumSantri,
            ),
            juzSebelumPeriode: posisiZiyadahSebelumSantri?.juz,
            posisiZiyadahSebelumPeriode: posisiZiyadahSebelumSantri,
            posisiMurojaahSebelumPeriode: posisiMurojaahTerakhirDariSetoran(
              murojaahSebelumSantri,
            ),
            halamanBulanIniLalu: hitungHalamanBulanIniLalu(
              ziyadahSebelumSetelahBulanIni:
                  ziyadahHalamanSebelumSetelahBulanIniBySantri[santri.id] ??
                  const [],
              murojaahSebelumSetelahBulanIni:
                  murojaahHalamanSebelumSetelahBulanIniBySantri[santri.id] ??
                  const [],
              anchorBulanLalu: anchorBulan.anchorBulanLalu,
              anchorBulanIni: anchorBulan.anchorBulanIni,
              anchorSetelahBulanIni: anchorBulan.anchorSetelahBulanIni,
            ),
            rows: susunBarisRekapKertas(
              setoranEntries: setoranBySantri[santri.id] ?? const [],
              kehadiranEntries: kehadiranBySantri[santri.id] ?? const [],
              liburEntries: [
                ...liburGlobal,
                ...(liburPersonalBySantri[santri.id] ?? const []),
              ],
              ujianKenaikanEntries:
                  ujianKenaikanBySantri[santri.id] ?? const [],
              dari: dari,
              sampai: sampai,
              mode: mode,
              quranMapping: quranMapping,
            ),
          );
        })
        .toList();
  }

  /// Rekap kertas untuk daftar santri terpilih (bukan seluruh halaqoh)
  /// — dipakai alur "Kirim" pada Rekap Murojaah / Rekap Ziyadah / Rekap
  /// Murojaah & Ziyadah setelah user mencentang satu atau beberapa
  /// santri dari daftar. Hasilnya berupa blok berturutan seperti
  /// [rekapKertasHalaqoh], tapi terbatas ke [santriIds] yang diberikan
  /// dan bisa lintas halaqoh (tidak mengasumsikan satu halaqoh yang sama).
  ///
  /// Mengambil per-santri (bukan query batch tunggal) karena DAO belum
  /// punya varian "WHERE santriId IN (...)" — untuk jumlah santri
  /// terpilih yang wajar (biasanya puluhan, bukan ribuan) ini cukup
  /// murah dan menghindari penambahan query khusus yang jarang dipakai.
  /// Santri yang idnya tidak ditemukan (mis. terhapus di antara waktu
  /// pilih dan kirim) dilewati secara diam-diam, bukan melempar error,
  /// supaya kegagalan satu santri tidak menggagalkan seluruh rekap.
  Future<List<RekapKertasSantri>> rekapKertasSantriTerpilih({
    required List<String> santriIds,
    required DateTime dari,
    required DateTime sampai,
    ModeRekapKertas mode = ModeRekapKertas.keduanya,
    QuranMappingService? quranMapping,
  }) async {
    final hasil = <RekapKertasSantri>[];
    for (final santriId in santriIds) {
      final santri = await _db.santriDao.getById(santriId);
      if (santri == null) continue;

      final hasilSantri = await rekapKertasSantri(
        santriId: santriId,
        dari: dari,
        sampai: sampai,
        mode: mode,
        quranMapping: quranMapping,
      );

      hasil.add(
        RekapKertasSantri(
          santriId: santri.id,
          nama: santri.nama,
          fotoPath: santri.fotoPath,
          namaWali: santri.namaWali,
          rows: hasilSantri.rows,
          himpunanHalamanZiyadahSebelumPeriode:
              hasilSantri.himpunanHalamanZiyadahSebelumPeriode,
          himpunanHalamanMurojaahSebelumPeriode:
              hasilSantri.himpunanHalamanMurojaahSebelumPeriode,
          juzSebelumPeriode: hasilSantri.juzSebelumPeriode,
          posisiZiyadahSebelumPeriode: hasilSantri.posisiZiyadahSebelumPeriode,
          posisiMurojaahSebelumPeriode:
              hasilSantri.posisiMurojaahSebelumPeriode,
          halamanBulanIniLalu: hasilSantri.halamanBulanIniLalu,
        ),
      );
    }
    return hasil;
  }
}
