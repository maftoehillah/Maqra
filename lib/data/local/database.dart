import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'daos/backup_log_dao.dart';
import 'daos/halaqoh_dao.dart';
import 'daos/kehadiran_dao.dart';
import 'daos/libur_dao.dart';
import 'daos/pencatat_dao.dart';
import 'daos/santri_dao.dart';
import 'daos/setoran_entry_dao.dart';
import 'daos/ujian_kenaikan_dao.dart';
import 'tables/backup_log_table.dart';
import 'tables/halaqoh_table.dart';
import 'tables/kehadiran_table.dart';
import 'tables/libur_table.dart';
import 'tables/pencatat_table.dart';
import 'tables/santri_table.dart';
import 'tables/setoran_entry_table.dart';
import 'tables/ujian_kenaikan_table.dart';
import '../../utils/mushaf_constants.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [
    Pencatat,
    Halaqoh,
    Santri,
    SetoranEntry,
    BackupLog,
    Kehadiran,
    UjianKenaikan,
    Libur,
  ],
  daos: [
    PencatatDao,
    HalaqohDao,
    SantriDao,
    SetoranEntryDao,
    BackupLogDao,
    KehadiranDao,
    UjianKenaikanDao,
    LiburDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// Konstruktor untuk testing — terima koneksi custom (mis. in-memory).
  AppDatabase.forTesting(super.connection);

  @override
  int get schemaVersion => 15;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (m) async {
        await m.createAll();
        await _createIndexes();
      },
      onUpgrade: (m, from, to) async {
        // v1 -> v2: tabel Kehadiran (izin/sakit/alpa) untuk fitur rekap
        // kertas (Murajaah/Ziyadah + baris kehadiran full-width).
        // Device lama yang sudah punya data (santri, setoran, dst)
        // hanya perlu tabel baru ini ditambahkan, tidak ada perubahan
        // pada tabel yang sudah ada.
        if (from < 2) {
          await m.createTable(kehadiran);
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_kehadiran_santri '
            'ON kehadiran(santri_id, tanggal);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_kehadiran_halaqoh '
            'ON kehadiran(halaqoh_id, tanggal);',
          );
        }
        // v2 -> v3: tabel UjianKenaikan (percobaan tes kenaikan hafalan
        // — tasmi', tanya jawab, dll) untuk fitur tab Pencapaian, yang
        // menggantikan tab Rekap lama (progres/PDF/bagikan kartu wali).
        if (from < 3) {
          await m.createTable(ujianKenaikan);
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_ujian_santri '
            'ON ujian_kenaikan(santri_id, tanggal);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_ujian_halaqoh '
            'ON ujian_kenaikan(halaqoh_id, tanggal);',
          );
        }
        // v3 -> v4: perbaikan data — SantriRepository.pindahkanSantri
        // sebelumnya HANYA memindahkan halaqoh_id di tabel santri dan
        // setoran_entry, tapi TIDAK di kehadiran dan ujian_kenaikan
        // (yang sama-sama mendenormalisasi halaqoh_id, lihat catatan di
        // masing-masing tabel). Akibatnya, santri yang pernah dipindah
        // sebelum perbaikan ini punya baris kehadiran/ujian_kenaikan
        // dengan halaqoh_id BASI (masih menunjuk halaqoh lama), membuat
        // rekap halaqoh lama tetap menampilkan data yang seharusnya
        // sudah tidak ada di sana, dan rekap halaqoh baru tidak
        // menampilkan riwayatnya. UPDATE ini menyamakan kembali
        // halaqoh_id kedua tabel dengan halaqoh_id di tabel santri saat
        // ini (sumber kebenaran) — aman dijalankan berkali-kali
        // (idempotent), tidak mengubah baris yang memang sudah sinkron.
        if (from < 4) {
          await customStatement('''
            UPDATE kehadiran
            SET halaqoh_id = (
              SELECT santri.halaqoh_id FROM santri
              WHERE santri.id = kehadiran.santri_id
            )
            WHERE EXISTS (
              SELECT 1 FROM santri WHERE santri.id = kehadiran.santri_id
            );
          ''');
          await customStatement('''
            UPDATE ujian_kenaikan
            SET halaqoh_id = (
              SELECT santri.halaqoh_id FROM santri
              WHERE santri.id = ujian_kenaikan.santri_id
            )
            WHERE EXISTS (
              SELECT 1 FROM santri WHERE santri.id = ujian_kenaikan.santri_id
            );
          ''');
        }
        // v4 -> v5: tambah kolom `juz_sampai` (nullable) di
        // setoran_entry — mendukung input rentang juz (mis. "Juz 1 - 4")
        // untuk setoran tipe per_halaman, konsisten dengan pola
        // halaman_dari/halaman_sampai yang sudah ada. Kolom `juz` lama
        // otomatis berfungsi sebagai "Juz Dari"; data lama tidak perlu
        // diubah karena juz_sampai baru default NULL (setoran 1 juz).
        if (from < 5) {
          await m.addColumn(setoranEntry, setoranEntry.juzSampai);
        }
        // v5 -> v6: tabel Libur (rentang tanggal libur, global 1
        // halaqoh atau personal 1 santri lewat santri_id nullable) —
        // lihat catatan desain di Libur table untuk kenapa ini
        // dipisah dari tabel Kehadiran (izin/sakit/alpa adalah fakta
        // per-santri, Libur adalah property jadwal).
        if (from < 6) {
          await m.createTable(libur);
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_libur_halaqoh '
            'ON libur(halaqoh_id, tanggal_mulai, tanggal_selesai);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_libur_santri '
            'ON libur(santri_id, tanggal_mulai, tanggal_selesai);',
          );
        }
        // v6 -> v7: kelas, no_wa_wali, nama_wali di tabel santri
        // dijadikan nullable (lihat catatan di santri_table.dart).
        // SQLite tidak mendukung ALTER COLUMN untuk melepas NOT NULL
        // secara langsung, jadi tabel dibangun ulang dengan skema baru
        // lalu data lama disalin — pola standar Drift untuk perubahan
        // constraint kolom. Data yang sudah ada TIDAK hilang; hanya
        // constraint NOT NULL yang dilepas, isi kolom tetap sama.
        //
        // Catatan: `TableMigration` ditandai experimental oleh drift
        // sendiri (API belum stabil, bisa berubah di versi drift
        // mendatang) — bukan error, dan tidak menghalangi build/test.
        // Warning-nya diredam eksplisit dengan `ignore:` di bawah
        // karena ini satu-satunya cara Drift melakukan migrasi
        // constraint kolom di SQLite saat ini; kalau upgrade drift dan
        // API ini berubah, cek changelog drift untuk migrasi ke API
        // pengganti.
        if (from < 7) {
          await m.alterTable(
            // ignore: experimental_member_use
            TableMigration(
              santri,
              columnTransformer: {
                // Kolom lain disalin apa adanya (identity transform);
                // hanya constraint yang berubah, bukan datanya.
              },
            ),
          );
        }
        // v7 -> v8: fitur "Sampah" (soft-delete yang bisa dipulihkan,
        // menggantikan tombol "Hapus Permanen" instan lama pada Halaqoh
        // & Santri). Tambah kolom `is_deleted` (bool, default false) +
        // `deleted_at` (int, nullable) di kedua tabel.
        //
        // Ini SENGAJA hanya `addColumn` (bukan TableMigration seperti
        // v6->v7) karena keduanya kolom baru murni dengan default aman
        // (false / null) — tidak ada constraint lama yang dilepas atau
        // data existing yang perlu ditransformasi. Baris lama otomatis
        // isDeleted=false, deletedAt=null (berarti "tidak di Sampah"),
        // konsisten dengan behavior sebelum migrasi ini ada.
        //
        // CATATAN DESAIN PENTING (lihat juga komentar di
        // Halaqoh.isDeleted / Santri.isDeleted): kolom ini SENGAJA
        // terpisah dari `is_archived`. isDeleted=true berarti baris
        // "disembunyikan" dari SEMUA query (aktif maupun arsip) sambil
        // menunggu auto-purge 30 hari — bukan hapus SQL sungguhan,
        // supaya CASCADE (halaqoh -> santri -> setoran_entry/kehadiran/
        // ujian_kenaikan/libur/pencatat) tidak langsung memusnahkan
        // data turunan saat item baru masuk Sampah. DELETE FROM yang
        // sesungguhnya baru terjadi saat purge (manual "Hapus Permanen"
        // di halaman Sampah, atau otomatis setelah 30 hari) — di titik
        // itu barulah CASCADE SQLite boleh bekerja seperti biasa.
        if (from < 8) {
          await m.addColumn(halaqoh, halaqoh.isDeleted);
          await m.addColumn(halaqoh, halaqoh.deletedAt);
          await m.addColumn(santri, santri.isDeleted);
          await m.addColumn(santri, santri.deletedAt);
        }
        // v8 -> v9: perbaikan bug deteksi "satu paket" pada fitur
        // Sampah. Sebelumnya, santri yang ikut ter-Sampah bersama
        // halaqoh induknya dibedakan dari santri yang dihapus sendiri
        // hanya lewat kesamaan `deletedAt` dengan halaqoh — tapi
        // `AppTimestamp.now()` beresolusi 1 detik, sehingga dua operasi
        // hapus terpisah dalam detik yang sama bisa menghasilkan
        // `deletedAt` yang kebetulan identik, membuat santri independen
        // ikut salah terpulihkan saat halaqoh dipulihkan (lihat komentar
        // lengkap di [Santri.deletedBatchId]). Kolom baru ini memakai
        // UUID acak per operasi, bukan timestamp, jadi tidak bisa
        // collide secara kebetulan.
        if (from < 9) {
          await m.addColumn(santri, santri.deletedBatchId);
        }
        // v9 -> v10: kolom `cakupan` ('surah'/'juz') di setoran_entry,
        // memisahkan CAKUPAN (Surah vs Juz) dari SATUAN (`tipeInput`:
        // per_ayat vs per_halaman) — dua keputusan yang sebelumnya
        // digabung jadi satu flag `tipeInput`, sehingga hanya
        // Surah+Ayat dan Juz+Halaman yang bisa dicatat. Fitur baru
        // "pilih Surah/Juz lalu pilih Per Ayat/Per Halaman di
        // bawahnya" butuh keduanya independen (lihat catatan desain
        // lengkap di SetoranEntry.cakupan / setoran_entry_table.dart).
        //
        // Backfill data lama: sebelum kolom ini ada, per_ayat SELALU
        // berarti Surah dan per_halaman SELALU berarti Juz (satu-
        // satunya 2 kombinasi yang mungkin saat itu) — jadi baris lama
        // bisa di-backfill 1:1 dari `tipe_input` tanpa ambiguitas dan
        // tanpa kehilangan informasi apa pun.
        if (from < 10) {
          await m.addColumn(setoranEntry, setoranEntry.cakupan);
          await customStatement('''
            UPDATE setoran_entry
            SET cakupan = CASE
              WHEN tipe_input = 'per_ayat' THEN 'surah'
              ELSE 'juz'
            END
            WHERE cakupan IS NULL;
          ''');
        }
        // v10 -> v11: kolom `surah_no_dari`/`surah_no_sampai` (nullable)
        // di setoran_entry — pelengkap NUMERIK dari kolom `surah` (teks
        // bebas) yang sudah ada, supaya rekap/statistik per-surah bisa
        // query angka alih-alih parsing teks bebas yang rawan variasi
        // ejaan. Lihat catatan desain lengkap di
        // SetoranEntry.surahNoDari (setoran_entry_table.dart) untuk
        // kenapa DUA kolom (bukan satu `surah_no`) — `surah` bisa
        // berisi rentang lintas-surah dalam satu teks.
        //
        // Backfill data lama dilakukan di DART (bukan SQL CASE seperti
        // migrasi v9->v10) karena butuh normalisasi teks yang SAMA
        // PERSIS dengan `_SurahAutocompleteField`
        // (form_setoran_screen.dart) — SQLite tidak punya regex bawaan
        // untuk itu. Logikanya ada di [MushafConstants.surahNoDariTeks]
        // (satu sumber kebenaran dipakai bersama migrasi ini,
        // `_SurahAutocompleteField`, dan
        // [SetoranRepository.catatSetoran] untuk baris baru) —
        // tinggal di utils/, bukan screens/, jadi aman diimport dari
        // data/ tanpa membalik arah dependency.
        //
        // Prinsip backfill: TIDAK YAKIN -> NULL. Hanya exact match
        // (setelah normalisasi) terhadap MushafConstants.namaSurah
        // yang diisi; ejaan yang meleset (typo, alias tidak baku)
        // dibiarkan NULL alih-alih ditebak — data kurang lengkap lebih
        // aman daripada nomor surah salah yang mencemari rekap/
        // statistik (lihat diskusi non-breaking enhancement).
        if (from < 11) {
          await m.addColumn(setoranEntry, setoranEntry.surahNoDari);
          await m.addColumn(setoranEntry, setoranEntry.surahNoSampai);

          final baris = await customSelect(
            "SELECT id, surah FROM setoran_entry "
            "WHERE cakupan = 'surah' AND surah IS NOT NULL",
          ).get();

          for (final row in baris) {
            final id = row.read<String>('id');
            final surahText = row.read<String>('surah');
            final (dari, sampai) = MushafConstants.surahNoDariTeks(
              surahText,
            );
            if (dari == null) continue;
            await customStatement(
              'UPDATE setoran_entry '
              'SET surah_no_dari = ?, surah_no_sampai = ? '
              'WHERE id = ?;',
              [dari, sampai, id],
            );
          }
        }
        // v11 -> v12: kolom `penuh` (boolean, nullable) di setoran_entry
        // — menandai apakah setoran cakupan='juz' mencatat rentang juz
        // [juz]-[juzSampai] SECARA PENUH (halaman = turunan deterministik
        // dari batas resmi juz lewat QuranMappingService.juzRangeBoundary)
        // atau SEBAGIAN (halaman = input manual pencatat, divalidasi
        // berada di dalam batas juz). Lihat catatan desain lengkap di
        // SetoranEntry.penuh (setoran_entry_table.dart) untuk kenapa
        // field ini merepresentasikan NIAT pencatat, bukan hasil
        // inferensi dari kebetulan rentang halaman sama dengan batas juz.
        //
        // TIDAK ada backfill untuk baris lama — beda dengan migrasi
        // v10->v11 yang bisa membackfill surah_no_dari/sampai dari teks
        // `surah` yang sudah ada, migrasi ini TIDAK PUNYA sumber data
        // lama yang bisa dipakai menebak nilai `penuh` dengan aman:
        // - Kalau `cakupan != 'juz'` pada baris lama, kolom ini memang
        //   tidak relevan — NULL sesuai desain, sama seperti field lain
        //   yang cuma relevan untuk satu sisi `cakupan` (lihat [surah]
        //   vs [juz]/[juzSampai]).
        // - Kalau `cakupan = 'juz'` pada baris lama, konsep "penuh vs
        //   sebagian" belum ada sama sekali sebelum migrasi ini — TIDAK
        //   ADA CARA aman menebak niat pencatat dulu hanya dari
        //   halaman_dari/halaman_sampai yang tersimpan (kebetulan sama
        //   dengan batas juz BUKAN bukti pencatat memang bermaksud
        //   "penuh", lihat catatan "SENGAJA tidak ada auto-konversi" di
        //   SetoranEntry.penuh). Prinsip "tidak yakin -> NULL" yang sudah
        //   dipakai konsisten di migrasi v10->v11 berlaku di sini juga —
        //   JANGAN menebak jadi true/false secara sepihak.
        //
        // Akibatnya baris lama (apa pun cakupan-nya) akan punya
        // `penuh = NULL` setelah ADD COLUMN — ini SUDAH BENAR DAN AMAN.
        // Lapisan atas (UI/rekap) yang membaca baris lama dengan
        // `penuh = NULL` perlu memperlakukannya seperti data yang belum
        // lengkap (tampilkan halaman apa adanya tanpa label "penuh"/
        // "sebagian") — tapi wiring UI itu DI LUAR CAKUPAN migrasi ini,
        // ditinggalkan sebagai catatan untuk langkah validasi
        // repository/form berikutnya.
        if (from < 12) {
          await m.addColumn(setoranEntry, setoranEntry.penuh);
        }
        // v12 -> v13: kolom `jenis` ('backup'/'restore') di backup_log —
        // sebelumnya tabel ini HANYA mencatat backup (lihat
        // BackupLogRepository.catatBackup); restoreDariBackup() di
        // SettingsProvider tidak mencatat apa pun, jadi tidak ada jejak
        // audit kapan restore terakhir terjadi di device ini, padahal
        // restore adalah operasi paling berisiko di seluruh fitur ini
        // (menghapus SEMUA data lokal lalu ganti dengan data dari Drive).
        //
        // Backfill: `addColumn` dengan `withDefault('backup')` di tabel
        // sudah otomatis mengisi baris lama dengan 'backup' — secara
        // historis benar, karena sebelum migrasi ini seluruh baris yang
        // ada memang berasal dari operasi backup.
        if (from < 13) {
          await m.addColumn(backupLog, backupLog.jenis);
        }
        // v13 -> v14: kolom `durasi_ms` dan `ukuran_bytes` di
        // backup_log — sebelumnya log hanya mencatat status dan
        // jumlah record, tidak ada metrik durasi/ukuran proses (lihat
        // catatan desain lengkap di BackupLog.durasiMs). Ini murni
        // peningkatan observability untuk mempermudah debugging
        // laporan pengguna ("backup lama sekali"/"kenapa gagal
        // terus") — Temuan 11, audit.
        //
        // Backfill: TIDAK ADA. Baris lama tidak punya cara mengetahui
        // durasi/ukuran proses backup/restore yang sudah lewat — NULL
        // apa adanya, sama seperti prinsip "tidak yakin -> NULL" yang
        // sudah dipakai di migrasi v10->v11 dan v11->v12. Lapisan UI
        // (Riwayat Backup) yang membaca baris lama dengan nilai NULL
        // ini perlu menyembunyikan bagian durasi/ukuran, bukan
        // menampilkan "0 detik"/"0 KB" yang salah.
        if (from < 14) {
          await m.addColumn(backupLog, backupLog.durasiMs);
          await m.addColumn(backupLog, backupLog.ukuranBytes);
        }
        // v14 -> v15: fitur libur BERULANG MINGGUAN (mis. "tiap Jumat
        // libur") — lihat catatan desain lengkap di Libur.tipe dan
        // Libur.hariDalamMinggu (libur_table.dart). Sebelumnya Libur
        // hanya mendukung rentang tanggal eksplisit (tanggal_mulai—
        // tanggal_selesai); migrasi ini menambah mode kedua di tabel
        // yang sama, mengikuti pola diskriminator yang sudah dipakai
        // untuk santri_id (global vs personal).
        //
        // Tiga perubahan:
        // 1. Kolom `tipe` (default 0) — baris lama otomatis jadi tipe
        //    "rentang tanggal" (perilaku asli), TIDAK perlu backfill
        //    karena default sudah merepresentasikan makna yang benar
        //    untuk seluruh baris yang ada sebelum migrasi ini.
        // 2. Kolom `hari_dalam_minggu` (nullable) — NULL untuk seluruh
        //    baris lama, karena konsep ini tidak relevan untuk tipe
        //    rentang (lihat CHECK constraint terbaru di libur_table.dart
        //    yang mensyaratkan NULL kalau tipe=0).
        // 3. `tanggal_selesai` dilepas dari NOT NULL supaya bisa NULL
        //    untuk baris tipe mingguan tanpa batas akhir. SQLite tidak
        //    mendukung ALTER COLUMN untuk melepas NOT NULL secara
        //    langsung, jadi dipakai `TableMigration` dengan identity
        //    transform (data lama disalin apa adanya) — pola persis
        //    sama dengan migrasi v6->v7 di atas untuk tabel `santri`.
        //    CHECK constraint baru (tanggal_selesai IS NULL OR >=
        //    tanggal_mulai) otomatis ikut terpasang lewat rebuild tabel
        //    ini, karena Drift membuat ulang tabel dari definisi kelas
        //    `Libur` yang sudah berisi constraint terbaru.
        //
        // Urutan penting: addColumn dulu untuk `tipe`/`hariDalamMinggu`
        // (operasi ringan, ALTER TABLE ADD COLUMN biasa), baru
        // TableMigration untuk melepas NOT NULL `tanggal_selesai` —
        // supaya saat tabel dibangun ulang di langkah TableMigration,
        // kedua kolom baru itu sudah ada dan ikut disalin sebagai
        // bagian dari struktur tabel yang direbuild.
        if (from < 15) {
          await m.addColumn(libur, libur.tipe);
          await m.addColumn(libur, libur.hariDalamMinggu);
          await m.alterTable(
            // ignore: experimental_member_use
            TableMigration(
              libur,
              columnTransformer: {
                // Seluruh kolom disalin apa adanya (identity
                // transform); hanya constraint tanggal_selesai yang
                // berubah (NOT NULL -> nullable), bukan datanya.
              },
            ),
          );
        }
        // Catatan: PRAGMA foreign_keys TIDAK diaktifkan di sini. Baca
        // dokumentasi `setup:` callback di [_openConnection] di bawah
        // — itu SATU-SATUNYA tempat PRAGMA ini diaktifkan, berjalan di
        // level koneksi sqlite3 mentah sebelum migrasi apa pun
        // (termasuk `onUpgrade` ini) dieksekusi. Baris duplikat pernah
        // ada di sini dan sudah dihapus (Temuan 8, audit) karena dua
        // klaim "satu-satunya tempat" yang tumpang tindih dalam file
        // yang sama berisiko membingungkan maintainer masa depan.
      },
    );
  }

  /// Index untuk performa query rekap — lihat skema-database-maqra.md
  /// bagian "Index yang perlu dibuat". Penting karena query rekap
  /// mingguan/bulanan dan "Rekap Grup Wali" selalu filter berdasarkan
  /// rentang tanggal.
  Future<void> _createIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_setoran_santri '
      'ON setoran_entry(santri_id, tanggal);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_setoran_halaqoh '
      'ON setoran_entry(halaqoh_id, tanggal);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_santri_halaqoh '
      'ON santri(halaqoh_id);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_pencatat_halaqoh '
      'ON pencatat(halaqoh_id);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_kehadiran_santri '
      'ON kehadiran(santri_id, tanggal);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_kehadiran_halaqoh '
      'ON kehadiran(halaqoh_id, tanggal);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_ujian_santri '
      'ON ujian_kenaikan(santri_id, tanggal);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_ujian_halaqoh '
      'ON ujian_kenaikan(halaqoh_id, tanggal);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_libur_halaqoh '
      'ON libur(halaqoh_id, tanggal_mulai, tanggal_selesai);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_libur_santri '
      'ON libur(santri_id, tanggal_mulai, tanggal_selesai);',
    );
  }
}

QueryExecutor _openConnection() {
  return driftDatabase(
    name: 'maqra_db',
    native: DriftNativeOptions(
      // databaseDirectory default (path_provider getApplicationDocumentsDirectory)
      // sudah cukup untuk kebutuhan offline-first — file DB persisten per device.
      //
      // `setup` dijalankan langsung di level koneksi sqlite3 mentah,
      // sebelum drift menyentuh koneksi ini sama sekali — ini SATU-
      // SATUNYA tempat PRAGMA foreign_keys diaktifkan di seluruh
      // codebase ini. Mencakup baik `onCreate` maupun `onUpgrade`
      // (lihat [AppDatabase.migration] di atas), karena berjalan
      // sebelum keduanya, bukan sesudah. [AppDatabase] tidak punya
      // `beforeOpen` sendiri untuk PRAGMA ini, jadi TIDAK ADA lapis
      // kedua di level drift — jangan tambahkan
      // `customStatement('PRAGMA foreign_keys = ON;')` di tempat lain
      // manapun (mis. di dalam `onUpgrade`); itu redundan dan pernah
      // jadi sumber kebingungan (Temuan 8, audit) karena menyiratkan
      // ada "satu-satunya tempat" kedua yang bersaing dengan komentar
      // ini (lihat juga test/helpers/test_database.dart untuk pola
      // yang sama di test).
      setup: (rawDb) {
        rawDb.execute('PRAGMA foreign_keys = ON;');
      },
    ),
  );
}