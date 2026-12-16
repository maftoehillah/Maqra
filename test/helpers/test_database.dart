import 'package:drift/native.dart';
import 'package:maqra/data/local/database.dart';

/// Buat [AppDatabase] baru dengan koneksi SQLite in-memory, khusus untuk
/// testing. Setiap panggilan menghasilkan database kosong yang terpisah
/// (tidak ada state yang bocor antar test), dan `onCreate` di
/// [AppDatabase.migration] tetap jalan seperti biasa (termasuk pembuatan
/// index) karena ini betulan lewat migration strategy yang sama dengan
/// yang dipakai di device asli.
///
/// `setup` di sini dijalankan langsung di level koneksi sqlite3
/// mentah, sebelum drift's migration lifecycle sempat berjalan — ini
/// SATU-SATUNYA tempat `PRAGMA foreign_keys = ON` diaktifkan;
/// [AppDatabase.migration] tidak punya `beforeOpen` sendiri untuk
/// pragma ini, jadi timing di sini (bukan lapis kedua) yang menentukan
/// pragma benar-benar aktif sebelum test apa pun berjalan.
AppDatabase createTestDatabase() {
  return AppDatabase.forTesting(
    NativeDatabase.memory(
      setup: (rawDb) {
        rawDb.execute('PRAGMA foreign_keys = ON;');
      },
    ),
  );
}
