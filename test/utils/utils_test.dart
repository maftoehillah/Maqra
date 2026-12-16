import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/utils/id_generator.dart';
import 'package:maqra/utils/timestamp.dart';

void main() {
  group('IdGenerator', () {
    test('menghasilkan UUID v4 valid', () {
      final id = IdGenerator.newId();
      final uuidV4Pattern = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        caseSensitive: false,
      );
      expect(id, matches(uuidV4Pattern));
    });

    test('setiap panggilan menghasilkan id yang berbeda (praktis unik)', () {
      final ids = List.generate(1000, (_) => IdGenerator.newId());
      expect(ids.toSet(), hasLength(1000));
    });
  });

  group('AppTimestamp', () {
    test('now() mengembalikan unix timestamp detik (bukan milidetik)', () {
      final before = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final now = AppTimestamp.now();
      final after = DateTime.now().millisecondsSinceEpoch ~/ 1000;

      expect(now, greaterThanOrEqualTo(before));
      expect(now, lessThanOrEqualTo(after));
    });

    test('fromDateTime dan toDateTime saling invers (presisi detik)', () {
      final original = DateTime(2026, 7, 22, 14, 30, 0);
      final unixTime = AppTimestamp.fromDateTime(original);
      final roundTrip = AppTimestamp.toDateTime(unixTime);

      expect(roundTrip, original);
    });

    test('tanggal setoran manual (backdated) tetap terkonversi benar', () {
      final tanggalTelat = DateTime(2026, 7, 18);
      final unixTime = AppTimestamp.fromDateTime(tanggalTelat);

      expect(AppTimestamp.toDateTime(unixTime), tanggalTelat);
    });
  });
}
