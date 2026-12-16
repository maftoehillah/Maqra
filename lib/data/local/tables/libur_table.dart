import 'package:drift/drift.dart';

// ignore: unused_import
import 'halaqoh_table.dart';
// ignore: unused_import
import 'santri_table.dart';

/// Satu baris = satu rentang libur, berlaku GLOBAL untuk seluruh
/// halaqoh (`santriId` NULL) atau PERSONAL untuk satu santri saja
/// (`santriId` diisi). Sengaja satu tabel, bukan dua (mis.
/// `LiburHalaqoh` + `LiburSantri`) — supaya query "apakah tanggal X
/// libur untuk santri Y" cukup satu WHERE
/// (`santri_id = Y OR santri_id IS NULL`), bukan union dua tabel di
/// setiap tempat yang butuh cek ini (form setoran, rekap, dsb).
///
/// Beda dengan [Kehadiran]: Kehadiran adalah FAKTA tentang satu
/// santri pada satu tanggal (dia izin/sakit/alpa, santri lain di
/// halaqoh yang sama tetap setor seperti biasa). Libur adalah
/// property JADWAL — menonaktifkan ekspektasi setoran pada rentang
/// tanggal tertentu, baik untuk satu santri (mis. sedang pulang
/// kampung) maupun seluruh halaqoh (mis. libur Jumat, libur hari
/// raya). Karena beda level ini, dipisah dari tabel Kehadiran, bukan
/// ditambah sebagai nilai ke-4 pada `Kehadiran.status` — kalau
/// digabung, setiap query rekap "berapa kali santri izin/sakit/alpa"
/// harus selalu ingat meng-exclude baris libur, padahal keduanya
/// secara alami menjawab pertanyaan yang berbeda.
class Libur extends Table {
  TextColumn get id => text()();

  /// FK ke halaqoh.id — libur selalu terikat satu halaqoh (bahkan
  /// untuk libur personal), supaya query rekap per-halaqoh yang sudah
  /// ada polanya (denormalisasi halaqoh_id, lihat catatan di
  /// SetoranEntry/Kehadiran) tetap konsisten dan tidak perlu join ke
  /// Santri untuk libur global.
  TextColumn get halaqohId => text()();

  /// NULL = libur global (seluruh halaqoh). Diisi = libur personal,
  /// hanya berlaku untuk santri ini.
  TextColumn get santriId => text().nullable()();

  /// 0 = RENTANG TANGGAL (default, perilaku asli tabel ini) — satu
  /// baris mewakili satu blok tanggal mulai—selesai yang eksplisit,
  /// mis. libur Idul Fitri atau santri pulang kampung.
  ///
  /// 1 = BERULANG MINGGUAN — satu baris mewakili SATU HARI dalam
  /// seminggu (lihat [hariDalamMinggu]) yang berulang terus selama
  /// aturan ini aktif, mis. "tiap Jumat libur" di pondok yang memang
  /// punya jadwal libur mingguan tetap. Sengaja satu kolom tipe pada
  /// tabel yang sama (bukan tabel terpisah `LiburMingguan`) — mengikuti
  /// pola nullable `santriId` di atas: satu tabel, makna berbeda lewat
  /// diskriminator, supaya seluruh query "apakah tanggal X libur"
  /// (LiburDao.adaLiburPadaTanggal dkk.) tetap cukup satu WHERE
  /// terhadap satu tabel, bukan union dua tabel.
  IntColumn get tipe => integer().withDefault(const Constant(0))();

  /// Hanya diisi kalau [tipe] = 1 (berulang mingguan). Nilai 1=Senin
  /// s.d. 7=Minggu — sama persis dengan konvensi `DateTime.weekday`
  /// bawaan Dart, supaya konversi tanggal→hari di layer DAO/repository
  /// tidak perlu tabel mapping sendiri. NULL kalau [tipe] = 0.
  IntColumn get hariDalamMinggu => integer().nullable()();

  /// Unix timestamp (detik) — awal hari pertama libur berlaku,
  /// inklusif. Untuk [tipe] = 0: awal rentang tanggal. Untuk
  /// [tipe] = 1: sejak kapan aturan mingguan ini mulai berlaku (mis.
  /// Jumat SEBELUM tanggal ini bukan libur, meski hari-nya cocok).
  IntColumn get tanggalMulai => integer()();

  /// Unix timestamp (detik), NULLABLE. Untuk [tipe] = 0: akhir hari
  /// terakhir libur, inklusif — WAJIB diisi (divalidasi di
  /// LiburRepository, bukan di skema, karena SQLite tidak punya NOT
  /// NULL bersyarat per-nilai kolom lain). Untuk libur satu hari, sama
  /// dengan tanggalMulai.
  ///
  /// Untuk [tipe] = 1: kapan aturan mingguan ini BERHENTI berlaku.
  /// NULL berarti TANPA BATAS — terus berulang sampai baris ini
  /// dihapus/diedit manual. Ini kebalikan dari [tipe] = 0 (yang
  /// tanggalSelesai-nya selalu punya nilai konkret): kasus paling
  /// umum untuk libur mingguan ("libur Jumat") memang tidak
  /// direncanakan berakhir, jadi NULL dipilih sebagai default form,
  /// bukan dipaksa isi tanggal yang belum tentu diketahui user.
  IntColumn get tanggalSelesai => integer().nullable()();

  /// Alasan/label libur (mis. "Libur Jumat", "Libur Idul Fitri",
  /// "Pulang kampung"). Tidak nullable — beda dengan Kehadiran.catatan
  /// yang opsional, label di sini yang ditampilkan di kalender/rekap
  /// sebagai pengganti baris kosong, jadi perlu selalu ada.
  TextColumn get label => text()();

  /// Unix timestamp
  IntColumn get createdAt => integer()();

  /// Unix timestamp — dasar resolve konflik saat merge
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (halaqoh_id) REFERENCES halaqoh(id) ON DELETE CASCADE',
    'FOREIGN KEY (santri_id) REFERENCES santri(id) ON DELETE CASCADE',
    // Direlaksasi dari `tanggal_selesai >= tanggal_mulai` (tanpa
    // IS NULL) — tipe=1 (mingguan) boleh punya tanggal_selesai NULL
    // (tanpa batas). Untuk tipe=0, tanggal_selesai tetap harus selalu
    // diisi (dijaga di LiburRepository) sehingga sisi kanan OR ini
    // efektif tidak pernah dipakai kecuali baris memang mingguan.
    'CHECK (tanggal_selesai IS NULL OR tanggal_selesai >= tanggal_mulai)',
    // tipe=0 (rentang) tidak boleh punya hari_dalam_minggu terisi;
    // tipe=1 (mingguan) WAJIB punya hari_dalam_minggu valid (1-7).
    // Mencegah baris "mingguan" yang lupa diisi harinya, atau baris
    // "rentang" yang menyimpan hari_dalam_minggu basi dari edit
    // sebelumnya.
    'CHECK ((tipe = 0 AND hari_dalam_minggu IS NULL) OR '
        '(tipe = 1 AND hari_dalam_minggu BETWEEN 1 AND 7))',
  ];
}
