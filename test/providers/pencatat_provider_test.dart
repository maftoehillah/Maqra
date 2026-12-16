import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/data/repositories/pencatat_repository.dart';
import 'package:maqra/data/repositories/repository_exceptions.dart';
import 'package:maqra/providers/pencatat_provider.dart';

import '../helpers/test_database.dart';

void main() {
  late AppDatabase db;
  late HalaqohRepository halaqohRepo;
  late PencatatProvider provider;
  late String halaqohId;

  setUp(() async {
    db = createTestDatabase();
    halaqohRepo = HalaqohRepository(db);
    provider = PencatatProvider(PencatatRepository(db));

    final halaqoh = await halaqohRepo.buatHalaqohBaru(
      namaHalaqoh: 'Halaqoh Ar-Rahman',
      namaPencatatUtama: 'Ustadz Ahmad',
    );
    halaqohId = halaqoh.id;
  });

  tearDown(() async {
    await db.close();
  });

  group('PencatatProvider.tambahPencatat', () {
    test('menyimpan pencatat badal lewat repository', () async {
      final pencatat = await provider.tambahPencatat(
        halaqohId: halaqohId,
        nama: 'Ustadz Fauzi',
        peran: PeranPencatat.badal,
      );

      expect(pencatat.nama, 'Ustadz Fauzi');
      expect(pencatat.peran, 'badal');
    });

    test('pencatat baru (badal) muncul di streamByHalaqoh bersama '
        'pencatat utama yang dibuat otomatis saat buatHalaqohBaru', () async {
      await provider.tambahPencatat(
        halaqohId: halaqohId,
        nama: 'Ustadz Fauzi',
        peran: PeranPencatat.badal,
      );

      final list = await provider.streamByHalaqoh(halaqohId).first;
      expect(list, hasLength(2));
      expect(
        list.map((p) => p.nama),
        containsAll(['Ustadz Ahmad', 'Ustadz Fauzi']),
      );
    });

    test('isSaving true selama proses, false setelah selesai', () async {
      expect(provider.isSaving, isFalse);

      final future = provider.tambahPencatat(
        halaqohId: halaqohId,
        nama: 'Ustadz Fauzi',
        peran: PeranPencatat.badal,
      );

      expect(provider.isSaving, isTrue);
      await future;
      expect(provider.isSaving, isFalse);
    });

    test('notifyListeners dipanggil saat mulai dan selesai', () async {
      var notifyCount = 0;
      provider.addListener(() => notifyCount++);

      await provider.tambahPencatat(
        halaqohId: halaqohId,
        nama: 'Ustadz Fauzi',
        peran: PeranPencatat.badal,
      );

      expect(notifyCount, greaterThanOrEqualTo(2));
    });
  });

  group('PencatatProvider.hapusPencatat', () {
    test('menghapus pencatat yang belum punya riwayat setoran', () async {
      final pencatat = await provider.tambahPencatat(
        halaqohId: halaqohId,
        nama: 'Ustadz Fauzi',
        peran: PeranPencatat.badal,
      );

      await provider.hapusPencatat(pencatat.id);

      final list = await provider.streamByHalaqoh(halaqohId).first;
      expect(list.map((p) => p.id), isNot(contains(pencatat.id)));
    });

    test('throws RecordNotFoundException kalau id tidak ada', () async {
      expect(
        () => provider.hapusPencatat('tidak-ada'),
        throwsA(isA<RecordNotFoundException>()),
      );
    });
  });
}
