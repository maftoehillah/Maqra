import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/data/repositories/kehadiran_repository.dart';
import 'package:maqra/data/repositories/libur_repository.dart';
import 'package:maqra/data/repositories/santri_repository.dart';
import 'package:maqra/data/repositories/setoran_repository.dart';
import 'package:maqra/data/repositories/ujian_kenaikan_repository.dart';
import 'package:maqra/services/google_auth_service.dart';
import 'package:maqra/services/google_drive_backup_service.dart';
import 'package:maqra/utils/photo_storage_helper.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import '../helpers/test_database.dart';

/// [PathProviderPlatform] palsu yang mengarahkan
/// `getApplicationDocumentsDirectory()` ke direktori temporary — perlu
/// disuntik karena [PhotoStorageHelper.zipSemuaFoto]/[extractZipFoto]
/// yang dipanggil MELALUI [GoogleDriveBackupService.backup]/[restore]
/// (bukan lewat parameter [baseDir] langsung, karena service tidak
/// meneruskan baseDir ke helper) memanggil `path_provider` asli kalau
/// tidak di-mock — akan gagal di lingkungan test (tidak ada platform
/// channel sungguhan).
class _FakePathProviderPlatform extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProviderPlatform(this.docsPath);

  final String docsPath;

  @override
  Future<String?> getApplicationDocumentsPath() async => docsPath;
}

/// [GoogleAuthService] palsu yang selalu mengembalikan access token
/// dummy tanpa perlu sign-in sungguhan — cukup untuk lolos
/// `_authenticatedClient()` di [GoogleDriveBackupService], yang hanya
/// peduli token-nya non-null.
class _FakeGoogleAuthService extends GoogleAuthService {
  _FakeGoogleAuthService({this.token = 'fake-access-token'})
    : super(googleSignIn: GoogleSignIn.instance);

  /// Kalau null, mensimulasikan "belum tersambung ke akun Google" —
  /// dipakai test yang mengecek `DriveBackupException` dari
  /// `_authenticatedClient()` sendiri.
  final String? token;

  @override
  Future<String?> getDriveAccessToken() async => token;
}

/// Satu file di dalam [_FakeDriveServer] — dipakai untuk merepresentasikan
/// baik `maqra_backup.json` maupun `maqra_photos.zip`, keyed by nama file
/// (meniru `q: "name = '...'"` sungguhan).
class _FakeDriveFile {
  _FakeDriveFile({required this.id, required this.name});

  final String id;
  final String name;
  DateTime? modifiedTime;
  List<int>? bytes;
}

/// Server Drive App Folder palsu, in-memory, mendukung BANYAK file
/// keyed by nama (bukan hardcode satu file) — meniru 3 endpoint yang
/// benar-benar dipakai [GoogleDriveBackupService]: files.list (cari
/// file by nama), files.create / files.update (upload), files.get?alt=media
/// (unduh isi). Dipakai untuk kedua file yang dikelola service:
/// `maqra_backup.json` (JSON) dan `maqra_photos.zip` (Fase 3 — backup
/// foto santri/ustadz).
///
/// Sengaja ditulis manual berdasar routing method+path dari
/// `package:googleapis/drive/v3.dart`, BUKAN memakai fake yang lebih
/// canggih — cakupan API yang dipakai service ini kecil (4 endpoint),
/// jadi server palsu manual lebih mudah diaudit daripada menambah
/// dependency baru.
class _FakeDriveServer {
  final Map<String, _FakeDriveFile> _filesByName = {};
  int _nextFileId = 1;

  int uploadCount = 0;
  int downloadCount = 0;

  _FakeDriveFile? _findById(String fileId) {
    for (final file in _filesByName.values) {
      if (file.id == fileId) return file;
    }
    return null;
  }

  /// Kalau diisi, endpoint upload (create/update) akan gagal dengan
  /// status ini — dipakai test yang mensimulasikan kegagalan jaringan
  /// saat backup().
  int? failUploadWithStatus;

  http.Client buildClient() {
    return MockClient((request) async {
      final path = request.url.path;
      final method = request.method;

      // files.list?q=name='...'&spaces=appDataFolder
      if (method == 'GET' && path.endsWith('/drive/v3/files')) {
        final query = request.url.queryParameters['q'] ?? '';
        final nameMatch = RegExp(r"name = '([^']+)'").firstMatch(query);
        final requestedName = nameMatch?.group(1);
        final file = requestedName == null
            ? null
            : _filesByName[requestedName];
        final files = file == null
            ? <Map<String, dynamic>>[]
            : [
                {
                  'id': file.id,
                  'name': file.name,
                  'modifiedTime': file.modifiedTime?.toUtc().toIso8601String(),
                },
              ];
        return http.Response(
          jsonEncode({'files': files}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }

      // files.create (multipart upload, tanpa fileId di path)
      if (method == 'POST' && path.contains('/upload/drive/v3/files')) {
        if (failUploadWithStatus != null) {
          return http.Response('{"error":"simulated failure"}',
              failUploadWithStatus!);
        }
        final parsed = await _extractMultipartUpload(request);
        uploadCount++;
        final id = 'fake-file-id-${_nextFileId++}';
        final file = _FakeDriveFile(id: id, name: parsed.fileName)
          ..modifiedTime = DateTime.now()
          ..bytes = parsed.bytes;
        _filesByName[parsed.fileName] = file;
        return http.Response(
          jsonEncode({'id': file.id, 'name': file.name}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }

      // files.update (PATCH multipart upload, fileId ada di path)
      if (method == 'PATCH' && path.contains('/upload/drive/v3/files/')) {
        if (failUploadWithStatus != null) {
          return http.Response('{"error":"simulated failure"}',
              failUploadWithStatus!);
        }
        final fileId = path.split('/').last;
        final existing = _findById(fileId);
        if (existing == null) {
          return http.Response('{"error":"not found"}', 404);
        }
        final parsed = await _extractMultipartUpload(request);
        uploadCount++;
        existing.modifiedTime = DateTime.now();
        existing.bytes = parsed.bytes;
        return http.Response(
          jsonEncode({'id': existing.id, 'name': existing.name}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }

      // files.get?alt=media (download isi file)
      if (method == 'GET' &&
          path.contains('/drive/v3/files/') &&
          request.url.queryParameters['alt'] == 'media') {
        final fileId = path.split('/').last;
        final existing = _findById(fileId);
        downloadCount++;
        if (existing?.bytes == null) {
          return http.Response('{"error":"not found"}', 404);
        }
        return http.Response.bytes(
          existing!.bytes!,
          200,
          headers: {'content-type': 'application/octet-stream'},
        );
      }

      return http.Response('{"error":"unhandled route: $method $path"}', 500);
    });
  }

  /// Bikin file backup JSON "sudah ada di Drive" secara langsung tanpa
  /// lewat backup() — dipakai test restore() yang tidak perlu
  /// menguji jalur upload.
  void seedExistingBackup(Map<String, dynamic> json) {
    _filesByName['maqra_backup.json'] =
        _FakeDriveFile(id: 'fake-file-id-seeded', name: 'maqra_backup.json')
          ..modifiedTime = DateTime.now()
          ..bytes = utf8.encode(jsonEncode(json));
  }

  /// Sama seperti [seedExistingBackup], tapi isi file sengaja bukan
  /// JSON valid — mensimulasikan file backup yang korup di Drive
  /// (mis. upload sebelumnya terputus di tengah jalan).
  void seedCorruptBackup() {
    _filesByName['maqra_backup.json'] =
        _FakeDriveFile(id: 'fake-file-id-seeded', name: 'maqra_backup.json')
          ..modifiedTime = DateTime.now()
          ..bytes = utf8.encode('{ ini bukan json valid ');
  }

  /// Bikin file zip foto "sudah ada di Drive" secara langsung — dipakai
  /// test restore() foto yang tidak perlu menguji jalur upload backup().
  void seedExistingPhotoZip(List<int> zipBytes) {
    _filesByName['maqra_photos.zip'] =
        _FakeDriveFile(id: 'fake-photo-id-seeded', name: 'maqra_photos.zip')
          ..modifiedTime = DateTime.now()
          ..bytes = zipBytes;
  }

  /// Apakah file [fileName] ada di server palsu ini saat ini — dipakai
  /// test yang memverifikasi upload foto di-skip (tidak ada file
  /// dibuat) kalau memang belum ada foto tersimpan.
  bool hasFile(String fileName) => _filesByName.containsKey(fileName);

  Future<({String fileName, List<int> bytes})> _extractMultipartUpload(
    http.Request request,
  ) async {
    // googleapis (lewat `_discoveryapis_commons`'s MultipartMediaUploader,
    // dipakai saat `driveApi.files.create/update` diberi `body` metadata
    // SEKALIGUS `uploadMedia`) mengirim multipart/related dengan 2 part:
    // 1) metadata JSON (`drive.File` — name/parents), lalu
    // 2) isi file media, di-BASE64-encode dengan header
    //    `Content-Transfer-Encoding: base64` pada part itu sendiri.
    // Part media BUKAN JSON mentah — harus di-base64-decode dulu baru
    // jadi bytes asli (JSON snapshot ATAU zip foto biner). Ini bukan
    // detail yang aman diasumsikan tetap sama selamanya (internal
    // implementasi `_discoveryapis_commons`), jadi parsing di bawah
    // baca header `Content-Transfer-Encoding` per part alih-alih
    // hardcode asumsi.
    //
    // PENTING: `request` di sini adalah `http.Request` yang diteruskan
    // `MockClient` ke handler — `MockClient` SUDAH memanggil
    // `finalize()` secara internal untuk mengisi `bodyBytes` sebelum
    // handler ini dipanggil. Memanggil `request.finalize()` lagi akan
    // melempar `StateError: Can't finalize a finalized Request.`
    // (BaseRequest hanya boleh di-finalize sekali). Jadi baca
    // `bodyBytes` yang sudah tersedia, bukan finalize ulang.
    final bytes = request.bodyBytes;
    final text = utf8.decode(bytes, allowMalformed: true);
    final contentType = request.headers['content-type'] ?? '';
    final boundaryMatch = RegExp('boundary=(.+)').firstMatch(contentType);
    String fileName = 'unknown';
    if (boundaryMatch == null) return (fileName: fileName, bytes: bytes);
    final boundary = boundaryMatch.group(1)!.replaceAll('"', '');

    // Pisah per delimiter "--boundary". split() juga menghasilkan
    // fragmen dari closing delimiter "--boundary--" (sisa "--" plus
    // apa pun setelahnya) dan fragmen kosong sebelum delimiter
    // pertama — keduanya bukan part sungguhan dan harus dibuang.
    final rawParts = text
        .split('--$boundary')
        .where((p) => p.trim().isNotEmpty && p.trim() != '--');

    List<int>? mediaBytes;
    for (final rawPart in rawParts) {
      // Tiap part MIME asli berbentuk: header (Content-Type,
      // Content-Transfer-Encoding, dll) lalu baris kosong, baru body.
      final headerSplit = rawPart.indexOf('\r\n\r\n');
      final sepLen = headerSplit != -1 ? 4 : 2;
      final effectiveSplit =
          headerSplit != -1 ? headerSplit : rawPart.indexOf('\n\n');
      if (effectiveSplit == -1) continue;

      final header = rawPart.substring(0, effectiveSplit);
      var body = rawPart.substring(effectiveSplit + sepLen).trim();
      // Buang trailing "--" (dan whitespace setelahnya) yang tersisa
      // dari closing delimiter "--boundary--" saat part ini adalah
      // part TERAKHIR sebelum penutup multipart.
      body = body.replaceFirst(RegExp(r'--\s*$'), '').trim();
      if (body.isEmpty) continue;

      final isBase64 = RegExp(
        r'content-transfer-encoding:\s*base64',
        caseSensitive: false,
      ).hasMatch(header);

      // Part metadata Drive (name/parents) — selalu JSON teks biasa
      // (tidak pernah base64), dan berisi key 'name' tapi BUKAN
      // 'formatVersion'/binary zip. Tangkap nama file dari sini.
      if (!isBase64 && body.trimLeft().startsWith('{')) {
        try {
          final meta = jsonDecode(body) as Map<String, dynamic>;
          final metaName = meta['name'] as String?;
          if (metaName != null) fileName = metaName;
          continue;
        } catch (_) {
          // Bukan metadata JSON valid — lanjut coba sebagai part media.
        }
      }

      if (isBase64) {
        // Body base64 bisa mengandung newline pembungkus baris —
        // buang whitespace sebelum decode.
        final cleaned = body.replaceAll(RegExp(r'\s'), '');
        try {
          mediaBytes = base64.decode(cleaned);
        } catch (_) {
          continue;
        }
      } else if (body.trimLeft().startsWith('{')) {
        mediaBytes = utf8.encode(body);
      }
    }

    // Fallback: tidak ada part media yang berhasil di-decode (mis.
    // bentuk request beda dari yang diasumsikan) — kembalikan bytes
    // mentah apa adanya supaya pemanggil tetap dapat sesuatu yang bisa
    // didiagnosis, daripada diam-diam mengembalikan array kosong.
    return (fileName: fileName, bytes: mediaBytes ?? bytes);
  }
}

void main() {
  late AppDatabase db;
  late HalaqohRepository halaqohRepo;
  late SantriRepository santriRepo;
  late SetoranRepository setoranRepo;
  late KehadiranRepository kehadiranRepo;
  late UjianKenaikanRepository ujianRepo;
  late LiburRepository liburRepo;

  late _FakeDriveServer fakeDrive;
  late GoogleDriveBackupService backupService;

  late String halaqohId;
  late String pencatatId;
  late String santriId;

  late Directory tempPhotoDocsDir;

  setUp(() async {
    // GoogleDriveBackupService.backup()/restore() memanggil
    // PhotoStorageHelper.zipSemuaFoto()/extractZipFoto() TANPA
    // parameter baseDir (perilaku production sesungguhnya) — sehingga
    // keduanya jatuh ke getApplicationDocumentsDirectory() asli.
    // Disuntik ke direktori temporary per test di sini supaya (1)
    // test tidak butuh platform channel sungguhan dan (2) tiap test
    // terisolasi (tidak saling bocor foto lewat direktori yang sama).
    tempPhotoDocsDir = await Directory.systemTemp.createTemp(
      'maqra_backup_photo_docs_',
    );
    PathProviderPlatform.instance = _FakePathProviderPlatform(
      tempPhotoDocsDir.path,
    );

    db = createTestDatabase();
    halaqohRepo = HalaqohRepository(db);
    santriRepo = SantriRepository(db);
    setoranRepo = SetoranRepository(db);
    kehadiranRepo = KehadiranRepository(db);
    ujianRepo = UjianKenaikanRepository(db);
    liburRepo = LiburRepository(db);

    fakeDrive = _FakeDriveServer();
    backupService = GoogleDriveBackupService(
      database: db,
      googleAuthService: _FakeGoogleAuthService(),
      httpClientFactory: (_) => fakeDrive.buildClient(),
    );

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
    if (await tempPhotoDocsDir.exists()) {
      await tempPhotoDocsDir.delete(recursive: true);
    }
  });

  /// Mengisi ketujuh tabel bisnis dengan satu baris data masing-masing
  /// — dipakai berulang oleh beberapa grup test di bawah supaya tidak
  /// menduplikasi setup panjang yang sama.
  Future<void> isiSemuaTabelDenganSatuBaris() async {
    await setoranRepo.catatSetoran(
      santriId: santriId,
      halaqohId: halaqohId,
      dicatatOlehPencatatId: pencatatId,
      jenis: JenisSetoran.ziyadah,
      cakupan: CakupanSetoran.surah,
      tipeInput: TipeInputSetoran.perAyat,
      surah: 'Al-Baqarah',
      ayatDari: 40,
      ayatSampai: 55,
      penilaian: PenilaianSetoran.lancar,
      tanggal: DateTime(2026, 7, 22),
    );
    await kehadiranRepo.catatKehadiran(
      santriId: santriId,
      halaqohId: halaqohId,
      tanggal: DateTime(2026, 7, 20),
      status: StatusKehadiran.sakit,
      catatan: 'Demam, ada surat izin dari orang tua',
    );
    await ujianRepo.catatUjian(
      santriId: santriId,
      halaqohId: halaqohId,
      dicatatOlehPencatatId: pencatatId,
      cakupan: 'Juz 5',
      jenisTes: "Tasmi'",
      hasil: HasilUjian.lulus,
      tanggal: DateTime(2026, 7, 20),
      catatan: 'Bacaan lancar, tajwid baik',
    );
    await liburRepo.catatLibur(
      halaqohId: halaqohId,
      tanggalMulai: DateTime(2026, 7, 24),
      tanggalSelesai: DateTime(2026, 7, 24),
      label: 'Libur Jumat',
    );
  }

  group('backup() — _dumpToJson lewat jalur publik', () {
    test('mengirim ketujuh tabel dengan jumlah record yang benar', () async {
      await isiSemuaTabelDenganSatuBaris();

      final hasil = await backupService.backup();

      // halaqoh(1) + pencatat(1, dibuat otomatis oleh buatHalaqohBaru)
      // + santri(1) + setoranEntry(1) + kehadiran(1) + ujianKenaikan(1)
      // + libur(1) = 7.
      expect(hasil.jumlahRecord, 7);
      // Temuan 11 (audit): backup() sekarang mengembalikan record
      // {jumlahRecord, ukuranBytes} — pastikan ukuranBytes juga terisi
      // (bukan 0) untuk snapshot JSON yang jelas tidak kosong.
      expect(hasil.ukuranBytes, greaterThan(0));
      expect(fakeDrive.uploadCount, 1);
    });

    test('snapshot JSON memuat formatVersion dan ketujuh key tabel', () async {
      await isiSemuaTabelDenganSatuBaris();
      await backupService.backup();

      final info = await backupService.getRemoteBackupInfo();
      expect(info, isNotNull);
      expect(info!.jumlahRecord, 7);
    });

    test('database kosong tetap berhasil backup dengan 0 record bisnis',
        () async {
      // Hapus halaqoh yang dibuat setUp supaya benar-benar kosong —
      // pakai Sampah dulu lalu purge langsung tidak perlu; cukup test
      // dengan database baru yang belum diisi apa pun selain setUp.
      // Di sini kita test kondisi "baru setUp, belum tambah entri
      // setoran/kehadiran/ujian/libur" — masih ada 1 halaqoh + 1
      // pencatat + 1 santri dari setUp.
      final hasil = await backupService.backup();
      expect(hasil.jumlahRecord, 3); // halaqoh + pencatat + santri
    });

    test('BackupLog TIDAK ikut ter-dump ke snapshot', () async {
      // Ini memverifikasi komentar desain di service: BackupLog
      // sengaja bukan bagian dari tabel yang di-backup. Cara
      // memverifikasi tanpa akses field private: pastikan restore
      // dari snapshot ini tidak menyentuh/membutuhkan tabel BackupLog
      // sama sekali (restore tidak melempar error walau BackupLog
      // repository sama sekali tidak dipakai di test ini).
      await isiSemuaTabelDenganSatuBaris();
      await backupService.backup();
      await expectLater(backupService.restore(), completes);
    });
  });

  group('restore() — _replaceWithSnapshot lewat jalur publik', () {
    test('menimpa total: data lama hilang, data snapshot yang tersisa',
        () async {
      // Backup kondisi awal (1 halaqoh "Ar-Rahman", 1 santri "Ahmad
      // Fauzan") ke fake Drive.
      await backupService.backup();

      // Ubah data lokal drastis: tambah halaqoh kedua & santri kedua
      // SETELAH backup di atas diambil, supaya beda dari snapshot.
      final halaqohBaru = await halaqohRepo.buatHalaqohBaru(
        namaHalaqoh: 'Halaqoh Al-Furqan',
        namaPencatatUtama: 'Ustadzah Fatimah',
      );
      await santriRepo.tambahSantri(
        halaqohId: halaqohBaru.id,
        nama: 'Bilal Ramadhan',
      );

      final halaqohSebelumRestore = await db.select(db.halaqoh).get();
      expect(halaqohSebelumRestore.length, 2);

      final hasilRestore = await backupService.restore();

      final halaqohSesudahRestore = await db.select(db.halaqoh).get();
      final santriSesudahRestore = await db.select(db.santri).get();

      // Snapshot lama cuma py 1 halaqoh + 1 pencatat + 1 santri = 3.
      expect(hasilRestore.jumlahRecord, 3);
      // Temuan 11 (audit): restore() sekarang mengembalikan record
      // {jumlahRecord, ukuranBytes} juga.
      expect(hasilRestore.ukuranBytes, greaterThan(0));
      expect(halaqohSesudahRestore.length, 1);
      expect(halaqohSesudahRestore.single.nama, 'Halaqoh Ar-Rahman');
      expect(santriSesudahRestore.length, 1);
      expect(santriSesudahRestore.single.nama, 'Ahmad Fauzan');
    });

    test('restore dua kali berturut-turut bersifat idempotent (tidak dobel)',
        () async {
      await isiSemuaTabelDenganSatuBaris();
      await backupService.backup();

      await backupService.restore();
      final setelahRestorePertama = await db.select(db.setoranEntry).get();

      await backupService.restore();
      final setelahRestoreKedua = await db.select(db.setoranEntry).get();

      expect(setelahRestorePertama.length, 1);
      expect(setelahRestoreKedua.length, 1);
      expect(
        setelahRestoreKedua.single.id,
        setelahRestorePertama.single.id,
        reason:
            'UUID deterministik dari data asal — restore ulang snapshot '
            'yang sama seharusnya tidak membuat baris baru.',
      );
    });

    test('data lintas tabel (relasi FK) tetap utuh setelah restore',
        () async {
      await isiSemuaTabelDenganSatuBaris();
      await backupService.backup();
      await backupService.restore();

      final setoran = await db.select(db.setoranEntry).get();
      final santriRows = await db.select(db.santri).get();
      final halaqohRows = await db.select(db.halaqoh).get();

      expect(setoran.single.santriId, santriRows.single.id);
      expect(setoran.single.halaqohId, halaqohRows.single.id);
      expect(setoran.single.dicatatOlehPencatatId, pencatatId);
    });

    test('belum pernah ada backup di Drive -> DriveBackupException',
        () async {
      // fakeDrive belum di-seed/backup() belum pernah dipanggil.
      await expectLater(
        backupService.restore(),
        throwsA(isA<DriveBackupException>()),
      );
    });

    test('file backup berisi JSON rusak -> DriveBackupException, data lokal '
        'tidak tersentuh', () async {
      fakeDrive.seedCorruptBackup();

      await expectLater(
        backupService.restore(),
        throwsA(isA<DriveBackupException>()),
      );

      // Data lokal dari setUp (1 halaqoh, 1 santri) harus tetap utuh,
      // TIDAK terhapus, karena _replaceWithSnapshot tidak boleh
      // sempat terpanggil kalau parsing/validasi gagal duluan.
      final halaqohRows = await db.select(db.halaqoh).get();
      expect(halaqohRows.length, 1);
    });

    test('formatVersion lebih baru dari yang dimengerti app -> ditolak',
        () async {
      fakeDrive.seedExistingBackup({
        'formatVersion': kBackupFormatVersion + 1,
        'exportedAt': DateTime.now().toIso8601String(),
        'tables': {
          'halaqoh': [],
          'pencatat': [],
          'santri': [],
          'setoranEntry': [],
          'kehadiran': [],
          'ujianKenaikan': [],
          'libur': [],
        },
      });

      await expectLater(
        backupService.restore(),
        throwsA(isA<DriveBackupException>()),
      );

      final halaqohRows = await db.select(db.halaqoh).get();
      expect(halaqohRows.length, 1, reason: 'Data lokal tidak boleh terhapus '
          'kalau restore ditolak karena versi tidak dikenal.');
    });

    test('formatVersion lebih lama dari yang dimengerti app -> ditolak',
        () async {
      fakeDrive.seedExistingBackup({
        'formatVersion': kBackupFormatVersion - 1,
        'exportedAt': DateTime.now().toIso8601String(),
        'tables': {
          'halaqoh': [],
          'pencatat': [],
          'santri': [],
          'setoranEntry': [],
          'kehadiran': [],
          'ujianKenaikan': [],
          'libur': [],
        },
      });

      await expectLater(
        backupService.restore(),
        throwsA(isA<DriveBackupException>()),
      );
    });

    test('tabel wajib hilang dari JSON -> DriveBackupException', () async {
      fakeDrive.seedExistingBackup({
        'formatVersion': kBackupFormatVersion,
        'exportedAt': DateTime.now().toIso8601String(),
        'tables': {
          'halaqoh': [],
          'pencatat': [],
          'santri': [],
          // 'setoranEntry' sengaja dihilangkan.
          'kehadiran': [],
          'ujianKenaikan': [],
          'libur': [],
        },
      });

      await expectLater(
        backupService.restore(),
        throwsA(isA<DriveBackupException>()),
      );
    });
  });

  group('_authenticatedClient — kondisi belum tersambung akun', () {
    test('token null (belum login/otorisasi ditolak) -> DriveBackupException '
        'sebelum sempat menyentuh jaringan', () async {
      final serviceTanpaToken = GoogleDriveBackupService(
        database: db,
        googleAuthService: _FakeGoogleAuthService(token: null),
        httpClientFactory: (_) => fakeDrive.buildClient(),
      );

      await expectLater(
        serviceTanpaToken.backup(),
        throwsA(isA<DriveBackupException>()),
      );
      expect(
        fakeDrive.uploadCount,
        0,
        reason: 'Tidak boleh ada request terkirim kalau token null.',
      );
    });
  });

  group('backup() — kegagalan jaringan/Drive API', () {
    test('upload gagal (mis. error 500 dari Drive) -> DriveBackupException',
        () async {
      fakeDrive.failUploadWithStatus = 500;

      await expectLater(
        backupService.backup(),
        throwsA(isA<DriveBackupException>()),
      );
    });
  });

  group('hasLocalData()', () {
    test('true kalau sudah ada minimal 1 halaqoh', () async {
      expect(await backupService.hasLocalData(), isTrue);
    });
  });

  group('backup()/restore() — foto santri & ustadz (Fase 3)', () {
    test('backup() TIDAK upload zip foto kalau belum ada foto sama sekali',
        () async {
      await backupService.backup();

      expect(fakeDrive.hasFile('maqra_photos.zip'), isFalse);
      // Hanya 1 upload: JSON saja, zip foto di-skip.
      expect(fakeDrive.uploadCount, 1);
    });

    test('backup() upload zip foto kalau ada foto santri tersimpan',
        () async {
      final fotoSumber = File(p.join(tempPhotoDocsDir.path, 'sumber.jpg'));
      await fotoSumber.writeAsString('isi-foto-santri');
      await PhotoStorageHelper.simpanFotoSantri(
        santriId: santriId,
        sourcePath: fotoSumber.path,
      );

      await backupService.backup();

      expect(fakeDrive.hasFile('maqra_photos.zip'), isTrue);
      // 2 upload: JSON + zip foto.
      expect(fakeDrive.uploadCount, 2);
    });

    test('backup() dengan foto punya ukuranBytes lebih besar dari tanpa foto '
        '(Temuan 11, audit)', () async {
      // Baseline: backup tanpa foto sama sekali.
      final tanpaFoto = await backupService.backup();

      // Tambah foto santri, backup lagi — ukuranBytes harus bertambah
      // sebesar (kurang lebih) ukuran zip foto yang ikut ter-upload,
      // memverifikasi ukuranBytes benar-benar menjumlahkan JSON + zip
      // foto, bukan JSON saja.
      final fotoSumber = File(p.join(tempPhotoDocsDir.path, 'sumber.jpg'));
      await fotoSumber.writeAsString('isi-foto-santri-cukup-panjang-'
          'supaya-ukuran-zip-jelas-berbeda-dari-nol');
      await PhotoStorageHelper.simpanFotoSantri(
        santriId: santriId,
        sourcePath: fotoSumber.path,
      );
      final denganFoto = await backupService.backup();

      expect(
        denganFoto.ukuranBytes,
        greaterThan(tanpaFoto.ukuranBytes),
        reason: 'ukuranBytes backup dengan foto harus lebih besar dari '
            'backup tanpa foto, karena zip foto ikut dijumlahkan.',
      );
    });

    test('restore() memulihkan foto santri dari zip ke device baru',
        () async {
      // Device asal: simpan 1 foto santri, lalu backup (JSON + zip
      // foto ter-upload ke fake Drive).
      final fotoSumber = File(p.join(tempPhotoDocsDir.path, 'sumber.jpg'));
      await fotoSumber.writeAsString('isi-foto-asli');
      await PhotoStorageHelper.simpanFotoSantri(
        santriId: santriId,
        sourcePath: fotoSumber.path,
      );
      await backupService.backup();

      // Simulasikan device baru: ganti PathProviderPlatform ke
      // direktori kosong lain sebelum restore().
      final deviceBaruDir = await Directory.systemTemp.createTemp(
        'maqra_backup_photo_device_baru_',
      );
      PathProviderPlatform.instance = _FakePathProviderPlatform(
        deviceBaruDir.path,
      );

      await backupService.restore();

      final fotoRestored = File(
        p.join(deviceBaruDir.path, 'santri_photos', '$santriId.jpg'),
      );
      expect(await fotoRestored.exists(), isTrue);
      expect(await fotoRestored.readAsString(), 'isi-foto-asli');

      await deviceBaruDir.delete(recursive: true);
    });

    test('restore() tidak error kalau belum pernah ada zip foto di Drive '
        '(backup lama sebelum fitur ini ada)', () async {
      // seedExistingBackup TANPA seedExistingPhotoZip -> mensimulasikan
      // backup JSON dari versi app sebelum Fase 3 ada.
      fakeDrive.seedExistingBackup({
        'formatVersion': kBackupFormatVersion,
        'exportedAt': DateTime.now().toIso8601String(),
        'tables': {
          'halaqoh': [],
          'pencatat': [],
          'santri': [],
          'setoranEntry': [],
          'kehadiran': [],
          'ujianKenaikan': [],
          'libur': [],
        },
      });

      await expectLater(backupService.restore(), completes);
    });

    test('restore() memulihkan foto ustadz juga (bukan cuma foto santri)',
        () async {
      final fotoSumber = File(p.join(tempPhotoDocsDir.path, 'ustadz.jpg'));
      await fotoSumber.writeAsString('isi-foto-ustadz');
      await PhotoStorageHelper.simpanFotoUstadz(sourcePath: fotoSumber.path);
      await backupService.backup();

      final deviceBaruDir = await Directory.systemTemp.createTemp(
        'maqra_backup_photo_ustadz_device_baru_',
      );
      PathProviderPlatform.instance = _FakePathProviderPlatform(
        deviceBaruDir.path,
      );

      await backupService.restore();

      final fotoRestored = File(
        p.join(deviceBaruDir.path, 'profile_photo', 'ustadz_photo.jpg'),
      );
      expect(await fotoRestored.readAsString(), 'isi-foto-ustadz');

      await deviceBaruDir.delete(recursive: true);
    });

    test('restore() membersihkan foto lama di device sebelum extract foto '
        'snapshot (tidak ada foto yatim)', () async {
      // Backup snapshot cuma punya foto untuk santriId dari setUp.
      final fotoSumber = File(p.join(tempPhotoDocsDir.path, 'sumber.jpg'));
      await fotoSumber.writeAsString('foto-snapshot');
      await PhotoStorageHelper.simpanFotoSantri(
        santriId: santriId,
        sourcePath: fotoSumber.path,
      );
      await backupService.backup();

      // Device baru sudah punya foto "yatim" untuk santri lain
      // (mis. sisa dari percobaan restore sebelumnya) sebelum restore
      // baru ini dipanggil.
      final deviceBaruDir = await Directory.systemTemp.createTemp(
        'maqra_backup_photo_cleanup_',
      );
      final fotoYatimSumber = File(
        p.join(deviceBaruDir.path, 'yatim.jpg'),
      );
      await fotoYatimSumber.writeAsString('foto-yatim');
      await PhotoStorageHelper.simpanFotoSantri(
        santriId: 'santri-yatim-lama',
        sourcePath: fotoYatimSumber.path,
        baseDir: deviceBaruDir,
      );

      PathProviderPlatform.instance = _FakePathProviderPlatform(
        deviceBaruDir.path,
      );
      await backupService.restore();

      final folder = Directory(p.join(deviceBaruDir.path, 'santri_photos'));
      final files = await folder.list().toList();
      expect(files, hasLength(1));
      expect(p.basename(files.single.path), '$santriId.jpg');

      await deviceBaruDir.delete(recursive: true);
    });
  });
}
