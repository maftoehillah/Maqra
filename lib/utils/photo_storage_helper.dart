import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Menyalin foto santri dari lokasi sementara (hasil ImagePicker, yang
/// bisa berada di cache OS/galeri dan sewaktu-waktu dibersihkan atau
/// tidak valid lagi setelah pindah device) ke folder milik aplikasi
/// sendiri yang persisten — `<AppDocuments>/santri_photos/<santriId>.jpg`.
///
/// Kenapa ini penting: `fotoPath` yang langsung menyimpan path mentah
/// dari `ImagePicker.pickImage()` rapuh dua kali lipat — (1) OS bisa
/// membersihkan cache kapan saja, foto bisa hilang bahkan tanpa ganti
/// device, dan (2) path itu tidak portable, tidak akan valid lagi
/// setelah restore ke device baru. Menyalin ke folder aplikasi sendiri
/// menyelesaikan keduanya, dan jadi fondasi yang benar untuk fitur
/// backup (folder ini tinggal disertakan dalam paket backup bersama
/// database).
class PhotoStorageHelper {
  const PhotoStorageHelper._();

  static const _folderName = 'santri_photos';

  /// Salin file foto dari [sourcePath] menjadi foto permanen milik
  /// [santriId]. Mengembalikan path baru yang harus disimpan sebagai
  /// `fotoPath` di database. Nama file dikunci ke `santriId` (bukan
  /// nama file asli) supaya foto lama otomatis tertimpa kalau santri
  /// ganti foto — tidak menumpuk file yatim di storage.
  ///
  /// [baseDir] opsional — dipakai unit test untuk menyuntikkan direktori
  /// temporary sebagai pengganti `getApplicationDocumentsDirectory()`,
  /// supaya test tidak perlu mock platform channel path_provider. Di
  /// production, biarkan null (default ke direktori aplikasi sesungguhnya).
  static Future<String> simpanFotoSantri({
    required String santriId,
    required String sourcePath,
    Directory? baseDir,
  }) async {
    final docsDir = baseDir ?? await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(docsDir.path, _folderName));
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }

    // Ekstensi diambil dari file sumber supaya format asli (jpg/png)
    // tetap terjaga; default ke .jpg kalau sumber tidak punya ekstensi.
    final ext = p.extension(sourcePath);
    final targetPath = p.join(
      folder.path,
      '$santriId${ext.isEmpty ? '.jpg' : ext}',
    );

    // Hapus foto lama dulu kalau ekstensinya beda dari sebelumnya (mis.
    // ganti dari .png ke .jpg) — supaya tidak ada file yatim tertinggal
    // dengan ekstensi lama untuk santriId yang sama.
    await _hapusFotoLama(folder, santriId, kecuali: targetPath);

    final sourceFile = File(sourcePath);
    await sourceFile.copy(targetPath);
    return targetPath;
  }

  static Future<void> _hapusFotoLama(
    Directory folder,
    String santriId, {
    required String kecuali,
  }) async {
    if (!await folder.exists()) return;
    await for (final entity in folder.list()) {
      if (entity is! File) continue;
      final isFotoSantriIni = p.basenameWithoutExtension(entity.path) ==
          santriId;
      if (isFotoSantriIni && entity.path != kecuali) {
        await entity.delete();
      }
    }
  }

  /// Hapus foto permanen milik satu santri — dipanggil saat santri
  /// dihapus permanen, supaya tidak ada file foto yatim tertinggal.
  static Future<void> hapusFotoSantri(String santriId, {Directory? baseDir}) async {
    final docsDir = baseDir ?? await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(docsDir.path, _folderName));
    await _hapusFotoLama(folder, santriId, kecuali: '');
  }

  /// Direktori tempat semua foto santri disimpan — dipakai fitur
  /// backup untuk menyertakan folder ini secara utuh ke dalam paket
  /// backup.
  static Future<Directory> folderFotoSantri() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(docsDir.path, _folderName));
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    return folder;
  }

  // ---------------------------------------------------------------------
  // Foto ustadz/ustadzah (profil aplikasi)
  // ---------------------------------------------------------------------
  //
  // Beda dari foto santri: hanya ada SATU ustadz per instalasi aplikasi
  // (lihat SettingsProvider — bukan tabel, cuma satu key SharedPreferences),
  // jadi nama file tidak perlu dikunci ke ID apa pun — cukup nama tetap
  // `ustadz_photo.<ext>` di folder terpisah `profile_photo`.

  static const _profileFolderName = 'profile_photo';
  static const _ustadzPhotoBaseName = 'ustadz_photo';

  /// Salin file foto dari [sourcePath] menjadi foto profil ustadz yang
  /// permanen. Mengembalikan path baru yang harus disimpan lewat
  /// `SettingsProvider.saveUstadzPhoto`. Foto lama (ekstensi apa pun)
  /// otomatis dihapus dulu supaya tidak menumpuk file yatim saat ganti
  /// foto berkali-kali.
  ///
  /// [baseDir] opsional — sama seperti [simpanFotoSantri], dipakai unit
  /// test untuk menyuntikkan direktori temporary.
  static Future<String> simpanFotoUstadz({
    required String sourcePath,
    Directory? baseDir,
  }) async {
    final docsDir = baseDir ?? await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(docsDir.path, _profileFolderName));
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }

    final ext = p.extension(sourcePath);
    final targetPath = p.join(
      folder.path,
      '$_ustadzPhotoBaseName${ext.isEmpty ? '.jpg' : ext}',
    );

    await _hapusFotoUstadzLama(folder, kecuali: targetPath);

    final sourceFile = File(sourcePath);
    await sourceFile.copy(targetPath);
    return targetPath;
  }

  static Future<void> _hapusFotoUstadzLama(
    Directory folder, {
    required String kecuali,
  }) async {
    if (!await folder.exists()) return;
    await for (final entity in folder.list()) {
      if (entity is! File) continue;
      final isFotoUstadz =
          p.basenameWithoutExtension(entity.path) == _ustadzPhotoBaseName;
      if (isFotoUstadz && entity.path != kecuali) {
        await entity.delete();
      }
    }
  }

  /// Hapus foto profil ustadz — dipakai saat user memilih "Hapus Foto"
  /// dari halaman Pengaturan.
  static Future<void> hapusFotoUstadz({Directory? baseDir}) async {
    final docsDir = baseDir ?? await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(docsDir.path, _profileFolderName));
    await _hapusFotoUstadzLama(folder, kecuali: '');
  }

  // ---------------------------------------------------------------------
  // Zip/unzip semua foto — dipakai GoogleDriveBackupService (Fase 3)
  // ---------------------------------------------------------------------
  //
  // Kedua folder foto (santri_photos/ dan profile_photo/) disatukan ke
  // dalam SATU file zip, bukan dua file terpisah di Drive — hemat API
  // call (Drive App Folder punya rate limit per-request) dan lebih
  // mudah dikelola sebagai satu unit atomik bareng JSON snapshot.
  // Nama entry di dalam zip diberi prefix nama folder asalnya
  // (`santri_photos/<file>` / `profile_photo/<file>`) supaya
  // [extractZipFoto] tahu harus mengembalikan tiap file ke folder yang
  // mana saat restore.

  /// Zip seluruh isi folder `santri_photos/` + `profile_photo/` jadi
  /// satu file zip di memory. Mengembalikan `null` kalau KEDUA folder
  /// kosong/tidak ada foto sama sekali — dipakai [GoogleDriveBackupService.backup]
  /// untuk skip upload file foto sepenuhnya (hemat kuota & waktu) kalau
  /// memang belum ada foto yang pernah disimpan.
  ///
  /// [baseDir] opsional — sama seperti method lain di kelas ini, dipakai
  /// unit test untuk menyuntikkan direktori temporary.
  static Future<Uint8List?> zipSemuaFoto({Directory? baseDir}) async {
    final docsDir = baseDir ?? await getApplicationDocumentsDirectory();
    final santriFolder = Directory(p.join(docsDir.path, _folderName));
    final profileFolder = Directory(p.join(docsDir.path, _profileFolderName));

    final archive = Archive();
    await _tambahFolderKeArchive(archive, santriFolder, _folderName);
    await _tambahFolderKeArchive(archive, profileFolder, _profileFolderName);

    if (archive.isEmpty) return null;

    final encoded = ZipEncoder().encode(archive);
    return Uint8List.fromList(encoded);
  }

  static Future<void> _tambahFolderKeArchive(
    Archive archive,
    Directory folder,
    String entryPrefix,
  ) async {
    if (!await folder.exists()) return;
    await for (final entity in folder.list()) {
      if (entity is! File) continue;
      final bytes = await entity.readAsBytes();
      final entryName = '$entryPrefix/${p.basename(entity.path)}';
      archive.addFile(ArchiveFile(entryName, bytes.length, bytes));
    }
  }

  /// Extract [zipBytes] hasil [zipSemuaFoto] kembali ke
  /// `santri_photos/` + `profile_photo/`. SELALU membersihkan dulu isi
  /// kedua folder sebelum extract — dipanggil setelah
  /// `_replaceWithSnapshot` (data bisnis sudah ditimpa total), jadi
  /// foto lama yang tidak lagi disebut snapshot manapun tidak boleh
  /// tertinggal jadi file yatim.
  ///
  /// Entry di dalam zip yang bukan berprefix `santri_photos/` atau
  /// `profile_photo/` diabaikan (defensif terhadap zip yang dibuat
  /// manual/rusak) — restore tidak boleh menulis file ke lokasi lain
  /// di luar dua folder foto yang dikenal aplikasi ini.
  ///
  /// [baseDir] opsional — sama seperti method lain di kelas ini.
  static Future<void> extractZipFoto(
    Uint8List zipBytes, {
    Directory? baseDir,
  }) async {
    final docsDir = baseDir ?? await getApplicationDocumentsDirectory();
    final santriFolder = Directory(p.join(docsDir.path, _folderName));
    final profileFolder = Directory(p.join(docsDir.path, _profileFolderName));

    await _bersihkanFolder(santriFolder);
    await _bersihkanFolder(profileFolder);

    final archive = ZipDecoder().decodeBytes(zipBytes);
    for (final file in archive) {
      if (!file.isFile) continue;
      final Directory targetFolder;
      final String targetBaseName;
      if (file.name.startsWith('$_folderName/')) {
        targetFolder = santriFolder;
        targetBaseName = file.name.substring('$_folderName/'.length);
      } else if (file.name.startsWith('$_profileFolderName/')) {
        targetFolder = profileFolder;
        targetBaseName = file.name.substring('$_profileFolderName/'.length);
      } else {
        continue;
      }
      // Nama file dari dalam zip dilewatkan lewat basename lagi
      // (bukan dipakai mentah) sebagai pengaman terhadap entry zip
      // yang sengaja/tidak sengaja memuat path traversal (mis.
      // "../../../etc/passwd") — file selalu ditulis LANGSUNG di
      // dalam target folder, tidak pernah di subfolder atau di luar
      // folder foto aplikasi.
      final safeName = p.basename(targetBaseName);
      if (safeName.isEmpty) continue;
      if (!await targetFolder.exists()) {
        await targetFolder.create(recursive: true);
      }
      final targetFile = File(p.join(targetFolder.path, safeName));
      await targetFile.writeAsBytes(file.content as List<int>);
    }
  }

  static Future<void> _bersihkanFolder(Directory folder) async {
    if (!await folder.exists()) return;
    await for (final entity in folder.list()) {
      if (entity is File) {
        await entity.delete();
      }
    }
  }
}
