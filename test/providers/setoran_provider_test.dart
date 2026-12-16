import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/data/repositories/repository_exceptions.dart';
import 'package:maqra/data/repositories/santri_repository.dart';
import 'package:maqra/data/repositories/setoran_repository.dart';
import 'package:maqra/providers/setoran_provider.dart';

import '../helpers/test_database.dart';

void main() {
  late AppDatabase db;
  late HalaqohRepository halaqohRepo;
  late SantriRepository santriRepo;
  late SetoranProvider provider;
  late String halaqohId;
  late String pencatatId;
  late String santriId;

  setUp(() async {
    db = createTestDatabase();
    halaqohRepo = HalaqohRepository(db);
    santriRepo = SantriRepository(db);
    provider = SetoranProvider(SetoranRepository(db));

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

  group('SetoranProvider.catatSetoran', () {
    test('menyimpan setoran per ayat lewat repository', () async {
      final entry = (await provider.catatSetoran(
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
        tanggal: DateTime(2026, 7, 22),
      )).single;

      expect(entry.surah, 'Al-Baqarah');
      expect(entry.ayatDari, 1);
      expect(entry.ayatSampai, 10);
    });

    test('isSaving true selama proses, false setelah selesai', () async {
      expect(provider.isSaving, isFalse);

      final future = provider.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.murojaah,
        cakupan: CakupanSetoran.juz,
        tipeInput: TipeInputSetoran.perHalaman,
        juz: 1,
        halamanDari: 1,
        halamanSampai: 5,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 22),
      );

      expect(provider.isSaving, isTrue);
      await future;
      expect(provider.isSaving, isFalse);
    });

    test('errorMessage terisi dan exception di-rethrow kalau constraint '
        'domain dilanggar (mis. tidak ada rentang ayat/halaman valid)', () async {
      // ayatDari null & tipeInput perAyat tanpa data valid → repository
      // seharusnya menolak (constraint domain), bukan menyimpan data
      // kosong begitu saja.
      await expectLater(
        provider.catatSetoran(
          santriId: santriId,
          halaqohId: halaqohId,
          dicatatOlehPencatatId: pencatatId,
          jenis: JenisSetoran.ziyadah,
          cakupan: CakupanSetoran.surah,
          tipeInput: TipeInputSetoran.perAyat,
          penilaian: PenilaianSetoran.lancar,
          tanggal: DateTime(2026, 7, 22),
        ),
        throwsA(isA<DomainConstraintException>()),
      );

      expect(provider.errorMessage, isNotNull);
      expect(provider.isSaving, isFalse);
    });

    test('notifyListeners dipanggil saat mulai dan selesai', () async {
      var notifyCount = 0;
      provider.addListener(() => notifyCount++);

      await provider.catatSetoran(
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
        tanggal: DateTime(2026, 7, 22),
      );

      expect(notifyCount, greaterThanOrEqualTo(2));
    });
  });

  group('SetoranProvider.hapusSetoran', () {
    test('menghapus entry lewat repository', () async {
      final entry = (await provider.catatSetoran(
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
        tanggal: DateTime(2026, 7, 22),
      )).single;

      await provider.hapusSetoran(entry.id);

      final list = await provider.streamBySantri(santriId).first;
      expect(list, isEmpty);
    });
  });

  group('SetoranProvider.adaSetoranPadaTanggal', () {
    test('true kalau sudah ada setoran pada tanggal itu', () async {
      await provider.catatSetoran(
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
        tanggal: DateTime(2026, 7, 22),
      );

      final ada = await provider.adaSetoranPadaTanggal(
        santriId,
        DateTime(2026, 7, 22),
      );

      expect(ada, isTrue);
    });

    test('false kalau tidak ada setoran pada tanggal itu', () async {
      final ada = await provider.adaSetoranPadaTanggal(
        santriId,
        DateTime(2026, 7, 22),
      );

      expect(ada, isFalse);
    });
  });

  group('SetoranProvider.streamBySantri', () {
    test('bisa difilter berdasarkan jenis setoran', () async {
      await provider.catatSetoran(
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
        tanggal: DateTime(2026, 7, 22),
      );
      await provider.catatSetoran(
        santriId: santriId,
        halaqohId: halaqohId,
        dicatatOlehPencatatId: pencatatId,
        jenis: JenisSetoran.murojaah,
        cakupan: CakupanSetoran.juz,
        tipeInput: TipeInputSetoran.perHalaman,
        juz: 1,
        halamanDari: 1,
        halamanSampai: 3,
        penilaian: PenilaianSetoran.lancar,
        tanggal: DateTime(2026, 7, 22),
      );

      final hanyaZiyadah = await provider
          .streamBySantri(santriId, jenis: JenisSetoran.ziyadah)
          .first;
      expect(hanyaZiyadah, hasLength(1));
      expect(hanyaZiyadah.first.jenis, 'ziyadah');

      final semua = await provider.streamBySantri(santriId).first;
      expect(semua, hasLength(2));
    });
  });
}
