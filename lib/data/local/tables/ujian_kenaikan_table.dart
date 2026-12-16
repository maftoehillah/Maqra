import 'package:drift/drift.dart';

// ignore: unused_import
import 'halaqoh_table.dart';
// ignore: unused_import
import 'pencatat_table.dart';
// ignore: unused_import
import 'santri_table.dart';

/// Satu baris = satu PERCOBAAN ujian kenaikan hafalan (mis. tasmi', tanya
/// jawab, atau metode lain — beda pondok/ustadz beda kebiasaan). Sengaja
/// dipisah dari [SetoranEntry] karena ini bukan setoran hafalan harian,
/// tapi validasi kelulusan sebelum santri boleh lanjut ke cakupan hafalan
/// berikutnya (mis. naik juz).
///
/// Desain ini sepenuhnya MANUAL — app tidak punya aturan otomatis kapan
/// tes "seharusnya" terjadi (beda pondok beda metode: ada yang wajib tiap
/// juz, ada yang cuma titik tertentu). Pencatat sendiri yang menentukan
/// kapan mencatat percobaan ujian. Lihat juga catatan di [cakupan] kenapa
/// itu teks bebas, bukan `int juz`.
///
/// Satu santri bisa punya banyak baris untuk cakupan yang "sama" (mis.
/// beberapa kali tes Juz 5 sampai akhirnya lulus) — ini sengaja disimpan
/// sebagai HISTORI percobaan, bukan ditimpa, supaya pencatat yang lupa
/// status santri bisa melihat riwayat lengkap percobaan sebelumnya.
class UjianKenaikan extends Table {
  TextColumn get id => text()();

  TextColumn get santriId => text()();

  /// Denormalisasi sengaja — sama seperti SetoranEntry.halaqohId dan
  /// Kehadiran.halaqohId, mempercepat query per halaqoh tanpa join.
  TextColumn get halaqohId => text()();

  /// Cakupan yang diuji — TEKS BEBAS ("Juz 5", "Al-Mulk", "Ayat 1-100
  /// Al-Baqarah", dst). Sengaja tidak distrukturkan jadi `int juz`
  /// karena cakupan tes bervariasi antar metode pondok: ada yang per
  /// juz, ada yang per surah, ada yang per rentang ayat. Memaksakan
  /// satu struktur numerik akan salah merepresentasikan cakupan yang
  /// sebenarnya diuji pencatat.
  TextColumn get cakupan => text()();

  /// Jenis tes — TEKS BEBAS ("Tasmi'", "Tanya Jawab", dst), pencatat
  /// ketik sendiri tanpa daftar baku, karena jenis tes juga bervariasi
  /// antar pondok/ustadz.
  TextColumn get jenisTes => text()();

  /// 'lulus' atau 'tidak_lulus'
  TextColumn get hasil => text().customConstraint(
    "NOT NULL CHECK (hasil IN ('lulus', 'tidak_lulus'))",
  )();

  /// Catatan tambahan, opsional (mis. alasan tidak lulus, evaluasi
  /// ustadz).
  TextColumn get catatan => text().nullable()();

  /// Unix timestamp (detik) — tanggal ujian dilaksanakan.
  IntColumn get tanggal => integer()();

  TextColumn get dicatatOlehPencatatId => text()();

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
    'FOREIGN KEY (dicatat_oleh_pencatat_id) REFERENCES pencatat(id) '
        'ON DELETE RESTRICT',
  ];
}
