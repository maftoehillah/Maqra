import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/widgets/rekap/header_identitas_santri.dart';

void main() {
  Future<void> pumpHeader(
    WidgetTester tester, {
    required String nama,
    String? namaWali,
    String? fotoPath,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HeaderIdentitasSantri(
            nama: nama,
            namaWali: namaWali,
            fotoPath: fotoPath,
          ),
        ),
      ),
    );
  }

  testWidgets('menampilkan nama dan nama wali', (tester) async {
    await pumpHeader(tester, nama: 'Ahmad Fauzan', namaWali: 'Bu Nur Aini');

    expect(find.text('Ahmad Fauzan'), findsOneWidget);
    expect(find.text('Wali: Bu Nur Aini'), findsOneWidget);
  });

  testWidgets('tanpa foto, menampilkan inisial nama di avatar', (
    tester,
  ) async {
    await pumpHeader(tester, nama: 'Bilal Musa', namaWali: 'Pak Musa');

    expect(find.text('B'), findsOneWidget);
  });

  testWidgets('namaWali null, baris wali disembunyikan sepenuhnya', (
    tester,
  ) async {
    await pumpHeader(tester, nama: 'Ahmad Fauzan');

    expect(find.text('Ahmad Fauzan'), findsOneWidget);
    expect(find.textContaining('Wali:'), findsNothing);
  });

  testWidgets('namaWali kosong (string kosong) juga disembunyikan', (
    tester,
  ) async {
    await pumpHeader(tester, nama: 'Ahmad Fauzan', namaWali: '   ');

    expect(find.textContaining('Wali:'), findsNothing);
  });

  testWidgets('fotoPath ke file yang tidak ada, jatuh ke inisial bukan crash', (
    tester,
  ) async {
    await pumpHeader(
      tester,
      nama: 'Ahmad Fauzan',
      fotoPath: '/path/tidak/ada/foto.jpg',
    );

    expect(find.text('A'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('nama kosong menampilkan tanda tanya sebagai inisial', (
    tester,
  ) async {
    await pumpHeader(tester, nama: '');

    expect(find.text('?'), findsOneWidget);
  });
}
