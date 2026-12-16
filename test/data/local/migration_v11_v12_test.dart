import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';

import '../../helpers/test_database.dart';

/// Test migrasi v11 -> v12 (tambah kolom `penuh` di `setoran_entry`)
/// lewat jalur migrasi SUNGGUHAN ([AppDatabase.migration] `onUpgrade`),
/// BUKAN reimplementasi manual logika migrasi di file test ini — sama
/// persis pola yang dipakai `migration_v10_v11_test.dart` (lihat catatan
/// lengkap di file itu untuk alasan pendekatan ini, termasuk kenapa
/// bukan `drift_dev` schema snapshot):
///
/// 1. Buka `AppDatabase` in-memory pada schema TERBARU (v12) sekali,
///    lalu ambil definisi `CREATE TABLE setoran_entry` yang BENAR-BENAR
///    dihasilkan drift dari `sqlite_master` (bukan ditulis ulang manual
///    dari ingatan) — satu-satunya bagian yang diedit manual adalah
///    membuang klausa kolom baru (`penuh`) dari string itu untuk
///    mendapatkan bentuk v11-nya.
/// 2. Definisi 6 tabel LAIN yang MEMANG tidak berubah sejak migrasi
///    v11 (halaqoh/pencatat/santri/kehadiran/ujian_kenaikan/backup_log)
///    disalin APA ADANYA dari `sqlite_master` v12 tanpa modifikasi.
///    `libur` DIKECUALIKAN dari salinan apa-adanya ini — tabel itu
///    berubah lagi di migrasi v14->v15 (kolom `tipe`/`hari_dalam_minggu`
///    ditambahkan), jadi definisi v12-nya juga perlu di-strip seperti
///    `setoran_entry` di atas, lihat blok `if (name == 'libur')` di
///    bawah.
/// 3. Definisi ini di-replay ke koneksi in-memory KEDUA yang masih
///    kosong, `PRAGMA user_version` diset ke 11, lalu data lama
///    (baris `setoran_entry` tanpa kolom `penuh`) disisipkan lewat SQL
///    mentah.
/// 4. Koneksi itu dibuka lewat `AppDatabase.forTesting(...)` — drift
///    membaca `user_version` = 11, membandingkan dengan `schemaVersion`
///    (12) yang dideklarasikan `AppDatabase`, lalu MEMANGGIL
///    `onUpgrade(m, 11, 12)` YANG SESUNGGUHNYA dari database.dart
///    (bukan salinan/reimplementasi test). Baris `if (from < 12) { ... }`
///    di sanalah yang benar-benar menjalankan `m.addColumn` — persis
///    kode produksi.
///
/// Beda dengan migrasi v10->v11 (yang backfill dari teks bebas lewat
/// Dart), migrasi ini TIDAK PUNYA backfill sama sekali — jadi fokus
/// assertion di sini adalah MEMBUKTIKAN dua hal: (a) kolom `penuh`
/// sungguhan bertambah di schema, dan (b) SEMUA baris lama (apa pun
/// `cakupan`-nya) berakhir dengan `penuh = NULL`, TIDAK ADA backfill
/// diam-diam yang menebak true/false.
void main() {
  /// Bangun definisi SQL skema v11 (schema v12 dikurangi kolom baru
  /// `penuh` di `setoran_entry`) dari `AppDatabase` v12 yang sungguhan.
  /// Buang klausa kolom bernama [columnName] dari string `CREATE TABLE`
  /// [sql] — melacak KEDALAMAN kurung secara eksplisit (bukan regex
  /// `[^,)]*` yang naif), supaya aman untuk klausa kolom yang punya
  /// kurung bersarang (mis. kolom boolean di project ini digenerate
  /// drift sebagai `... CHECK ("penuh" IN (0, 1))` — DUA level kurung.
  /// Regex `[^,)]*` akan berhenti di kurung tutup PERTAMA yang ditemui,
  /// yaitu penutup `("penuh"` di tengah `IN (0,`, jauh sebelum akhir
  /// klausa sungguhan — memotong SQL jadi rusak/tidak valid).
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
        searchFrom = clauseEnd;
        continue;
      }

      final start = sql.lastIndexOf(',', checkIdx);
      return sql.substring(0, start) + sql.substring(clauseEnd);
    }
  }

  Future<List<String>> buildV11SchemaStatements() async {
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
        // Buang klausa kolom `penuh` dari CREATE TABLE yang sudah jadi
        // v12, supaya hasilnya persis bentuk v11 — satu-satunya
        // perbedaan skema antara v11 dan v12 (lihat migrasi v11->v12 di
        // database.dart).
        expect(
          sql,
          contains('"penuh"'),
          reason:
              'Kolom penuh harus ada di schema v12 referensi — kalau '
              'tidak, drift generation berubah dan test ini perlu '
              'ditinjau ulang.',
        );
        sql = stripColumnClause(sql, 'penuh');
        expect(
          sql.contains('"penuh"'),
          isFalse,
          reason:
              'Gagal membuang kolom penuh saat membangun schema v11 '
              'sintetis — stripColumnClause perlu disesuaikan dengan '
              'format SQL yang benar-benar dihasilkan drift.',
        );
      }
      if (name == 'libur') {
        // Buang klausa kolom `tipe` dan `hari_dalam_minggu`
        // (ditambahkan migrasi v14->v15, fitur libur berulang mingguan)
        // dari CREATE TABLE yang sudah jadi schema terbaru, supaya
        // hasilnya persis bentuk v11 — kalau tidak dibuang, replay
        // `onUpgrade` dari v11 akan mencoba `ADD COLUMN` pada kolom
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
                'v11 sintetis untuk libur — stripColumnClause perlu '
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
        // ini menyebut kolom yang sudah tidak ada di skema v11 sintetis.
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
              'membangun schema v11 sintetis untuk libur — '
              'stripCheckClauseContaining perlu disesuaikan dengan '
              'format SQL yang benar-benar dihasilkan drift.',
        );
      }
      if (name == 'backup_log') {
        // Buang klausa kolom `jenis` (ditambahkan migrasi v12->v13) DAN
        // `durasi_ms`/`ukuran_bytes` (ditambahkan migrasi v13->v14,
        // Temuan 11 audit) dari CREATE TABLE yang sudah jadi schema
        // terbaru, supaya hasilnya persis bentuk v11 — kalau tidak
        // dibuang, replay `onUpgrade` dari v11 akan mencoba
        // `ADD COLUMN` pada kolom yang sudah ada (duplicate column
        // name) saat migrasi berikutnya dijalankan. INI DAFTAR YANG
        // SAMA HARUS DIPERBARUI LAGI setiap kali schemaVersion project
        // naik dan migrasinya menyentuh backup_log.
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
                'v11 sintetis untuk backup_log — stripColumnClause perlu '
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

  /// Buat `AppDatabase` yang terbuka di atas koneksi v11 sintetis
  /// (schema v11 + beberapa baris `setoran_entry` lama) — membuka
  /// koneksi ini via `AppDatabase.forTesting` akan memicu
  /// `onUpgrade(m, 11, 12)` yang SESUNGGUHNYA dari database.dart.
  Future<AppDatabase> openUpgradedFromV11({
    required List<Map<String, Object?>> setoranEntryRowsV11,
  }) async {
    final v11Statements = await buildV11SchemaStatements();

    final db = AppDatabase.forTesting(
      NativeDatabase.memory(
        setup: (rawDb) {
          rawDb.execute('PRAGMA foreign_keys = OFF;');
          for (final stmt in v11Statements) {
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

          for (final row in setoranEntryRowsV11) {
            final columns = row.keys.join(', ');
            final placeholders = List.filled(row.length, '?').join(', ');
            final stmt = rawDb.prepare(
              'INSERT INTO setoran_entry ($columns) VALUES ($placeholders);',
            );
            stmt.execute(row.values.toList());
            stmt.dispose();
          }

          // Skema v11 sintetis di atas belum punya `user_version` yang
          // benar (masih 0, bawaan sqlite3 kosong) — drift menentukan
          // `from` di `onUpgrade(m, from, to)` dari PRAGMA ini, jadi
          // baris ini WAJIB ada supaya drift benar-benar mendeteksi
          // "database ini versi 11" alih-alih mengira database kosong
          // (yang akan memicu `onCreate`, bukan `onUpgrade`).
          rawDb.execute('PRAGMA user_version = 11;');
        },
      ),
    );
    return db;
  }

  test(
    'kolom penuh benar-benar ADA di schema setelah migrasi (bukan cuma '
    'nilainya null karena kolom tidak pernah ditambahkan)',
    () async {
      final db = await openUpgradedFromV11(
        setoranEntryRowsV11: [
          {
            'id': 'e1',
            'santri_id': 's1',
            'halaqoh_id': 'h1',
            'dicatat_oleh_pencatat_id': 'p1',
            'jenis': 'murojaah',
            'tipe_input': 'per_halaman',
            'cakupan': 'juz',
            'juz': 5,
            'halaman_dari': 82,
            'halaman_sampai': 101,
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

      expect(columnNames, contains('penuh'));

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

  test(
    'baris lama cakupan=juz (konsep penuh/sebagian belum ada saat itu) '
    'punya penuh=NULL setelah migrasi, TIDAK ditebak true/false',
    () async {
      final db = await openUpgradedFromV11(
        setoranEntryRowsV11: [
          {
            'id': 'e1',
            'santri_id': 's1',
            'halaqoh_id': 'h1',
            'dicatat_oleh_pencatat_id': 'p1',
            'jenis': 'murojaah',
            'tipe_input': 'per_halaman',
            'cakupan': 'juz',
            'juz': 5,
            // Kebetulan PERSIS batas resmi Juz 5 (82-101, lihat
            // MushafConstants) — sengaja dipilih untuk membuktikan
            // migrasi TIDAK menebak `penuh = true` hanya karena halaman
            // kebetulan cocok dengan batas juz penuh (lihat catatan
            // "SENGAJA tidak ada auto-konversi" di SetoranEntry.penuh).
            'halaman_dari': 82,
            'halaman_sampai': 101,
            'penilaian': 'lancar',
            'tanggal': 0,
            'created_at': 0,
            'updated_at': 0,
          },
        ],
      );
      addTearDown(db.close);

      final e1 = (await db.select(db.setoranEntry).get()).single;
      expect(
        e1.penuh,
        isNull,
        reason:
            'Migrasi tidak boleh menebak niat pencatat dari kebetulan '
            'rentang halaman cocok dengan batas juz penuh.',
      );
    },
  );

  test(
    'baris lama cakupan=surah punya penuh=NULL setelah migrasi (kolom '
    'memang tidak relevan untuk cakupan ini)',
    () async {
      final db = await openUpgradedFromV11(
        setoranEntryRowsV11: [
          {
            'id': 'e1',
            'santri_id': 's1',
            'halaqoh_id': 'h1',
            'dicatat_oleh_pencatat_id': 'p1',
            'jenis': 'ziyadah',
            'tipe_input': 'per_ayat',
            'cakupan': 'surah',
            'surah': 'Al-Baqarah',
            'surah_no_dari': 2,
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
      expect(e1.penuh, isNull);
    },
  );

  test(
    'beberapa baris campuran (cakupan surah & juz) semuanya penuh=NULL '
    'setelah satu migrasi yang sama — tidak ada backfill parsial',
    () async {
      final db = await openUpgradedFromV11(
        setoranEntryRowsV11: [
          {
            'id': 'e-surah',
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
            'id': 'e-juz-1',
            'santri_id': 's1',
            'halaqoh_id': 'h1',
            'dicatat_oleh_pencatat_id': 'p1',
            'jenis': 'murojaah',
            'tipe_input': 'per_halaman',
            'cakupan': 'juz',
            'juz': 1,
            'halaman_dari': 1,
            'halaman_sampai': 21,
            'penilaian': 'lancar',
            'tanggal': 1,
            'created_at': 1,
            'updated_at': 1,
          },
          {
            'id': 'e-juz-2',
            'santri_id': 's1',
            'halaqoh_id': 'h1',
            'dicatat_oleh_pencatat_id': 'p1',
            'jenis': 'murojaah',
            'tipe_input': 'per_halaman',
            'cakupan': 'juz',
            'juz': 5,
            'juz_sampai': 7,
            'halaman_dari': 90,
            'halaman_sampai': 135,
            'penilaian': 'lancar',
            'tanggal': 2,
            'created_at': 2,
            'updated_at': 2,
          },
        ],
      );
      addTearDown(db.close);

      final byId = {
        for (final r in await db.select(db.setoranEntry).get()) r.id: r,
      };

      expect(byId['e-surah']!.penuh, isNull);
      expect(byId['e-juz-1']!.penuh, isNull);
      expect(byId['e-juz-2']!.penuh, isNull);

      // Data lama lain (juz/halaman) tetap utuh tidak berubah — migrasi
      // ini murni ADD COLUMN, tidak menyentuh kolom lain sama sekali.
      expect(byId['e-juz-2']!.juz, 5);
      expect(byId['e-juz-2']!.juzSampai, 7);
      expect(byId['e-juz-2']!.halamanDari, 90);
      expect(byId['e-juz-2']!.halamanSampai, 135);
    },
  );
}