import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';

import '../../helpers/test_database.dart';

/// Test ini memverifikasi pertahanan lapis kedua di level SQLite: CHECK
/// constraint dan index yang didefinisikan di
/// skema-database-maqra.md harus benar-benar terbentuk saat `onCreate`
/// jalan — bukan cuma didokumentasikan di komentar kode. Repository
/// layer sudah menjaga path normal lewat enum, tapi kalau suatu saat ada
/// jalur lain yang menulis SQL mentah (mis. proses merge Fase 2/3),
/// constraint di DB inilah yang jadi pengaman terakhir.
void main() {
  late AppDatabase db;

  setUp(() {
    db = createTestDatabase();
  });

  tearDown(() async {
    await db.close();
  });

  group('CHECK constraint — setoran_entry', () {
    Future<void> insertSantriAndPencatatPrereq() async {
      await db.customStatement(
        "INSERT INTO halaqoh (id, nama, created_at, updated_at, is_archived) "
        "VALUES ('h1', 'Halaqoh Test', 0, 0, 0);",
      );
      await db.customStatement(
        "INSERT INTO pencatat (id, halaqoh_id, nama, peran, created_at, updated_at) "
        "VALUES ('p1', 'h1', 'Ustadz Test', 'utama', 0, 0);",
      );
      await db.customStatement(
        "INSERT INTO santri (id, halaqoh_id, nama, kelas, no_wa_wali, nama_wali, "
        "created_at, updated_at, is_archived) "
        "VALUES ('s1', 'h1', 'Santri Test', 'Kelas 1', '628123', 'Wali Test', 0, 0, 0);",
      );
    }

    test('menolak nilai jenis di luar ziyadah/murojaah', () async {
      await insertSantriAndPencatatPrereq();

      expect(
        () => db.customStatement(
          "INSERT INTO setoran_entry (id, santri_id, halaqoh_id, "
          "dicatat_oleh_pencatat_id, jenis, tipe_input, penilaian, tanggal, "
          "created_at, updated_at) VALUES ('e1', 's1', 'h1', 'p1', "
          "'jenis_ngasal', 'per_ayat', 'lancar', 0, 0, 0);",
        ),
        throwsA(anything),
      );
    });

    test('menolak nilai tipe_input di luar per_ayat/per_halaman', () async {
      await insertSantriAndPencatatPrereq();

      expect(
        () => db.customStatement(
          "INSERT INTO setoran_entry (id, santri_id, halaqoh_id, "
          "dicatat_oleh_pencatat_id, jenis, tipe_input, penilaian, tanggal, "
          "created_at, updated_at) VALUES ('e1', 's1', 'h1', 'p1', "
          "'ziyadah', 'tipe_ngasal', 'lancar', 0, 0, 0);",
        ),
        throwsA(anything),
      );
    });

    test('menolak nilai penilaian di luar 3 opsi yang ditentukan', () async {
      await insertSantriAndPencatatPrereq();

      expect(
        () => db.customStatement(
          "INSERT INTO setoran_entry (id, santri_id, halaqoh_id, "
          "dicatat_oleh_pencatat_id, jenis, tipe_input, penilaian, tanggal, "
          "created_at, updated_at) VALUES ('e1', 's1', 'h1', 'p1', "
          "'ziyadah', 'per_ayat', 'nilai_ngasal', 0, 0, 0);",
        ),
        throwsA(anything),
      );
    });

    test(
      'menolak media_type di luar foto/video (tapi null tetap boleh)',
      () async {
        await insertSantriAndPencatatPrereq();

        expect(
          () => db.customStatement(
            "INSERT INTO setoran_entry (id, santri_id, halaqoh_id, "
            "dicatat_oleh_pencatat_id, jenis, tipe_input, penilaian, tanggal, "
            "media_type, created_at, updated_at) VALUES ('e1', 's1', 'h1', "
            "'p1', 'ziyadah', 'per_ayat', 'lancar', 0, 'audio', 0, 0);",
          ),
          throwsA(anything),
        );

        // media_type NULL harus tetap diterima (kolom nullable).
        await db.customStatement(
          "INSERT INTO setoran_entry (id, santri_id, halaqoh_id, "
          "dicatat_oleh_pencatat_id, jenis, tipe_input, penilaian, tanggal, "
          "created_at, updated_at) VALUES ('e2', 's1', 'h1', 'p1', 'ziyadah', "
          "'per_ayat', 'lancar', 0, 0, 0);",
        );
        final count = await db
            .customSelect('SELECT COUNT(*) AS c FROM setoran_entry')
            .map((r) => r.read<int>('c'))
            .getSingle();
        expect(count, 1);
      },
    );
  });

  group('CHECK constraint — backup_log', () {
    test('menolak status di luar sukses/gagal', () async {
      expect(
        () => db.customStatement(
          "INSERT INTO backup_log (id, timestamp, status, jumlah_record) "
          "VALUES ('b1', 0, 'status_ngasal', 0);",
        ),
        throwsA(anything),
      );
    });
  });

  group('Foreign key onDelete behavior', () {
    test('PRAGMA foreign_keys benar-benar ON di koneksi test', () async {
      final result = await db
          .customSelect('PRAGMA foreign_keys;')
          .map((r) => r.read<int>('foreign_keys'))
          .getSingle();
      expect(
        result,
        1,
        reason:
            'PRAGMA foreign_keys harus 1 (ON) — kalau ini gagal, berarti '
            '`setup:` di createTestDatabase() belum benar-benar jalan '
            'sebelum test lain mengeksekusi statement.',
      );
    });

    test('DIAGNOSTIK: santri.halaqoh_id benar-benar terdaftar sebagai FK '
        'di schema (PRAGMA foreign_key_list)', () async {
      final fkList = await db
          .customSelect("PRAGMA foreign_key_list('santri');")
          .get();

      // Kalau list ini kosong, berarti drift TIDAK menulis FK clause
      // untuk tabel santri sama sekali di CREATE TABLE — artinya
      // masalahnya bukan di pragma foreign_keys, tapi skema tabel itu
      // sendiri tidak punya FK constraint yang bisa ditegakkan.
      expect(
        fkList,
        isNotEmpty,
        reason:
            'Kalau ini kosong: tabel santri tidak punya FOREIGN KEY '
            'clause sama sekali di schema-nya, jadi PRAGMA foreign_keys '
            'ON pun tidak ada yang mau ditegakkan. Print isi CREATE '
            'TABLE santri via: SELECT sql FROM sqlite_master WHERE '
            "name = 'santri' untuk konfirmasi.",
      );

      // Kalau ada, print detailnya supaya kelihatan kolomnya benar
      // (halaqoh_id -> halaqoh.id) dan on_delete-nya CASCADE.
      for (final row in fkList) {
        // ignore: avoid_print
        print('FK santri: ${row.data}');
      }
    });

    test('DIAGNOSTIK: isi CREATE TABLE santri dari sqlite_master', () async {
      final row = await db
          .customSelect(
            "SELECT sql FROM sqlite_master WHERE type = 'table' "
            "AND name = 'santri';",
          )
          .getSingle();
      // ignore: avoid_print
      print('CREATE TABLE santri: ${row.data['sql']}');
    });

    test('hapus halaqoh cascade menghapus santri di dalamnya', () async {
      await db.customStatement(
        "INSERT INTO halaqoh (id, nama, created_at, updated_at, is_archived) "
        "VALUES ('h1', 'Halaqoh Test', 0, 0, 0);",
      );
      await db.customStatement(
        "INSERT INTO santri (id, halaqoh_id, nama, kelas, no_wa_wali, "
        "nama_wali, created_at, updated_at, is_archived) VALUES ('s1', 'h1', "
        "'Santri Test', 'Kelas 1', '628123', 'Wali Test', 0, 0, 0);",
      );

      // Diagnostik tambahan: cek dulu apakah foreign_key_check melihat
      // relasi ini sebagai valid sebelum delete (harus kosong/tidak ada
      // violation).
      final preCheck = await db.customSelect('PRAGMA foreign_key_check;').get();
      // ignore: avoid_print
      print('foreign_key_check sebelum delete: ${preCheck.length} baris');

      await db.customStatement("DELETE FROM halaqoh WHERE id = 'h1';");

      final count = await db
          .customSelect('SELECT COUNT(*) AS c FROM santri')
          .map((r) => r.read<int>('c'))
          .getSingle();
      expect(count, 0);
    });

    test('restrict mencegah hapus pencatat yang masih dirujuk '
        'setoran_entry (langsung via SQL, bukan lewat repository)', () async {
      await db.customStatement(
        "INSERT INTO halaqoh (id, nama, created_at, updated_at, is_archived) "
        "VALUES ('h1', 'Halaqoh Test', 0, 0, 0);",
      );
      await db.customStatement(
        "INSERT INTO pencatat (id, halaqoh_id, nama, peran, created_at, "
        "updated_at) VALUES ('p1', 'h1', 'Ustadz Test', 'utama', 0, 0);",
      );
      await db.customStatement(
        "INSERT INTO santri (id, halaqoh_id, nama, kelas, no_wa_wali, "
        "nama_wali, created_at, updated_at, is_archived) VALUES ('s1', 'h1', "
        "'Santri Test', 'Kelas 1', '628123', 'Wali Test', 0, 0, 0);",
      );
      await db.customStatement(
        "INSERT INTO setoran_entry (id, santri_id, halaqoh_id, "
        "dicatat_oleh_pencatat_id, jenis, tipe_input, penilaian, tanggal, "
        "created_at, updated_at) VALUES ('e1', 's1', 'h1', 'p1', 'ziyadah', "
        "'per_ayat', 'lancar', 0, 0, 0);",
      );

      expect(
        () => db.customStatement("DELETE FROM pencatat WHERE id = 'p1';"),
        throwsA(anything),
      );
    });
  });

  group('Index yang didefinisikan di migration', () {
    test('semua 4 index dari skema tercipta di sqlite_master', () async {
      final indexNames = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'index' "
            "AND name LIKE 'idx_%'",
          )
          .map((r) => r.read<String>('name'))
          .get();

      expect(
        indexNames,
        containsAll([
          'idx_setoran_santri',
          'idx_setoran_halaqoh',
          'idx_santri_halaqoh',
          'idx_pencatat_halaqoh',
        ]),
      );
    });
  });
}
