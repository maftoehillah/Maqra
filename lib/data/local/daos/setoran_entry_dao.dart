import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/santri_table.dart';
import '../tables/setoran_entry_table.dart';

part 'setoran_entry_dao.g.dart';

/// Hasil agregat rekap per santri (dipakai layar Rekap: Mingguan/Bulanan).
///
/// Ziyadah dan murojaah dipisah (bukan digabung jadi satu "totalAyat"/
/// "totalHalaman" seperti sebelumnya) — dua jenis ini punya makna
/// berbeda: ziyadah = hafalan baru, murojaah = pengulangan. Menjumlahkan
/// keduanya jadi satu angka bikin "Total Ayat" tidak mencerminkan
/// hafalan baru yang sesungguhnya bertambah.
class RekapSantri {
  RekapSantri({
    required this.ziyadahAyat,
    required this.ziyadahHalaman,
    required this.murojaahAyat,
    required this.murojaahHalaman,
    required this.hariSetoran,
  });

  final int ziyadahAyat;
  final int ziyadahHalaman;
  final int murojaahAyat;
  final int murojaahHalaman;
  final int hariSetoran;

  /// Alias ke [ziyadahAyat] — dipertahankan supaya layar Kartu Share/PDF
  /// (yang secara desain memang menampilkan progres ziyadah, bukan
  /// campuran ziyadah+murojaah) tidak perlu diubah pemanggilannya.
  int get totalAyat => ziyadahAyat;

  /// Alias ke [ziyadahHalaman] — lihat catatan [totalAyat].
  int get totalHalaman => ziyadahHalaman;
}

/// Progres hafalan all-time satu santri (khusus ziyadah — hafalan baru).
/// Berbeda dari [RekapSantri] yang dibatasi periode Mingguan/Bulanan, ini
/// akumulasi sepanjang waktu.
///
/// CATATAN STATUS: fungsi ini (dan `rekapProgresSantri` di
/// [SetoranProvider]/[SetoranRepository]) SAAT INI TIDAK DIPANGGIL dari
/// screen/widget mana pun — tidak ada lagi kartu "Progres Hafalan" yang
/// menampilkannya di Tab Rekap (kemungkinan sudah digantikan kartu
/// "Posisi Terakhir", lihat `_posisiZiyadahTerakhirDariSetoran` di
/// profil_santri_screen.dart, yang punya semantik lebih tepat — halaman
/// TERTINGGI yang dicapai, bukan SUM). Dipertahankan (bukan dihapus)
/// untuk jaga-jaga kalau dibutuhkan lagi, TAPI kalau mau dipakai ulang:
/// [totalHalaman] di sini masih SUM mentah tiap baris (lihat query SQL
/// di [SetoranEntryDao.rekapProgresSantri]) — BELUM disamakan dengan
/// cara hitung selisih-posisi yang dipakai [hitungTotalRekapKertas]
/// (rekap_kertas.dart) dan `_kelompokkanSetoranPerBulan`
/// (profil_santri_screen.dart), yang men-dedup halaman Ziyadah yang
/// sama disetor di lebih dari satu hari. Kalau kartu ini dihidupkan
/// lagi, [totalHalaman] perlu diselaraskan dulu ke logika yang sama
/// supaya tidak menampilkan angka yang lebih besar dari total di
/// tempat lain untuk santri yang sama.
///
/// [tipeDominan] menentukan skala mana yang relevan ditampilkan ke
/// pencatat/wali — santri yang dicatat dengan mode per_ayat akan punya
/// [totalAyat] > 0 dan [totalHalaman] == 0 (atau sebaliknya) dalam
/// praktiknya, karena satu halaqoh biasanya konsisten memakai satu mode
/// pencatatan. Kartu UI memilih salah satu skala berdasarkan field ini,
/// bukan menjumlahkan/mengonversi ayat↔halaman — konversi presisi
/// butuh tabel pemetaan mushaf standar yang tidak (dan sengaja tidak)
/// ada di app ini (lihat diskusi desain di riwayat chat).
class RekapProgresSantri {
  RekapProgresSantri({
    required this.totalAyat,
    required this.totalHalaman,
    required this.tipeDominan,
  });

  final int totalAyat;
  final int totalHalaman;

  /// 'per_ayat' atau 'per_halaman' — null kalau belum ada setoran ziyadah
  /// sama sekali.
  final String? tipeDominan;
}

@DriftAccessor(tables: [SetoranEntry, Santri])
class SetoranEntryDao extends DatabaseAccessor<AppDatabase>
    with _$SetoranEntryDaoMixin {
  SetoranEntryDao(super.db);

  /// Riwayat setoran satu santri, terbaru dulu — dipakai di tab
  /// Ziyadah/Murojaah pada Profil Santri. Filter jenis opsional.
  Stream<List<SetoranEntryData>> streamBySantri(
    String santriId, {
    String? jenis,
  }) {
    final query = select(setoranEntry)
      ..where((t) => t.santriId.equals(santriId))
      ..orderBy([(t) => OrderingTerm.desc(t.tanggal)]);
    if (jenis != null) {
      query.where((t) => t.jenis.equals(jenis));
    }
    return query.watch();
  }

  /// Setoran satu santri dalam rentang tanggal [dari, sampai] inklusif
  /// (Unix timestamp detik), sekali ambil — dipakai menyusun rekap
  /// kertas (gabungan dengan Kehadiran, lihat
  /// [SetoranRepository.rekapKertasSantri]).
  Future<List<SetoranEntryData>> getBySantriDalamRentang(
    String santriId,
    int dari,
    int sampai,
  ) {
    return (select(setoranEntry)..where(
          (t) =>
              t.santriId.equals(santriId) &
              t.tanggal.isBiggerOrEqualValue(dari) &
              t.tanggal.isSmallerOrEqualValue(sampai),
        ))
        .get();
  }

  /// Setoran satu halaqoh dalam rentang tanggal, sekali ambil — dipakai
  /// rekap kertas per-halaqoh (blok per santri berturutan) supaya tidak
  /// query berulang per santri. Lihat juga
  /// [KehadiranDao.getByHalaqohDalamRentang] untuk pasangannya.
  Future<List<SetoranEntryData>> getByHalaqohDalamRentang(
    String halaqohId,
    int dari,
    int sampai,
  ) {
    return (select(setoranEntry)..where(
          (t) =>
              t.halaqohId.equals(halaqohId) &
              t.tanggal.isBiggerOrEqualValue(dari) &
              t.tanggal.isSmallerOrEqualValue(sampai),
        ))
        .get();
  }

  /// Entri Ziyadah + satuan Halaman satu santri dengan tanggal SEBELUM
  /// [sebelumTanggal] (Unix timestamp AWAL HARI, entri di tanggal
  /// kalender yang sama TIDAK ikut — pakai `<`, bukan `<=`) — dipakai
  /// [SetoranRepository.rekapKertasSantri] untuk mendapatkan "himpunan
  /// halaman yang sudah pernah disetor SEBELUM periode ini dimulai",
  /// input [himpunanHalamanZiyadah] (rekap_kertas.dart) dan
  /// [posisiZiyadahTerakhirDariSetoran], yang dibutuhkan
  /// [hitungTotalRekapKertas] menghitung total Ziyadah-Halaman lewat
  /// selisih ukuran himpunan (bukan SUM mentah, dan bukan lagi selisih
  /// posisi tertinggi) — lihat catatan desain panjang di sana.
  ///
  /// Filter `jenis`/`tipeInput` SENGAJA dilakukan di query ini (bukan
  /// ambil semua lalu filter di Dart) supaya baris yang dikembalikan
  /// seminimal mungkin — riwayat lengkap satu santri bisa panjang,
  /// padahal cuma kombinasi ini yang relevan untuk perhitungan posisi.
  Future<List<SetoranEntryData>> getZiyadahHalamanSebelumTanggal(
    String santriId,
    int sebelumTanggal,
  ) {
    return (select(setoranEntry)..where(
          (t) =>
              t.santriId.equals(santriId) &
              t.jenis.equals('ziyadah') &
              t.tipeInput.equals('per_halaman') &
              t.tanggal.isSmallerThanValue(sebelumTanggal),
        ))
        .get();
  }

  /// Varian [getZiyadahHalamanSebelumTanggal] untuk SATU HALAQOH (semua
  /// santri sekaligus, bukan satu santri) — dipakai
  /// [SetoranRepository.rekapKertasHalaqoh] supaya bisa query sekali
  /// untuk seluruh halaqoh (sama pola dengan
  /// [getByHalaqohDalamRentang] vs [getBySantriDalamRentang]),
  /// alih-alih satu query per santri. Pemanggil mengelompokkan hasil
  /// per `santriId` sendiri (lihat pola yang sama di
  /// [SetoranRepository.rekapKertasHalaqoh] untuk [setoranEntries]).
  Future<List<SetoranEntryData>> getZiyadahHalamanHalaqohSebelumTanggal(
    String halaqohId,
    int sebelumTanggal,
  ) {
    return (select(setoranEntry)..where(
          (t) =>
              t.halaqohId.equals(halaqohId) &
              t.jenis.equals('ziyadah') &
              t.tipeInput.equals('per_halaman') &
              t.tanggal.isSmallerThanValue(sebelumTanggal),
        ))
        .get();
  }

  /// Entri Murojaah + satuan Halaman satu santri dengan tanggal SEBELUM
  /// [sebelumTanggal] — padanan [getZiyadahHalamanSebelumTanggal] untuk
  /// Murojaah. Dipakai [SetoranRepository.rekapKertasSantri] untuk
  /// mendapatkan "himpunan halaman yang sudah pernah dimuroja'ahkan
  /// SEBELUM periode ini dimulai", input [himpunanHalamanMurojaah]
  /// (rekap_kertas.dart), yang dibutuhkan [hitungTotalRekapKertas]
  /// menghitung total Murojaah-Halaman lewat selisih ukuran himpunan
  /// (bukan SUM mentah) — lihat catatan desain panjang di sana.
  Future<List<SetoranEntryData>> getMurojaahHalamanSebelumTanggal(
    String santriId,
    int sebelumTanggal,
  ) {
    return (select(setoranEntry)..where(
          (t) =>
              t.santriId.equals(santriId) &
              t.jenis.equals('murojaah') &
              t.tipeInput.equals('per_halaman') &
              t.tanggal.isSmallerThanValue(sebelumTanggal),
        ))
        .get();
  }

  /// Varian [getMurojaahHalamanSebelumTanggal] untuk SATU HALAQOH (semua
  /// santri sekaligus) — padanan [getZiyadahHalamanHalaqohSebelumTanggal]
  /// untuk Murojaah, sama pola query-sekali-untuk-seluruh-halaqoh.
  Future<List<SetoranEntryData>> getMurojaahHalamanHalaqohSebelumTanggal(
    String halaqohId,
    int sebelumTanggal,
  ) {
    return (select(setoranEntry)..where(
          (t) =>
              t.halaqohId.equals(halaqohId) &
              t.jenis.equals('murojaah') &
              t.tipeInput.equals('per_halaman') &
              t.tanggal.isSmallerThanValue(sebelumTanggal),
        ))
        .get();
  }

  Future<int> insertSetoran(SetoranEntryCompanion entry) {
    return into(setoranEntry).insert(entry);
  }

  Future<bool> updateSetoran(SetoranEntryCompanion entry) {
    return update(setoranEntry).replace(entry);
  }

  Future<int> deleteSetoran(String id) {
    return (delete(setoranEntry)..where((t) => t.id.equals(id))).go();
  }

  /// Pindahkan seluruh riwayat setoran satu santri ke `halaqoh_id` baru —
  /// dipanggil bersamaan dengan [SantriDao.setHalaqoh] di dalam satu
  /// transaction (lihat [SantriRepository.pindahkanSantri]) agar rekap
  /// grup wali di halaqoh baru langsung mencakup riwayat lama santri
  /// tersebut, bukan cuma setoran yang dicatat setelah pindah.
  Future<int> pindahkanHalaqohSantri(
    String santriId,
    String halaqohIdBaru,
    int updatedAt,
  ) {
    return (update(setoranEntry)..where((t) => t.santriId.equals(santriId)))
        .write(
          SetoranEntryCompanion(
            halaqohId: Value(halaqohIdBaru),
            updatedAt: Value(updatedAt),
          ),
        );
  }

  /// Rekap Mingguan/Bulanan per santri — lihat skema-database-maqra.md
  /// bagian "Query contoh — Rekap Mingguan per Santri".
  ///
  /// Ziyadah dan murojaah dijumlahkan terpisah (lihat catatan desain di
  /// [RekapSantri]) supaya baris ziyadah tidak tercampur ke total
  /// murojaah, dan sebaliknya.
  Future<RekapSantri> rekapSantri({
    required String santriId,
    required int dariTimestamp,
    required int sampaiTimestamp,
  }) async {
    final query = customSelect(
      '''
      SELECT
        SUM(CASE WHEN jenis = 'ziyadah' AND tipe_input = 'per_ayat' THEN (ayat_sampai - ayat_dari + 1) ELSE 0 END) AS ziyadah_ayat,
        SUM(CASE WHEN jenis = 'ziyadah' AND tipe_input = 'per_halaman' THEN (halaman_sampai - halaman_dari + 1) ELSE 0 END) AS ziyadah_halaman,
        SUM(CASE WHEN jenis = 'murojaah' AND tipe_input = 'per_ayat' THEN (ayat_sampai - ayat_dari + 1) ELSE 0 END) AS murojaah_ayat,
        SUM(CASE WHEN jenis = 'murojaah' AND tipe_input = 'per_halaman' THEN (halaman_sampai - halaman_dari + 1) ELSE 0 END) AS murojaah_halaman,
        COUNT(DISTINCT DATE(tanggal, 'unixepoch')) AS hari_setoran
      FROM setoran_entry
      WHERE santri_id = ?1
        AND tanggal BETWEEN ?2 AND ?3
      ''',
      variables: [
        Variable.withString(santriId),
        Variable.withInt(dariTimestamp),
        Variable.withInt(sampaiTimestamp),
      ],
      readsFrom: {setoranEntry},
    );

    final row = await query.getSingle();
    return RekapSantri(
      ziyadahAyat: row.read<int?>('ziyadah_ayat') ?? 0,
      ziyadahHalaman: row.read<int?>('ziyadah_halaman') ?? 0,
      murojaahAyat: row.read<int?>('murojaah_ayat') ?? 0,
      murojaahHalaman: row.read<int?>('murojaah_halaman') ?? 0,
      hariSetoran: row.read<int?>('hari_setoran') ?? 0,
    );
  }

  /// Progres hafalan all-time (khusus ziyadah) — dipakai kartu "Progres
  /// Hafalan", terpisah dari toggle Mingguan/Bulanan karena progres
  /// hafalan itu akumulasi sepanjang waktu, bukan per-periode.
  ///
  /// [RekapProgresSantri.tipeDominan] diambil dari `tipe_input` dengan
  /// jumlah BARIS terbanyak (bukan jumlah ayat/halaman terbanyak) —
  /// mencerminkan mode pencatatan yang dipakai halaqoh ini, bukan
  /// sekadar mode mana yang kebetulan menghasilkan angka lebih besar.
  Future<RekapProgresSantri> rekapProgresSantri(String santriId) async {
    final query = customSelect(
      '''
      SELECT
        SUM(CASE WHEN tipe_input = 'per_ayat' THEN (ayat_sampai - ayat_dari + 1) ELSE 0 END) AS total_ayat,
        SUM(CASE WHEN tipe_input = 'per_halaman' THEN (halaman_sampai - halaman_dari + 1) ELSE 0 END) AS total_halaman,
        SUM(CASE WHEN tipe_input = 'per_ayat' THEN 1 ELSE 0 END) AS jumlah_baris_ayat,
        SUM(CASE WHEN tipe_input = 'per_halaman' THEN 1 ELSE 0 END) AS jumlah_baris_halaman
      FROM setoran_entry
      WHERE santri_id = ?1
        AND jenis = 'ziyadah'
      ''',
      variables: [Variable.withString(santriId)],
      readsFrom: {setoranEntry},
    );

    final row = await query.getSingle();
    final jumlahBarisAyat = row.read<int?>('jumlah_baris_ayat') ?? 0;
    final jumlahBarisHalaman = row.read<int?>('jumlah_baris_halaman') ?? 0;

    String? tipeDominan;
    if (jumlahBarisAyat == 0 && jumlahBarisHalaman == 0) {
      tipeDominan = null;
    } else if (jumlahBarisAyat >= jumlahBarisHalaman) {
      tipeDominan = 'per_ayat';
    } else {
      tipeDominan = 'per_halaman';
    }

    return RekapProgresSantri(
      totalAyat: row.read<int?>('total_ayat') ?? 0,
      totalHalaman: row.read<int?>('total_halaman') ?? 0,
      tipeDominan: tipeDominan,
    );
  }

  /// Timestamp setoran terakhir (ziyadah maupun murojaah) di satu halaqoh —
  /// dipakai HalaqohCard untuk label "Terakhir diisi" yang mencerminkan
  /// setoran sungguhan, bukan `halaqoh.updatedAt` (yang cuma berubah saat
  /// record halaqoh sendiri di-edit, mis. ganti nama). Stream (bukan
  /// Future) supaya kartu di Home ikut ter-update reaktif begitu ada
  /// setoran baru, sama seperti `jumlahSantri` yang juga di-stream.
  Stream<int?> streamLatestSetoranTimestamp(String halaqohId) {
    final query = customSelect(
      '''
      SELECT MAX(tanggal) AS terakhir
      FROM setoran_entry
      WHERE halaqoh_id = ?1
      ''',
      variables: [Variable.withString(halaqohId)],
      readsFrom: {setoranEntry},
    );
    return query.watchSingle().map((row) => row.read<int?>('terakhir'));
  }

  /// Cek apakah santri [santriId] sudah punya SetoranEntry (ziyadah
  /// atau murojaah) pada tanggal kalender [awalHari, akhirHari] — dipakai
  /// validasi silang saat menyimpan Kehadiran, supaya pencatat
  /// diperingatkan kalau tanggal yang sama sudah ada catatan setoran.
  Future<bool> adaSetoranPadaTanggal(
    String santriId,
    int awalHari,
    int akhirHari,
  ) async {
    final hasil =
        await (select(setoranEntry)..where(
              (t) =>
                  t.santriId.equals(santriId) &
                  t.tanggal.isBiggerOrEqualValue(awalHari) &
                  t.tanggal.isSmallerOrEqualValue(akhirHari),
            ))
            .get();
    return hasil.isNotEmpty;
  }
}