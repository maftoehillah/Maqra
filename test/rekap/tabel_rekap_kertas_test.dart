import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/repositories/kehadiran_repository.dart';
import 'package:maqra/data/repositories/rekap_kertas.dart';
import 'package:maqra/services/quran_mapping_service.dart';
import 'package:maqra/widgets/rekap/tabel_rekap_kertas.dart';
import 'package:provider/provider.dart';

void main() {
  // TabelRekapKertas.build() sudah membaca context.watch<QuranMappingService>()
  // sejak kartu Ziyadah/Murojaah baru + baris surah/ayat italic
  // ditambahkan — WAJIB di-Provide di sini atau ProviderNotFoundException
  // dilempar saat widget di-build, terlepas dari test itu sendiri peduli
  // pada nilai [QuranMappingService] atau tidak.
  //
  // Instance TIDAK di-`init()` (tetap `isReady == false`) — SENGAJA,
  // karena semua test di file ini memverifikasi isi tabel/header/baris
  // full-width yang tidak bergantung pada lookup surah/ayat (baris
  // italic opsional itu hanya dirender kalau `isReady`, lihat
  // TabelRekapKertas._buildBarisJenis/_labelSurahAyat) — jadi tidak
  // perlu memuat asset JSON asli di sini, tetap cepat sama seperti
  // sebelum kartu Ziyadah/Murojaah ditambahkan.
  Future<void> pumpTabel(
    WidgetTester tester,
    List<RekapKertasRow> rows, {
    ModeRekapKertas mode = ModeRekapKertas.keduanya,
  }) {
    return tester.pumpWidget(
      Provider<QuranMappingService>.value(
        value: QuranMappingService(),
        child: MaterialApp(
          home: Scaffold(body: TabelRekapKertas(rows: rows, mode: mode)),
        ),
      ),
    );
  }

  testWidgets('menampilkan header MURAJAAH dan ZIYADAH', (tester) async {
    await pumpTabel(tester, const []);

    expect(find.text('MURAJAAH'), findsOneWidget);
    expect(find.text('ZIYADAH'), findsOneWidget);
  });

  testWidgets('menampilkan pesan kosong ketika tidak ada baris', (
    tester,
  ) async {
    await pumpTabel(tester, const []);

    expect(find.text('Belum ada data pada periode ini.'), findsOneWidget);
  });

  testWidgets('menampilkan sel murojaah dan ziyadah pada baris data, '
      'tanpa kolom penilaian', (tester) async {
    final rows = [
      RekapKertasRow(
        tanggal: DateTime(2026, 7, 5),
        murojaah: RekapKertasSel(
          namaSurahAtauJuz: 'Juz 3',
          keteranganAyatAtauHalaman: 'Hal. 1-2',
          penilaianLabel: 'Lancar',
          entryId: 'm1',
        ),
        ziyadah: RekapKertasSel(
          namaSurahAtauJuz: 'Al-Baqarah',
          keteranganAyatAtauHalaman: '40-45',
          penilaianLabel: 'Lancar',
          entryId: 'z1',
        ),
      ),
    ];

    await pumpTabel(tester, rows);

    expect(find.text('Juz 3'), findsOneWidget);
    expect(find.text('Hal. 1-2'), findsOneWidget);
    expect(find.text('Al-Baqarah'), findsOneWidget);
    expect(find.text('40-45'), findsOneWidget);
    // Penilaian ("Lancar") tidak lagi dirender di tabel, meski masih
    // ada di data model — supaya Juz/Surat & Halaman/Ayat lebih menonjol.
    expect(find.text('Lancar'), findsNothing);
    // Kolom tanggal terpisah di kiri, angka saja (bukan "5 Jul 2026").
    expect(find.text('5'), findsOneWidget);
  });

  testWidgets('kolom tanggal digabung untuk baris dengan tanggal sama '
      '(mis. 2x setoran sehari)', (tester) async {
    final rows = [
      RekapKertasRow(
        tanggal: DateTime(2026, 7, 5),
        ziyadah: RekapKertasSel(
          namaSurahAtauJuz: 'Al-Baqarah',
          keteranganAyatAtauHalaman: '1-10',
          penilaianLabel: 'Lancar',
          entryId: 'z1',
        ),
      ),
      RekapKertasRow(
        tanggal: DateTime(2026, 7, 5),
        ziyadah: RekapKertasSel(
          namaSurahAtauJuz: 'Al-Baqarah',
          keteranganAyatAtauHalaman: '11-20',
          penilaianLabel: 'Lancar',
          entryId: 'z2',
        ),
      ),
    ];

    await pumpTabel(tester, rows);

    // Angka tanggal "5" hanya muncul sekali (baris pertama grup),
    // meski ada 2 baris isi untuk tanggal yang sama.
    expect(find.text('5'), findsOneWidget);
    expect(find.text('1-10'), findsOneWidget);
    expect(find.text('11-20'), findsOneWidget);
  });

  testWidgets('mode hanyaMurojaah hanya menampilkan header MURAJAAH', (
    tester,
  ) async {
    await pumpTabel(tester, const [], mode: ModeRekapKertas.hanyaMurojaah);

    expect(find.text('MURAJAAH'), findsOneWidget);
    expect(find.text('ZIYADAH'), findsNothing);
  });

  testWidgets('mode hanyaZiyadah hanya menampilkan header ZIYADAH', (
    tester,
  ) async {
    await pumpTabel(tester, const [], mode: ModeRekapKertas.hanyaZiyadah);

    expect(find.text('ZIYADAH'), findsOneWidget);
    expect(find.text('MURAJAAH'), findsNothing);
  });

  testWidgets('menampilkan baris kehadiran full-width dengan status dan '
      'catatan', (tester) async {
    final rows = [
      RekapKertasRow(
        tanggal: DateTime(2026, 7, 5),
        statusKehadiran: StatusKehadiran.izin,
        catatanKehadiran: 'Pulang kampung',
      ),
    ];

    await pumpTabel(tester, rows);

    expect(find.textContaining('IZIN'), findsOneWidget);
    expect(find.textContaining('Pulang kampung'), findsOneWidget);
  });

  testWidgets('baris kehadiran tanpa catatan hanya menampilkan status', (
    tester,
  ) async {
    final rows = [
      RekapKertasRow(tanggal: DateTime(2026, 7, 5), statusKehadiran: StatusKehadiran.alpa),
    ];

    await pumpTabel(tester, rows);

    expect(find.text('ALPA'), findsOneWidget);
  });

  testWidgets('menampilkan baris libur full-width dengan label', (
    tester,
  ) async {
    final rows = [
      RekapKertasRow(tanggal: DateTime(2026, 7, 5), labelLibur: 'Libur Jumat'),
    ];

    await pumpTabel(tester, rows);

    expect(find.text('LIBUR — Libur Jumat'), findsOneWidget);
    // Kolom tanggal tetap tampil untuk baris libur.
    expect(find.text('5'), findsOneWidget);
  });

  testWidgets('baris libur tidak mengisi kolom Murajaah/Ziyadah', (
    tester,
  ) async {
    final rows = [
      RekapKertasRow(tanggal: DateTime(2026, 7, 5), labelLibur: 'Pulang kampung'),
    ];

    await pumpTabel(tester, rows);

    expect(find.text('LIBUR — Pulang kampung'), findsOneWidget);
    // Tidak ada sel Juz/Surat/Ayat/Halaman yang ikut dirender.
    expect(find.textContaining('Juz'), findsNothing);
  });

  testWidgets('menampilkan baris ujian kenaikan full-width dengan cakupan, '
      'jenis tes, dan hasil', (tester) async {
    final rows = [
      RekapKertasRow(
        tanggal: DateTime(2026, 7, 5),
        ujianKenaikan: RekapKertasUjian(
          cakupan: 'Juz 5',
          jenisTes: "Tasmi'",
          hasilLabel: 'Lulus',
          entryId: 'u1',
        ),
      ),
    ];

    await pumpTabel(tester, rows);

    expect(
      find.text("UJIAN — Juz 5 (Tasmi') — LULUS"),
      findsOneWidget,
    );
    // Kolom tanggal tetap tampil untuk baris ujian kenaikan.
    expect(find.text('5'), findsOneWidget);
  });

  testWidgets('baris ujian kenaikan tidak mengisi kolom Murajaah/Ziyadah', (
    tester,
  ) async {
    final rows = [
      RekapKertasRow(
        tanggal: DateTime(2026, 7, 5),
        ujianKenaikan: RekapKertasUjian(
          cakupan: 'Al-Mulk',
          jenisTes: 'Tanya Jawab',
          hasilLabel: 'Tidak Lulus',
          entryId: 'u2',
        ),
      ),
    ];

    await pumpTabel(tester, rows);

    expect(
      find.text('UJIAN — Al-Mulk (Tanya Jawab) — TIDAK LULUS'),
      findsOneWidget,
    );
    // Tidak ada sel Juz/Surat/Ayat/Halaman yang ikut dirender.
    expect(find.textContaining('Hal.'), findsNothing);
  });
}
