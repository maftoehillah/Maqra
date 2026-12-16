import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';

import '../../helpers/test_database.dart';

/// Test migrasi v13 -> v14 (tambah kolom `durasi_ms` dan `ukuran_bytes`
/// di `backup_log` — Temuan 11, audit) lewat jalur migrasi SUNGGUHAN
/// ([AppDatabase.migration] `onUpgrade`), BUKAN reimplementasi manual
/// logika migrasi di file test ini — pola yang sama persis dengan
/// `migration_v11_v12_test.dart` (lihat catatan lengkap di file itu
/// untuk alasan pendekatan ini):
///
/// 1. Buka `AppDatabase` in-memory pada schema TERBARU (v14) sekali,
///    lalu ambil definisi `CREATE TABLE backup_log` yang BENAR-BENAR
///    dihasilkan drift dari `sqlite_master` — satu-satunya bagian yang
///    diedit manual adalah membuang klausa kolom baru (`durasi_ms`,
///    `ukuran_bytes`) dari string itu untuk mendapatkan bentuk v13-nya.
/// 2. Definisi 6 tabel LAIN yang MEMANG tidak berubah sejak migrasi
///    v13 disalin APA ADANYA dari `sqlite_master` v14 tanpa modifikasi.
///    `libur` DIKECUALIKAN dari salinan apa-adanya ini — tabel itu
///    berubah lagi di migrasi v14->v15 (kolom `tipe`/`hari_dalam_minggu`
///    ditambahkan), jadi definisi v14-nya juga perlu di-strip, lihat
///    blok `if (name == 'libur')` di bawah.
/// 3. Definisi ini di-replay ke koneksi in-memory KEDUA yang masih
///    kosong, `PRAGMA user_version` diset ke 13, lalu data lama (baris
///    `backup_log` tanpa kolom `durasi_ms`/`ukuran_bytes`) disisipkan
///    lewat SQL mentah.
/// 4. Koneksi itu dibuka lewat `AppDatabase.forTesting(...)` — drift
///    membaca `user_version` = 13, membandingkan dengan `schemaVersion`
///    (14) yang dideklarasikan `AppDatabase`, lalu MEMANGGIL
///    `onUpgrade(m, 13, 14)` YANG SESUNGGUHNYA dari database.dart
///    (bukan salinan/reimplementasi test). Baris `if (from < 14) { ... }`
///    di sanalah yang benar-benar menjalankan dua `m.addColumn` —
///    persis kode produksi.
///
/// Migrasi ini TIDAK PUNYA backfill sama sekali (sama seperti v11->v12)
/// — jadi fokus assertion di sini adalah MEMBUKTIKAN dua hal: (a) kedua
/// kolom baru sungguhan bertambah di schema, dan (b) SEMUA baris lama
/// berakhir dengan `durasi_ms = NULL` DAN `ukuran_bytes = NULL`, TIDAK
/// ADA backfill diam-diam yang menebak angka (mis. 0).
void main() {
  /// Bangun definisi SQL skema v13 (schema v14 dikurangi kolom baru
  /// `durasi_ms`/`ukuran_bytes` di `backup_log`) dari `AppDatabase` v14
  /// yang sungguhan. Buang klausa kolom bernama [columnName] dari
  /// string `CREATE TABLE` [sql] — melacak KEDALAMAN kurung secara
  /// eksplisit (bukan regex `[^,)]*` yang naif), sama seperti
  /// `stripColumnClause` di `migration_v11_v12_test.dart` (lihat catatan
  /// lengkap di sana soal kenapa pendekatan regex naif tidak aman untuk
  /// klausa kolom dengan kurung bersarang).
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

  Future<List<String>> buildV13SchemaStatements() async {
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
      if (name == 'libur') {
        // Buang klausa kolom `tipe` dan `hari_dalam_minggu`
        // (ditambahkan migrasi v14->v15, fitur libur berulang mingguan)
        // dari CREATE TABLE yang sudah jadi schema terbaru, supaya
        // hasilnya persis bentuk v13 — kalau tidak dibuang, replay
        // `onUpgrade` dari v13 akan mencoba `ADD COLUMN` pada kolom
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
                'v13 sintetis untuk libur — stripColumnClause perlu '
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
        // ini menyebut kolom yang sudah tidak ada di skema v13 sintetis.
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
              'membangun schema v13 sintetis untuk libur — '
              'stripCheckClauseContaining perlu disesuaikan dengan '
              'format SQL yang benar-benar dihasilkan drift.',
        );
      }
      if (name == 'backup_log') {
        // Buang klausa kolom `durasi_ms` dan `ukuran_bytes` (ditambahkan
        // migrasi v13->v14) dari CREATE TABLE yang sudah jadi schema
        // terbaru, supaya hasilnya persis bentuk v13 — kalau tidak
        // dibuang, replay `onUpgrade` dari v13 akan mencoba
        // `ADD COLUMN` pada kolom yang sudah ada (duplicate column
        // name) saat migrasi v13->v14 dijalankan.
        for (final columnName in ['durasi_ms', 'ukuran_bytes']) {
          expect(
            sql,
            contains('"$columnName"'),
            reason:
                'Kolom $columnName harus ada di schema v14 referensi — '
                'kalau tidak, drift generation berubah dan test ini '
                'perlu ditinjau ulang.',
          );
          sql = stripColumnClause(sql, columnName);
          expect(
            sql.contains('"$columnName"'),
            isFalse,
            reason:
                'Gagal membuang kolom $columnName saat membangun schema '
                'v13 sintetis untuk backup_log — stripColumnClause perlu '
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

  /// Buat `AppDatabase` yang terbuka di atas koneksi v13 sintetis
  /// (schema v13 + beberapa baris `backup_log` lama) — membuka koneksi
  /// ini via `AppDatabase.forTesting` akan memicu `onUpgrade(m, 13, 14)`
  /// yang SESUNGGUHNYA dari database.dart.
  Future<AppDatabase> openUpgradedFromV13({
    required List<Map<String, Object?>> backupLogRowsV13,
  }) async {
    final v13Statements = await buildV13SchemaStatements();

    final db = AppDatabase.forTesting(
      NativeDatabase.memory(
        setup: (rawDb) {
          rawDb.execute('PRAGMA foreign_keys = OFF;');
          for (final stmt in v13Statements) {
            rawDb.execute(stmt);
          }
          rawDb.execute('PRAGMA foreign_keys = ON;');

          for (final row in backupLogRowsV13) {
            final columns = row.keys.join(', ');
            final placeholders = List.filled(row.length, '?').join(', ');
            final stmt = rawDb.prepare(
              'INSERT INTO backup_log ($columns) VALUES ($placeholders);',
            );
            stmt.execute(row.values.toList());
            stmt.dispose();
          }

          // Skema v13 sintetis di atas belum punya `user_version` yang
          // benar (masih 0, bawaan sqlite3 kosong) — drift menentukan
          // `from` di `onUpgrade(m, from, to)` dari PRAGMA ini, jadi
          // baris ini WAJIB ada supaya drift benar-benar mendeteksi
          // "database ini versi 13" alih-alih mengira database kosong
          // (yang akan memicu `onCreate`, bukan `onUpgrade`).
          rawDb.execute('PRAGMA user_version = 13;');
        },
      ),
    );
    return db;
  }

  test(
    'kolom durasi_ms dan ukuran_bytes benar-benar ADA di schema setelah '
    'migrasi (bukan cuma nilainya null karena kolom tidak pernah '
    'ditambahkan)',
    () async {
      final db = await openUpgradedFromV13(
        backupLogRowsV13: [
          {
            'id': 'log1',
            'timestamp': 0,
            'jenis': 'backup',
            'status': 'sukses',
            'jumlah_record': 42,
            'drive_file_id': 'drive-abc',
          },
        ],
      );
      addTearDown(db.close);

      final columnNames = await db
          .customSelect("PRAGMA table_info('backup_log');")
          .map((r) => r.read<String>('name'))
          .get();

      expect(columnNames, contains('durasi_ms'));
      expect(columnNames, contains('ukuran_bytes'));

      final userVersion = await db
          .customSelect('PRAGMA user_version;')
          .map((r) => r.read<int>('user_version'))
          .getSingle();
      expect(
        userVersion,
        // Dibandingkan ke `db.schemaVersion` (bukan literal angka) —
        // supaya assertion ini otomatis tetap benar tiap kali
        // schemaVersion project naik lewat migrasi baru, tanpa perlu
        // diupdate manual di sini lagi (lihat catatan yang sama di
        // migration_v11_v12_test.dart soal riwayat test ini
        // ketinggalan update sebelumnya).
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
    'baris lama (sebelum kolom durasi/ukuran ada) punya durasi_ms=NULL '
    'DAN ukuran_bytes=NULL setelah migrasi, TIDAK ditebak angka (mis. 0)',
    () async {
      final db = await openUpgradedFromV13(
        backupLogRowsV13: [
          {
            'id': 'log-backup-sukses',
            'timestamp': 100,
            'jenis': 'backup',
            'status': 'sukses',
            'jumlah_record': 7,
            'drive_file_id': 'drive-xyz',
          },
          {
            'id': 'log-restore-gagal',
            'timestamp': 200,
            'jenis': 'restore',
            'status': 'gagal',
            'jumlah_record': 0,
            'drive_file_id': null,
          },
        ],
      );
      addTearDown(db.close);

      final rows = await db.select(db.backupLog).get();
      final byId = {for (final r in rows) r.id: r};

      expect(
        byId['log-backup-sukses']!.durasiMs,
        isNull,
        reason:
            'Migrasi tidak boleh menebak durasi baris lama — tidak ada '
            'cara mengetahui berapa lama backup lama itu berlangsung.',
      );
      expect(byId['log-backup-sukses']!.ukuranBytes, isNull);
      expect(byId['log-restore-gagal']!.durasiMs, isNull);
      expect(byId['log-restore-gagal']!.ukuranBytes, isNull);

      // Data lama lain tetap utuh tidak berubah — migrasi ini murni
      // ADD COLUMN, tidak menyentuh kolom lain sama sekali.
      expect(byId['log-backup-sukses']!.status, 'sukses');
      expect(byId['log-backup-sukses']!.jumlahRecord, 7);
      expect(byId['log-backup-sukses']!.driveFileId, 'drive-xyz');
      expect(byId['log-restore-gagal']!.jenis, 'restore');
      expect(byId['log-restore-gagal']!.status, 'gagal');
    },
  );

  test(
    'baris BARU setelah migrasi bisa mengisi durasi_ms dan ukuran_bytes '
    'dengan angka sungguhan (bukan cuma bisa NULL)',
    () async {
      final db = await openUpgradedFromV13(backupLogRowsV13: []);
      addTearDown(db.close);

      await db.into(db.backupLog).insert(
            BackupLogCompanion.insert(
              id: 'log-baru',
              timestamp: 300,
              jenis: const Value('backup'),
              status: 'sukses',
              jumlahRecord: 10,
              durasiMs: const Value(4521),
              ukuranBytes: const Value(153600),
            ),
          );

      final log = (await db.select(db.backupLog).get()).single;
      expect(log.durasiMs, 4521);
      expect(log.ukuranBytes, 153600);
    },
  );
}
