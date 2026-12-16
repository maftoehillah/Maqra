import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/utils/timestamp.dart';
import 'package:maqra/utils/ui_formatters.dart';

void main() {
  group('UiFormatters.shortDateFromSeconds', () {
    test('format dd/mm/yyyy dengan padding dua digit', () {
      final unixSeconds = AppTimestamp.fromDateTime(DateTime(2026, 7, 5));
      expect(UiFormatters.shortDateFromSeconds(unixSeconds), '05/07/2026');
    });

    test('tanggal dan bulan dua digit tidak ikut terpotong', () {
      final unixSeconds = AppTimestamp.fromDateTime(DateTime(2026, 12, 25));
      expect(UiFormatters.shortDateFromSeconds(unixSeconds), '25/12/2026');
    });
  });

  group('UiFormatters.halamanCount', () {
    test('label "halaman" ditambahkan tanpa perbedaan singular/plural', () {
      expect(UiFormatters.halamanCount(1), '1 halaman');
      expect(UiFormatters.halamanCount(6), '6 halaman');
    });

    test('nol halaman tetap terformat wajar', () {
      expect(UiFormatters.halamanCount(0), '0 halaman');
    });
  });

  group('UiFormatters.tanggalJamFromSeconds', () {
    test('format "d MMM, HH:mm" dengan nama bulan Indonesia', () {
      final unixSeconds = AppTimestamp.fromDateTime(
        DateTime(2026, 7, 22, 9, 41),
      );
      expect(UiFormatters.tanggalJamFromSeconds(unixSeconds), '22 Jul, 09:41');
    });

    test('jam dan menit di bawah 10 tetap dua digit (padding nol)', () {
      final unixSeconds = AppTimestamp.fromDateTime(
        DateTime(2026, 7, 5, 3, 5),
      );
      expect(UiFormatters.tanggalJamFromSeconds(unixSeconds), '5 Jul, 03:05');
    });

    test('semua nama bulan singkatan sesuai (Jan-Des)', () {
      const namaBulan = [
        'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
        'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
      ];
      for (var bulan = 1; bulan <= 12; bulan++) {
        final unixSeconds = AppTimestamp.fromDateTime(
          DateTime(2026, bulan, 1, 0, 0),
        );
        final hasil = UiFormatters.tanggalJamFromSeconds(unixSeconds);
        expect(hasil, contains(namaBulan[bulan - 1]));
      }
    });
  });
}
