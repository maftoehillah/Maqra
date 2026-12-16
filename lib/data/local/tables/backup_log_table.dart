import 'package:drift/drift.dart';

/// Mencatat riwayat backup DAN restore, ditampilkan di halaman "Riwayat
/// Backup" (Settings).
class BackupLog extends Table {
  TextColumn get id => text()();

  /// Kapan backup/restore terjadi (Unix timestamp)
  IntColumn get timestamp => integer()();

  /// 'backup' atau 'restore'.
  ///
  /// Kolom ditambahkan di migrasi v13 (lihat AppDatabase.migration,
  /// `from < 13`) — sebelum ini tabel HANYA mencatat backup, restore
  /// (operasi paling berisiko di seluruh fitur ini: menghapus SEMUA
  /// data lokal lalu ganti dengan data dari Drive) tidak punya jejak
  /// audit sama sekali. Default `'backup'` dipakai untuk baris lama
  /// lewat migrasi supaya CHECK constraint tetap terpenuhi dan makna
  /// historisnya tetap benar (baris lama memang seluruhnya backup).
  TextColumn get jenis => text()
      .customConstraint("NOT NULL CHECK (jenis IN ('backup', 'restore'))")
      .withDefault(const Constant('backup'))();

  /// 'sukses' atau 'gagal'
  TextColumn get status => text().customConstraint(
    "NOT NULL CHECK (status IN ('sukses', 'gagal'))",
  )();

  /// Jumlah total record yang di-backup/di-restore saat itu
  IntColumn get jumlahRecord => integer()();

  /// ID file di Google Drive App Folder. Untuk baris `jenis = 'backup'`,
  /// dipakai untuk restore nanti; untuk baris `jenis = 'restore'`,
  /// dicatat sebagai referensi file mana yang jadi sumber pemulihan.
  TextColumn get driveFileId => text().nullable()();

  /// Durasi proses backup/restore dalam milidetik, dari mulai sampai
  /// selesai (sukses maupun gagal). Nullable — kolom ditambahkan di
  /// migrasi v14 (lihat AppDatabase.migration, `from < 14`), baris
  /// lama tidak punya data ini dan TIDAK ditebak (beda dari durasi
  /// sungguhan yang bisa menyesatkan kalau diisi angka pura-pura).
  ///
  /// Temuan 11 (audit): tanpa metrik ini, laporan pengguna pesantren
  /// ("backup saya lama sekali") sulit dibedakan dari "gagal karena
  /// auth" hanya lewat status+jumlahRecord yang sudah ada.
  IntColumn get durasiMs => integer().nullable()();

  /// Ukuran total file yang diunggah/diunduh (bytes) — untuk backup:
  /// gabungan JSON snapshot + zip foto (kalau ada); untuk restore:
  /// JSON snapshot yang diunduh + zip foto (kalau ada). Nullable
  /// dengan alasan yang sama seperti [durasiMs] — kolom baru migrasi
  /// v14, baris lama tidak punya data ini.
  IntColumn get ukuranBytes => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
