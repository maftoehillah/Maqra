import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/data/repositories/kehadiran_repository.dart';
import 'package:maqra/data/repositories/libur_repository.dart';
import 'package:maqra/data/repositories/rekap_kertas.dart';
import 'package:maqra/data/repositories/santri_repository.dart';
import 'package:maqra/data/repositories/setoran_repository.dart';
import 'package:maqra/data/repositories/ujian_kenaikan_repository.dart';
import 'package:maqra/services/quran_mapping_service.dart';
import 'package:maqra/utils/timestamp.dart';

import '../../helpers/test_database.dart';

void main() {
  group('susunBarisRekapKertas — logic murni', () {
    test('menghasilkan 1 baris kosong per tanggal tanpa aktivitas', () {
      final rows = susunBarisRekapKertas(
        setoranEntries: const [],
        kehadiranEntries: const [],
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 3),
      );

      expect(rows, hasLength(3));
      expect(rows.every((r) => r.isKosong), isTrue);
      expect(rows[0].tanggal, DateTime(2026, 7, 1));
      expect(rows[2].tanggal, DateTime(2026, 7, 3));
    });

    test('baris kehadiran menembus dua kolom, tidak diisi setoran', () {
      final kehadiran = _buatKehadiran(
        tanggal: DateTime(2026, 7, 2),
        status: 'izin',
        catatan: 'Pulang kampung',
      );

      final rows = susunBarisRekapKertas(
        setoranEntries: const [],
        kehadiranEntries: [kehadiran],
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 3),
      );

      expect(rows, hasLength(3));
      final rowIzin = rows[1];
      expect(rowIzin.isKehadiran, isTrue);
      expect(rowIzin.statusKehadiran, StatusKehadiran.izin);
      expect(rowIzin.catatanKehadiran, 'Pulang kampung');
      expect(rowIzin.murojaah, isNull);
      expect(rowIzin.ziyadah, isNull);
    });

    test('kehadiran menang atas setoran di tanggal yang sama (seharusnya '
        'tidak terjadi bersamaan, tapi kalau terjadi, kehadiran diprioritaskan)', () {
      final setoran = _buatSetoranPerAyat(
        tanggal: DateTime(2026, 7, 2),
        jenis: 'ziyadah',
      );
      final kehadiran = _buatKehadiran(
        tanggal: DateTime(2026, 7, 2),
        status: 'sakit',
      );

      final rows = susunBarisRekapKertas(
        setoranEntries: [setoran],
        kehadiranEntries: [kehadiran],
        dari: DateTime(2026, 7, 2),
        sampai: DateTime(2026, 7, 2),
      );

      expect(rows, hasLength(1));
      expect(rows.first.isKehadiran, isTrue);
      expect(rows.first.statusKehadiran, StatusKehadiran.sakit);
    });

    test('murojaah dan ziyadah pada tanggal sama disatukan jadi 1 baris', () {
      final murojaah = _buatSetoranPerHalaman(
        tanggal: DateTime(2026, 7, 5),
        jenis: 'murojaah',
        juz: 3,
        halamanDari: 1,
        halamanSampai: 2,
        penilaian: 'ada_diulang',
      );
      final ziyadah = _buatSetoranPerAyat(
        tanggal: DateTime(2026, 7, 5),
        jenis: 'ziyadah',
        surah: 'Al-Baqarah',
        ayatDari: 40,
        ayatSampai: 45,
      );

      final rows = susunBarisRekapKertas(
        setoranEntries: [murojaah, ziyadah],
        kehadiranEntries: const [],
        dari: DateTime(2026, 7, 5),
        sampai: DateTime(2026, 7, 5),
      );

      expect(rows, hasLength(1));
      final row = rows.first;
      expect(row.murojaah!.namaSurahAtauJuz, 'Juz 3');
      // Baris kedua sel HANYA "Hal. X-Y" — TIDAK mengulang label Juz
      // yang sudah tampil di namaSurahAtauJuz (baris pertama). Lihat
      // catatan desain lengkap di _selFromSetoran (rekap_kertas.dart).
      expect(row.murojaah!.keteranganAyatAtauHalaman, 'Hal. 1-2');
      expect(row.murojaah!.penilaianLabel, 'Ada Diulang');
      expect(row.ziyadah!.namaSurahAtauJuz, 'Al-Baqarah');
      expect(row.ziyadah!.keteranganAyatAtauHalaman, 'Ayat 40-45');
    });

    test('2 entri jenis sama di tanggal sama menghasilkan 2 baris, '
        'bukan menimpa satu sama lain', () {
      final ziyadah1 = _buatSetoranPerAyat(
        tanggal: DateTime(2026, 7, 5),
        jenis: 'ziyadah',
        surah: 'Al-Baqarah',
        ayatDari: 1,
        ayatSampai: 10,
      );
      final ziyadah2 = _buatSetoranPerAyat(
        tanggal: DateTime(2026, 7, 5),
        jenis: 'ziyadah',
        surah: 'Al-Baqarah',
        ayatDari: 11,
        ayatSampai: 20,
      );

      final rows = susunBarisRekapKertas(
        setoranEntries: [ziyadah1, ziyadah2],
        kehadiranEntries: const [],
        dari: DateTime(2026, 7, 5),
        sampai: DateTime(2026, 7, 5),
      );

      expect(rows, hasLength(2));
      expect(rows[0].ziyadah!.keteranganAyatAtauHalaman, 'Ayat 1-10');
      expect(rows[0].murojaah, isNull);
      expect(rows[1].ziyadah!.keteranganAyatAtauHalaman, 'Ayat 11-20');
      expect(rows[1].murojaah, isNull);
      // Kedua baris tetap tanggal yang sama.
      expect(rows[0].tanggal, rows[1].tanggal);
    });

    test('ayat/halaman 1 unit (dari == sampai) tidak menampilkan rentang', () {
      final ziyadah = _buatSetoranPerAyat(
        tanggal: DateTime(2026, 7, 5),
        jenis: 'ziyadah',
        surah: 'Al-Fatihah',
        ayatDari: 1,
        ayatSampai: 1,
      );

      final rows = susunBarisRekapKertas(
        setoranEntries: [ziyadah],
        kehadiranEntries: const [],
        dari: DateTime(2026, 7, 5),
        sampai: DateTime(2026, 7, 5),
      );

      expect(rows.first.ziyadah!.keteranganAyatAtauHalaman, 'Ayat 1');
    });

    test(
      'cakupan Juz+Halaman: keteranganAyatAtauHalaman murni "Hal. X-Y", '
      'TIDAK mengulang label Juz yang sudah tampil di namaSurahAtauJuz',
      () {
        final murojaah = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 5),
          jenis: 'murojaah',
          juz: 3,
          halamanDari: 41,
          halamanSampai: 42,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: [murojaah],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 5),
          sampai: DateTime(2026, 7, 5),
        );

        expect(rows.first.murojaah!.namaSurahAtauJuz, 'Juz 3');
        expect(
          rows.first.murojaah!.keteranganAyatAtauHalaman,
          'Hal. 41-42',
        );
      },
    );

    test(
      'cakupan Juz+Halaman rentang juz (juzSampai terisi): '
      'keteranganAyatAtauHalaman TETAP murni "Hal. X-Y" — label rentang '
      'Juz "Juz 5 - 7" sudah cukup tampil sekali di namaSurahAtauJuz',
      () {
        final murojaah = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 5),
          jenis: 'murojaah',
          juz: 5,
          juzSampai: 7,
          halamanDari: 90,
          halamanSampai: 135,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: [murojaah],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 5),
          sampai: DateTime(2026, 7, 5),
        );

        expect(rows.first.murojaah!.namaSurahAtauJuz, 'Juz 5 - 7');
        expect(
          rows.first.murojaah!.keteranganAyatAtauHalaman,
          'Hal. 90-135',
        );
      },
    );

    test(
      'cakupan Surah+Halaman TIDAK terpengaruh perubahan format Juz — '
      'tetap "Hal. X-Y" polos tanpa nama surah diulang',
      () {
        final ziyadah = _buatSetoranSurahHalaman(
          tanggal: DateTime(2026, 7, 5),
          jenis: 'ziyadah',
          surah: 'Al-Baqarah',
          surahNoDari: 2,
          halamanDari: 5,
          halamanSampai: 6,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: [ziyadah],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 5),
          sampai: DateTime(2026, 7, 5),
        );

        expect(rows.first.ziyadah!.namaSurahAtauJuz, 'Al-Baqarah');
        expect(rows.first.ziyadah!.keteranganAyatAtauHalaman, 'Hal. 5-6');
      },
    );

    test('rentang tanggal berbeda jam tetap dianggap tanggal kalender sama', () {
      // Tanggal setoran tersimpan dengan jam siang, rentang dari/sampai
      // adalah awal & akhir hari — keduanya harus match by calendar day.
      final ziyadah = _buatSetoranPerAyat(
        tanggal: DateTime(2026, 7, 5, 14, 30),
        jenis: 'ziyadah',
      );

      final rows = susunBarisRekapKertas(
        setoranEntries: [ziyadah],
        kehadiranEntries: const [],
        dari: DateTime(2026, 7, 5),
        sampai: DateTime(2026, 7, 5, 23, 59, 59),
      );

      expect(rows, hasLength(1));
      expect(rows.first.ziyadah, isNotNull);
    });
  });

  group('susunBarisRekapKertas — libur', () {
    test('tanggal libur tanpa aktivitas jadi baris libur, bukan kosong', () {
      final libur = _buatLibur(
        tanggalMulai: DateTime(2026, 7, 2),
        label: 'Libur Jumat',
      );

      final rows = susunBarisRekapKertas(
        setoranEntries: const [],
        kehadiranEntries: const [],
        liburEntries: [libur],
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 3),
      );

      expect(rows, hasLength(3));
      expect(rows[0].isKosong, isTrue);
      expect(rows[1].isLibur, isTrue);
      expect(rows[1].labelLibur, 'Libur Jumat');
      expect(rows[1].isKosong, isFalse);
      expect(rows[2].isKosong, isTrue);
    });

    test('rentang libur multi-hari ter-expand jadi satu baris per tanggal', () {
      final libur = _buatLibur(
        tanggalMulai: DateTime(2026, 7, 10),
        tanggalSelesai: DateTime(2026, 7, 12),
        label: 'Libur Idul Fitri',
      );

      final rows = susunBarisRekapKertas(
        setoranEntries: const [],
        kehadiranEntries: const [],
        liburEntries: [libur],
        dari: DateTime(2026, 7, 9),
        sampai: DateTime(2026, 7, 13),
      );

      expect(rows, hasLength(5));
      expect(rows[0].isLibur, isFalse); // 9 Jul, di luar rentang libur
      expect(rows[1].isLibur, isTrue); // 10 Jul
      expect(rows[2].isLibur, isTrue); // 11 Jul
      expect(rows[3].isLibur, isTrue); // 12 Jul
      expect(rows[4].isLibur, isFalse); // 13 Jul, di luar rentang libur
      expect(
        rows.sublist(1, 4).every((r) => r.labelLibur == 'Libur Idul Fitri'),
        isTrue,
      );
    });

    test('kehadiran menang atas libur pada tanggal yang sama', () {
      final libur = _buatLibur(
        tanggalMulai: DateTime(2026, 7, 2),
        label: 'Libur Jumat',
      );
      final kehadiran = _buatKehadiran(
        tanggal: DateTime(2026, 7, 2),
        status: 'sakit',
      );

      final rows = susunBarisRekapKertas(
        setoranEntries: const [],
        kehadiranEntries: [kehadiran],
        liburEntries: [libur],
        dari: DateTime(2026, 7, 2),
        sampai: DateTime(2026, 7, 2),
      );

      expect(rows, hasLength(1));
      expect(rows.first.isKehadiran, isTrue);
      expect(rows.first.isLibur, isFalse);
      expect(rows.first.statusKehadiran, StatusKehadiran.sakit);
    });

    test('setoran menang atas libur pada tanggal yang sama', () {
      final libur = _buatLibur(
        tanggalMulai: DateTime(2026, 7, 2),
        label: 'Libur Jumat',
      );
      final ziyadah = _buatSetoranPerAyat(
        tanggal: DateTime(2026, 7, 2),
        jenis: 'ziyadah',
      );

      final rows = susunBarisRekapKertas(
        setoranEntries: [ziyadah],
        kehadiranEntries: const [],
        liburEntries: [libur],
        dari: DateTime(2026, 7, 2),
        sampai: DateTime(2026, 7, 2),
      );

      expect(rows, hasLength(1));
      expect(rows.first.isLibur, isFalse);
      expect(rows.first.ziyadah, isNotNull);
    });

    test('libur personal menang atas libur global di tanggal overlap', () {
      final global = _buatLibur(
        tanggalMulai: DateTime(2026, 7, 2),
        label: 'Libur Jumat',
      );
      final personal = _buatLibur(
        tanggalMulai: DateTime(2026, 7, 2),
        santriId: 'santri-test',
        label: 'Pulang kampung',
      );

      final rows = susunBarisRekapKertas(
        setoranEntries: const [],
        kehadiranEntries: const [],
        // Global didaftarkan lebih dulu — hasil harus tetap personal
        // yang menang, terlepas dari urutan kemunculan di list.
        liburEntries: [global, personal],
        dari: DateTime(2026, 7, 2),
        sampai: DateTime(2026, 7, 2),
      );

      expect(rows, hasLength(1));
      expect(rows.first.isLibur, isTrue);
      expect(rows.first.labelLibur, 'Pulang kampung');
    });

    test(
      'libur global tidak menimpa libur personal walau didaftar belakangan',
      () {
        final personal = _buatLibur(
          tanggalMulai: DateTime(2026, 7, 2),
          santriId: 'santri-test',
          label: 'Pulang kampung',
        );
        final global = _buatLibur(
          tanggalMulai: DateTime(2026, 7, 2),
          label: 'Libur Jumat',
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: const [],
          kehadiranEntries: const [],
          liburEntries: [personal, global],
          dari: DateTime(2026, 7, 2),
          sampai: DateTime(2026, 7, 2),
        );

        expect(rows, hasLength(1));
        expect(rows.first.labelLibur, 'Pulang kampung');
      },
    );

    // --- Tahap 5/8 — libur berulang mingguan (tipe=1) ---
    //
    // Semua tanggal di bawah diverifikasi manual terhadap konvensi
    // DateTime.weekday (1=Senin..7=Minggu): 3 Jul 2026 = Jumat, 10 Jul
    // 2026 = Jumat, 17 Jul 2026 = Jumat.
    test(
      'rekap 14 hari, libur tipe:1 Jumat tanpa batas mulai jauh sebelum '
      'rentang → isLibur true tepat di hari Jumat saja',
      () {
        final liburJumat = _buatLibur(
          tanggalMulai: DateTime(2025, 1, 1),
          label: 'Libur Jumat',
          tipe: 1,
          hariDalamMinggu: DateTime.friday,
        );

        final dari = DateTime(2026, 7, 1);
        final sampai = DateTime(2026, 7, 14);
        final rows = susunBarisRekapKertas(
          setoranEntries: const [],
          kehadiranEntries: const [],
          liburEntries: [liburJumat],
          dari: dari,
          sampai: sampai,
        );

        expect(rows, hasLength(14));
        for (final row in rows) {
          final seharusnyaLibur = row.tanggal.weekday == DateTime.friday;
          expect(
            row.isLibur,
            seharusnyaLibur,
            reason: '${row.tanggal} (weekday ${row.tanggal.weekday})',
          );
        }
      },
    );

    test(
      'libur mingguan tanggalMulai jatuh DI TENGAH rentang rekap → Jumat '
      'sebelum tanggalMulai tetap false, sesudahnya true',
      () {
        // 10 Jul 2026 (Jumat) jadi tanggalMulai — Jumat sebelumnya (3
        // Jul) ada di dalam rentang rekap tapi tidak boleh libur.
        final liburJumat = _buatLibur(
          tanggalMulai: DateTime(2026, 7, 10),
          label: 'Libur Jumat',
          tipe: 1,
          hariDalamMinggu: DateTime.friday,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: const [],
          kehadiranEntries: const [],
          liburEntries: [liburJumat],
          dari: DateTime(2026, 7, 1),
          sampai: DateTime(2026, 7, 14),
        );

        final jumatSebelum = rows.firstWhere(
          (r) => r.tanggal == DateTime(2026, 7, 3),
        );
        final jumatSesudah = rows.firstWhere(
          (r) => r.tanggal == DateTime(2026, 7, 10),
        );

        expect(jumatSebelum.isLibur, isFalse);
        expect(jumatSesudah.isLibur, isTrue);
      },
    );

    test(
      'libur mingguan dengan tanggalSelesai diisi, jatuh di tengah rentang '
      '→ Jumat setelah tanggalSelesai kembali isLibur false',
      () {
        // Batas akhir 10 Jul 2026 (Jumat) — Jumat setelahnya (17 Jul)
        // masih ada di dalam rentang rekap tapi sudah lewat batas.
        final liburJumat = _buatLibur(
          tanggalMulai: DateTime(2025, 1, 1),
          tanggalSelesai: DateTime(2026, 7, 10),
          label: 'Libur Jumat',
          tipe: 1,
          hariDalamMinggu: DateTime.friday,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: const [],
          kehadiranEntries: const [],
          liburEntries: [liburJumat],
          dari: DateTime(2026, 7, 1),
          sampai: DateTime(2026, 7, 20),
        );

        final jumatDalamBatas = rows.firstWhere(
          (r) => r.tanggal == DateTime(2026, 7, 10),
        );
        final jumatSetelahBatas = rows.firstWhere(
          (r) => r.tanggal == DateTime(2026, 7, 17),
        );

        expect(jumatDalamBatas.isLibur, isTrue);
        expect(jumatSetelahBatas.isLibur, isFalse);
      },
    );

    test(
      'personal (tipe:0) vs global (tipe:1) bertumpuk di tanggal sama → '
      'personal tetap menang',
      () {
        // 3 Jul 2026 adalah Jumat — global mingguan cocok di tanggal
        // yang sama dengan personal rentang.
        final globalMingguan = _buatLibur(
          tanggalMulai: DateTime(2025, 1, 1),
          label: 'Libur Jumat',
          tipe: 1,
          hariDalamMinggu: DateTime.friday,
        );
        final personalRentang = _buatLibur(
          tanggalMulai: DateTime(2026, 7, 3),
          santriId: 'santri-test',
          label: 'Pulang kampung',
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: const [],
          kehadiranEntries: const [],
          liburEntries: [globalMingguan, personalRentang],
          dari: DateTime(2026, 7, 3),
          sampai: DateTime(2026, 7, 3),
        );

        expect(rows, hasLength(1));
        expect(rows.first.isLibur, isTrue);
        expect(rows.first.labelLibur, 'Pulang kampung');
      },
    );

    test(
      'label pada row hasil ekspansi mingguan == label baris tipe:1 '
      'aslinya, bukan placeholder',
      () {
        final liburJumat = _buatLibur(
          tanggalMulai: DateTime(2025, 1, 1),
          label: 'Libur Jumat Rutin Pondok',
          tipe: 1,
          hariDalamMinggu: DateTime.friday,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: const [],
          kehadiranEntries: const [],
          liburEntries: [liburJumat],
          dari: DateTime(2026, 7, 3),
          sampai: DateTime(2026, 7, 3),
        );

        expect(rows, hasLength(1));
        expect(rows.first.labelLibur, 'Libur Jumat Rutin Pondok');
      },
    );
  });

  group('susunBarisRekapKertas — ujian kenaikan', () {
    test('baris ujian kenaikan menembus dua kolom, tidak diisi setoran', () {
      final ujian = _buatUjianKenaikan(
        tanggal: DateTime(2026, 7, 2),
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: 'lulus',
      );

      final rows = susunBarisRekapKertas(
        setoranEntries: const [],
        kehadiranEntries: const [],
        ujianKenaikanEntries: [ujian],
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 3),
      );

      expect(rows, hasLength(3));
      final rowUjian = rows[1];
      expect(rowUjian.isUjianKenaikan, isTrue);
      expect(rowUjian.ujianKenaikan!.cakupan, 'Juz 5');
      expect(rowUjian.ujianKenaikan!.jenisTes, "Tasmi'");
      expect(rowUjian.ujianKenaikan!.hasilLabel, 'Lulus');
      expect(rowUjian.murojaah, isNull);
      expect(rowUjian.ziyadah, isNull);
    });

    test('ujian kenaikan menang atas setoran di tanggal yang sama', () {
      final setoran = _buatSetoranPerAyat(
        tanggal: DateTime(2026, 7, 2),
        jenis: 'ziyadah',
      );
      final ujian = _buatUjianKenaikan(
        tanggal: DateTime(2026, 7, 2),
        hasil: 'tidak_lulus',
      );

      final rows = susunBarisRekapKertas(
        setoranEntries: [setoran],
        kehadiranEntries: const [],
        ujianKenaikanEntries: [ujian],
        dari: DateTime(2026, 7, 2),
        sampai: DateTime(2026, 7, 2),
      );

      expect(rows, hasLength(1));
      expect(rows.first.isUjianKenaikan, isTrue);
      expect(rows.first.ujianKenaikan!.hasilLabel, 'Tidak Lulus');
    });

    test('ujian kenaikan menang atas kehadiran di tanggal yang sama', () {
      final kehadiran = _buatKehadiran(
        tanggal: DateTime(2026, 7, 2),
        status: 'sakit',
      );
      final ujian = _buatUjianKenaikan(tanggal: DateTime(2026, 7, 2));

      final rows = susunBarisRekapKertas(
        setoranEntries: const [],
        kehadiranEntries: [kehadiran],
        ujianKenaikanEntries: [ujian],
        dari: DateTime(2026, 7, 2),
        sampai: DateTime(2026, 7, 2),
      );

      expect(rows, hasLength(1));
      expect(rows.first.isUjianKenaikan, isTrue);
      expect(rows.first.isKehadiran, isFalse);
    });

    test('ujian kenaikan menang atas libur di tanggal yang sama', () {
      final libur = _buatLibur(tanggalMulai: DateTime(2026, 7, 2));
      final ujian = _buatUjianKenaikan(tanggal: DateTime(2026, 7, 2));

      final rows = susunBarisRekapKertas(
        setoranEntries: const [],
        kehadiranEntries: const [],
        liburEntries: [libur],
        ujianKenaikanEntries: [ujian],
        dari: DateTime(2026, 7, 2),
        sampai: DateTime(2026, 7, 2),
      );

      expect(rows, hasLength(1));
      expect(rows.first.isUjianKenaikan, isTrue);
      expect(rows.first.isLibur, isFalse);
    });

    test(
      'dua percobaan ujian pada tanggal sama — hanya yang TERAKHIR '
      'tercatat (createdAt terbesar) yang dipakai, apa pun urutan '
      'kemunculan di list',
      () {
        final percobaanPertama = _buatUjianKenaikan(
          tanggal: DateTime(2026, 7, 2),
          hasil: 'tidak_lulus',
          createdAt: 1000,
        );
        final percobaanKedua = _buatUjianKenaikan(
          tanggal: DateTime(2026, 7, 2),
          hasil: 'lulus',
          createdAt: 2000,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: const [],
          kehadiranEntries: const [],
          // Didaftarkan tidak berurutan waktu — hasil harus tetap
          // mengambil createdAt terbesar (percobaanKedua).
          ujianKenaikanEntries: [percobaanKedua, percobaanPertama],
          dari: DateTime(2026, 7, 2),
          sampai: DateTime(2026, 7, 2),
        );

        expect(rows, hasLength(1));
        expect(rows.first.ujianKenaikan!.hasilLabel, 'Lulus');
      },
    );

    test('tanggal tanpa ujian kenaikan tetap tersusun seperti biasa', () {
      final ujian = _buatUjianKenaikan(tanggal: DateTime(2026, 7, 2));
      final murojaah = _buatSetoranPerHalaman(
        tanggal: DateTime(2026, 7, 5),
        jenis: 'murojaah',
      );

      final rows = susunBarisRekapKertas(
        setoranEntries: [murojaah],
        kehadiranEntries: const [],
        ujianKenaikanEntries: [ujian],
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 5),
      );

      expect(rows, hasLength(5));
      expect(rows[1].isUjianKenaikan, isTrue);
      expect(rows[4].isUjianKenaikan, isFalse);
      expect(rows[4].murojaah, isNotNull);
    });
  });

  group('SetoranRepository.rekapKertasSantri — integrasi database', () {
    late AppDatabase db;
    late HalaqohRepository halaqohRepo;
    late SantriRepository santriRepo;
    late SetoranRepository setoranRepo;
    late KehadiranRepository kehadiranRepo;
    late LiburRepository liburRepo;
    late UjianKenaikanRepository ujianKenaikanRepo;
    late String halaqohId;
    late String pencatatId;
    late String santriId;

    setUp(() async {
      db = createTestDatabase();
      halaqohRepo = HalaqohRepository(db);
      santriRepo = SantriRepository(db);
      setoranRepo = SetoranRepository(db);
      kehadiranRepo = KehadiranRepository(db);
      liburRepo = LiburRepository(db);
      ujianKenaikanRepo = UjianKenaikanRepository(db);

      final halaqoh = await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Ar-Rahman',
        namaPencatatUtama: 'Ustadz Ahmad',
      );
      halaqohId = halaqoh.id;
      pencatatId = halaqoh.dibuatOlehPencatatId!;

      final santri = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );
      santriId = santri.id;
    });

    tearDown(() async {
      await db.close();
    });

    test('menggabungkan setoran dan kehadiran satu santri jadi baris '
        'terurut tanggal', () async {
      await setoranRepo.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.ziyadah,
        cakupan: CakupanSetoran.surah,
        tipeInput: TipeInputSetoran.perAyat,
        surah: 'Al-Baqarah',
        ayatDari: 1,
        ayatSampai: 10,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 1),
      );
      await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 2),
        status: StatusKehadiran.sakit,
      );
      await setoranRepo.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.murojaah,
        cakupan: CakupanSetoran.juz,
        tipeInput: TipeInputSetoran.perHalaman,
        juz: 1,
        halamanDari: 1,
        halamanSampai: 2,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 3),
      );

      final hasil = await setoranRepo.rekapKertasSantri(
        santriId: santriId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 3),
      );
      final rows = hasil.rows;

      expect(rows, hasLength(3));
      expect(rows[0].ziyadah, isNotNull);
      expect(rows[1].isKehadiran, isTrue);
      expect(rows[1].statusKehadiran, StatusKehadiran.sakit);
      expect(rows[2].murojaah, isNotNull);
    });

    test('mode hanyaMurojaah menyaring entri ziyadah, kehadiran tetap '
        'muncul', () async {
      await setoranRepo.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.ziyadah,
        cakupan: CakupanSetoran.surah,
        tipeInput: TipeInputSetoran.perAyat,
        surah: 'Al-Baqarah',
        ayatDari: 1,
        ayatSampai: 10,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 1),
      );
      await setoranRepo.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.murojaah,
        cakupan: CakupanSetoran.juz,
        tipeInput: TipeInputSetoran.perHalaman,
        juz: 1,
        halamanDari: 1,
        halamanSampai: 2,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 1),
      );
      await kehadiranRepo.catatKehadiran(
        santriId: santriId,
        halaqohId: halaqohId,
        tanggal: DateTime(2026, 7, 2),
        status: StatusKehadiran.izin,
      );

      final hasil = await setoranRepo.rekapKertasSantri(
        santriId: santriId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 2),
        mode: ModeRekapKertas.hanyaMurojaah,
      );
      final rows = hasil.rows;

      expect(rows, hasLength(2));
      expect(rows[0].murojaah, isNotNull);
      expect(rows[0].ziyadah, isNull);
      expect(rows[1].isKehadiran, isTrue);
    });

    test('libur global dan personal santri ini ikut ditampilkan, dengan '
        'prioritas kehadiran/setoran', () async {
      // Libur global halaqoh: 1-2 Juli.
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 1),
        tanggalSelesai: DateTime(2026, 7, 2),
        label: 'Libur Jumat',
      );
      // Libur personal santri ini: 3 Juli (pulang kampung).
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        santriId: santriId,
        tanggalMulai: DateTime(2026, 7, 3),
        tanggalSelesai: DateTime(2026, 7, 3),
        label: 'Pulang kampung',
      );
      // Tanggal 1 Juli sebetulnya libur global, TAPI santri tetap
      // dicatat setoran hari itu — setoran harus menang, bukan libur.
      await setoranRepo.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.ziyadah,
        cakupan: CakupanSetoran.surah,
        tipeInput: TipeInputSetoran.perAyat,
        surah: 'Al-Baqarah',
        ayatDari: 1,
        ayatSampai: 5,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 1),
      );

      final hasil = await setoranRepo.rekapKertasSantri(
        santriId: santriId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 3),
      );
      final rows = hasil.rows;

      expect(rows, hasLength(3));
      // 1 Juli: setoran menang atas libur global.
      expect(rows[0].isLibur, isFalse);
      expect(rows[0].ziyadah, isNotNull);
      // 2 Juli: libur global murni, tidak ada aktivitas lain.
      expect(rows[1].isLibur, isTrue);
      expect(rows[1].labelLibur, 'Libur Jumat');
      // 3 Juli: libur personal santri ini.
      expect(rows[2].isLibur, isTrue);
      expect(rows[2].labelLibur, 'Pulang kampung');
    });

    test('percobaan ujian kenaikan menang atas setoran pada tanggal yang '
        'sama, tanggal lain tetap tersusun seperti biasa', () async {
      await setoranRepo.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.ziyadah,
        cakupan: CakupanSetoran.surah,
        tipeInput: TipeInputSetoran.perAyat,
        surah: 'Al-Baqarah',
        ayatDari: 1,
        ayatSampai: 10,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 1),
      );
      await setoranRepo.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.ziyadah,
        cakupan: CakupanSetoran.surah,
        tipeInput: TipeInputSetoran.perAyat,
        surah: 'Al-Baqarah',
        ayatDari: 11,
        ayatSampai: 15,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 2),
      );
      await ujianKenaikanRepo.catatUjian(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.lulus,
        tanggal: DateTime(2026, 7, 2),
      );

      final hasil = await setoranRepo.rekapKertasSantri(
        santriId: santriId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 2),
      );
      final rows = hasil.rows;

      expect(rows, hasLength(2));
      // 1 Juli: setoran biasa, tidak ada ujian.
      expect(rows[0].isUjianKenaikan, isFalse);
      expect(rows[0].ziyadah, isNotNull);
      // 2 Juli: ujian kenaikan menang, setoran hari itu tidak tampil.
      expect(rows[1].isUjianKenaikan, isTrue);
      expect(rows[1].ujianKenaikan!.hasilLabel, 'Lulus');
      expect(rows[1].ziyadah, isNull);
    });

    // Regresi: [RekapKertasSantriTunggal.halamanBulanIniLalu] pernah
    // terisi benar di sini tapi diam-diam DIABAIKAN oleh pemanggil PDF
    // (PdfHelpers.buildRekapKertasSantriPdf lupa meneruskannya ke
    // hitungTotalRekapKertas) — test ini mengunci KONTRAK bahwa
    // repository mengisi field ini dengan angka yang benar, supaya
    // regresi di sisi manapun (repository ATAU pemanggil PDF) mudah
    // terdeteksi lewat CI, bukan cuma ketahuan manual dari PDF cetakan.
    test(
      'halamanBulanIniLalu terisi dengan benar untuk periode PDF yang '
      'menutup satu bulan kalender penuh (kasus umum "Buat PDF" bulanan)',
      () async {
        await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 1,
          halamanDari: 1,
          halamanSampai: 20,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 8, 5),
        );
        await setoranRepo.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.murojaah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 1,
          halamanDari: 1,
          halamanSampai: 15,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 8, 20),
        );

        final hasil = await setoranRepo.rekapKertasSantri(
          santriId: santriId,
          dari: DateTime(2026, 8, 1),
          sampai: DateTime(2026, 8, 31),
        );

        expect(hasil.halamanBulanIniLalu, isNotNull);
        expect(hasil.halamanBulanIniLalu!.ziyadahBulanIni, 20);
        expect(hasil.halamanBulanIniLalu!.ziyadahBulanLalu, 0);
        expect(hasil.halamanBulanIniLalu!.murojaahBulanIni, 15);
        expect(hasil.halamanBulanIniLalu!.murojaahBulanLalu, 0);
      },
    );
  });

  group('SetoranRepository.rekapKertasHalaqoh — integrasi database', () {
    late AppDatabase db;
    late HalaqohRepository halaqohRepo;
    late SantriRepository santriRepo;
    late SetoranRepository setoranRepo;
    late LiburRepository liburRepo;
    late UjianKenaikanRepository ujianKenaikanRepo;
    late String halaqohId;
    late String pencatatId;

    setUp(() async {
      db = createTestDatabase();
      halaqohRepo = HalaqohRepository(db);
      santriRepo = SantriRepository(db);
      setoranRepo = SetoranRepository(db);
      liburRepo = LiburRepository(db);
      ujianKenaikanRepo = UjianKenaikanRepository(db);

      final halaqoh = await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Ar-Rahman',
        namaPencatatUtama: 'Ustadz Ahmad',
      );
      halaqohId = halaqoh.id;
      pencatatId = halaqoh.dibuatOlehPencatatId!;
    });

    tearDown(() async {
      await db.close();
    });

    test('mengembalikan satu blok per santri, termasuk yang belum ada '
        'aktivitas sama sekali', () async {
      final santri1 = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );
      final santri2 = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Bilal Musa',
        kelas: 'Kelas 3',
        noWaWali: '6281111111111',
        namaWali: 'Pak Musa',
      );

      await setoranRepo.catatSetoran(
        santriId: santri1.id,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.ziyadah,
        cakupan: CakupanSetoran.surah,
        tipeInput: TipeInputSetoran.perAyat,
        surah: 'Al-Baqarah',
        ayatDari: 1,
        ayatSampai: 10,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 1),
      );
      // santri2 belum ada aktivitas sama sekali.

      final blocks = await setoranRepo.rekapKertasHalaqoh(
        halaqohId: halaqohId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 1),
      );

      expect(blocks, hasLength(2));
      final block1 = blocks.firstWhere((b) => b.santriId == santri1.id);
      expect(block1.rows, hasLength(1));
      expect(block1.rows.first.ziyadah, isNotNull);
      expect(block1.namaWali, 'Bu Nur Aini');

      final block2 = blocks.firstWhere((b) => b.santriId == santri2.id);
      expect(block2.rows, hasLength(1));
      expect(block2.rows.first.isKosong, isTrue);
      expect(block2.namaWali, 'Pak Musa');
    });

    test('libur global muncul di semua blok santri, libur personal '
        'hanya di blok santri terkait', () async {
      final santri1 = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );
      final santri2 = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Bilal Musa',
        kelas: 'Kelas 3',
        noWaWali: '6281111111111',
        namaWali: 'Pak Musa',
      );

      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        tanggalMulai: DateTime(2026, 7, 1),
        tanggalSelesai: DateTime(2026, 7, 1),
        label: 'Libur Jumat',
      );
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        santriId: santri1.id,
        tanggalMulai: DateTime(2026, 7, 2),
        tanggalSelesai: DateTime(2026, 7, 2),
        label: 'Pulang kampung',
      );

      final blocks = await setoranRepo.rekapKertasHalaqoh(
        halaqohId: halaqohId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 2),
      );

      final block1 = blocks.firstWhere((b) => b.santriId == santri1.id);
      expect(block1.rows[0].isLibur, isTrue);
      expect(block1.rows[0].labelLibur, 'Libur Jumat');
      expect(block1.rows[1].isLibur, isTrue);
      expect(block1.rows[1].labelLibur, 'Pulang kampung');

      final block2 = blocks.firstWhere((b) => b.santriId == santri2.id);
      expect(block2.rows[0].isLibur, isTrue);
      expect(block2.rows[0].labelLibur, 'Libur Jumat');
      // santri2 tidak ikut libur personal santri1.
      expect(block2.rows[1].isLibur, isFalse);
      expect(block2.rows[1].isKosong, isTrue);
    });

    test('percobaan ujian kenaikan hanya muncul di blok santri terkait, '
        'menang atas setoran santri itu pada tanggal yang sama', () async {
      final santri1 = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );
      final santri2 = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Bilal Musa',
        kelas: 'Kelas 3',
        noWaWali: '6281111111111',
        namaWali: 'Pak Musa',
      );

      await setoranRepo.catatSetoran(
        santriId: santri1.id,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.ziyadah,
        cakupan: CakupanSetoran.surah,
        tipeInput: TipeInputSetoran.perAyat,
        surah: 'Al-Baqarah',
        ayatDari: 1,
        ayatSampai: 10,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 1),
      );
      await ujianKenaikanRepo.catatUjian(
        santriId: santri1.id,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        cakupan: 'Juz 5',
        jenisTes: "Tasmi'",
        hasil: HasilUjian.lulus,
        tanggal: DateTime(2026, 7, 1),
      );
      await setoranRepo.catatSetoran(
        santriId: santri2.id,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.ziyadah,
        cakupan: CakupanSetoran.surah,
        tipeInput: TipeInputSetoran.perAyat,
        surah: 'Al-Baqarah',
        ayatDari: 1,
        ayatSampai: 10,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 1),
      );

      final blocks = await setoranRepo.rekapKertasHalaqoh(
        halaqohId: halaqohId,
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 1),
      );

      final block1 = blocks.firstWhere((b) => b.santriId == santri1.id);
      expect(block1.rows, hasLength(1));
      expect(block1.rows.first.isUjianKenaikan, isTrue);
      expect(block1.rows.first.ziyadah, isNull);

      // santri2 tidak ikut ujian santri1 — setoran biasa tetap tampil.
      final block2 = blocks.firstWhere((b) => b.santriId == santri2.id);
      expect(block2.rows, hasLength(1));
      expect(block2.rows.first.isUjianKenaikan, isFalse);
      expect(block2.rows.first.ziyadah, isNotNull);
    });

    // Regresi: kasus PERSIS PDF "Rekap Murojaah & Ziyadah" per-halaqoh
    // yang menampilkan "Bulan ini - 0 hal." / "Bulan lalu - 0 hal." untuk
    // SEMUA santri padahal total & posisi Juz-nya benar — akar masalah
    // ada di PdfHelpers.buildRekapKertasTerpilihPdf yang lupa meneruskan
    // block.halamanBulanIniLalu ke hitungTotalRekapKertas. Test ini
    // mengunci bahwa rekapKertasHalaqoh SUDAH mengisi field itu dengan
    // benar per blok santri, terpisah untuk tiap santri (bukan tercampur
    // antar santri dalam satu halaqoh).
    test(
      'halamanBulanIniLalu terisi benar per santri, tidak tercampur '
      'antar santri dalam halaqoh yang sama',
      () async {
        final santri1 = await santriRepo.tambahSantri(
          halaqohId: halaqohId,
          nama: 'Fulan',
          kelas: 'Kelas 3',
          noWaWali: '6281234560000',
          namaWali: 'Bu Nur Aini',
        );
        final santri2 = await santriRepo.tambahSantri(
          halaqohId: halaqohId,
          nama: 'Fulanah',
          kelas: 'Kelas 3',
          noWaWali: '6281111111111',
          namaWali: 'Pak Musa',
        );

        // santri1: Ziyadah 31 halaman + Murojaah 44 halaman, tersebar
        // sepanjang Agustus — sama pola dengan PDF nyata yang memicu bug.
        await setoranRepo.catatSetoran(
          santriId: santri1.id,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 1,
          halamanDari: 1,
          halamanSampai: 21,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 8, 1),
        );
        await setoranRepo.catatSetoran(
          santriId: santri1.id,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 2,
          halamanDari: 22,
          halamanSampai: 31,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 8, 31),
        );
        await setoranRepo.catatSetoran(
          santriId: santri1.id,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.murojaah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 1,
          halamanDari: 1,
          halamanSampai: 44,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 8, 15),
        );

        // santri2: belum ada aktivitas sama sekali bulan ini.

        final blocks = await setoranRepo.rekapKertasHalaqoh(
          halaqohId: halaqohId,
          dari: DateTime(2026, 8, 1),
          sampai: DateTime(2026, 8, 31),
        );

        final block1 = blocks.firstWhere((b) => b.santriId == santri1.id);
        expect(block1.halamanBulanIniLalu, isNotNull);
        expect(block1.halamanBulanIniLalu!.ziyadahBulanIni, 31);
        expect(block1.halamanBulanIniLalu!.ziyadahBulanLalu, 0);
        expect(block1.halamanBulanIniLalu!.murojaahBulanIni, 44);
        expect(block1.halamanBulanIniLalu!.murojaahBulanLalu, 0);

        final block2 = blocks.firstWhere((b) => b.santriId == santri2.id);
        expect(block2.halamanBulanIniLalu, isNotNull);
        expect(block2.halamanBulanIniLalu!.ziyadahBulanIni, 0);
        expect(block2.halamanBulanIniLalu!.murojaahBulanIni, 0);
      },
    );
  });

  group('SetoranRepository.rekapKertasSantriTerpilih — integrasi database', () {
    late AppDatabase db;
    late HalaqohRepository halaqohRepo;
    late SantriRepository santriRepo;
    late SetoranRepository setoranRepo;
    late LiburRepository liburRepo;
    late String halaqohId;
    late String pencatatId;

    setUp(() async {
      db = createTestDatabase();
      halaqohRepo = HalaqohRepository(db);
      santriRepo = SantriRepository(db);
      setoranRepo = SetoranRepository(db);
      liburRepo = LiburRepository(db);

      final halaqoh = await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Ar-Rahman',
        namaPencatatUtama: 'Ustadz Ahmad',
      );
      halaqohId = halaqoh.id;
      pencatatId = halaqoh.dibuatOlehPencatatId!;
    });

    tearDown(() async {
      await db.close();
    });

    test('mengembalikan blok hanya untuk santriIds yang diminta, lengkap '
        'dengan fotoPath dan namaWali', () async {
      final santri1 = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );
      final santri2 = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Bilal Musa',
        kelas: 'Kelas 3',
        noWaWali: '6281111111111',
        namaWali: 'Pak Musa',
      );
      // santri3 sengaja tidak dimasukkan ke santriIds — memverifikasi
      // hasil benar-benar terbatas ke yang diminta, bukan seluruh halaqoh.
      await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Umar Yusuf',
        kelas: 'Kelas 3',
        noWaWali: '6282222222222',
        namaWali: 'Pak Yusuf',
      );

      await setoranRepo.catatSetoran(
        santriId: santri1.id,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.ziyadah,
        cakupan: CakupanSetoran.surah,
        tipeInput: TipeInputSetoran.perAyat,
        surah: 'Al-Baqarah',
        ayatDari: 1,
        ayatSampai: 10,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 1),
      );

      final blocks = await setoranRepo.rekapKertasSantriTerpilih(
        santriIds: [santri1.id, santri2.id],
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 1),
      );

      expect(blocks, hasLength(2));
      final block1 = blocks.firstWhere((b) => b.santriId == santri1.id);
      expect(block1.nama, 'Ahmad Fauzan');
      expect(block1.namaWali, 'Bu Nur Aini');
      expect(block1.rows.first.ziyadah, isNotNull);

      final block2 = blocks.firstWhere((b) => b.santriId == santri2.id);
      expect(block2.nama, 'Bilal Musa');
      expect(block2.namaWali, 'Pak Musa');
      expect(block2.rows.first.isKosong, isTrue);
    });

    test('santriId yang tidak ditemukan dilewati diam-diam, tidak '
        'melempar error', () async {
      final santri1 = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );

      final blocks = await setoranRepo.rekapKertasSantriTerpilih(
        santriIds: [santri1.id, 'santri-id-tidak-ada'],
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 1),
      );

      expect(blocks, hasLength(1));
      expect(blocks.first.santriId, santri1.id);
    });

    test('mode hanyaZiyadah diteruskan ke setiap blok santri terpilih', () async {
      final santri1 = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );
      await setoranRepo.catatSetoran(
        santriId: santri1.id,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.murojaah,
        cakupan: CakupanSetoran.juz,
        tipeInput: TipeInputSetoran.perHalaman,
        juz: 1,
        halamanDari: 1,
        halamanSampai: 2,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 1),
      );

      final blocks = await setoranRepo.rekapKertasSantriTerpilih(
        santriIds: [santri1.id],
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 1),
        mode: ModeRekapKertas.hanyaZiyadah,
      );

      expect(blocks.first.rows.first.murojaah, isNull);
    });

    test('libur santri terpilih ikut terbawa (delegasi ke '
        'rekapKertasSantri)', () async {
      final santri1 = await santriRepo.tambahSantri(
        halaqohId: halaqohId,
        nama: 'Ahmad Fauzan',
        kelas: 'Kelas 3',
        noWaWali: '6281234560000',
        namaWali: 'Bu Nur Aini',
      );
      await liburRepo.catatLibur(
        halaqohId: halaqohId,
        santriId: santri1.id,
        tanggalMulai: DateTime(2026, 7, 1),
        tanggalSelesai: DateTime(2026, 7, 1),
        label: 'Pulang kampung',
      );

      final blocks = await setoranRepo.rekapKertasSantriTerpilih(
        santriIds: [santri1.id],
        dari: DateTime(2026, 7, 1),
        sampai: DateTime(2026, 7, 1),
      );

      expect(blocks.first.rows.first.isLibur, isTrue);
      expect(blocks.first.rows.first.labelLibur, 'Pulang kampung');
    });

    // Regresi: rekapKertasSantriTerpilih membungkus ulang hasil
    // rekapKertasSantri jadi RekapKertasSantri secara MANUAL field demi
    // field (bukan reuse objek RekapKertasSantriTunggal apa adanya) —
    // titik rawan field baru (halamanBulanIniLalu,
    // posisiMurojaahSebelumPeriode) lupa disalin saat pembungkusan itu,
    // persis pola bug yang membuat PDF menampilkan 0. Test ini mengunci
    // bahwa kedua field itu ikut terbawa, tidak diam-diam null.
    test(
      'halamanBulanIniLalu dan posisiMurojaahSebelumPeriode ikut terbawa '
      'saat rekapKertasSantri dibungkus ulang jadi RekapKertasSantri',
      () async {
        final santri1 = await santriRepo.tambahSantri(
          halaqohId: halaqohId,
          nama: 'Ahmad Fauzan',
          kelas: 'Kelas 3',
          noWaWali: '6281234560000',
          namaWali: 'Bu Nur Aini',
        );
        await setoranRepo.catatSetoran(
          santriId: santri1.id,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 1,
          halamanDari: 1,
          halamanSampai: 12,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 8, 8),
        );
        await setoranRepo.catatSetoran(
          santriId: santri1.id,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.murojaah,
          cakupan: CakupanSetoran.juz,
          tipeInput: TipeInputSetoran.perHalaman,
          juz: 1,
          halamanDari: 1,
          halamanSampai: 5,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 8, 8),
        );

        final blocks = await setoranRepo.rekapKertasSantriTerpilih(
          santriIds: [santri1.id],
          dari: DateTime(2026, 8, 1),
          sampai: DateTime(2026, 8, 31),
        );

        final block = blocks.first;
        expect(block.halamanBulanIniLalu, isNotNull);
        expect(block.halamanBulanIniLalu!.ziyadahBulanIni, 12);
        expect(block.halamanBulanIniLalu!.murojaahBulanIni, 5);
        expect(block.posisiMurojaahSebelumPeriode, isNull);
      },
    );
  });

  group('keteranganTambahan — QuranMappingService (susunBarisRekapKertas)', () {
    // `keteranganTambahan` murni info TURUNAN dari QuranMappingService
    // (lihat catatan desain di RekapKertasSel.keteranganTambahan) —
    // butuh service yang benar-benar `isReady` (asset dimuat). Sama
    // seperti pola di `quran_mapping_service_test.dart`: SATU instance
    // [sharedMapping] di-`init()` sekali lewat `setUpAll` (perlu
    // `TestWidgetsFlutterBinding` untuk binding `rootBundle`-nya, tapi
    // TIDAK ada widget yang dirender), lalu dipakai bersama oleh semua
    // test di bawah yang hanya butuh service yang sudah `isReady`.
    // Sebelumnya tiap test bikin `QuranMappingService()` baru + panggil
    // `init()` sendiri di dalam `testWidgets` masing-masing — membaca +
    // decode + sort ulang 6236 baris JSON (~186KB) sebanyak 7 kali,
    // ditambah overhead `testWidgets` per test, itulah yang membuat
    // suite ini jadi sangat lambat (lihat catatan performa yang sama
    // di quran_mapping_service_test.dart).
    //
    // Test yang justru menguji PERILAKU seputar `init()` itu sendiri
    // (service belum isReady) sengaja TETAP pakai instance baru sendiri
    // — memakai [sharedMapping] untuk kasus itu akan salah menguji
    // (instance sudah isReady sejak awal). Test itu, dan test
    // "quranMapping null", juga tidak pernah menyentuh `rootBundle`
    // sama sekali sehingga cukup `test()` biasa tanpa widget binding.
    //
    // Nilai harapan (halaman/juz) di bawah dikonfirmasi terhadap isi
    // `assets/quran/quran_pages.json` — lihat catatan fakta mushaf yang
    // sama di quran_mapping_service_test.dart:
    // - Al-Fatihah (surah 1) ayat 1-7 seluruhnya di halaman 1, juz 1.
    // - Batas Juz 1/2 jatuh di antara 2:141 (hal. 21) dan 2:142 (hal. 22).
    late QuranMappingService sharedMapping;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      sharedMapping = QuranMappingService();
      await sharedMapping.init();
    });

    test(
      'Surah+Ayat: keteranganTambahan berisi "Hal. X · Juz Y" hasil '
      'lookup ayat->halaman/juz',
      () {
        final ziyadah = _buatSetoranPerAyat(
          tanggal: DateTime(2026, 7, 5),
          jenis: 'ziyadah',
          surah: 'Al-Fatihah',
          ayatDari: 1,
          ayatSampai: 7,
          surahNoDari: 1,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: [ziyadah],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 5),
          sampai: DateTime(2026, 7, 5),
          quranMapping: sharedMapping,
        );

        expect(rows, hasLength(1));
        expect(rows.first.ziyadah!.keteranganTambahan, 'Hal. 1 · Juz 1');
      },
    );

    test(
      'Surah+Ayat rentang lintas juz (2:141-142): keteranganTambahan '
      'menampilkan rentang halaman DAN rentang juz sekaligus ("Hal. '
      '21-22 · Juz 1-2")',
      () {
        final ziyadah = _buatSetoranPerAyat(
          tanggal: DateTime(2026, 7, 5),
          jenis: 'ziyadah',
          surah: 'Al-Baqarah',
          ayatDari: 141,
          ayatSampai: 142,
          surahNoDari: 2,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: [ziyadah],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 5),
          sampai: DateTime(2026, 7, 5),
          quranMapping: sharedMapping,
        );

        expect(
          rows.first.ziyadah!.keteranganTambahan,
          'Hal. 21-22 · Juz 1-2',
        );
      },
    );

    test(
      'Surah+Ayat: surahNoDari null (belum ter-backfill) -> '
      'keteranganTambahan null, bukan throw/lookup keliru',
      () {
        final ziyadah = _buatSetoranPerAyat(
          tanggal: DateTime(2026, 7, 5),
          jenis: 'ziyadah',
          surah: 'Ejaan Tidak Baku',
          ayatDari: 1,
          ayatSampai: 5,
          surahNoDari: null,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: [ziyadah],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 5),
          sampai: DateTime(2026, 7, 5),
          quranMapping: sharedMapping,
        );

        expect(rows.first.ziyadah!.keteranganTambahan, isNull);
      },
    );

    test(
      'Surah+Halaman: keteranganTambahan berisi "Nama X-Y" (satu surah, '
      'lookup halaman->surah/ayat), TANPA info juz karena isSurah true',
      () {
        final ziyadah = _buatSetoranSurahHalaman(
          tanggal: DateTime(2026, 7, 5),
          jenis: 'ziyadah',
          surah: 'Al-Fatihah',
          surahNoDari: 1,
          halamanDari: 1,
          halamanSampai: 1,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: [ziyadah],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 5),
          sampai: DateTime(2026, 7, 5),
          quranMapping: sharedMapping,
        );

        expect(rows.first.ziyadah!.keteranganTambahan, 'Al-Fatihah 1-7');
      },
    );

    test(
      'Juz+Halaman: keteranganTambahan berisi murni "Nama X-Y" (TIDAK '
      'lagi diakhiri "· Juz Z" — namaSurahAtauJuz sudah menampilkan Juz '
      'yang sama), lintas surah pada halaman 604 -> '
      '"Al-Ikhlas 1 - An-Nas 6"',
      () {
        final murojaah = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 5),
          jenis: 'murojaah',
          juz: 30,
          halamanDari: 604,
          halamanSampai: 604,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: [murojaah],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 5),
          sampai: DateTime(2026, 7, 5),
          quranMapping: sharedMapping,
        );

        expect(
          rows.first.murojaah!.keteranganTambahan,
          "Al-Ikhlas 1 - An-Nas 6",
        );
      },
    );

    test(
      'Juz+Halaman rentang 1 juz penuh (satuJuz true): keteranganTambahan '
      'murni "Nama X-Y" TANPA akhiran Juz sama sekali (bukan "· Juz 1" '
      'maupun "· Juz 30-30")',
      () {
        final murojaah = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 5),
          jenis: 'murojaah',
          juz: 1,
          halamanDari: 1,
          halamanSampai: 1,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: [murojaah],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 5),
          sampai: DateTime(2026, 7, 5),
          quranMapping: sharedMapping,
        );

        expect(
          rows.first.murojaah!.keteranganTambahan,
          'Al-Fatihah 1-7',
        );
      },
    );

    test(
      'Juz+Ayat: SENGAJA tidak ada keteranganTambahan sama sekali '
      '(juz + rentang ayat generik tidak cukup menentukan surah mana)',
      () {
        // Kombinasi Juz+Ayat: cakupan='juz' tapi tipeInput='per_ayat'
        // — tidak dicover builder manapun yang sudah ada, dibangun
        // inline di sini karena hanya dipakai 1 kali.
        final ts = AppTimestamp.fromDateTime(DateTime(2026, 7, 5));
        final ziyadah = SetoranEntryData(
          id: 'test-juz-ayat',
          santriId: 'santri-test',
          halaqohId: 'halaqoh-test',
          dicatatOlehPencatatId: 'pencatat-test',
          jenis: 'ziyadah',
          cakupan: 'juz',
          tipeInput: 'per_ayat',
          surah: null,
          ayatDari: 1,
          ayatSampai: 5,
          juz: 1,
          halamanDari: null,
          halamanSampai: null,
          penilaian: 'lancar',
          catatan: null,
          tanggal: ts,
          mediaPath: null,
          mediaType: null,
          createdAt: ts,
          updatedAt: ts,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: [ziyadah],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 5),
          sampai: DateTime(2026, 7, 5),
          quranMapping: sharedMapping,
        );

        expect(rows.first.ziyadah!.keteranganTambahan, isNull);
      },
    );

    test(
      'quranMapping null (tidak diberikan) -> keteranganTambahan null '
      'untuk semua kombinasi, perilaku existing tidak berubah',
      () {
        final ziyadah = _buatSetoranPerAyat(
          tanggal: DateTime(2026, 7, 5),
          jenis: 'ziyadah',
          surah: 'Al-Fatihah',
          ayatDari: 1,
          ayatSampai: 7,
          surahNoDari: 1,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: [ziyadah],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 5),
          sampai: DateTime(2026, 7, 5),
          // quranMapping sengaja tidak diisi (default null).
        );

        expect(rows.first.ziyadah!.keteranganTambahan, isNull);
      },
    );

    test(
      'quranMapping diberikan tapi belum isReady (init() belum '
      'dipanggil) -> keteranganTambahan tetap null, bukan throw',
      () {
        final mappingBelumInit = QuranMappingService();

        final ziyadah = _buatSetoranPerAyat(
          tanggal: DateTime(2026, 7, 5),
          jenis: 'ziyadah',
          surah: 'Al-Fatihah',
          ayatDari: 1,
          ayatSampai: 7,
          surahNoDari: 1,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: [ziyadah],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 5),
          sampai: DateTime(2026, 7, 5),
          quranMapping: mappingBelumInit,
        );

        expect(rows.first.ziyadah!.keteranganTambahan, isNull);
      },
    );
  });

  group('hitungTotalRekapKertas — Ziyadah-Halaman selisih posisi', () {
    test(
      'halaman yang sama disetor di 2 hari berbeda tidak dihitung dobel',
      () {
        // Santri sudah sampai halaman 49 SEBELUM periode ini (Senin-
        // Selasa) dimulai — anchor ini diperlukan supaya test ini
        // benar-benar menunjukkan dedup "halaman yang sama disetor 2
        // hari", bukan sekadar "cakupan absolut dari kosong" (yang
        // tanpa anchor akan correctly menghasilkan 2 juga, tapi tidak
        // menguji bahwa anchor benar-benar dipakai sebagai basis
        // selisih ukuran himpunan).
        final himpunanSebelumPeriode = {for (var h = 1; h <= 49; h++) h};

        // Senin: setor halaman 50 (belum lancar).
        final senin = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 6),
          jenis: 'ziyadah',
          juz: 3,
          halamanDari: 50,
          halamanSampai: 50,
        );
        // Selasa: mengulang halaman 50 yang sama, lalu lanjut ke 51.
        final selasa = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 7),
          jenis: 'ziyadah',
          juz: 3,
          halamanDari: 50,
          halamanSampai: 51,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: [senin, selasa],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 6),
          sampai: DateTime(2026, 7, 7),
        );
        final total = hitungTotalRekapKertas(
          rows,
          himpunanHalamanZiyadahSebelumPeriode: himpunanSebelumPeriode,
        );

        // SUM mentah lama akan menghasilkan 1 + 2 = 3 halaman. Dengan
        // himpunan sebelum periode = {1..49}, himpunan akhir periode
        // ini = {1..49} ∪ {50, 51} -> selisih ukuran = 2 halaman (50
        // dan 51), BUKAN 3 — halaman 50 yang muncul di kedua hari itu
        // adalah HALAMAN YANG SAMA, bukan progres baru pada hari kedua.
        expect(total.ziyadahHalaman, 2);
      },
    );

    test(
      'himpunanHalamanZiyadahSebelumPeriode dipakai sebagai titik anchor, '
      'bukan reset ke himpunan kosong',
      () {
        // Santri sudah sampai halaman 50 SEBELUM periode ini dimulai.
        // Periode ini cuma menyetor sampai halaman 52 (lanjut 2
        // halaman: 51 dan 52) — total yang benar adalah 2, BUKAN 52.
        final entry = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 10),
          jenis: 'ziyadah',
          juz: 3,
          halamanDari: 51,
          halamanSampai: 52,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: [entry],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 10),
          sampai: DateTime(2026, 7, 10),
        );
        final total = hitungTotalRekapKertas(
          rows,
          himpunanHalamanZiyadahSebelumPeriode: {
            for (var h = 1; h <= 50; h++) h,
          },
        );

        expect(total.ziyadahHalaman, 2);
      },
    );

    test(
      'total per-bulan yang dijumlahkan sama persis dengan total periode '
      'gabungan (konsistensi anchor absolut)',
      () {
        // Bulan 1 (Juli): halaman 1-50.
        final juli = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 15),
          jenis: 'ziyadah',
          juz: 1,
          halamanDari: 1,
          halamanSampai: 50,
        );
        // Bulan 2 (Agustus): mengulang beberapa halaman terakhir (48-50)
        // sebelum lanjut ke 60.
        final agustus = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 8, 10),
          jenis: 'ziyadah',
          juz: 1,
          halamanDari: 48,
          halamanSampai: 60,
        );

        final rowsJuli = susunBarisRekapKertas(
          setoranEntries: [juli],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 1),
          sampai: DateTime(2026, 7, 31),
        );
        final totalJuli = hitungTotalRekapKertas(
          rowsJuli,
          himpunanHalamanZiyadahSebelumPeriode: const {},
        );

        final rowsAgustus = susunBarisRekapKertas(
          setoranEntries: [agustus],
          kehadiranEntries: const [],
          dari: DateTime(2026, 8, 1),
          sampai: DateTime(2026, 8, 31),
        );
        final totalAgustus = hitungTotalRekapKertas(
          rowsAgustus,
          // Himpunan sebelum Agustus = seluruh halaman yang sudah
          // tersentuh sampai akhir Juli ({1..50}).
          himpunanHalamanZiyadahSebelumPeriode: {
            for (var h = 1; h <= 50; h++) h,
          },
        );

        final rowsGabungan = susunBarisRekapKertas(
          setoranEntries: [juli, agustus],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 1),
          sampai: DateTime(2026, 8, 31),
        );
        final totalGabungan = hitungTotalRekapKertas(
          rowsGabungan,
          himpunanHalamanZiyadahSebelumPeriode: const {},
        );

        expect(totalJuli.ziyadahHalaman, 50);
        expect(totalAgustus.ziyadahHalaman, 10);
        expect(
          totalJuli.ziyadahHalaman + totalAgustus.ziyadahHalaman,
          totalGabungan.ziyadahHalaman,
        );
      },
    );

    test(
      'Murajaah-Halaman dihitung lewat UNION halaman unik — halaman yang '
      'sama diulang di hari lain tidak dihitung dobel (siklus muroja\'ah)',
      () {
        final senin = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 6),
          jenis: 'murojaah',
          juz: 3,
          halamanDari: 50,
          halamanSampai: 50,
        );
        final selasa = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 7),
          jenis: 'murojaah',
          juz: 3,
          halamanDari: 50,
          halamanSampai: 51,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: [senin, selasa],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 6),
          sampai: DateTime(2026, 7, 7),
        );
        final total = hitungTotalRekapKertas(rows);

        // Union halaman unik: Senin {50}, Selasa {50, 51} → {50, 51} = 2.
        // Halaman 50 yang diulang di hari lain tidak dihitung dobel,
        // sesuai desain siklus Murojaah (lihat dokumentasi
        // hitungTotalRekapKertas).
        expect(total.murojaahHalaman, 2);
      },
    );

    test('Ziyadah-Ayat tetap SUM mentah, tidak terpengaruh perubahan ini', () {
      final ziyadah1 = _buatSetoranPerAyat(
        tanggal: DateTime(2026, 7, 6),
        jenis: 'ziyadah',
        surah: 'Al-Baqarah',
        ayatDari: 1,
        ayatSampai: 10,
      );
      final ziyadah2 = _buatSetoranPerAyat(
        tanggal: DateTime(2026, 7, 7),
        jenis: 'ziyadah',
        surah: 'Al-Baqarah',
        ayatDari: 5,
        ayatSampai: 15,
      );

      final rows = susunBarisRekapKertas(
        setoranEntries: [ziyadah1, ziyadah2],
        kehadiranEntries: const [],
        dari: DateTime(2026, 7, 6),
        sampai: DateTime(2026, 7, 7),
      );
      final total = hitungTotalRekapKertas(rows);

      // 10 + 11 = 21, SUM mentah seperti sebelumnya (Ziyadah-Ayat tidak
      // ikut logika dedup posisi — hanya Ziyadah-Halaman).
      expect(total.ziyadahAyat, 21);
    });

    test(
      'tanpa himpunanHalamanZiyadahSebelumPeriode (default himpunan '
      'kosong), halaman berulang DALAM periode itu sendiri tetap tidak '
      'dobel',
      () {
        final entry1 = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 6),
          jenis: 'ziyadah',
          juz: 1,
          halamanDari: 10,
          halamanSampai: 20,
        );
        final entry2 = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 7),
          jenis: 'ziyadah',
          juz: 1,
          halamanDari: 18,
          halamanSampai: 20,
        );

        final rows = susunBarisRekapKertas(
          setoranEntries: [entry1, entry2],
          kehadiranEntries: const [],
          dari: DateTime(2026, 7, 6),
          sampai: DateTime(2026, 7, 7),
        );
        final total = hitungTotalRekapKertas(rows);

        // Union halaman unik: {10..20} ∪ {18..20} = {10..20} = 11
        // halaman, BUKAN 11 + 3 = 14 (SUM lama) ataupun double-counting
        // lain — halaman 18-20 yang muncul di kedua entri adalah
        // halaman yang sama, bukan progres baru pada entri kedua.
        expect(total.ziyadahHalaman, 11);
      },
    );
  });

  // Regresi: fungsi ini sebelumnya sudah benar, tapi TIDAK ADA TEST SAMA
  // SEKALI — bug yang lolos ada di dua pemanggil PDF (pdf_helpers.dart)
  // yang lupa MENERUSKAN hasil fungsi ini ke hitungTotalRekapKertas
  // (parameter ziyadahHalamanBulanIni/dst berdefault 0, jadi PDF diam-
  // diam menampilkan "Bulan ini - 0 hal." / "Bulan lalu - 0 hal." walau
  // datanya ada). Group ini menguji logic murni fungsi ini; group
  // integrasi rekapKertasSantri/rekapKertasHalaqoh/
  // rekapKertasSantriTerpilih di atas menguji bahwa repository benar-
  // benar MENGISI RekapKertasSantri(Tunggal).halamanBulanIniLalu —
  // kontrak yang harus dijaga pemanggil PDF supaya bug ini tidak lolos
  // lagi tanpa terdeteksi.
  group('hitungHalamanBulanIniLalu — breakdown per bulan kalender', () {
    test(
      'seluruh setoran jatuh di "bulan ini" (periode PDF = akhir bulan '
      'kalender penuh) dihitung sebagai ziyadahBulanIni/murojaahBulanIni, '
      'BUKAN 0 — kasus persis PDF Rekap Kertas Halaqoh 1-31 Agustus',
      () {
        // 3 entri Ziyadah-Halaman tersebar sepanjang Agustus (union 31
        // halaman: 1-31), sama pola dengan PDF nyata yang memicu bug ini.
        final ziyadah1 = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 8, 1),
          jenis: 'ziyadah',
          juz: 1,
          halamanDari: 1,
          halamanSampai: 10,
        );
        final ziyadah2 = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 8, 15),
          jenis: 'ziyadah',
          juz: 1,
          halamanDari: 11,
          halamanSampai: 20,
        );
        final ziyadah3 = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 8, 31),
          jenis: 'ziyadah',
          juz: 2,
          halamanDari: 21,
          halamanSampai: 31,
        );
        final murojaah1 = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 8, 10),
          jenis: 'murojaah',
          juz: 1,
          halamanDari: 1,
          halamanSampai: 44,
        );

        final anchor = _anchorBulanRekapKertasUntukTest(DateTime(2026, 8, 31));
        final hasil = hitungHalamanBulanIniLalu(
          ziyadahSebelumSetelahBulanIni: [ziyadah1, ziyadah2, ziyadah3],
          murojaahSebelumSetelahBulanIni: [murojaah1],
          anchorBulanLalu: anchor.anchorBulanLalu,
          anchorBulanIni: anchor.anchorBulanIni,
          anchorSetelahBulanIni: anchor.anchorSetelahBulanIni,
        );

        expect(hasil.ziyadahBulanIni, 31);
        expect(hasil.ziyadahBulanLalu, 0);
        expect(hasil.murojaahBulanIni, 44);
        expect(hasil.murojaahBulanLalu, 0);
      },
    );

    test(
      'setoran bulan lalu dan bulan ini terpisah benar ke kolom '
      'masing-masing, tidak tercampur',
      () {
        // Bulan lalu (Juli): halaman 1-20.
        final juli = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 15),
          jenis: 'ziyadah',
          juz: 1,
          halamanDari: 1,
          halamanSampai: 20,
        );
        // Bulan ini (Agustus): lanjut ke halaman 21-30.
        final agustus = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 8, 5),
          jenis: 'ziyadah',
          juz: 1,
          halamanDari: 21,
          halamanSampai: 30,
        );

        final anchor = _anchorBulanRekapKertasUntukTest(DateTime(2026, 8, 31));
        final hasil = hitungHalamanBulanIniLalu(
          ziyadahSebelumSetelahBulanIni: [juli, agustus],
          murojaahSebelumSetelahBulanIni: const [],
          anchorBulanLalu: anchor.anchorBulanLalu,
          anchorBulanIni: anchor.anchorBulanIni,
          anchorSetelahBulanIni: anchor.anchorSetelahBulanIni,
        );

        expect(hasil.ziyadahBulanLalu, 20);
        expect(hasil.ziyadahBulanIni, 10);
      },
    );

    test(
      'halaman yang sudah disetor bulan lalu lalu diulang lagi bulan ini '
      'tidak dihitung dobel sebagai progres baru bulan ini (union, bukan '
      'SUM mentah)',
      () {
        // Bulan lalu (Juli): halaman 1-20.
        final juli = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 20),
          jenis: 'ziyadah',
          juz: 1,
          halamanDari: 1,
          halamanSampai: 20,
        );
        // Bulan ini (Agustus): mengulang 18-20 (belum lancar) sebelum
        // lanjut ke 21-25 — hanya 21-25 yang progres baru bulan ini.
        final agustus = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 8, 3),
          jenis: 'ziyadah',
          juz: 1,
          halamanDari: 18,
          halamanSampai: 25,
        );

        final anchor = _anchorBulanRekapKertasUntukTest(DateTime(2026, 8, 31));
        final hasil = hitungHalamanBulanIniLalu(
          ziyadahSebelumSetelahBulanIni: [juli, agustus],
          murojaahSebelumSetelahBulanIni: const [],
          anchorBulanLalu: anchor.anchorBulanLalu,
          anchorBulanIni: anchor.anchorBulanIni,
          anchorSetelahBulanIni: anchor.anchorSetelahBulanIni,
        );

        expect(hasil.ziyadahBulanLalu, 20);
        // Union {1..20} -> {1..25} = 5 halaman baru (21-25), BUKAN 8
        // (SUM mentah dari rentang 18-25 pada entri Agustus).
        expect(hasil.ziyadahBulanIni, 5);
      },
    );

    test(
      'tidak ada setoran sama sekali menghasilkan 4 angka 0, bukan error '
      'atau nilai negatif',
      () {
        final anchor = _anchorBulanRekapKertasUntukTest(DateTime(2026, 8, 31));
        final hasil = hitungHalamanBulanIniLalu(
          ziyadahSebelumSetelahBulanIni: const [],
          murojaahSebelumSetelahBulanIni: const [],
          anchorBulanLalu: anchor.anchorBulanLalu,
          anchorBulanIni: anchor.anchorBulanIni,
          anchorSetelahBulanIni: anchor.anchorSetelahBulanIni,
        );

        expect(hasil.ziyadahBulanIni, 0);
        expect(hasil.ziyadahBulanLalu, 0);
        expect(hasil.murojaahBulanIni, 0);
        expect(hasil.murojaahBulanLalu, 0);
      },
    );

    test(
      'setoran dari 2 bulan sebelum "bulan lalu" tidak ikut terhitung di '
      'kolom manapun (di luar 3 rentang anchor)',
      () {
        // Juni — 2 bulan sebelum periode PDF (Agustus) — harus sudah
        // masuk himpunan "sebelum bulan lalu", tidak nongol di
        // ziyadahBulanIni maupun ziyadahBulanLalu.
        final juni = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 6, 10),
          jenis: 'ziyadah',
          juz: 1,
          halamanDari: 1,
          halamanSampai: 15,
        );

        final anchor = _anchorBulanRekapKertasUntukTest(DateTime(2026, 8, 31));
        final hasil = hitungHalamanBulanIniLalu(
          ziyadahSebelumSetelahBulanIni: [juni],
          murojaahSebelumSetelahBulanIni: const [],
          anchorBulanLalu: anchor.anchorBulanLalu,
          anchorBulanIni: anchor.anchorBulanIni,
          anchorSetelahBulanIni: anchor.anchorSetelahBulanIni,
        );

        expect(hasil.ziyadahBulanLalu, 0);
        expect(hasil.ziyadahBulanIni, 0);
      },
    );
  });

  group('formatRangeJuzMurojaah — label range Juz dari himpunan halaman', () {
    Set<int> himpunanDariEntries(List<SetoranEntryData> entries) {
      final halaman = <int>{};
      for (final e in entries) {
        for (var h = e.halamanDari!; h <= e.halamanSampai!; h++) {
          halaman.add(h);
        }
      }
      return halaman;
    }

    test('himpunan kosong menghasilkan string kosong', () {
      expect(formatRangeJuzMurojaah(const {}, const []), '');
    });

    test(
      'satu Juz penuh (Juz 1, Hal. 1-21) menghasilkan "Juz 1" tanpa '
      'detail halaman',
      () {
        final entry = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 8, 1),
          jenis: 'murojaah',
          juz: 1,
          halamanDari: 1,
          halamanSampai: 21,
        );
        final halaman = himpunanDariEntries([entry]);
        expect(formatRangeJuzMurojaah(halaman, [entry]), 'Juz 1');
      },
    );

    test(
      'satu Juz PARSIAL (Juz 5, baru Hal. 95-101 dari 82-101) '
      'menampilkan rentang halaman persis yang disentuh',
      () {
        final entry = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 8, 1),
          jenis: 'murojaah',
          juz: 5,
          halamanDari: 95,
          halamanSampai: 101,
        );
        final halaman = himpunanDariEntries([entry]);
        expect(
          formatRangeJuzMurojaah(halaman, [entry]),
          'Juz 5 (Hal. 95-101)',
        );
      },
    );

    test(
      'beberapa Juz penuh berurutan numerik DAN kronologis digabung '
      'jadi satu range "Juz 1-3"',
      () {
        final entries = [
          _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 8, 1),
            jenis: 'murojaah',
            juz: 1,
            halamanDari: 1,
            halamanSampai: 21,
          ),
          _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 8, 2),
            jenis: 'murojaah',
            juz: 2,
            halamanDari: 22,
            halamanSampai: 41,
          ),
          _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 8, 3),
            jenis: 'murojaah',
            juz: 3,
            halamanDari: 42,
            halamanSampai: 61,
          ),
        ];
        final halaman = himpunanDariEntries(entries);
        expect(formatRangeJuzMurojaah(halaman, entries), 'Juz 1-3');
      },
    );

    test(
      'wrap-around: Juz 29 lalu Juz 30 (kronologis, numerik berurutan) '
      'digabung "Juz 29-30", TAPI Juz 1 setelahnya (numerik TIDAK '
      'berurutan dari 30) tetap terpisah — bukan "Juz 29-30, Juz 1" '
      'yang salah kaprah seolah wrap ke 31',
      () {
        final entries = [
          _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 8, 1),
            jenis: 'murojaah',
            juz: 29,
            halamanDari: 562,
            halamanSampai: 581,
          ),
          _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 8, 2),
            jenis: 'murojaah',
            juz: 30,
            halamanDari: 582,
            halamanSampai: 604,
          ),
          _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 8, 3),
            jenis: 'murojaah',
            juz: 1,
            halamanDari: 1,
            halamanSampai: 21,
          ),
        ];
        final halaman = himpunanDariEntries(entries);
        expect(
          formatRangeJuzMurojaah(halaman, entries),
          'Juz 29-30, Juz 1',
        );
      },
    );

    test(
      'urutan label mengikuti KRONOLOGIS kemunculan, bukan urut '
      'numerik — Juz 30 disentuh duluan lalu Juz 1-3 belakangan '
      'menghasilkan "Juz 30, Juz 1-3", BUKAN "Juz 1-3, Juz 30"',
      () {
        final entries = [
          _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 8, 1),
            jenis: 'murojaah',
            juz: 30,
            halamanDari: 582,
            halamanSampai: 604,
          ),
          _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 8, 2),
            jenis: 'murojaah',
            juz: 1,
            halamanDari: 1,
            halamanSampai: 21,
          ),
          _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 8, 3),
            jenis: 'murojaah',
            juz: 2,
            halamanDari: 22,
            halamanSampai: 41,
          ),
          _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 8, 4),
            jenis: 'murojaah',
            juz: 3,
            halamanDari: 42,
            halamanSampai: 61,
          ),
        ];
        final halaman = himpunanDariEntries(entries);
        expect(
          formatRangeJuzMurojaah(halaman, entries),
          'Juz 30, Juz 1-3',
        );
      },
    );

    test(
      'Juz penuh berurutan diikuti Juz PARSIAL yang numeriknya juga '
      'bersebelahan tetap digabung SATU label, kurung hanya berisi '
      'rentang halaman milik Juz parsial ("Juz 1-3 (Hal. 42-50)")',
      () {
        final entries = [
          _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 8, 1),
            jenis: 'murojaah',
            juz: 1,
            halamanDari: 1,
            halamanSampai: 21,
          ),
          _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 8, 2),
            jenis: 'murojaah',
            juz: 2,
            halamanDari: 22,
            halamanSampai: 41,
          ),
          // Juz 3 = Hal. 42-61, baru sampai 50 (parsial).
          _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 8, 3),
            jenis: 'murojaah',
            juz: 3,
            halamanDari: 42,
            halamanSampai: 50,
          ),
        ];
        final halaman = himpunanDariEntries(entries);
        expect(
          formatRangeJuzMurojaah(halaman, entries),
          'Juz 1-3 (Hal. 42-50)',
        );
      },
    );

    test(
      'dua Juz penuh yang TIDAK bersebelahan numerik (Juz 1 dan Juz 5) '
      'tetap tampil terpisah walau keduanya penuh',
      () {
        final entries = [
          _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 8, 1),
            jenis: 'murojaah',
            juz: 1,
            halamanDari: 1,
            halamanSampai: 21,
          ),
          _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 8, 2),
            jenis: 'murojaah',
            juz: 5,
            halamanDari: 82,
            halamanSampai: 101,
          ),
        ];
        final halaman = himpunanDariEntries(entries);
        expect(formatRangeJuzMurojaah(halaman, entries), 'Juz 1, Juz 5');
      },
    );

    test(
      'halaman di luar [semuaEntries] (mis. hasil union dari sumber '
      'lain) tetap diberi label lewat fallback urutan numerik, tanpa '
      'throw, kalau tidak ada entry yang cocok untuk tanggal',
      () {
        // Himpunan dikirim manual tanpa entries pendukung sama sekali —
        // fungsi tidak boleh throw, harus tetap menghasilkan label
        // (urutan fallback ke nomor Juz karena tidak ada info tanggal).
        final halaman = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15,
            16, 17, 18, 19, 20, 21};
        expect(formatRangeJuzMurojaah(halaman, const []), 'Juz 1');
      },
    );
  });

  group(
    'hitungHalamanBulanIniLalu — rangeJuzMurojaahBulanIni/Lalu (kumulatif)',
    () {
      test(
        'Juz yang sudah selesai BULAN LALU tetap muncul di label '
        '"Bulan ini" walau tidak ada setoran murojaah baru bulan ini '
        '— KUMULATIF, bukan cuma aktivitas baru per bulan',
        () {
          final juli = _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 7, 15),
            jenis: 'murojaah',
            juz: 1,
            halamanDari: 1,
            halamanSampai: 21,
          );

          final anchor = _anchorBulanRekapKertasUntukTest(
            DateTime(2026, 8, 31),
          );
          final hasil = hitungHalamanBulanIniLalu(
            ziyadahSebelumSetelahBulanIni: const [],
            murojaahSebelumSetelahBulanIni: [juli],
            anchorBulanLalu: anchor.anchorBulanLalu,
            anchorBulanIni: anchor.anchorBulanIni,
            anchorSetelahBulanIni: anchor.anchorSetelahBulanIni,
          );

          expect(hasil.rangeJuzMurojaahBulanLalu, 'Juz 1');
          expect(hasil.rangeJuzMurojaahBulanIni, 'Juz 1');
          // Angka "halaman BARU" bulan ini tetap 0 (beda konsep dari
          // label kumulatif di atas) — tidak ada setoran murojaah baru
          // di Agustus pada kasus ini.
          expect(hasil.murojaahBulanIni, 0);
        },
      );

      test(
        'Juz baru yang ditambahkan bulan ini muncul di label "Bulan '
        'ini" tapi TIDAK di "Bulan lalu"',
        () {
          final juli = _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 7, 15),
            jenis: 'murojaah',
            juz: 1,
            halamanDari: 1,
            halamanSampai: 21,
          );
          final agustus = _buatSetoranPerHalaman(
            tanggal: DateTime(2026, 8, 5),
            jenis: 'murojaah',
            juz: 2,
            halamanDari: 22,
            halamanSampai: 41,
          );

          final anchor = _anchorBulanRekapKertasUntukTest(
            DateTime(2026, 8, 31),
          );
          final hasil = hitungHalamanBulanIniLalu(
            ziyadahSebelumSetelahBulanIni: const [],
            murojaahSebelumSetelahBulanIni: [juli, agustus],
            anchorBulanLalu: anchor.anchorBulanLalu,
            anchorBulanIni: anchor.anchorBulanIni,
            anchorSetelahBulanIni: anchor.anchorSetelahBulanIni,
          );

          expect(hasil.rangeJuzMurojaahBulanLalu, 'Juz 1');
          expect(hasil.rangeJuzMurojaahBulanIni, 'Juz 1-2');
        },
      );

      test(
        'belum ada Murojaah-Halaman sama sekali menghasilkan string '
        'kosong untuk kedua label (bukan null, bukan throw)',
        () {
          final anchor = _anchorBulanRekapKertasUntukTest(
            DateTime(2026, 8, 31),
          );
          final hasil = hitungHalamanBulanIniLalu(
            ziyadahSebelumSetelahBulanIni: const [],
            murojaahSebelumSetelahBulanIni: const [],
            anchorBulanLalu: anchor.anchorBulanLalu,
            anchorBulanIni: anchor.anchorBulanIni,
            anchorSetelahBulanIni: anchor.anchorSetelahBulanIni,
          );

          expect(hasil.rangeJuzMurojaahBulanLalu, '');
          expect(hasil.rangeJuzMurojaahBulanIni, '');
        },
      );
    },
  );

  group('posisiZiyadahTerakhirDariSetoran', () {
    test('mengembalikan null kalau tidak ada entri Ziyadah-Halaman', () {
      final murojaah = _buatSetoranPerHalaman(
        tanggal: DateTime(2026, 7, 5),
        jenis: 'murojaah',
        halamanDari: 10,
        halamanSampai: 20,
      );

      expect(posisiZiyadahTerakhirDariSetoran([murojaah]), isNull);
    });

    test(
      'mengambil Juz dari entri tanggal PALING BARU, bukan halaman '
      'tertinggi — santri yang mulai dari Juz 30 lalu mundur ke Juz 1 '
      'harus terhitung SEDANG di Juz 1',
      () {
        // Tanggal 1: Juz 30 (Hal. 582-604) — halaman tertinggi.
        final entryJuz30 = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 1),
          jenis: 'ziyadah',
          juz: 30,
          halamanDari: 582,
          halamanSampai: 604,
        );
        // Tanggal 2: Juz 1 (Hal. 1-21) — tanggal lebih baru, halaman
        // jauh lebih rendah. Pendekatan lama ("halaman tertinggi") akan
        // tetap mengembalikan Juz 30 di sini — BUG yang diperbaiki.
        final entryJuz1 = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 2),
          jenis: 'ziyadah',
          juz: 1,
          halamanDari: 1,
          halamanSampai: 21,
        );

        final posisi = posisiZiyadahTerakhirDariSetoran([
          entryJuz30,
          entryJuz1,
        ]);
        expect(posisi?.juz, 1);
      },
    );

    test(
      'sebelumTanggal mengecualikan entri pada tanggal itu sendiri '
      '(strict less-than, bukan less-than-or-equal)',
      () {
        final tanggalCutoff = AppTimestamp.fromDateTime(DateTime(2026, 7, 10));
        final entryPadaCutoff = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 10),
          jenis: 'ziyadah',
          juz: 5,
          halamanDari: 90,
          halamanSampai: 100,
        );
        final entrySebelumCutoff = _buatSetoranPerHalaman(
          tanggal: DateTime(2026, 7, 9),
          jenis: 'ziyadah',
          juz: 4,
          halamanDari: 70,
          halamanSampai: 75,
        );

        final posisi = posisiZiyadahTerakhirDariSetoran(
          [entryPadaCutoff, entrySebelumCutoff],
          sebelumTanggal: tanggalCutoff,
        );
        expect(posisi?.juz, 4);
      },
    );

    test('mengabaikan entri Ziyadah-Ayat (bukan per_halaman)', () {
      final ziyadahAyat = _buatSetoranPerAyat(
        tanggal: DateTime(2026, 7, 5),
        jenis: 'ziyadah',
        ayatDari: 1,
        ayatSampai: 10,
      );

      expect(posisiZiyadahTerakhirDariSetoran([ziyadahAyat]), isNull);
    });
  });
}

SetoranEntryData _buatSetoranPerAyat({
  required DateTime tanggal,
  required String jenis,
  String surah = 'Al-Baqarah',
  int ayatDari = 1,
  int ayatSampai = 5,
  String penilaian = 'lancar',
  int? surahNoDari,
  int? surahNoSampai,
}) {
  final ts = AppTimestamp.fromDateTime(tanggal);
  return SetoranEntryData(
    id: 'test-$ts-$jenis-$ayatDari',
    santriId: 'santri-test',
    halaqohId: 'halaqoh-test',
    dicatatOlehPencatatId: 'pencatat-test',
    jenis: jenis,
    cakupan: 'surah',
    tipeInput: 'per_ayat',
    surah: surah,
    surahNoDari: surahNoDari,
    surahNoSampai: surahNoSampai,
    ayatDari: ayatDari,
    ayatSampai: ayatSampai,
    juz: null,
    halamanDari: null,
    halamanSampai: null,
    penilaian: penilaian,
    catatan: null,
    tanggal: ts,
    mediaPath: null,
    mediaType: null,
    createdAt: ts,
    updatedAt: ts,
  );
}

/// Kombinasi Surah+Halaman — TIDAK dicover [_buatSetoranPerAyat] (selalu
/// `cakupan: 'surah'` + `tipeInput: 'per_ayat'`) maupun
/// [_buatSetoranPerHalaman] (selalu `cakupan: 'juz'` +
/// `tipeInput: 'per_halaman'`), karena keduanya sengaja mengunci 1
/// pasangan cakupan+tipeInput saja. Builder terpisah ini khusus untuk
/// kombinasi ketiga (dari 4 kombinasi valid — lihat catatan desain di
/// SetoranEntry.cakupan) yang dibutuhkan test `keteranganTambahan`.
SetoranEntryData _buatSetoranSurahHalaman({
  required DateTime tanggal,
  required String jenis,
  required String surah,
  required int surahNoDari,
  int? surahNoSampai,
  required int halamanDari,
  required int halamanSampai,
  String penilaian = 'lancar',
}) {
  final ts = AppTimestamp.fromDateTime(tanggal);
  return SetoranEntryData(
    id: 'test-$ts-$jenis-surahhalaman-$halamanDari',
    santriId: 'santri-test',
    halaqohId: 'halaqoh-test',
    dicatatOlehPencatatId: 'pencatat-test',
    jenis: jenis,
    cakupan: 'surah',
    tipeInput: 'per_halaman',
    surah: surah,
    surahNoDari: surahNoDari,
    surahNoSampai: surahNoSampai,
    ayatDari: null,
    ayatSampai: null,
    juz: null,
    halamanDari: halamanDari,
    halamanSampai: halamanSampai,
    penilaian: penilaian,
    catatan: null,
    tanggal: ts,
    mediaPath: null,
    mediaType: null,
    createdAt: ts,
    updatedAt: ts,
  );
}

SetoranEntryData _buatSetoranPerHalaman({
  required DateTime tanggal,
  required String jenis,
  int juz = 1,
  int? juzSampai,
  int halamanDari = 1,
  int halamanSampai = 1,
  bool? penuh,
  String penilaian = 'lancar',
}) {
  final ts = AppTimestamp.fromDateTime(tanggal);
  return SetoranEntryData(
    id: 'test-$ts-$jenis-halaman',
    santriId: 'santri-test',
    halaqohId: 'halaqoh-test',
    dicatatOlehPencatatId: 'pencatat-test',
    jenis: jenis,
    cakupan: 'juz',
    tipeInput: 'per_halaman',
    surah: null,
    ayatDari: null,
    ayatSampai: null,
    juz: juz,
    juzSampai: juzSampai,
    penuh: penuh,
    halamanDari: halamanDari,
    halamanSampai: halamanSampai,
    penilaian: penilaian,
    catatan: null,
    tanggal: ts,
    mediaPath: null,
    mediaType: null,
    createdAt: ts,
    updatedAt: ts,
  );
}

KehadiranData _buatKehadiran({
  required DateTime tanggal,
  required String status,
  String? catatan,
}) {
  final ts = AppTimestamp.fromDateTime(tanggal);
  return KehadiranData(
    id: 'test-kehadiran-$ts',
    santriId: 'santri-test',
    halaqohId: 'halaqoh-test',
    tanggal: ts,
    status: status,
    catatan: catatan,
    createdAt: ts,
    updatedAt: ts,
  );
}

UjianKenaikanData _buatUjianKenaikan({
  required DateTime tanggal,
  String cakupan = 'Juz 5',
  String jenisTes = "Tasmi'",
  String hasil = 'lulus',
  String? catatan,
  int? createdAt,
}) {
  final ts = AppTimestamp.fromDateTime(tanggal);
  return UjianKenaikanData(
    id: 'test-ujian-$ts-$hasil-${createdAt ?? ts}',
    santriId: 'santri-test',
    halaqohId: 'halaqoh-test',
    dicatatOlehPencatatId: 'pencatat-test',
    cakupan: cakupan,
    jenisTes: jenisTes,
    hasil: hasil,
    catatan: catatan,
    tanggal: ts,
    createdAt: createdAt ?? ts,
    updatedAt: createdAt ?? ts,
  );
}

/// [tipe]/[hariDalamMinggu] mendukung kasus libur berulang mingguan —
/// default tetap tipe=0 (rentang) supaya seluruh pemanggil existing di
/// atas tidak perlu diubah. Untuk tipe=1, [tanggalSelesai] BOLEH null
/// (berarti tanpa batas akhir) — beda dari tipe=0 yang selalu
/// di-default ke [tanggalMulai] kalau tidak diisi eksplisit.
LiburData _buatLibur({
  required DateTime tanggalMulai,
  DateTime? tanggalSelesai,
  String? santriId,
  String label = 'Libur Jumat',
  int tipe = 0,
  int? hariDalamMinggu,
}) {
  final mulaiTs = AppTimestamp.fromDateTime(tanggalMulai);
  final selesaiTs = tipe == 1
      ? (tanggalSelesai == null
            ? null
            : AppTimestamp.fromDateTime(tanggalSelesai))
      : AppTimestamp.fromDateTime(tanggalSelesai ?? tanggalMulai);
  return LiburData(
    id: 'test-libur-$mulaiTs-${santriId ?? 'global'}',
    halaqohId: 'halaqoh-test',
    santriId: santriId,
    tipe: tipe,
    hariDalamMinggu: hariDalamMinggu,
    tanggalMulai: mulaiTs,
    tanggalSelesai: selesaiTs,
    label: label,
    createdAt: mulaiTs,
    updatedAt: mulaiTs,
  );
}

/// Padanan `_anchorBulanRekapKertas` PRIVAT di
/// `setoran_repository.dart` (sengaja tidak diekspor dari sana) —
/// duplikasi logic MINIMAL ini dipakai group test
/// 'hitungHalamanBulanIniLalu' di atas supaya bisa menghasilkan 3
/// anchor ("bulan ini" = bulan kalender yang memuat [akhirPeriode],
/// "bulan lalu" = bulan sebelumnya, "setelah bulan ini" = bulan
/// setelahnya) TANPA perlu membongkar SetoranRepository lewat
/// reflection atau menaikkan visibility fungsi privat itu hanya demi
/// test. Kalau logic anchor asli di setoran_repository.dart berubah,
/// helper ini WAJIB disinkronkan manual — lihat dokumentasi lengkap
/// alasan desain anchor di `_anchorBulanRekapKertas`.
({int anchorBulanLalu, int anchorBulanIni, int anchorSetelahBulanIni})
_anchorBulanRekapKertasUntukTest(DateTime akhirPeriode) {
  final bulanIni = DateTime(akhirPeriode.year, akhirPeriode.month);
  final bulanLalu = DateTime(akhirPeriode.year, akhirPeriode.month - 1);
  final setelahBulanIni = DateTime(akhirPeriode.year, akhirPeriode.month + 1);
  return (
    anchorBulanLalu: AppTimestamp.awalHari(bulanLalu),
    anchorBulanIni: AppTimestamp.awalHari(bulanIni),
    anchorSetelahBulanIni: AppTimestamp.awalHari(setelahBulanIni),
  );
}