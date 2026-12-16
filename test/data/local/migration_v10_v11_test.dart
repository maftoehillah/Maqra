import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';

import '../../helpers/test_database.dart';

/// Test migrasi v10 -> v11 (backfill `surah_no_dari`/`surah_no_sampai`
/// di `setoran_entry`) lewat jalur migrasi SUNGGUHAN
/// ([AppDatabase.migration] `onUpgrade`), BUKAN reimplementasi manual
/// logika backfill di file test ini — sandbox CI tidak punya Dart SDK
/// untuk men-generate schema snapshot v10 asli lewat `drift_dev`
/// (`GeneratedSchema`/`SchemaVersion` yang biasa dipakai `drift`'s
/// `verifySelf`/`schemaTest`), jadi pendekatan yang dipakai di sini:
///
/// 1. Buka `AppDatabase` in-memory pada schema TERBARU (v11) sekali,
///    lalu ambil definisi `CREATE TABLE setoran_entry` yang BENAR-BENAR
///    dihasilkan drift dari `sqlite_master` (bukan ditulis ulang manual
///    dari ingatan) — satu-satunya bagian yang diedit manual adalah
///    membuang klausa 2 kolom baru (`surah_no_dari`/`surah_no_sampai`)
///    dari string itu untuk mendapatkan bentuk v10-nya.
/// 2. Definisi 6 tabel LAIN (halaqoh/pencatat/santri/kehadiran/
///    ujian_kenaikan/backup_log) yang MEMANG tidak berubah sejak
///    sebelum v9 disalin APA ADANYA dari `sqlite_master` v11 tanpa
///    modifikasi. `libur` DIKECUALIKAN dari salinan apa-adanya ini —
///    tabel itu berubah di migrasi v14->v15 (kolom `tipe`/
///    `hari_dalam_minggu` ditambahkan), jadi definisi v11-nya juga
///    perlu di-strip seperti `setoran_entry`/`backup_log` di bawah,
///    lihat blok `if (name == 'libur')`.
/// 3. Definisi ini di-replay ke koneksi in-memory KEDUA yang masih
///    kosong, `PRAGMA user_version` diset ke 10, lalu data lama
///    (baris `setoran_entry` tanpa kolom surah_no_dari/surah_no_sampai)
///    disisipkan lewat SQL mentah.
/// 4. Koneksi itu dibuka lewat `AppDatabase.forTesting(...)` —
///    drift membaca `user_version` = 10, membandingkan dengan
///    `schemaVersion` (11) yang dideklarasikan `AppDatabase`, lalu
///    MEMANGGIL `onUpgrade(m, 10, 11)` YANG SESUNGGUHNYA dari
///    database.dart (bukan salinan/reimplementasi test). Baris
///    `if (from < 11) { ... }` di sanalah yang benar-benar
///    menjalankan `MushafConstants.surahNoDariTeks` dan menulis hasil
///    backfill — persis kode produksi.
///
/// Assertion di bawah membaca ULANG isi tabel via repository/DAO
/// (`db.select(db.setoranEntry)`), bukan menghitung ulang nilai yang
/// diharapkan lewat panggilan `MushafConstants` di file test —
/// nilai harapan ditulis eksplisit sebagai literal angka supaya test
/// ini benar-benar independen dari (dan bisa menangkap regresi pada)
/// migrasi maupun `MushafConstants.surahNoDariTeks` itu sendiri.
void main() {
  /// Buang klausa kolom bernama [columnName] dari string `CREATE TABLE`
  /// [sql] — melacak KEDALAMAN kurung secara eksplisit (bukan regex
  /// `[^,)]*` yang naif), supaya aman untuk klausa kolom yang punya
  /// kurung bersarang (mis. kolom boolean di project ini digenerate
  /// drift sebagai `... CHECK ("penuh" IN (0, 1))` — DUA level kurung.
  /// Regex `[^,)]*` akan berhenti di kurung tutup PERTAMA yang ditemui,
  /// jauh sebelum akhir klausa sungguhan — memotong SQL jadi rusak).
  ///
  /// Cara kerja: cari koma SEBELUM nama kolom (awal klausa), lalu dari
  /// posisi nama kolom scan maju sambil menghitung depth kurung; koma
  /// PERTAMA yang ditemukan pada depth 0 (di luar semua kurung, apa pun
  /// levelnya) adalah akhir klausa kolom ini yang sesungguhnya.
  String stripColumnClause(String sql, String columnName) {
    final marker = '"$columnName"';
    final idx = sql.indexOf(marker);
    if (idx == -1) return sql;

    final start = sql.lastIndexOf(',', idx);
    var depth = 0;
    var end = sql.length;
    for (var i = idx; i < sql.length; i++) {
      final ch = sql[i];
      if (ch == '(') {
        depth++;
      } else if (ch == ')') {
        depth--;
      } else if (ch == ',' && depth == 0) {
        end = i;
        break;
      }
    }
    return sql.substring(0, start) + sql.substring(end);
  }

  /// Buang klausa `CHECK (...)` TOP-LEVEL yang badannya mengandung teks
  /// [needle] SEBAGAI REFERENSI EKSPRESI (mis. `tipe = 0`), BUKAN
  /// sebagai nama kolom berkutip (`"tipe"`) — [stripColumnClause] di
  /// atas hanya mencari `"$columnName"` dan karena itu TIDAK MENEMUKAN
  /// klausa CHECK gabungan macam
  /// `CHECK ((tipe = 0 AND hari_dalam_minggu IS NULL) OR ...)` (lihat
  /// customConstraints kedua di libur_table.dart), yang menyebut nama
  /// kolom tanpa kutip di dalam ekspresi SQL, bukan sebagai definisi
  /// kolom. Kalau klausa CHECK ini tidak ikut dibuang, replay
  /// `onUpgrade` dari versi lama akan gagal dengan
  /// `no such column: tipe` — kolom sudah dibuang oleh
  /// [stripColumnClause], tapi CHECK constraint yang mereferensikannya
  /// tertinggal utuh dan tetap dievaluasi SQLite saat CREATE TABLE.
  ///
  /// Cara kerja: cari kemunculan PERTAMA `CHECK (` yang badannya
  /// mengandung [needle] sebelum kurung penutup levelnya sendiri, lalu
  /// hitung depth kurung dari situ untuk menemukan akhir klausa CHECK
  /// ini secara utuh (bisa berisi kurung bersarang, mis. `((...) OR
  /// (...))`), baru buang klausa itu beserta koma sebelumnya.
  String stripCheckClauseContaining(String sql, String needle) {
    var searchFrom = 0;
    while (true) {
      final checkIdx = sql.indexOf('CHECK (', searchFrom);
      if (checkIdx == -1) return sql;

      // Cari akhir klausa CHECK ini (posisi kurung pembuka tepat
      // setelah 'CHECK ' sampai kurung penutup pasangannya).
      final openParenIdx = checkIdx + 'CHECK '.length;
      var depth = 0;
      var clauseEnd = sql.length;
      for (var i = openParenIdx; i < sql.length; i++) {
        final ch = sql[i];
        if (ch == '(') {
          depth++;
        } else if (ch == ')') {
          depth--;
          if (depth == 0) {
            clauseEnd = i + 1;
            break;
          }
        }
      }

      final body = sql.substring(checkIdx, clauseEnd);
      if (!body.contains(needle)) {
        // Klausa CHECK ini bukan yang dicari (mis. CHECK tanggal_selesai
        // yang sudah ada sejak awal) — lanjut cari CHECK berikutnya.
        searchFrom = clauseEnd;
        continue;
      }

      final start = sql.lastIndexOf(',', checkIdx);
      return sql.substring(0, start) + sql.substring(clauseEnd);
    }
  }

  /// Bangun definisi SQL skema v10 (schema TERBARU dikurangi SEMUA
  /// kolom yang ditambahkan setelah v10 — saat ini
  /// `surah_no_dari`/`surah_no_sampai` dari migrasi v10->v11,
  /// `penuh` dari migrasi v11->v12, DAN `backup_log.jenis` dari
  /// migrasi v12->v13) dari `AppDatabase` yang sungguhan.
  ///
  /// PENTING: `createTestDatabase()` selalu membuka schema TERBARU
  /// (mengikuti `AppDatabase.schemaVersion` saat ini, BUKAN terkunci ke
  /// v11) — jadi setiap kali `schemaVersion` project naik, kolom BARU
  /// yang ditambahkan migrasi setelah v10 HARUS ikut dibuang di sini
  /// juga, kalau tidak "skema v10 sintetis" ini diam-diam sudah punya
  /// kolom yang seharusnya belum ada di v10, dan replay `onUpgrade`
  /// dari v10 akan mencoba `ADD COLUMN` pada kolom yang sudah ada
  /// (duplicate column name) — persis kegagalan yang pernah terjadi
  /// saat migrasi v11->v12 (dan lagi saat v12->v13) ditambahkan tanpa
  /// memperbarui daftar ini.
  Future<List<String>> buildV10SchemaStatements() async {
    final referenceDb = createTestDatabase();
    final rows = await referenceDb
        .customSelect(
          "SELECT name, sql FROM sqlite_master "
          "WHERE type = 'table' AND name NOT LIKE 'sqlite_%' "
          "AND name != '__EXPECTED_MIGRATION_FALLBACK__' "
          "AND sql IS NOT NULL",
        )
        .get();

    final statements = <String>[];
    for (final row in rows) {
      final name = row.read<String>('name');
      var sql = row.read<String>('sql');
      if (name == 'setoran_entry') {
        // Buang klausa kolom surah_no_dari/surah_no_sampai (dari
        // migrasi v10->v11) DAN penuh (dari migrasi v11->v12) dari
        // CREATE TABLE yang sudah jadi schema terbaru, supaya hasilnya
        // persis bentuk v10 — lihat catatan PENTING di
        // buildV10SchemaStatements soal kenapa daftar kolom ini harus
        // ikut diperbarui tiap kali schemaVersion project naik.
        expect(
          sql,
          contains('"surah_no_dari"'),
          reason:
              'Kolom surah_no_dari harus ada di schema referensi — '
              'kalau tidak, drift generation berubah dan test ini perlu '
              'ditinjau ulang.',
        );
        expect(
          sql,
          contains('"penuh"'),
          reason:
              'Kolom penuh harus ada di schema referensi (ditambahkan '
              'migrasi v11->v12) — kalau tidak, drift generation '
              'berubah dan test ini perlu ditinjau ulang.',
        );
        sql = stripColumnClause(sql, 'surah_no_dari');
        sql = stripColumnClause(sql, 'surah_no_sampai');
        sql = stripColumnClause(sql, 'penuh');
        expect(
          sql.contains('surah_no_dari') ||
              sql.contains('surah_no_sampai') ||
              sql.contains('"penuh"'),
          isFalse,
          reason:
              'Gagal membuang salah satu kolom (surah_no_dari/'
              'surah_no_sampai/penuh) saat membangun schema v10 '
              'sintetis — stripColumnClause perlu disesuaikan dengan '
              'format SQL yang benar-benar dihasilkan drift.',
        );
      }
      if (name == 'libur') {
        // Buang klausa kolom `tipe` dan `hari_dalam_minggu`
        // (ditambahkan migrasi v14->v15, fitur libur berulang mingguan)
        // dari CREATE TABLE yang sudah jadi schema terbaru, supaya
        // hasilnya persis bentuk v10 — kalau tidak dibuang, replay
        // `onUpgrade` dari v10 akan mencoba `ADD COLUMN` pada kolom
        // yang sudah ada (duplicate column name) saat migrasi v14->v15
        // dijalankan nanti dalam urutan onUpgrade yang sama. INI DAFTAR
        // YANG SAMA HARUS DIPERBARUI LAGI setiap kali schemaVersion
        // project naik dan migrasinya menyentuh libur.
        for (final columnName in ['tipe', 'hari_dalam_minggu']) {
          expect(
            sql,
            contains('"$columnName"'),
            reason:
                'Kolom $columnName harus ada di schema referensi libur '
                '— kalau tidak, drift generation berubah dan test ini '
                'perlu ditinjau ulang.',
          );
          sql = stripColumnClause(sql, columnName);
          expect(
            sql.contains('"$columnName"'),
            isFalse,
            reason:
                'Gagal membuang kolom $columnName saat membangun schema '
                'v10 sintetis untuk libur — stripColumnClause perlu '
                'disesuaikan dengan format SQL yang benar-benar '
                'dihasilkan drift.',
          );
        }
        // Kolom sudah dibuang di atas, tapi CHECK constraint gabungan
        // yang MEREFERENSIKAN tipe/hari_dalam_minggu (customConstraints
        // kedua di libur_table.dart) masih tertinggal di string SQL —
        // itu bukan definisi kolom sehingga tidak tertangkap
        // stripColumnClause. Kalau tidak ikut dibuang, SQLite gagal
        // parse CREATE TABLE dengan "no such column: tipe" karena CHECK
        // ini menyebut kolom yang sudah tidak ada di skema v10 sintetis.
        expect(
          sql,
          contains('CHECK ((tipe'),
          reason:
              'CHECK gabungan tipe/hari_dalam_minggu harus ada di schema '
              'referensi libur — kalau tidak, drift generation berubah '
              'dan test ini perlu ditinjau ulang.',
        );
        sql = stripCheckClauseContaining(sql, 'tipe');
        expect(
          sql.contains('CHECK ((tipe'),
          isFalse,
          reason:
              'Gagal membuang CHECK gabungan tipe/hari_dalam_minggu saat '
              'membangun schema v10 sintetis untuk libur — '
              'stripCheckClauseContaining perlu disesuaikan dengan '
              'format SQL yang benar-benar dihasilkan drift.',
        );
      }
      if (name == 'backup_log') {
        // Buang klausa kolom `jenis` (ditambahkan migrasi v12->v13) DAN
        // `durasi_ms`/`ukuran_bytes` (ditambahkan migrasi v13->v14,
        // Temuan 11 audit) dari CREATE TABLE yang sudah jadi schema
        // terbaru, supaya hasilnya persis bentuk v10 — kalau tidak
        // dibuang, replay `onUpgrade` dari v10 akan mencoba
        // `ADD COLUMN` pada kolom yang sudah ada (duplicate column
        // name), persis kegagalan yang pernah terjadi saat migrasi
        // v12->v13 ditambahkan tanpa memperbarui daftar ini — sama
        // seperti catatan PENTING soal setoran_entry di atas. INI
        // DAFTAR YANG SAMA HARUS DIPERBARUI LAGI setiap kali
        // schemaVersion project naik dan migrasinya menyentuh
        // backup_log.
        for (final columnName in ['jenis', 'durasi_ms', 'ukuran_bytes']) {
          expect(
            sql,
            contains('"$columnName"'),
            reason:
                'Kolom $columnName harus ada di schema referensi '
                'backup_log — kalau tidak, drift generation berubah dan '
                'test ini perlu ditinjau ulang.',
          );
          sql = stripColumnClause(sql, columnName);
          expect(
            sql.contains('"$columnName"'),
            isFalse,
            reason:
                'Gagal membuang kolom $columnName saat membangun schema '
                'v10 sintetis untuk backup_log — stripColumnClause perlu '
                'disesuaikan dengan format SQL yang benar-benar '
                'dihasilkan drift.',
          );
        }
      }
      statements.add(sql);
    }
    await referenceDb.close();
    return statements;
  }

  /// Buat `AppDatabase` yang terbuka di atas koneksi v10 sintetis
  /// (schema v10 + 3 baris `setoran_entry` lama) — membuka koneksi ini
  /// via `AppDatabase.forTesting` akan memicu `onUpgrade(m, 10, 11)`
  /// yang SESUNGGUHNYA dari database.dart.
  Future<AppDatabase> openUpgradedFromV10({
    required List<Map<String, Object?>> setoranEntryRowsV10,
  }) async {
    final v10Statements = await buildV10SchemaStatements();

    final db = AppDatabase.forTesting(
      NativeDatabase.memory(
        setup: (rawDb) {
          rawDb.execute('PRAGMA foreign_keys = OFF;');
          for (final stmt in v10Statements) {
            rawDb.execute(stmt);
          }
          rawDb.execute('PRAGMA foreign_keys = ON;');

          rawDb.execute(
            "INSERT INTO halaqoh (id, nama, created_at, updated_at, "
            "is_archived) VALUES ('h1', 'Halaqoh Test', 0, 0, 0);",
          );
          rawDb.execute(
            "INSERT INTO pencatat (id, halaqoh_id, nama, peran, "
            "created_at, updated_at) VALUES ('p1', 'h1', 'Ustadz Test', "
            "'utama', 0, 0);",
          );
          rawDb.execute(
            "INSERT INTO santri (id, halaqoh_id, nama, created_at, "
            "updated_at, is_archived) VALUES ('s1', 'h1', 'Santri Test', "
            "0, 0, 0);",
          );

          for (final row in setoranEntryRowsV10) {
            final columns = row.keys.join(', ');
            final placeholders = List.filled(row.length, '?').join(', ');
            final stmt = rawDb.prepare(
              'INSERT INTO setoran_entry ($columns) VALUES ($placeholders);',
            );
            stmt.execute(row.values.toList());
            stmt.dispose();
          }

          // Skema v10 sintetis di atas belum punya `user_version` yang
          // benar (masih 0, bawaan sqlite3 kosong) — drift menentukan
          // `from` di `onUpgrade(m, from, to)` dari PRAGMA ini, jadi
          // baris ini WAJIB ada supaya drift benar-benar mendeteksi
          // "database ini versi 10" alih-alih mengira database kosong
          // (yang akan memicu `onCreate`, bukan `onUpgrade`).
          rawDb.execute('PRAGMA user_version = 10;');
        },
      ),
    );
    return db;
  }

  test(
    'baris lama cakupan=surah dengan nama surah baku persis '
    'ter-backfill surah_no_dari/surah_no_sampai lewat onUpgrade nyata',
    () async {
      final db = await openUpgradedFromV10(
        setoranEntryRowsV10: [
          {
            'id': 'e1',
            'santri_id': 's1',
            'halaqoh_id': 'h1',
            'dicatat_oleh_pencatat_id': 'p1',
            'jenis': 'ziyadah',
            'tipe_input': 'per_ayat',
            'cakupan': 'surah',
            'surah': 'Al-Baqarah',
            'ayat_dari': 1,
            'ayat_sampai': 5,
            'penilaian': 'lancar',
            'tanggal': 0,
            'created_at': 0,
            'updated_at': 0,
          },
        ],
      );
      addTearDown(db.close);

      final rows = await db.select(db.setoranEntry).get();
      final e1 = rows.singleWhere((r) => r.id == 'e1');

      expect(
        e1.surahNoDari,
        2,
        reason: 'Al-Baqarah adalah surah ke-2 pada urutan mushaf.',
      );
      expect(
        e1.surahNoSampai,
        isNull,
        reason: 'Satu surah saja (bukan rentang) -> surahNoSampai null.',
      );
    },
  );

  test(
    'baris lama cakupan=surah dengan teks RENTANG dua surah ter-backfill '
    'surah_no_dari dan surah_no_sampai',
    () async {
      final db = await openUpgradedFromV10(
        setoranEntryRowsV10: [
          {
            'id': 'e1',
            'santri_id': 's1',
            'halaqoh_id': 'h1',
            'dicatat_oleh_pencatat_id': 'p1',
            'jenis': 'ziyadah',
            'tipe_input': 'per_ayat',
            'cakupan': 'surah',
            'surah': "Al-Anfal - At-Taubah",
            'ayat_dari': 1,
            'ayat_sampai': 5,
            'penilaian': 'lancar',
            'tanggal': 0,
            'created_at': 0,
            'updated_at': 0,
          },
        ],
      );
      addTearDown(db.close);

      final e1 = (await db.select(db.setoranEntry).get()).single;

      expect(e1.surahNoDari, 8, reason: 'Al-Anfal adalah surah ke-8.');
      expect(e1.surahNoSampai, 9, reason: 'At-Taubah adalah surah ke-9.');
    },
  );

  test(
    'baris lama cakupan=surah dengan ejaan tidak dikenal TETAP NULL '
    'setelah migrasi (prinsip "tidak yakin -> NULL", bukan ditebak)',
    () async {
      final db = await openUpgradedFromV10(
        setoranEntryRowsV10: [
          {
            'id': 'e1',
            'santri_id': 's1',
            'halaqoh_id': 'h1',
            'dicatat_oleh_pencatat_id': 'p1',
            'jenis': 'ziyadah',
            'tipe_input': 'per_ayat',
            'cakupan': 'surah',
            'surah': 'Al-Baqoroh Typo Ngasal',
            'ayat_dari': 1,
            'ayat_sampai': 5,
            'penilaian': 'lancar',
            'tanggal': 0,
            'created_at': 0,
            'updated_at': 0,
          },
        ],
      );
      addTearDown(db.close);

      final e1 = (await db.select(db.setoranEntry).get()).single;

      expect(e1.surahNoDari, isNull);
      expect(e1.surahNoSampai, isNull);
    },
  );

  test(
    'baris lama cakupan=juz TIDAK disentuh migrasi (surah_no_dari/'
    'surah_no_sampai tetap null, tidak ada percobaan lookup dari kolom '
    'juz)',
    () async {
      final db = await openUpgradedFromV10(
        setoranEntryRowsV10: [
          {
            'id': 'e1',
            'santri_id': 's1',
            'halaqoh_id': 'h1',
            'dicatat_oleh_pencatat_id': 'p1',
            'jenis': 'murojaah',
            'tipe_input': 'per_halaman',
            'cakupan': 'juz',
            'juz': 5,
            'halaman_dari': 100,
            'halaman_sampai': 102,
            'penilaian': 'lancar',
            'tanggal': 0,
            'created_at': 0,
            'updated_at': 0,
          },
        ],
      );
      addTearDown(db.close);

      final e1 = (await db.select(db.setoranEntry).get()).single;

      expect(e1.surahNoDari, isNull);
      expect(e1.surahNoSampai, isNull);
    },
  );

  test(
    'baris lama dengan surah NULL (data tidak lengkap sebelum v11) '
    'dilewati migrasi tanpa error, surah_no_dari/sampai tetap null',
    () async {
      final db = await openUpgradedFromV10(
        setoranEntryRowsV10: [
          {
            'id': 'e1',
            'santri_id': 's1',
            'halaqoh_id': 'h1',
            'dicatat_oleh_pencatat_id': 'p1',
            'jenis': 'ziyadah',
            'tipe_input': 'per_ayat',
            'cakupan': 'surah',
            'surah': null,
            'ayat_dari': 1,
            'ayat_sampai': 5,
            'penilaian': 'lancar',
            'tanggal': 0,
            'created_at': 0,
            'updated_at': 0,
          },
        ],
      );
      addTearDown(db.close);

      final e1 = (await db.select(db.setoranEntry).get()).single;

      expect(e1.surahNoDari, isNull);
      expect(e1.surahNoSampai, isNull);
    },
  );

  test(
    'beberapa baris campuran (surah baku, rentang, juz, ejaan tidak '
    'dikenal) di-backfill masing-masing secara independen dalam satu '
    'migrasi yang sama',
    () async {
      final db = await openUpgradedFromV10(
        setoranEntryRowsV10: [
          {
            'id': 'e-baku',
            'santri_id': 's1',
            'halaqoh_id': 'h1',
            'dicatat_oleh_pencatat_id': 'p1',
            'jenis': 'ziyadah',
            'tipe_input': 'per_ayat',
            'cakupan': 'surah',
            'surah': 'Yasin',
            'ayat_dari': 1,
            'ayat_sampai': 3,
            'penilaian': 'lancar',
            'tanggal': 0,
            'created_at': 0,
            'updated_at': 0,
          },
          {
            'id': 'e-rentang',
            'santri_id': 's1',
            'halaqoh_id': 'h1',
            'dicatat_oleh_pencatat_id': 'p1',
            'jenis': 'ziyadah',
            'tipe_input': 'per_ayat',
            'cakupan': 'surah',
            'surah': 'Yunus sampai Yusuf',
            'ayat_dari': 1,
            'ayat_sampai': 3,
            'penilaian': 'lancar',
            'tanggal': 1,
            'created_at': 1,
            'updated_at': 1,
          },
          {
            'id': 'e-juz',
            'santri_id': 's1',
            'halaqoh_id': 'h1',
            'dicatat_oleh_pencatat_id': 'p1',
            'jenis': 'murojaah',
            'tipe_input': 'per_halaman',
            'cakupan': 'juz',
            'juz': 2,
            'halaman_dari': 30,
            'halaman_sampai': 31,
            'penilaian': 'lancar',
            'tanggal': 2,
            'created_at': 2,
            'updated_at': 2,
          },
          {
            'id': 'e-typo',
            'santri_id': 's1',
            'halaqoh_id': 'h1',
            'dicatat_oleh_pencatat_id': 'p1',
            'jenis': 'ziyadah',
            'tipe_input': 'per_ayat',
            'cakupan': 'surah',
            'surah': 'Surah Yang Tidak Ada',
            'ayat_dari': 1,
            'ayat_sampai': 3,
            'penilaian': 'lancar',
            'tanggal': 3,
            'created_at': 3,
            'updated_at': 3,
          },
        ],
      );
      addTearDown(db.close);

      final byId = {
        for (final r in await db.select(db.setoranEntry).get()) r.id: r,
      };

      expect(
        byId['e-baku']!.surahNoDari,
        36,
        reason: 'Yasin (nama file "Yasin" tanpa spasi/strip) tidak cocok '
            'exact ke "Ya Sin" di MushafConstants.namaSurah kecuali lewat '
            'normalisasi — kalau assertion ini gagal karena hasilnya '
            'null, berarti normalisasi "Ya Sin" vs "Yasin" perlu '
            'ditinjau di MushafConstants, BUKAN test ini yang salah.',
      );
      expect(byId['e-baku']!.surahNoSampai, isNull);

      expect(byId['e-rentang']!.surahNoDari, 10);
      expect(byId['e-rentang']!.surahNoSampai, 12);

      expect(byId['e-juz']!.surahNoDari, isNull);
      expect(byId['e-juz']!.surahNoSampai, isNull);

      expect(byId['e-typo']!.surahNoDari, isNull);
      expect(byId['e-typo']!.surahNoSampai, isNull);
    },
  );

  test(
    'kolom baru surah_no_dari/surah_no_sampai benar-benar ADA di '
    'schema setelah migrasi (bukan cuma nilainya null karena kolom '
    'tidak pernah ditambahkan)',
    () async {
      final db = await openUpgradedFromV10(
        setoranEntryRowsV10: [
          {
            'id': 'e1',
            'santri_id': 's1',
            'halaqoh_id': 'h1',
            'dicatat_oleh_pencatat_id': 'p1',
            'jenis': 'ziyadah',
            'tipe_input': 'per_ayat',
            'cakupan': 'surah',
            'surah': 'Al-Fatihah',
            'ayat_dari': 1,
            'ayat_sampai': 7,
            'penilaian': 'lancar',
            'tanggal': 0,
            'created_at': 0,
            'updated_at': 0,
          },
        ],
      );
      addTearDown(db.close);

      final columnNames = await db
          .customSelect("PRAGMA table_info('setoran_entry');")
          .map((r) => r.read<String>('name'))
          .get();

      expect(
        columnNames,
        // `penuh` ikut ada di sini bukan karena migrasi v10->v11 yang
        // menambahkannya (migrasi itu HANYA menambah surah_no_dari/
        // surah_no_sampai) — tapi karena membuka database dari v10
        // sekarang menjalankan SELURUH rantai onUpgrade sampai
        // schemaVersion project saat ini (12), yang mencakup migrasi
        // v11->v12 juga. Lihat test khusus migrasi v11->v12 di
        // migration_v11_v12_test.dart untuk assertion yang fokus pada
        // kolom `penuh` itu sendiri.
        containsAll(['surah_no_dari', 'surah_no_sampai', 'penuh']),
      );

      final userVersion = await db
          .customSelect('PRAGMA user_version;')
          .map((r) => r.read<int>('user_version'))
          .getSingle();
      expect(
        userVersion,
        // Dibandingkan ke `db.schemaVersion` (bukan literal angka) —
        // supaya assertion ini otomatis tetap benar tiap kali
        // schemaVersion project naik lewat migrasi baru, tanpa perlu
        // diupdate manual di sini lagi (lihat riwayat: test ini sempat
        // hardcode 11, lalu 12, dan ketinggalan lagi saat migrasi
        // v12->v13 ditambahkan).
        db.schemaVersion,
        reason:
            'Setelah onUpgrade selesai, drift harus menuliskan '
            'user_version = schemaVersion project SAAT INI '
            '(${db.schemaVersion}) — kalau ini gagal, migrasi belum '
            'benar-benar tuntas/tersimpan.',
      );
    },
  );
}