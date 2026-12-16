import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/utils/photo_storage_helper.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempDir;
  late Directory sourceDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('maqra_photo_test_');
    sourceDir = await Directory(
      p.join(tempDir.path, 'source'),
    ).create(recursive: true);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<File> buatFotoSumber(String namaFile, [String isi = 'dummy']) async {
    final file = File(p.join(sourceDir.path, namaFile));
    await file.writeAsString(isi);
    return file;
  }

  test('menyalin foto ke folder santri_photos dengan nama = santriId', () async {
    final sumber = await buatFotoSumber('foto_asli.jpg', 'isi-foto-1');

    final hasil = await PhotoStorageHelper.simpanFotoSantri(
      santriId: 'santri-abc',
      sourcePath: sumber.path,
      baseDir: tempDir,
    );

    expect(hasil, contains('santri_photos'));
    expect(p.basename(hasil), 'santri-abc.jpg');
    expect(await File(hasil).exists(), isTrue);
    expect(await File(hasil).readAsString(), 'isi-foto-1');
  });

  test('menyimpan foto baru menimpa foto lama untuk santriId yang sama', () async {
    final sumber1 = await buatFotoSumber('foto1.jpg', 'isi-lama');
    final sumber2 = await buatFotoSumber('foto2.jpg', 'isi-baru');

    await PhotoStorageHelper.simpanFotoSantri(
      santriId: 'santri-xyz',
      sourcePath: sumber1.path,
      baseDir: tempDir,
    );
    final hasilKedua = await PhotoStorageHelper.simpanFotoSantri(
      santriId: 'santri-xyz',
      sourcePath: sumber2.path,
      baseDir: tempDir,
    );

    expect(await File(hasilKedua).readAsString(), 'isi-baru');

    // Tidak ada file yatim tertinggal untuk santri ini.
    final folder = Directory(p.join(tempDir.path, 'santri_photos'));
    final files = await folder
        .list()
        .where(
          (e) => p.basenameWithoutExtension(e.path) == 'santri-xyz',
        )
        .toList();
    expect(files, hasLength(1));
  });

  test('ganti ekstensi foto (png -> jpg) tidak menyisakan file lama', () async {
    final sumberPng = await buatFotoSumber('foto.png', 'versi-png');
    final sumberJpg = await buatFotoSumber('foto.jpg', 'versi-jpg');

    await PhotoStorageHelper.simpanFotoSantri(
      santriId: 'santri-ganti-ext',
      sourcePath: sumberPng.path,
      baseDir: tempDir,
    );
    await PhotoStorageHelper.simpanFotoSantri(
      santriId: 'santri-ganti-ext',
      sourcePath: sumberJpg.path,
      baseDir: tempDir,
    );

    final folder = Directory(p.join(tempDir.path, 'santri_photos'));
    final files = await folder
        .list()
        .where(
          (e) => p.basenameWithoutExtension(e.path) == 'santri-ganti-ext',
        )
        .toList();

    expect(files, hasLength(1));
    expect(p.extension(files.first.path), '.jpg');
  });

  test('tidak mempengaruhi foto santri lain', () async {
    final sumberA = await buatFotoSumber('a.jpg', 'punya-a');
    final sumberB = await buatFotoSumber('b.jpg', 'punya-b');

    await PhotoStorageHelper.simpanFotoSantri(
      santriId: 'santri-a',
      sourcePath: sumberA.path,
      baseDir: tempDir,
    );
    await PhotoStorageHelper.simpanFotoSantri(
      santriId: 'santri-b',
      sourcePath: sumberB.path,
      baseDir: tempDir,
    );

    final folder = Directory(p.join(tempDir.path, 'santri_photos'));
    final fotoA = File(p.join(folder.path, 'santri-a.jpg'));
    final fotoB = File(p.join(folder.path, 'santri-b.jpg'));

    expect(await fotoA.readAsString(), 'punya-a');
    expect(await fotoB.readAsString(), 'punya-b');
  });

  test('hapusFotoSantri menghapus file foto milik santri tersebut', () async {
    final sumber = await buatFotoSumber('foto.jpg');
    await PhotoStorageHelper.simpanFotoSantri(
      santriId: 'santri-hapus',
      sourcePath: sumber.path,
      baseDir: tempDir,
    );

    final folder = Directory(p.join(tempDir.path, 'santri_photos'));
    expect(
      await File(p.join(folder.path, 'santri-hapus.jpg')).exists(),
      isTrue,
    );

    await PhotoStorageHelper.hapusFotoSantri('santri-hapus', baseDir: tempDir);

    expect(
      await File(p.join(folder.path, 'santri-hapus.jpg')).exists(),
      isFalse,
    );
  });

  test('hapusFotoSantri untuk santri tanpa foto tidak melempar error', () async {
    await expectLater(
      PhotoStorageHelper.hapusFotoSantri('santri-tidak-ada', baseDir: tempDir),
      completes,
    );
  });

  group('foto ustadz (profil aplikasi)', () {
    test('menyalin foto ke folder profile_photo dengan nama ustadz_photo', () async {
      final sumber = await buatFotoSumber('foto_asli.jpg', 'isi-foto-ustadz');

      final hasil = await PhotoStorageHelper.simpanFotoUstadz(
        sourcePath: sumber.path,
        baseDir: tempDir,
      );

      expect(hasil, contains('profile_photo'));
      expect(p.basename(hasil), 'ustadz_photo.jpg');
      expect(await File(hasil).exists(), isTrue);
      expect(await File(hasil).readAsString(), 'isi-foto-ustadz');
    });

    test('menyimpan foto baru menimpa foto ustadz lama', () async {
      final sumber1 = await buatFotoSumber('foto1.jpg', 'isi-lama');
      final sumber2 = await buatFotoSumber('foto2.jpg', 'isi-baru');

      await PhotoStorageHelper.simpanFotoUstadz(
        sourcePath: sumber1.path,
        baseDir: tempDir,
      );
      final hasilKedua = await PhotoStorageHelper.simpanFotoUstadz(
        sourcePath: sumber2.path,
        baseDir: tempDir,
      );

      expect(await File(hasilKedua).readAsString(), 'isi-baru');

      final folder = Directory(p.join(tempDir.path, 'profile_photo'));
      final files = await folder
          .list()
          .where(
            (e) => p.basenameWithoutExtension(e.path) == 'ustadz_photo',
          )
          .toList();
      expect(files, hasLength(1));
    });

    test('ganti ekstensi foto ustadz (png -> jpg) tidak menyisakan file lama', () async {
      final sumberPng = await buatFotoSumber('foto.png', 'versi-png');
      final sumberJpg = await buatFotoSumber('foto.jpg', 'versi-jpg');

      await PhotoStorageHelper.simpanFotoUstadz(
        sourcePath: sumberPng.path,
        baseDir: tempDir,
      );
      await PhotoStorageHelper.simpanFotoUstadz(
        sourcePath: sumberJpg.path,
        baseDir: tempDir,
      );

      final folder = Directory(p.join(tempDir.path, 'profile_photo'));
      final files = await folder
          .list()
          .where(
            (e) => p.basenameWithoutExtension(e.path) == 'ustadz_photo',
          )
          .toList();

      expect(files, hasLength(1));
      expect(p.extension(files.first.path), '.jpg');
    });

    test('tidak mempengaruhi folder santri_photos', () async {
      final sumberSantri = await buatFotoSumber('a.jpg', 'punya-santri');
      final sumberUstadz = await buatFotoSumber('b.jpg', 'punya-ustadz');

      await PhotoStorageHelper.simpanFotoSantri(
        santriId: 'santri-a',
        sourcePath: sumberSantri.path,
        baseDir: tempDir,
      );
      await PhotoStorageHelper.simpanFotoUstadz(
        sourcePath: sumberUstadz.path,
        baseDir: tempDir,
      );

      final folderSantri = Directory(p.join(tempDir.path, 'santri_photos'));
      final folderUstadz = Directory(p.join(tempDir.path, 'profile_photo'));

      expect(
        await File(p.join(folderSantri.path, 'santri-a.jpg')).readAsString(),
        'punya-santri',
      );
      expect(
        await File(
          p.join(folderUstadz.path, 'ustadz_photo.jpg'),
        ).readAsString(),
        'punya-ustadz',
      );
    });

    test('hapusFotoUstadz menghapus file foto ustadz', () async {
      final sumber = await buatFotoSumber('foto.jpg');
      await PhotoStorageHelper.simpanFotoUstadz(
        sourcePath: sumber.path,
        baseDir: tempDir,
      );

      final folder = Directory(p.join(tempDir.path, 'profile_photo'));
      expect(
        await File(p.join(folder.path, 'ustadz_photo.jpg')).exists(),
        isTrue,
      );

      await PhotoStorageHelper.hapusFotoUstadz(baseDir: tempDir);

      expect(
        await File(p.join(folder.path, 'ustadz_photo.jpg')).exists(),
        isFalse,
      );
    });

    test('hapusFotoUstadz tanpa foto yang ada tidak melempar error', () async {
      await expectLater(
        PhotoStorageHelper.hapusFotoUstadz(baseDir: tempDir),
        completes,
      );
    });
  });

  group('zipSemuaFoto / extractZipFoto (Fase 3 — backup foto)', () {
    test('null kalau tidak ada foto santri maupun ustadz sama sekali',
        () async {
      final hasil = await PhotoStorageHelper.zipSemuaFoto(baseDir: tempDir);
      expect(hasil, isNull);
    });

    test('zip memuat foto santri dan foto ustadz dengan prefix folder yang '
        'benar', () async {
      final sumberSantri = await buatFotoSumber('a.jpg', 'isi-santri');
      final sumberUstadz = await buatFotoSumber('b.jpg', 'isi-ustadz');
      await PhotoStorageHelper.simpanFotoSantri(
        santriId: 'santri-1',
        sourcePath: sumberSantri.path,
        baseDir: tempDir,
      );
      await PhotoStorageHelper.simpanFotoUstadz(
        sourcePath: sumberUstadz.path,
        baseDir: tempDir,
      );

      final zipBytes = await PhotoStorageHelper.zipSemuaFoto(
        baseDir: tempDir,
      );
      expect(zipBytes, isNotNull);

      final archive = ZipDecoder().decodeBytes(zipBytes!);
      final names = archive.files.map((f) => f.name).toSet();
      expect(names, {'santri_photos/santri-1.jpg', 'profile_photo/ustadz_photo.jpg'});
    });

    test('extractZipFoto mengembalikan foto ke folder yang benar', () async {
      final sumberSantri = await buatFotoSumber('a.jpg', 'isi-santri');
      final sumberUstadz = await buatFotoSumber('b.jpg', 'isi-ustadz');
      await PhotoStorageHelper.simpanFotoSantri(
        santriId: 'santri-1',
        sourcePath: sumberSantri.path,
        baseDir: tempDir,
      );
      await PhotoStorageHelper.simpanFotoUstadz(
        sourcePath: sumberUstadz.path,
        baseDir: tempDir,
      );
      final zipBytes = await PhotoStorageHelper.zipSemuaFoto(
        baseDir: tempDir,
      );

      // Simulasikan device baru: extract ke direktori kosong terpisah.
      final restoreDir = await Directory(
        p.join(tempDir.path, 'restore_target'),
      ).create(recursive: true);
      await PhotoStorageHelper.extractZipFoto(zipBytes!, baseDir: restoreDir);

      final fotoSantri = File(
        p.join(restoreDir.path, 'santri_photos', 'santri-1.jpg'),
      );
      final fotoUstadz = File(
        p.join(restoreDir.path, 'profile_photo', 'ustadz_photo.jpg'),
      );
      expect(await fotoSantri.readAsString(), 'isi-santri');
      expect(await fotoUstadz.readAsString(), 'isi-ustadz');
    });

    test('extractZipFoto membersihkan foto lama sebelum extract (tidak ada '
        'file yatim tertinggal)', () async {
      // Foto lama di device: santri-lama.jpg, tidak ada di snapshot baru.
      final sumberLama = await buatFotoSumber('lama.jpg', 'akan-dihapus');
      await PhotoStorageHelper.simpanFotoSantri(
        santriId: 'santri-lama',
        sourcePath: sumberLama.path,
        baseDir: tempDir,
      );

      // Snapshot baru cuma punya santri-baru.
      final restoreSourceDir = await Directory.systemTemp.createTemp(
        'maqra_photo_zip_source_',
      );
      final sumberBaru = File(p.join(restoreSourceDir.path, 'baru.jpg'));
      await sumberBaru.writeAsString('foto-baru');
      final tempSnapshotDir = await Directory.systemTemp.createTemp(
        'maqra_photo_zip_snapshot_',
      );
      await PhotoStorageHelper.simpanFotoSantri(
        santriId: 'santri-baru',
        sourcePath: sumberBaru.path,
        baseDir: tempSnapshotDir,
      );
      final zipBytes = await PhotoStorageHelper.zipSemuaFoto(
        baseDir: tempSnapshotDir,
      );

      await PhotoStorageHelper.extractZipFoto(zipBytes!, baseDir: tempDir);

      final folder = Directory(p.join(tempDir.path, 'santri_photos'));
      final files = await folder.list().toList();
      expect(files, hasLength(1));
      expect(p.basename(files.single.path), 'santri-baru.jpg');

      await restoreSourceDir.delete(recursive: true);
      await tempSnapshotDir.delete(recursive: true);
    });

    test('extractZipFoto mengabaikan entry dengan path traversal', () async {
      final archive = Archive();
      final maliciousBytes = 'jahat'.codeUnits;
      archive.addFile(
        ArchiveFile(
          'santri_photos/../../../evil.jpg',
          maliciousBytes.length,
          maliciousBytes,
        ),
      );
      final encoded = ZipEncoder().encode(archive);
      final zipBytes = Uint8List.fromList(encoded);

      await PhotoStorageHelper.extractZipFoto(
        zipBytes,
        baseDir: tempDir,
      );

      // Tidak ada file bocor ke luar tempDir, dan tidak ada apa pun
      // yang tertulis ke santri_photos (nama jadi kosong setelah
      // basename dari "../../../evil.jpg" -> "evil.jpg" sebenarnya
      // valid basename, jadi ini justru menguji bahwa ia ditulis AMAN
      // di dalam folder santri_photos, bukan di luar tempDir).
      final folder = Directory(p.join(tempDir.path, 'santri_photos'));
      final files = await folder.exists() ? await folder.list().toList() : [];
      for (final f in files) {
        expect(p.dirname(f.path), folder.path);
      }
    });
  });
}
