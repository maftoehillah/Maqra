import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/widgets/rekap/bulan_tahun_picker.dart';

void main() {
  group('BulanTahun (model)', () {
    test('sekarang() mengambil bulan+tahun dari DateTime.now()', () {
      final now = DateTime.now();
      final bt = BulanTahun.sekarang();

      expect(bt.bulan, now.month);
      expect(bt.tahun, now.year);
    });

    test('rentang: hari pertama s.d. hari terakhir bulan (bulan biasa)', () {
      const bt = BulanTahun(bulan: 4, tahun: 2026); // April, 30 hari
      final rentang = bt.rentang;

      expect(rentang.dari, DateTime(2026, 4, 1));
      expect(rentang.sampai, DateTime(2026, 4, 30));
    });

    test('rentang: Desember menyeberang ke tahun berikutnya dengan benar', () {
      const bt = BulanTahun(bulan: 12, tahun: 2026);
      final rentang = bt.rentang;

      expect(rentang.dari, DateTime(2026, 12, 1));
      expect(rentang.sampai, DateTime(2026, 12, 31));
    });

    test('rentang: Februari tahun kabisat (29 hari)', () {
      const bt = BulanTahun(bulan: 2, tahun: 2028); // 2028 kabisat
      expect(bt.rentang.sampai, DateTime(2028, 2, 29));
    });

    test('rentang: Februari tahun non-kabisat (28 hari)', () {
      const bt = BulanTahun(bulan: 2, tahun: 2026);
      expect(bt.rentang.sampai, DateTime(2026, 2, 28));
    });

    test('label menghasilkan format "Nama Tahun"', () {
      expect(const BulanTahun(bulan: 1, tahun: 2026).label, 'Januari 2026');
      expect(const BulanTahun(bulan: 7, tahun: 2026).label, 'Juli 2026');
      expect(const BulanTahun(bulan: 12, tahun: 2025).label, 'Desember 2025');
    });

    test('assert: bulan di luar 1-12 dilempar sebagai error', () {
      expect(() => BulanTahun(bulan: 0, tahun: 2026), throwsAssertionError);
      expect(() => BulanTahun(bulan: 13, tahun: 2026), throwsAssertionError);
    });

    group('tambahBulan', () {
      test('maju dalam tahun yang sama', () {
        const bt = BulanTahun(bulan: 3, tahun: 2026);
        final hasil = bt.tambahBulan(2);
        expect(hasil, const BulanTahun(bulan: 5, tahun: 2026));
      });

      test('maju melewati akhir tahun', () {
        const bt = BulanTahun(bulan: 11, tahun: 2026);
        final hasil = bt.tambahBulan(3);
        expect(hasil, const BulanTahun(bulan: 2, tahun: 2027));
      });

      test('mundur dalam tahun yang sama', () {
        const bt = BulanTahun(bulan: 6, tahun: 2026);
        final hasil = bt.tambahBulan(-2);
        expect(hasil, const BulanTahun(bulan: 4, tahun: 2026));
      });

      test('mundur dari Januari mundur ke Desember tahun sebelumnya', () {
        const bt = BulanTahun(bulan: 1, tahun: 2026);
        final hasil = bt.tambahBulan(-1);
        expect(hasil, const BulanTahun(bulan: 12, tahun: 2025)); 
      });

      test('mundur beberapa bulan dari awal tahun ikut mundur tahun', () {
        const bt = BulanTahun(bulan: 2, tahun: 2026);
        final hasil = bt.tambahBulan(-3);
        expect(hasil, const BulanTahun(bulan: 11, tahun: 2025)); 
      });

      test('mundur tepat 12 bulan — tahun mundur satu, bulan tetap', () {
        const bt = BulanTahun(bulan: 5, tahun: 2026);
        final hasil = bt.tambahBulan(-12);
        expect(hasil, const BulanTahun(bulan: 5, tahun: 2025));
      });

      test('delta 0 mengembalikan bulan+tahun yang sama', () {
        const bt = BulanTahun(bulan: 8, tahun: 2026);
        expect(bt.tambahBulan(0), bt);
      });

      test('delta 12 hanya mengubah tahun, bulan tetap', () {
        const bt = BulanTahun(bulan: 5, tahun: 2026);
        final hasil = bt.tambahBulan(12);
        expect(hasil, const BulanTahun(bulan: 5, tahun: 2027));
      });
    });

    test('gantiTahun mengganti tahun, bulan tetap', () {
      const bt = BulanTahun(bulan: 9, tahun: 2026);
      expect(bt.gantiTahun(2030), const BulanTahun(bulan: 9, tahun: 2030));
    });

    test('operator == dan hashCode konsisten untuk nilai sama', () {
      const a = BulanTahun(bulan: 7, tahun: 2026);
      const b = BulanTahun(bulan: 7, tahun: 2026);
      const c = BulanTahun(bulan: 8, tahun: 2026);

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == c, isFalse);
    });
  });

  group('BulanTahunPicker (widget)', () {
    Future<void> pumpPicker(
      WidgetTester tester, {
      required BulanTahun value,
      required ValueChanged<BulanTahun> onChanged,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BulanTahunPicker(value: value, onChanged: onChanged),
          ),
        ),
      );
    }

    testWidgets('menampilkan label bulan+tahun yang diberikan', (
      tester,
    ) async {
      await pumpPicker(
        tester,
        value: const BulanTahun(bulan: 7, tahun: 2026),
        onChanged: (_) {},
      );

      expect(find.text('Juli 2026'), findsOneWidget);
    });

    testWidgets('tap pill membuka bottom sheet showBulanTahunSheet', (
      tester,
    ) async {
      await pumpPicker(
        tester,
        value: const BulanTahun(bulan: 7, tahun: 2026),
        onChanged: (_) {},
      );

      await tester.tap(find.text('Juli 2026'));
      await tester.pumpAndSettle();

      // Grid bulan dari sheet muncul, termasuk tahun berjalan di header.
      expect(find.text('2026'), findsOneWidget);
      expect(find.text('Jul'), findsOneWidget);
      expect(find.text('Des'), findsOneWidget);
    });

    testWidgets('memilih bulan lain di sheet memanggil onChanged dan '
        'menutup sheet', (tester) async {
      BulanTahun? hasil;
      await pumpPicker(
        tester,
        value: const BulanTahun(bulan: 7, tahun: 2026),
        onChanged: (bt) => hasil = bt,
      );

      await tester.tap(find.text('Juli 2026'));
      await tester.pumpAndSettle();

      final oktFinder = find.text('Okt');
      await tester.ensureVisible(oktFinder);

      await tester.tap(oktFinder);
      await tester.pumpAndSettle();

      expect(hasil, const BulanTahun(bulan: 10, tahun: 2026));
      // Sheet tertutup — grid bulan tidak lagi ada di tree.
      expect(find.text('Okt'), findsNothing);
    });

    testWidgets('navigasi tahun (panah kanan/kiri) mengubah tahun tampil '
        'tanpa memanggil onChanged', (tester) async {
      var onChangedCallCount = 0;
      await pumpPicker(
        tester,
        value: const BulanTahun(bulan: 7, tahun: 2026),
        onChanged: (_) => onChangedCallCount++,
      );

      await tester.tap(find.text('Juli 2026'));
      await tester.pumpAndSettle();

      expect(find.text('2026'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pump();

      expect(find.text('2027'), findsOneWidget);
      expect(find.text('2026'), findsNothing);
      expect(onChangedCallCount, 0);

      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pump();

      expect(find.text('2025'), findsOneWidget);
      expect(onChangedCallCount, 0);
    });

    testWidgets('memilih bulan setelah pindah tahun mengirim tahun yang '
        'baru, bukan tahun awal', (tester) async {
      BulanTahun? hasil;
      await pumpPicker(
        tester,
        value: const BulanTahun(bulan: 7, tahun: 2026),
        onChanged: (bt) => hasil = bt,
      );

      await tester.tap(find.text('Juli 2026'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pump();
      await tester.tap(find.text('Jan'));
      await tester.pumpAndSettle();

      expect(hasil, const BulanTahun(bulan: 1, tahun: 2027));
    });

    testWidgets('menutup sheet tanpa memilih (swipe-down) tidak memanggil '
        'onChanged', (tester) async {
      var onChangedCalled = false;
      await pumpPicker(
        tester,
        value: const BulanTahun(bulan: 7, tahun: 2026),
        onChanged: (_) => onChangedCalled = true,
      );

      await tester.tap(find.text('Juli 2026'));
      await tester.pumpAndSettle();

      // Tap di luar sheet (barrier) untuk membatalkannya.
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(onChangedCalled, isFalse);
      expect(find.text('Jul'), findsNothing);
    });

    testWidgets('bulan yang sedang aktif ditandai terpilih (warna primary) '
        'di grid sheet', (tester) async {
      await pumpPicker(
        tester,
        value: const BulanTahun(bulan: 3, tahun: 2026),
        onChanged: (_) {},
      );

      await tester.tap(find.text('Maret 2026'));
      await tester.pumpAndSettle();

      final container = tester.widget<AnimatedContainer>(
        find
            .ancestor(
              of: find.text('Mar'),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      final decoration = container.decoration as BoxDecoration;
      expect(decoration.color, const Color(0xFF2D5F4C)); // AppColors.primary
    });
  });

  group('showBulanTahunSheet (function)', () {
    testWidgets('mengembalikan null saat sheet ditutup tanpa memilih', (
      tester,
    ) async {
      BulanTahun? hasil;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  hasil = await showBulanTahunSheet(
                    context,
                    awal: const BulanTahun(bulan: 5, tahun: 2026),
                  );
                },
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(hasil, isNull);
    });

    testWidgets('mengembalikan BulanTahun yang dipilih', (tester) async {
      BulanTahun? hasil;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  hasil = await showBulanTahunSheet(
                    context,
                    awal: const BulanTahun(bulan: 5, tahun: 2026),
                  );
                },
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();

      final sepFinder = find.text('Sep');
      await tester.ensureVisible(sepFinder);

      await tester.tap(sepFinder);
      await tester.pumpAndSettle();

      expect(hasil, const BulanTahun(bulan: 9, tahun: 2026));
    });
  });
}