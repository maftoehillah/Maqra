import 'package:drift/drift.dart';

import '../../local/daos/setoran_entry_dao.dart';
import '../../local/database.dart';
import '../../../services/quran_mapping_service.dart';
import '../../../utils/id_generator.dart';
import '../../../utils/mushaf_constants.dart';
import '../../../utils/timestamp.dart';
import '../repository_exceptions.dart';
import 'setoran_segmentasi.dart';

enum JenisSetoran { ziyadah, murojaah }

extension JenisSetoranValue on JenisSetoran {
  String get value => this == JenisSetoran.ziyadah ? 'ziyadah' : 'murojaah';
}

/// Satuan hitung — independen dari [CakupanSetoran] (lihat catatan
/// desain di SetoranEntry.cakupan / setoran_entry_table.dart untuk
/// kenapa keduanya dipisah).
enum TipeInputSetoran { perAyat, perHalaman }

extension TipeInputSetoranValue on TipeInputSetoran {
  String get value =>
      this == TipeInputSetoran.perAyat ? 'per_ayat' : 'per_halaman';
}

/// Cakupan — Surah tertentu atau Juz tertentu. Independen dari
/// [TipeInputSetoran] (satuan): kombinasi Surah+Halaman dan Juz+Ayat
/// sama validnya dengan Surah+Ayat dan Juz+Halaman.
enum CakupanSetoran { surah, juz }

extension CakupanSetoranValue on CakupanSetoran {
  String get value => this == CakupanSetoran.surah ? 'surah' : 'juz';
}

enum PenilaianSetoran { lancar, adaDiulang, perluDiulang }

extension PenilaianSetoranValue on PenilaianSetoran {
  String get value {
    switch (this) {
      case PenilaianSetoran.lancar:
        return 'lancar';
      case PenilaianSetoran.adaDiulang:
        return 'ada_diulang';
      case PenilaianSetoran.perluDiulang:
        return 'perlu_diulang';
    }
  }
}

/// Penulisan (bukan pembacaan/rekap) SetoranEntry — `catatSetoran()` dan
/// `hapusSetoran()`.
///
/// Diekstrak dari `setoran_repository.dart` (lihat Audit Menyeluruh —
/// Temuan 12: file itu sebelumnya menggabungkan penulisan setoran,
/// query rekap per-santri/halaqoh/terpilih, DAN helper segmentasi murni
/// dalam satu file 1156 baris). Class ini HANYA menangani tanggung
/// jawab (1) — validasi & penulisan setoran. Query rekap ada di
/// [SetoranRekapRepository], helper segmentasi murni (tidak butuh
/// akses DB) ada di [SetoranSegmentasi].
///
/// `SetoranRepository` (facade publik yang dipakai provider/screen)
/// menggabungkan class ini dengan [SetoranRekapRepository] — lihat
/// `setoran_repository.dart`. Pemecahan ini murni struktural, TIDAK
/// mengubah perilaku/API publik apa pun.
class SetoranWriteRepository {
  SetoranWriteRepository(this._db) : _setoranEntryDao = _db.setoranEntryDao;

  final AppDatabase _db;
  final SetoranEntryDao _setoranEntryDao;

  /// Catat setoran baru (Ziyadah atau Murojaah).
  ///
  /// Validasi mengikuti dua sumbu independen (lihat catatan desain di
  /// SetoranEntry.cakupan / setoran_entry_table.dart):
  /// - `cakupan` menentukan surah vs juz/juzSampai yang wajib diisi.
  /// - `tipeInput` menentukan ayatDari/ayatSampai vs halamanDari/
  ///   halamanSampai yang wajib diisi.
  ///
  /// Field yang tidak relevan terhadap kombinasi cakupan+tipeInput
  /// yang dipilih dipaksa NULL di sini (bukan sekadar diabaikan)
  /// supaya data tidak pernah dalam kondisi ambigu (mis. cakupan
  /// surah tapi juz ikut terisi).
  ///
  /// [penuh] relevan untuk SATUAN HALAMAN — baik cakupan Juz maupun
  /// Surah (lihat catatan desain lengkap di [SetoranEntry.penuh],
  /// digeneralisasi dari sebelumnya yang khusus Juz+Halaman) — DUA
  /// JALUR EKSPLISIT dan saling eksklusif:
  /// - **Penuh** ([penuh] == true): [halamanDari]/[halamanSampai] yang
  ///   DIKIRIM pemanggil DIABAIKAN — repository meng-OVERWRITE
  ///   keduanya dengan turunan DETERMINISTIK dari
  ///   [QuranMappingService.juzRangeBoundary] (cakupan Juz) atau
  ///   [QuranMappingService.surahRangeBoundary] (cakupan Surah).
  ///   Pencatat tidak perlu tahu/mengetik halaman sama sekali untuk
  ///   kasus ini — cukup pilih juz/surah dan centang "Penuh".
  ///   [quranMapping] WAJIB diberikan dan `isReady` untuk jalur ini
  ///   (lookup boundary tidak bisa dilewati dengan "tidak yakin ->
  ///   NULL" seperti derivasi tampilan lain di app ini, karena di
  ///   jalur Penuh nilai halaman itu SENDIRI yang mau ditulis ke
  ///   database, bukan sekadar info tambahan opsional) — lempar
  ///   [DomainConstraintException] kalau tidak tersedia. Untuk cakupan
  ///   Surah, batas dihitung dari [surah] (teks) yang di-resolve lewat
  ///   [MushafConstants.surahNoDariTeks] — lempar
  ///   [DomainConstraintException] kalau teks itu tidak cocok ke nomor
  ///   surah yang dikenal (tidak ada batas yang bisa dihitung).
  /// - **Sebagian** ([penuh] == false/null, default): [halamanDari]/
  ///   [halamanSampai] adalah INPUT SADAR pencatat sendiri, dipakai
  ///   APA ADANYA (tidak di-overwrite). Kalau [quranMapping] diberikan
  ///   dan `isReady`, repository MEMVALIDASI rentang itu berada di
  ///   dalam batas juz/surah yang dipilih (lewat
  ///   [QuranMappingService.isPageRangeInsideJuzRange] atau
  ///   [QuranMappingService.isPageRangeInsideSurahRange]) — lempar
  ///   [DomainConstraintException] kalau di luar batas. Kalau
  ///   [quranMapping] TIDAK diberikan/belum `isReady`, validasi ini
  ///   DILEWATI (fail-open, bukan fail-closed) — service lookup
  ///   read-only ini sengaja tidak pernah jadi syarat sah data (lihat
  ///   catatan desain [QuranMappingService]); pencatat tetap bisa
  ///   menyimpan setoran sebagian tanpa validasi silang kalau service
  ///   kebetulan belum siap (mis. race saat app baru start).
  ///
  /// Kombinasi satuan AYAT (Surah+Ayat maupun Juz+Ayat) mengabaikan
  /// [penuh] sepenuhnya (dipaksa NULL di database, sama seperti field
  /// tidak relevan lain) — "penuh"/"sebagian" tidak berarti apa-apa
  /// untuk satuan ayat.
  ///
  /// Mengembalikan `List<SetoranEntryData>` (BUKAN satu entri tunggal)
  /// — biasanya panjang 1, tapi jadi panjang 2 kalau rentang yang
  /// diketik pencatat wrap-around mushaf (mis. Juz "30 - 1") dan
  /// disegmentasi jadi 2 baris menaik tersendiri. Lihat catatan
  /// "SEGMENTASI WRAP-AROUND" di dalam method ini untuk alasan lengkap
  /// kenapa dipecah jadi beberapa baris alih-alih 1 baris dengan
  /// juzSampai < juz.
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
    final isSurah = cakupan == CakupanSetoran.surah;
    final isPerAyat = tipeInput == TipeInputSetoran.perAyat;
    // Satuan Halaman — syarat relevansi [penuh], berlaku untuk KEDUA
    // cakupan (Surah maupun Juz) — lihat dokumentasi method ini dan
    // [SetoranEntry.penuh] (digeneralisasi dari sebelumnya yang khusus
    // Juz+Halaman).
    final isPerHalaman = !isPerAyat;

    if (isSurah) {
      if (surah == null || surah.trim().isEmpty) {
        throw const DomainConstraintException(
          'Surah wajib diisi untuk cakupan Surah.',
        );
      }
    } else {
      if (juz == null) {
        throw const DomainConstraintException(
          'Juz wajib diisi untuk cakupan Juz.',
        );
      }
      // juzSampai opsional — kosong berarti setoran hanya mencakup 1
      // juz (juzSampai == juz). Diisi hanya kalau rentang lebih dari 1
      // juz, mis. "Juz 1 - 4".
      //
      // juzSampai < juz TIDAK ditolak di sini (beda dari versi
      // sebelumnya) — itu rentang WRAP-AROUND mushaf yang valid, mis.
      // "Juz 30 - 1" untuk santri yang mulai hafalan dari Juz 30/Juz
      // Amma lalu mundur ke Juz 1. Domain 1-30 tetap divalidasi
      // langsung di bawah ini sebelum dipakai — nilai di luar domain
      // (mis. "35 - 1") tetap ditolak, hanya arahnya (menaik vs wrap)
      // yang sekarang diterima keduanya. Lihat catatan lengkap
      // "SEGMENTASI WRAP-AROUND" di bawah method ini untuk bagaimana
      // rentang wrap ini kemudian dipecah jadi 2 baris menaik lewat
      // [MushafConstants.splitJuzWrap].
      if (juz < 1 || juz > MushafConstants.totalJuz) {
        throw DomainConstraintException(
          'Juz harus di antara 1 dan ${MushafConstants.totalJuz}.',
        );
      }
      if (juzSampai != null &&
          (juzSampai < 1 || juzSampai > MushafConstants.totalJuz)) {
        throw DomainConstraintException(
          'Juz harus di antara 1 dan ${MushafConstants.totalJuz}.',
        );
      }
    }

    if (isPerAyat) {
      if (ayatDari == null || ayatSampai == null) {
        throw const DomainConstraintException(
          'Ayat dari dan ayat sampai wajib diisi untuk satuan Per Ayat.',
        );
      }
      if (ayatSampai < ayatDari) {
        throw const DomainConstraintException(
          'Ayat sampai tidak boleh lebih kecil dari ayat dari.',
        );
      }
    } else {
      if (halamanDari == null || halamanSampai == null) {
        throw const DomainConstraintException(
          'Halaman dari dan halaman sampai wajib diisi untuk satuan Per '
          'Halaman.',
        );
      }
      // halamanSampai < halamanDari TIDAK ditolak di sini — sama alasan
      // dengan juzSampai < juz di atas: rentang wrap-around mushaf yang
      // valid (mis. halaman "600 - 10" karena Juz 30 mundur ke Juz 1),
      // relevan untuk jalur Sebagian (Penuh selalu overwrite dari
      // batas juz/surah, tidak pernah baca nilai mentah ini). Domain
      // 1-604 tetap divalidasi — TAPI HANYA untuk jalur Sebagian.
      //
      // Jalur Penuh ([penuh] == true) SENGAJA melewati validasi domain
      // ini: [halamanDari]/[halamanSampai] di jalur itu adalah nilai
      // mentah pemanggil yang akan DIABAIKAN sepenuhnya dan di-overwrite
      // dengan turunan deterministik dari juzRangeBoundary/
      // surahRangeBoundary (lihat blok jalur Penuh di bawah) — nilai
      // asalnya tidak pernah ditulis ke database, jadi menolaknya di
      // sini berdasarkan domain 1-604 hanya akan menghalangi UI yang
      // mengirim placeholder (mis. 0 atau 999) saat "Penuh" dicentang.
      // Field ini tetap WAJIB non-null di jalur Penuh (dicek di atas)
      // supaya sinyal "field ini relevan untuk kombinasi cakupan+
      // tipeInput ini" tetap konsisten — hanya validasi RENTANGnya yang
      // dilewati.
      if (penuh != true) {
        if (halamanDari < 1 || halamanDari > MushafConstants.totalHalaman) {
          throw DomainConstraintException(
            'Halaman harus di antara 1 dan ${MushafConstants.totalHalaman}.',
          );
        }
        if (halamanSampai < 1 ||
            halamanSampai > MushafConstants.totalHalaman) {
          throw DomainConstraintException(
            'Halaman harus di antara 1 dan ${MushafConstants.totalHalaman}.',
          );
        }
      }
    }

    if (mediaPath != null && mediaType == null) {
      throw const DomainConstraintException(
        'Jenis media (foto/video) wajib diisi kalau ada file media.',
      );
    }

    // SEGMENTASI WRAP-AROUND — satu panggilan catatSetoran() bisa
    // menghasilkan LEBIH DARI SATU baris SetoranEntry kalau rentang
    // yang diketik pencatat wrap-around mushaf (mis. Juz "30 - 1",
    // Surah "An-Naba - Al-Baqarah", atau Halaman Sebagian "600 - 10").
    // Alasan dipecah jadi baris terpisah (bukan satu baris dengan
    // juzSampai < juz disimpan apa adanya): SETIAP fungsi lain di app
    // ini (QuranMappingService.juzRangeBoundary/surahRangeBoundary/
    // pageRangeToInfo, rekap kertas, kartu Posisi Terakhir, dst)
    // mengasumsikan rentang selalu menaik (dari <= sampai) — mengubah
    // semua itu jadi wrap-aware adalah perubahan jauh lebih invasif
    // dan berisiko dibanding menyimpan 2 baris menaik yang MASING-
    // MASING valid untuk seluruh fungsi itu tanpa perubahan apa pun di
    // luar method ini. Dari sudut pandang wali/pencatat, "Juz 30 - 1"
    // di form tetap 1 input, hasilnya cuma tampil sebagai 2 baris
    // berurutan di rekap kertas (Juz 30, lalu Juz 1) pada tanggal yang
    // sama — bukan kehilangan makna aslinya.
    //
    // - Cakupan Juz: wrap dideteksi dari [juz]/[juzSampai], dipecah
    //   lewat [MushafConstants.splitJuzWrap]. Kalau satuan-nya Halaman
    //   Sebagian DAN halaman manual JUGA wrap sendiri (mis. Juz "30 -
    //   1" + Halaman "600 - 10"), kedua sisi dipecah BERSAMA per
    //   segmen (segmen 1 = Juz 30 + Hal 600-604, segmen 2 = Juz 1 +
    //   Hal 1-10) — bukan independen, supaya jumlah segmen Juz dan
    //   Halaman selalu sinkron 1:1. Kalau juz wrap tapi halaman TIDAK
    //   (mis. pencatat cuma kirim satu sisi halaman untuk seluruh
    //   rentang), halaman diulang apa adanya di tiap segmen — lihat
    //   [SetoranSegmentasi.segmenHalamanSebagian].
    // - Cakupan Surah: wrap dideteksi dari `surah` (teks) via
    //   [MushafConstants.surahNoDariTeks], dipecah lewat
    //   [MushafConstants.splitSurahWrap] jadi 2 TEKS surah terpisah
    //   (nama surah awal segmen "-" nama surah akhir segmen), lalu tiap
    //   segmen diproses lewat jalur Surah+Halaman yang sudah ada apa
    //   adanya (termasuk Penuh/Sebagian).
    // - Ayat TIDAK PERNAH wrap (lihat [_validateRangeInput] allowWrap:
    //   di form) — kombinasi Surah+Ayat maupun Juz+Ayat selalu 1
    //   segmen. Juz+Ayat KHUSUS: [juz]/[juzSampai] TETAP TIDAK dipecah
    //   sekalipun wrap (mis. "Juz 30 - 1" + Ayat) — beda dari Juz+
    //   Halaman, tidak ada info halaman untuk menentukan titik potong
    //   [ayatDari]/[ayatSampai] yang sesuai per segmen (satuan Ayat di
    //   sini generik per-juz, bukan per-surah — lihat catatan "Tidak
    //   ada info tambahan" di _buildQuranMappingPreview form), jadi
    //   memecah juz-nya saja akan menduplikasi ayatDari/ayatSampai
    //   yang SAMA ke 2 baris dan menggandakan total ayat yang salah.
    //   Kombinasi ini SENGAJA dibiarkan tersimpan sebagai satu baris
    //   apa adanya dengan juzSampai < juz (satu-satunya kombinasi yang
    //   masih menyimpan wrap mentah) — pencatat yang butuh breakdown
    //   akurat untuk kasus ini disarankan mencatat sebagai entri
    //   terpisah per juz.
    final segmenJuz = isSurah || juz == null || !isPerHalaman
        ? const <(int, int)>[(0, 0)] // placeholder, tidak dipakai
        : MushafConstants.splitJuzWrap(juz, juzSampai ?? juz);

    final segmenSurahTeks = !isSurah || surah == null
        ? const <String>[''] // placeholder, tidak dipakai (!isSurah)
        : SetoranSegmentasi.segmenTeksSurahWrap(surah);

    final jumlahSegmen = isSurah ? segmenSurahTeks.length : segmenJuz.length;

    // Halaman Sebagian manual — hanya relevan untuk isPerHalaman.
    // Dipecah SELARAS dengan segmen Juz/Surah di atas (lihat
    // dokumentasi blok ini) supaya tiap segmen dapat pasangan
    // halamanDari/halamanSampai yang benar, bukan rentang penuh
    // diulang di kedua segmen.
    final segmenHalamanSebagian =
        (isPerHalaman && halamanDari != null && halamanSampai != null)
        ? SetoranSegmentasi.segmenHalamanSebagian(
            halamanDari: halamanDari,
            halamanSampai: halamanSampai,
            jumlahSegmenCakupan: jumlahSegmen,
          )
        : List<(int, int)>.filled(jumlahSegmen, (0, 0));

    // SELURUH loop segmen di bawah ini dibungkus satu transaction —
    // wajib untuk kasus wrap-around (jumlahSegmen > 1, mis. "Juz 30 -
    // 1" yang dipecah jadi 2 baris, lihat dokumentasi "SEGMENTASI
    // WRAP-AROUND" di atas). Tanpa ini, kegagalan di tengah loop (app
    // force-close, exception tak terduga dari QuranMappingService pada
    // segmen kedua, dst) bisa menyisakan SEBAGIAN segmen sudah
    // ter-commit permanen ke database sementara sisanya tidak pernah
    // tercatat — satu input pencatat yang seharusnya jadi 2 baris utuh
    // malah tersimpan sebagai 1 baris saja, tanpa jejak apa pun bahwa
    // separuh datanya hilang. Pola ini sudah dipakai konsisten di
    // tempat lain untuk multi-step write yang harus atomik (lihat
    // SantriRepository.pindahkanSantri, HalaqohRepository.buatHalaqohBaru)
    // — method ini menyusulkan pola yang sama.
    return _db.transaction(() async {
      final hasil = <SetoranEntryData>[];
      final now = AppTimestamp.now();

      for (var segIdx = 0; segIdx < jumlahSegmen; segIdx++) {
        // Juz+Ayat TIDAK di-split (lihat catatan di atas [segmenJuz]) —
        // baca juz/juzSampai MENTAH apa adanya di sini alih-alih dari
        // [segmenJuz] (yang berisi placeholder (0,0) untuk kombinasi
        // ini), supaya wrap "Juz 30 - 1" + Ayat tetap tersimpan utuh
        // sebagai satu baris dengan juzSampai < juz.
        final segJuzDari = isSurah
            ? null
            : (isPerHalaman ? segmenJuz[segIdx].$1 : juz);
        final segJuzSampaiMentah = isSurah
            ? null
            : (isPerHalaman ? segmenJuz[segIdx].$2 : juzSampai);
        final segSurahTeks = isSurah ? segmenSurahTeks[segIdx] : null;
        final segHalamanDari = isPerHalaman
            ? segmenHalamanSebagian[segIdx].$1
            : null;
        final segHalamanSampai = isPerHalaman
            ? segmenHalamanSebagian[segIdx].$2
            : null;

        // Dua jalur eksplisit satuan Halaman (Penuh/Sebagian) — lihat
        // dokumentasi lengkap di atas method ini. Dihitung di sini (bukan
        // langsung dipakai dari parameter mentah) supaya nilai yang
        // benar-benar ditulis ke database ([halamanDariFinal]/
        // [halamanSampaiFinal]) SELALU sudah melalui jalur yang benar,
        // tidak mungkin tertukar antara input pencatat mentah dan hasil
        // derivasi. Cabang cakupan Juz vs Surah paralel persis satu sama
        // lain, cuma beda sumber boundary (juzRangeBoundary vs
        // surahRangeBoundary via resolve teks->nomor surah).
        var halamanDariFinal = segHalamanDari;
        var halamanSampaiFinal = segHalamanSampai;

        if (isPerHalaman && !isSurah) {
          final juzSampaiEfektif = segJuzSampaiMentah!;
          if (penuh == true) {
            // Jalur PENUH: halaman WAJIB turunan deterministik dari batas
            // resmi juz — input halaman mentah dari pemanggil diabaikan
            // sepenuhnya (bukan divalidasi, bukan digabung).
            if (quranMapping == null || !quranMapping.isReady) {
              throw const DomainConstraintException(
                "Tidak bisa menghitung batas halaman Juz Penuh — layanan "
                "pemetaan Qur'an belum siap. Coba lagi sesaat lagi.",
              );
            }
            final batas = quranMapping.juzRangeBoundary(
              segJuzDari!,
              juzSampaiEfektif,
            );
            halamanDariFinal = batas.firstPage;
            halamanSampaiFinal = batas.lastPage;
          } else {
            // Jalur SEBAGIAN (default): halaman APA ADANYA dari pencatat,
            // divalidasi berada di dalam batas juz — tapi validasi ini
            // fail-open kalau service belum siap (lihat dokumentasi
            // method ini soal kenapa TIDAK fail-closed di sini).
            //
            // segHalamanSampai < segHalamanDari di TITIK INI (setelah
            // lolos [SetoranSegmentasi.segmenHalamanSebagian]) berarti
            // halaman-nya BUKAN bagian dari wrap yang valid — kalau
            // memang wrap valid, [SetoranSegmentasi.segmenHalamanSebagian]
            // sudah memecahnya jadi 2 segmen menaik lebih dulu (lihat
            // dokumentasi fungsi itu), jadi segmen yang sampai ke sini
            // dengan sampai < dari pasti salah input murni (mis.
            // "Halaman 5-2" untuk Juz 1 tunggal, tidak wrap sama
            // sekali) — ditolak eksplisit di sini, TIDAK dibiarkan
            // lolos ke isPageRangeInsideJuzRange (yang basisnya
            // >=/<= independen, bisa salah meloloskan rentang
            // terbalik yang kebetulan sama-sama di dalam batas juz).
            if (segHalamanSampai != null &&
                segHalamanDari != null &&
                segHalamanSampai < segHalamanDari) {
              throw const DomainConstraintException(
                'Halaman sampai tidak boleh lebih kecil dari halaman dari.',
              );
            }
            if (quranMapping != null &&
                quranMapping.isReady &&
                segHalamanDari != null &&
                segHalamanSampai != null) {
              final dalamBatas = quranMapping.isPageRangeInsideJuzRange(
                segHalamanDari,
                segHalamanSampai,
                segJuzDari!,
                juzSampaiEfektif,
              );
              if (!dalamBatas) {
                final batas = quranMapping.juzRangeBoundary(
                  segJuzDari,
                  juzSampaiEfektif,
                );
                throw DomainConstraintException(
                  'Halaman $segHalamanDari-$segHalamanSampai di luar batas '
                  '${SetoranSegmentasi.labelJuzUntukPesan(segJuzDari, juzSampaiEfektif)} '
                  '(hal. ${batas.firstPage}-${batas.lastPage}).',
                );
              }
            }
          }
        } else if (isPerHalaman && isSurah) {
          // Cabang PARALEL untuk cakupan Surah — sama logika persis dengan
          // cabang Juz di atas, cuma sumber boundary dari resolve teks
          // `surah` ke nomor lewat MushafConstants.surahNoDariTeks
          // (SATU-SATUNYA sumber kebenaran yang sama dipakai autocomplete
          // form dan migrasi v10->v11, lihat catatan desain
          // SetoranEntry.surahNoDari) alih-alih juz mentah.
          final (surahNoDariSeg, surahNoSampaiSeg) =
              MushafConstants.surahNoDariTeks(segSurahTeks!);
          if (penuh == true) {
            if (quranMapping == null || !quranMapping.isReady) {
              throw const DomainConstraintException(
                "Tidak bisa menghitung batas halaman Surah Penuh — layanan "
                "pemetaan Qur'an belum siap. Coba lagi sesaat lagi.",
              );
            }
            if (surahNoDariSeg == null) {
              throw DomainConstraintException(
                'Nama surah "$segSurahTeks" tidak dikenali — tidak bisa '
                'menghitung batas halaman penuh. Periksa ejaan atau pilih '
                'dari saran autocomplete.',
              );
            }
            final batas = quranMapping.surahRangeBoundary(
              surahNoDariSeg,
              surahNoSampaiSeg ?? surahNoDariSeg,
            );
            halamanDariFinal = batas.firstPage;
            halamanSampaiFinal = batas.lastPage;
          } else {
            // Jalur SEBAGIAN (default): sama pola fail-open dengan cabang
            // Juz — validasi silang dilewati (bukan ditolak) kalau surah
            // tidak dikenali/service belum siap, karena field `surah`
            // (teks bebas) TETAP sumber kebenaran utama, bukan bergantung
            // ke lookup ini (lihat catatan desain QuranMappingService).
            if (quranMapping != null &&
                quranMapping.isReady &&
                surahNoDariSeg != null &&
                segHalamanDari != null &&
                segHalamanSampai != null) {
              final surahNoSampaiEfektif = surahNoSampaiSeg ?? surahNoDariSeg;
              final dalamBatas = quranMapping.isPageRangeInsideSurahRange(
                segHalamanDari,
                segHalamanSampai,
                surahNoDariSeg,
                surahNoSampaiEfektif,
              );
              if (!dalamBatas) {
                final batas = quranMapping.surahRangeBoundary(
                  surahNoDariSeg,
                  surahNoSampaiEfektif,
                );
                throw DomainConstraintException(
                  'Halaman $segHalamanDari-$segHalamanSampai di luar batas '
                  'surah "$segSurahTeks" (hal. ${batas.firstPage}-'
                  '${batas.lastPage}).',
                );
              }
            }
          }
        }

        final id = IdGenerator.newId();

        // surahNoDari/surahNoSampai — derivasi NUMERIK dari `surah` (teks
        // bebas), murni pelengkap untuk query/rekap (lihat catatan desain
        // lengkap di SetoranEntry.surahNoDari). Prinsip "tidak yakin ->
        // NULL" yang sama dipakai migrasi v10->v11 berlaku di sini juga —
        // kalau ejaan `surah` tidak cocok persis (setelah normalisasi)
        // dengan MushafConstants.namaSurah, kedua kolom ini dibiarkan NULL
        // alih-alih menebak. `surah` (teks) TETAP tersimpan apa adanya
        // terlepas dari hasil lookup ini — bukan diganti/divalidasi ulang.
        var (surahNoDari, surahNoSampai) = isSurah && segSurahTeks != null
            ? MushafConstants.surahNoDariTeks(segSurahTeks)
            : (null, null);

        // Backfill lintas-sumbu — berlaku untuk SEMUA kombinasi satuan
        // Halaman (Surah+Halaman maupun Juz+Halaman) dan kombinasi
        // Surah+Ayat, digeneralisasi dari sebelumnya yang cuma 2 kombinasi
        // (dulu Quick/Precise) karena form sekarang mendukung 4 kombinasi
        // penuh (lihat keputusan desain simplifikasi form — toggle Cakupan
        // dan Satuan independen, bukan satu toggle Mode Input gabungan).
        // Kombinasi Juz+Ayat TETAP TIDAK mendapat backfill (sama seperti
        // sebelumnya) — ayat generik dalam satu juz tidak cukup menentukan
        // surah mana (satu juz bisa berisi beberapa surah), jadi tidak ada
        // lookup akurat yang bisa dihitung tanpa field surah yang memang
        // tidak diisi pencatat untuk kombinasi ini.
        //
        // Fail-open KONSISTEN dengan pola validasi Sebagian di atas: kalau
        // [quranMapping] tidak diberikan/belum isReady, field pelengkap ini
        // dibiarkan NULL (TIDAK throw) — service lookup read-only ini tidak
        // pernah jadi syarat sah data, sama seperti prinsip yang sudah
        // didokumentasikan di [QuranMappingService].
        //
        // Field pelengkap yang di-backfill di jalur ini menjadi CACHE/QUERY
        // FIELD, bukan source of truth baru — source of truth kombinasi
        // satuan Halaman tetap juz-atau-surah/halaman (apa yang ditulis
        // pencatat), source of truth kombinasi Surah+Ayat tetap surah/ayat.
        // Lihat catatan "dua jalur eksplisit" di dokumentasi method ini.
        String? surahBackfill;
        int? ayatDariBackfill;
        int? ayatSampaiBackfill;
        var juzBackfill = segJuzDari;
        var juzSampaiBackfill =
            (segJuzSampaiMentah != null && segJuzSampaiMentah != segJuzDari)
            ? segJuzSampaiMentah
            : null;
        var halamanDariBackfillPresisi = segHalamanDari;
        var halamanSampaiBackfillPresisi = segHalamanSampai;

        if (quranMapping != null && quranMapping.isReady) {
          if (isPerHalaman) {
            // Satuan Halaman (cakupan Surah ATAU Juz): halaman (sudah
            // final — Penuh atau Sebagian) adalah source of truth, derivasi
            // surah/ayat murni tampilan/cache. Berlaku sama untuk kedua
            // cakupan karena keduanya sama-sama berakhir sebagai
            // halamanDariFinal/halamanSampaiFinal yang sudah pasti terisi
            // di titik ini (lolos validasi wajib-diisi di atas).
            final range = quranMapping.pageRangeToInfo(
              halamanDariFinal!,
              halamanSampaiFinal!,
            );
            surahBackfill = QuranMappingService.formatSurahAyat(range);
            (surahNoDari, surahNoSampai) = (range.surahAwal, range.surahAkhir);
            ayatDariBackfill = range.ayahAwal;
            ayatSampaiBackfill = range.ayahAkhir;
            // Untuk cakupan Surah, juz/juzSampai bukan input pencatat (NULL
            // dipaksa di bawah untuk field itu) — backfill juz turunan
            // dipakai sebagai cache tampilan sama seperti surah/ayat di
            // cakupan Juz.
            if (isSurah) {
              juzBackfill = range.juzAwal;
              juzSampaiBackfill = range.juzAkhir == range.juzAwal
                  ? null
                  : range.juzAkhir;
            }
          } else if (isSurah && isPerAyat) {
            // Jalur Surah+Ayat: surah/ayat adalah source of truth, derivasi
            // halaman/juz murni tampilan/cache. Hanya berlaku kalau `surah`
            // (teks) memang cocok persis ke satu surah tunggal (surahNoDari
            // != null tanpa rentang) — sejalan dengan prinsip "tidak yakin ->
            // NULL": rentang lintas-surah manual ambigu untuk dipetakan
            // balik ke satu halaman/juz tunggal, jadi backfill dilewati
            // untuk kasus itu. Tidak ada wrap di sini (jumlahSegmen == 1
            // untuk Surah+Ayat, lihat dokumentasi blok segmentasi).
            if (surahNoDari != null && surahNoSampai == null) {
              final hasil2 = quranMapping.halamanDariRentangSurahAyat(
                surahDari: surahNoDari,
                ayahDari: ayatDari!,
                surahSampai: surahNoDari,
                ayahSampai: ayatSampai!,
              );
              if (hasil2 != null) {
                juzBackfill = hasil2.juzAwal;
                juzSampaiBackfill = hasil2.juzAkhir == hasil2.juzAwal
                    ? null
                    : hasil2.juzAkhir;
                halamanDariBackfillPresisi = hasil2.halamanAwal;
                halamanSampaiBackfillPresisi = hasil2.halamanAkhir;
              }
            }
          }
        }

        await _setoranEntryDao.insertSetoran(
          SetoranEntryCompanion.insert(
            id: id,
            santriId: santriId,
            halaqohId: halaqohId,
            dicatatOlehPencatatId: dicatatOlehPencatatId,
            jenis: jenis.value,
            tipeInput: tipeInput.value,
            cakupan: Value(cakupan.value),
            surah: Value(isSurah ? segSurahTeks : surahBackfill),
            surahNoDari: Value(isSurah || isPerHalaman ? surahNoDari : null),
            surahNoSampai: Value(
              isSurah || isPerHalaman ? surahNoSampai : null,
            ),
            ayatDari: Value(isPerAyat ? ayatDari : ayatDariBackfill),
            ayatSampai: Value(isPerAyat ? ayatSampai : ayatSampaiBackfill),
            juz: Value(isSurah ? juzBackfill : segJuzDari),
            juzSampai: Value(isSurah ? juzSampaiBackfill : segJuzSampaiMentah),
            // penuh relevan utk satuan Halaman pada KEDUA cakupan (lihat
            // dokumentasi method ini) — dulu cuma isJuzHalaman, sekarang
            // isPerHalaman (mencakup Surah+Halaman juga).
            penuh: Value(isPerHalaman ? (penuh ?? false) : null),
            halamanDari: Value(
              isPerAyat ? halamanDariBackfillPresisi : halamanDariFinal,
            ),
            halamanSampai: Value(
              isPerAyat ? halamanSampaiBackfillPresisi : halamanSampaiFinal,
            ),
            penilaian: penilaian.value,
            catatan: Value(catatan),
            tanggal: AppTimestamp.fromDateTime(tanggal),
            mediaPath: Value(mediaPath),
            mediaType: Value(mediaType),
            createdAt: now,
            updatedAt: now,
          ),
        );
        final created = await (_db.select(
          _db.setoranEntry,
        )..where((t) => t.id.equals(id))).getSingleOrNull();
        if (created == null) {
          throw const RecordNotFoundException(
            'Setoran gagal disimpan, silakan coba lagi.',
          );
        }
        hasil.add(created);
      }

      return hasil;
    });
  }

  Future<void> hapusSetoran(String id) => _setoranEntryDao.deleteSetoran(id);
}
