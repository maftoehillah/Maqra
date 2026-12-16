import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/utils/app_theme.dart';
import 'package:maqra/utils/share_helpers.dart';

void main() {
  group('ShareHelpers.statusPeriode', () {
    test('mengembalikan "Perlu Perhatian" kalau tidak ada hari setoran', () {
      final status = ShareHelpers.statusPeriode(
        hariSetoran: 0,
        periodeDari: DateTime(2026, 7, 14),
        periodeSampai: DateTime(2026, 7, 22),
      );
      expect(status, 'Perlu Perhatian');
    });

    test('mengembalikan "Baik" kalau rasio hari setoran >= 0.7', () {
      // 9 hari periode, 7 hari setoran -> rasio 0.777...
      final status = ShareHelpers.statusPeriode(
        hariSetoran: 7,
        periodeDari: DateTime(2026, 7, 14),
        periodeSampai: DateTime(2026, 7, 22),
      );
      expect(status, 'Baik');
    });

    test('mengembalikan "Cukup" kalau rasio hari setoran < 0.7 tapi > 0', () {
      // 9 hari periode, 3 hari setoran -> rasio 0.333...
      final status = ShareHelpers.statusPeriode(
        hariSetoran: 3,
        periodeDari: DateTime(2026, 7, 14),
        periodeSampai: DateTime(2026, 7, 22),
      );
      expect(status, 'Cukup');
    });

    test('batas rasio tepat 0.7 dihitung sebagai "Baik" (inklusif)', () {
      // 10 hari periode (dari-sampai inklusif), 7 hari setoran -> rasio 0.7
      final status = ShareHelpers.statusPeriode(
        hariSetoran: 7,
        periodeDari: DateTime(2026, 7, 13),
        periodeSampai: DateTime(2026, 7, 22),
      );
      expect(status, 'Baik');
    });
  });

  group('ShareHelpers.statusColor', () {
    test('"Baik" -> AppColors.success', () {
      expect(ShareHelpers.statusColor('Baik'), AppColors.success);
    });

    test('"Cukup" -> AppColors.accent', () {
      expect(ShareHelpers.statusColor('Cukup'), AppColors.accent);
    });

    test('status lain (mis. "Perlu Perhatian"/"Perhatian") -> AppColors.warning', () {
      expect(ShareHelpers.statusColor('Perlu Perhatian'), AppColors.warning);
      expect(ShareHelpers.statusColor('Perhatian'), AppColors.warning);
    });
  });

  group('ShareHelpers.formatTanggalRingkas', () {
    test('format tanggal jadi "22 Jul 2026"', () {
      expect(
        ShareHelpers.formatTanggalRingkas(DateTime(2026, 7, 22)),
        '22 Jul 2026',
      );
    });

    test('semua bulan terpetakan dengan benar (Jan & Des)', () {
      expect(
        ShareHelpers.formatTanggalRingkas(DateTime(2026, 1, 1)),
        '1 Jan 2026',
      );
      expect(
        ShareHelpers.formatTanggalRingkas(DateTime(2026, 12, 31)),
        '31 Des 2026',
      );
    });
  });
}
