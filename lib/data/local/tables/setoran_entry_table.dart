import 'package:drift/drift.dart';

// ignore: unused_import
import 'halaqoh_table.dart';
// ignore: unused_import
import 'pencatat_table.dart';
// ignore: unused_import
import 'santri_table.dart';

/// Tabel inti — satu baris = satu catatan ziyadah/murojaah.
///
/// Catatan desain: DUA sumbu independen menentukan field mana yang
/// terisi —
/// - `cakupan` ('surah'/'juz'): 'surah' mengisi [surah], 'juz' mengisi
///   [juz]/[juzSampai].
/// - `tipeInput` ('per_ayat'/'per_halaman'): 'per_ayat' mengisi
///   [ayatDari]/[ayatSampai], 'per_halaman' mengisi [halamanDari]/
///   [halamanSampai].
///
/// Keduanya independen sehingga ada 4 kombinasi valid (Surah+Ayat,
/// Surah+Halaman, Juz+Ayat, Juz+Halaman) — sebelum `cakupan`
/// ditambahkan, hanya `tipeInput` yang ada dan ia merangkap kedua
/// keputusan sekaligus (per_ayat berarti otomatis Surah, per_halaman
/// berarti otomatis Juz), sehingga cuma 2 dari 4 kombinasi ini yang
/// bisa dicatat. Field yang tidak relevan terhadap kombinasi
/// cakupan+tipeInput yang dipilih dibiarkan NULL — trade-off sederhana
/// dibanding pisah jadi banyak tabel; untuk skala data per santri ini
/// tidak masalah performa dan bikin query rekap jauh lebih simpel
/// (tidak perlu UNION antar tabel).
class SetoranEntry extends Table {
  TextColumn get id => text()();

  TextColumn get santriId => text()();

  /// Denormalisasi sengaja — mempercepat query rekap per halaqoh tanpa join.
  TextColumn get halaqohId => text()();

  TextColumn get dicatatOlehPencatatId => text()();

  /// 'ziyadah' atau 'murojaah'
  TextColumn get jenis => text().customConstraint(
    "NOT NULL CHECK (jenis IN ('ziyadah', 'murojaah'))",
  )();

  /// 'per_ayat' atau 'per_halaman' — SATUAN hitung yang dipakai
  /// (menentukan apakah ayatDari/ayatSampai atau halamanDari/
  /// halamanSampai yang terisi). Sejak kolom [cakupan] ditambahkan,
  /// `tipeInput` TIDAK LAGI merangkap penanda "Surah vs Juz" — itu
  /// murni tanggung jawab [cakupan] sekarang, supaya satuan (ayat/
  /// halaman) dan cakupan (surah/juz) bisa independen 4 kombinasi:
  /// Surah+Ayat, Surah+Halaman, Juz+Ayat, Juz+Halaman. Lihat catatan
  /// desain di [cakupan] untuk kenapa perubahan ini dibuat.
  TextColumn get tipeInput => text().customConstraint(
    "NOT NULL CHECK (tipe_input IN ('per_ayat', 'per_halaman'))",
  )();

  /// 'surah' atau 'juz' — CAKUPAN yang dipakai (menentukan apakah
  /// [surah] atau [juz]/[juzSampai] yang terisi), independen dari
  /// [tipeInput] (satuan). Ditambahkan supaya pencatat bisa memilih
  /// "Surah + Halaman" atau "Juz + Ayat" (dulu mustahil — versi lama
  /// mengunci Surah selalu dengan Ayat dan Juz selalu dengan Halaman
  /// lewat satu flag `tipeInput` yang merangkap dua keputusan
  /// sekaligus). Kolom baru ini nullable murni untuk kompatibilitas
  /// migrasi (SQLite tidak bisa ADD COLUMN NOT NULL tanpa DEFAULT pada
  /// tabel berisi data) — lihat migrasi v9->v10 di database.dart yang
  /// membackfill semua baris lama dari `tipeInput` sebelum kolom ini
  /// dipakai aplikasi, jadi secara PRAKTIK kolom ini selalu terisi
  /// begitu baris keluar dari `catatSetoran` (SetoranRepository
  /// memvalidasi `cakupan` wajib ada sebelum insert).
  TextColumn get cakupan => text()
      .nullable()
      .customConstraint(
        "CHECK (cakupan IS NULL OR cakupan IN ('surah', 'juz'))",
      )();

  /// Diisi kalau cakupan = 'surah'. Teks BEBAS (bukan enum/FK) —
  /// tetap SATU-SATUNYA sumber kebenaran untuk cakupan surah (lihat
  /// [surahNoDari]/[surahNoSampai] di bawah untuk kenapa dua kolom
  /// baru itu TIDAK menggantikan field ini).
  TextColumn get surah => text().nullable()();

  /// Nomor surah (1-114, urutan mushaf) PELENGKAP dari [surah] —
  /// ditambahkan migrasi v10->v11 supaya rekap/statistik per-surah
  /// bisa query angka alih-alih parsing teks bebas yang rawan variasi
  /// ejaan ("Al-An'am" vs "Al An'am" vs "Al Anam", lihat audit mapping
  /// Qur'an). Backfill dari [surah] via normalisasi deterministik
  /// (lihat migrasi v10->v11 di database.dart) — kalau tidak ada
  /// kecocokan persis setelah normalisasi, dibiarkan NULL (lebih baik
  /// data kurang lengkap daripada nomor surah salah yang mencemari
  /// rekap).
  ///
  /// SENGAJA nullable dan BUKAN sumber kebenaran baru — [surah] (teks)
  /// tetap yang ditulis/dibaca form (`_SurahAutocompleteField`), field
  /// ini murni derivasi untuk query/lookup yang butuh angka. Karena
  /// [surah] bisa berisi RENTANG dalam satu teks ("Al-Baqarah -
  /// Ali 'Imran" — lihat `_SurahAutocompleteField` di
  /// form_setoran_screen.dart), disimpan sebagai DUA kolom
  /// (surahNoDari/surahNoSampai) mengikuti pola [juz]/[juzSampai] di
  /// bawah — bukan satu kolom `surahNo` yang tidak bisa merepresentasikan
  /// rentang lintas-surah.
  IntColumn get surahNoDari => integer().nullable()();

  /// Nomor surah akhir kalau [surah] berisi rentang lintas-surah
  /// (mis. "Al-Anfal - At-Taubah" -> surahNoDari=8, surahNoSampai=9).
  /// NULL kalau [surah] cuma satu surah (TIDAK di-duplikasi dari
  /// [surahNoDari] — pola sama dengan [juzSampai]: null berarti "sama
  /// dengan *Dari", cek eksplisit di kode pemakai, lihat [_formatJuz]
  /// di rekap_kertas.dart sebagai contoh pola null-check yang sama).
  IntColumn get surahNoSampai => integer().nullable()();

  /// Diisi kalau tipeInput = 'per_ayat'
  IntColumn get ayatDari => integer().nullable()();
  IntColumn get ayatSampai => integer().nullable()();

  /// Diisi kalau cakupan = 'juz'. `juz` berfungsi sebagai "Juz Dari"
  /// — kalau setoran mencakup rentang juz (mis. "1 - 4"), `juzSampai`
  /// diisi juz akhir; kalau cuma satu juz, `juzSampai` dibiarkan NULL.
  /// Pola ini sengaja dibuat konsisten dengan halamanDari/halamanSampai
  /// di bawah, bukan disimpan sebagai teks bebas ("1 - 4") — supaya
  /// tetap query-able sebagai angka untuk rekap/laporan.
  ///
  /// Lihat juga [penuh] — menandai apakah rentang juz ini dicatat
  /// secara PENUH atau SEBAGIAN.
  IntColumn get juz => integer().nullable()();
  IntColumn get juzSampai => integer().nullable()();

  /// Diisi kalau tipeInput = 'per_halaman' (satuan Halaman), berlaku
  /// untuk KEDUA cakupan (Surah maupun Juz) — digeneralisasi dari
  /// sebelumnya yang khusus cakupan='juz' saja, supaya kombinasi
  /// Surah+Halaman juga bisa menandai "surah ini sudah dicatat penuh
  /// satu surah" tanpa pencatat perlu tahu/mengetik batas halamannya
  /// sendiri.
  ///
  /// True kalau setoran mencakup juz/rentang juz ([juz]-[juzSampai])
  /// ATAU surah/rentang surah ([surah]) SECARA PENUH —
  /// [halamanDari]/[halamanSampai] dalam kasus ini adalah TURUNAN
  /// DETERMINISTIK dari batas resmi (lihat
  /// QuranMappingService.juzRangeBoundary untuk cakupan Juz,
  /// QuranMappingService.surahRangeBoundary untuk cakupan Surah), bukan
  /// input manual. False kalau SEBAGIAN — [halamanDari]/[halamanSampai]
  /// adalah INPUT SADAR pencatat, divalidasi berada di dalam batas
  /// juz/surah terkait (lihat SetoranRepository.catatSetoran, langkah
  /// validasi repository).
  ///
  /// SENGAJA tidak ada auto-konversi antara true/false berdasarkan
  /// kebetulan halaman sama dengan batas juz/surah — field ini
  /// merepresentasikan NIAT pencatat (dia secara eksplisit centang
  /// "penuh" atau tidak), bukan hasil inferensi dari rentang halaman.
  /// Kalau pencatat pilih "sebagian" tapi kebetulan mengisi halaman
  /// yang persis sama dengan batas penuh, field ini TETAP false — itu
  /// keputusan desain sadar, bukan bug.
  ///
  /// Nullable secara SKEMA untuk kompatibilitas migrasi (SQLite ADD
  /// COLUMN pada tabel berisi data), tapi SECARA PRAKTIK selalu terisi
  /// begitu baris keluar dari `catatSetoran` untuk satuan Halaman
  /// (lihat pola yang sama seperti [cakupan], yang juga nullable di
  /// skema tapi wajib diisi lewat repository).
  ///
  /// Tidak relevan (biarkan NULL) kalau tipeInput != 'per_halaman'
  /// (satuan Ayat) — "penuh"/"sebagian" tidak berarti apa-apa untuk
  /// satuan ayat, terlepas dari cakupannya.
  BoolColumn get penuh => boolean().nullable()();

  /// Diisi kalau tipeInput = 'per_halaman'
  IntColumn get halamanDari => integer().nullable()();
  IntColumn get halamanSampai => integer().nullable()();

  /// 'lancar', 'ada_diulang', 'perlu_diulang'
  TextColumn get penilaian => text().customConstraint(
    "NOT NULL CHECK (penilaian IN ('lancar', 'ada_diulang', 'perlu_diulang'))",
  )();

  /// Catatan tambahan bebas
  TextColumn get catatan => text().nullable()();

  /// Unix timestamp tanggal setoran (bisa beda dari createdAt kalau
  /// input telat)
  IntColumn get tanggal => integer()();

  /// Path lokal file foto/video
  TextColumn get mediaPath => text().nullable()();

  /// 'foto' atau 'video'
  TextColumn get mediaType => text().nullable().customConstraint(
    "CHECK (media_type IS NULL OR media_type IN ('foto', 'video'))",
  )();

  /// Unix timestamp
  IntColumn get createdAt => integer()();

  /// Unix timestamp — dasar resolve konflik saat merge
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (santri_id) REFERENCES santri(id) ON DELETE CASCADE',
    'FOREIGN KEY (halaqoh_id) REFERENCES halaqoh(id) ON DELETE CASCADE',
    'FOREIGN KEY (dicatat_oleh_pencatat_id) REFERENCES pencatat(id) ON DELETE RESTRICT',
  ];
}