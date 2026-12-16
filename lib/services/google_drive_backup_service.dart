import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import '../data/local/database.dart';
import '../utils/app_logger.dart';
import '../utils/photo_storage_helper.dart';
import 'google_auth_service.dart';

/// Dilempar untuk semua kegagalan backup/restore ke Google Drive —
/// membungkus error teknis (`http`, `googleapis`, otorisasi) supaya
/// UI (Settings) bisa menampilkan pesan yang ramah, sama seperti pola
/// [GoogleAuthException] di [GoogleAuthService].
class DriveBackupException implements Exception {
  const DriveBackupException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

/// Ringkasan satu file backup yang ada di Drive App Folder — dipakai
/// UI Settings untuk menampilkan "Backup terakhir: ..." dan untuk
/// [GoogleDriveBackupService.restore] memilih file yang benar.
class DriveBackupFile {
  const DriveBackupFile({
    required this.id,
    required this.name,
    required this.modifiedTime,
    required this.jumlahRecord,
  });

  final String id;
  final String name;
  final DateTime? modifiedTime;
  final int jumlahRecord;
}

/// Format versi struktur JSON snapshot. Dinaikkan kalau bentuk field
/// di dalam snapshot berubah dengan cara yang tidak backward-compatible
/// (mis. rename key) — [restore] bisa memeriksa ini dan menolak file
/// yang lebih baru dari yang dimengerti versi app saat ini, daripada
/// diam-diam meng-insert data yang salah bentuk.
const int kBackupFormatVersion = 2;

const String _kBackupFileName = 'maqra_backup.json';
const String _kBackupMimeType = 'application/json';

// Fase 3 — Backup foto santri & ustadz. File terpisah dari JSON (bukan
// disatukan/base64 di dalam JSON) supaya JSON snapshot tetap ringan
// dan mudah dibuka manual untuk debugging (lihat dokumentasi kelas
// ini), sementara foto (potensial jauh lebih besar) hanya diunduh
// saat memang dibutuhkan (restore), bukan setiap kali getRemoteBackupInfo
// memeriksa status backup.
const String _kPhotosFileName = 'maqra_photos.zip';
const String _kPhotosMimeType = 'application/zip';

// Temuan 10 (audit) — `http.Client` bawaan Dart tidak punya timeout
// default; tanpa ini, satu request yang menggantung (koneksi lambat/
// putus, umum untuk pesantren dengan internet terbatas) bisa membuat
// backup()/restore() menggantung tanpa batas waktu alih-alih gagal
// cepat dengan pesan jelas. 30 detik dipilih cukup longgar untuk upload
// JSON+foto di koneksi lambat, tapi tidak selama itu user menganggap
// aplikasi hang.
const Duration _kDriveRequestTimeout = Duration(seconds: 30);

/// Maksimum percobaan ULANG (bukan termasuk percobaan pertama) untuk
/// kegagalan TRANSIENT (timeout, error server 5xx) — lihat
/// [_withRetry]. Kegagalan permanen (401/403, format tidak valid, dsb)
/// TIDAK pernah diretry berapa pun nilai ini, supaya tidak retry
/// sia-sia saat token memang invalid/kadaluwarsa.
const int _kMaxRetryAttempts = 2;
const Duration _kRetryBaseDelay = Duration(seconds: 1);

/// Hasil [GoogleDriveBackupService.backup]/[GoogleDriveBackupService.restore]
/// — Temuan 11 (audit): sebelumnya kedua method ini hanya mengembalikan
/// `jumlahRecord` (int polos), sehingga pemanggil ([SettingsProvider])
/// tidak punya cara mengetahui ukuran file yang diunggah/diunduh untuk
/// dicatat ke `BackupLog`. Record kecil ini dipilih daripada kelas baru
/// karena hanya dipakai sebagai nilai kembali sementara di dalam satu
/// alur pemanggilan, tidak butuh identitas/method sendiri.
typedef BackupResult = ({int jumlahRecord, int ukuranBytes});

/// Menjahit [AppDatabase] (dump/restore JSON) dengan [GoogleAuthService]
/// (access token) dan `googleapis` Drive API untuk backup penuh
/// aplikasi ke Drive App Folder (`drive.appdata` — folder tersembunyi
/// khusus app, tidak terlihat di Drive utama user).
///
/// Kenapa satu file JSON, bukan copy file SQLite mentah:
/// - Copy file `.db` berisiko corrupt kalau ada write yang sedang
///   berlangsung saat file disalin (tidak ada "snapshot atomik" tanpa
///   API khusus SQLite yang belum dipakai project ini).
///   Query lewat Drift untuk membuat JSON snapshot berjalan di dalam
///   satu transaction (lihat [_dumpToJson]), jadi konsisten walau ada
///   write lain yang sedang terjadi.
/// - JSON bisa dibuka & diperiksa manual kalau ada laporan bug dari
///   ustadz lain di lapangan — file `.db` mentah tidak bisa dibaca
///   tanpa tool tambahan.
/// - Tidak terkunci ke satu `schemaVersion` — [restore] bisa menangani
///   field yang hilang/berubah secara eksplisit per versi, bukan
///   bergantung pada mekanisme migrasi SQLite yang didesain untuk
///   kasus lain (upgrade in-place, bukan restore lintas versi app).
///
/// File selalu ditimpa (nama tetap `maqra_backup.json`) — Drive App
/// Folder dirancang untuk state aplikasi, bukan riwayat versi;
/// riwayat "kapan & seberapa besar" backup sudah dicatat terpisah di
/// [BackupLogRepository]/tabel `BackupLog`.
class GoogleDriveBackupService {
  GoogleDriveBackupService({
    required this._database,
    required this._googleAuthService,
    @visibleForTesting http.Client Function(String accessToken)?
    httpClientFactory,
  }) : _httpClientFactory = httpClientFactory ?? _BearerTokenClient.new;

  final AppDatabase _database;
  final GoogleAuthService _googleAuthService;

  /// Pabrik `http.Client` yang dipakai untuk komunikasi ke Drive API.
  /// Bawaannya [_BearerTokenClient] (perilaku produksi asli, tidak
  /// berubah) — parameter ini HANYA untuk testing, supaya
  /// [GoogleDriveBackupService] bisa diuji tanpa jaringan sungguhan
  /// dengan menyuntik `http.testing.MockClient` yang mensimulasikan
  /// respons Drive API (lihat google_drive_backup_service_test.dart).
  final http.Client Function(String accessToken) _httpClientFactory;

  /// Urutan HARUS mengikuti dependency FK: Halaqoh dulu (tidak
  /// bergantung tabel lain), lalu Pencatat & Santri (bergantung
  /// Halaqoh), baru SetoranEntry & Kehadiran (bergantung keduanya).
  /// [restore] menginsert dengan urutan yang sama supaya FK
  /// constraint tidak gagal saat baris anak diinsert sebelum
  /// induknya. `BackupLog` sengaja TIDAK ikut di-dump — itu adalah
  /// meta-riwayat backup itu sendiri, bukan data bisnis, dan akan
  /// ditulis ulang (entry baru) setiap kali backup/restore terjadi.
  Future<http.Client> _authenticatedClient() async {
    final token = await _googleAuthService.getDriveAccessToken();
    if (token == null) {
      throw const DriveBackupException(
        'Belum tersambung ke akun Google, atau izin akses Drive '
        'ditolak. Hubungkan akun dari Settings terlebih dahulu.',
      );
    }
    // Dibungkus _TimeoutClient (Temuan 10, audit) supaya SETIAP request
    // ke Drive API (lewat drive.DriveApi maupun panggilan langsung di
    // kelas ini) otomatis punya batas waktu, tanpa perlu menambahkan
    // `.timeout(...)` manual di tiap titik panggilan satu-satu.
    return _TimeoutClient(_httpClientFactory(token), _kDriveRequestTimeout);
  }

  /// Jalankan [action] dengan retry otomatis (backoff sederhana,
  /// eksponensial: 1s, 2s, ...) HANYA untuk kegagalan yang bersifat
  /// TRANSIENT — timeout ([TimeoutException]) atau error server 5xx
  /// dari Drive (`DetailedApiRequestError.status` di rentang 500-599).
  ///
  /// SENGAJA TIDAK meretry kegagalan permanen (401 unauthorized, 403
  /// forbidden, 4xx lain, atau exception non-jaringan seperti JSON
  /// rusak) — meretry token yang memang invalid/kadaluwarsa hanya
  /// membuang waktu user tanpa peluang berhasil, dan bisa menutupi
  /// pesan error yang seharusnya jelas (mis. "hubungkan ulang akun").
  Future<T> _withRetry<T>(Future<T> Function() action) async {
    var attempt = 0;
    while (true) {
      try {
        return await action();
      } on TimeoutException {
        if (attempt >= _kMaxRetryAttempts) rethrow;
      } on drive.DetailedApiRequestError catch (e) {
        final status = e.status;
        final transient = status != null && status >= 500 && status < 600;
        if (!transient || attempt >= _kMaxRetryAttempts) rethrow;
      }
      attempt++;
      await Future<void>.delayed(_kRetryBaseDelay * attempt);
    }
  }

  /// Dump seluruh data bisnis (Halaqoh, Pencatat, Santri, SetoranEntry,
  /// Kehadiran, UjianKenaikan, dan Libur) jadi satu snapshot JSON, lalu
  /// upload/timpa ke `maqra_backup.json` di Drive App Folder.
  ///
  /// Mencatat hasilnya (sukses/gagal + jumlah record) ke
  /// [BackupLogRepository] lewat pemanggil — service ini murni
  /// mengurus transport ke Drive, TIDAK menulis ke `BackupLog`
  /// sendiri, supaya pemanggil (mis. [SettingsProvider]) yang
  /// mengontrol urutan "backup jalan → baru catat log" termasuk
  /// kasus gagal di tengah jalan.
  ///
  /// Melempar [DriveBackupException] kalau gagal di titik manapun.
  /// Mengembalikan [BackupResult] — jumlah total record yang berhasil
  /// di-backup DAN ukuran total bytes yang diunggah (JSON snapshot +
  /// zip foto kalau ada, Temuan 11 audit) — untuk dicatat ke
  /// `BackupLog` oleh pemanggil.
  Future<BackupResult> backup() async {
    final client = await _authenticatedClient();
    try {
      final driveApi = drive.DriveApi(client);
      final snapshot = await _dumpToJson();
      final bytes = utf8.encode(jsonEncode(snapshot.json));
      var ukuranBytes = snapshot.ukuranBytes;

      await _uploadOrReplace(
        driveApi,
        _kBackupFileName,
        bytes,
        _kBackupMimeType,
      );

      // Foto di-zip dan diupload SETELAH JSON snapshot berhasil —
      // urutan ini penting: kalau JSON gagal upload duluan, seluruh
      // backup() sudah melempar exception sebelum sempat menyentuh
      // foto sama sekali, jadi tidak ada foto "yatim" ter-upload tanpa
      // JSON yang menyertainya.
      //
      // Kalau belum pernah ada foto sama sekali (instalasi baru/semua
      // santri belum difoto), zipSemuaFoto() null -> upload foto
      // dilewati sepenuhnya, hemat API call. File maqra_photos.zip
      // dari backup SEBELUMNYA (kalau ada, mis. user sempat tambah
      // foto lalu hapus semua) SENGAJA tidak dihapus di sini — bukan
      // skenario yang realistis untuk ditangani khusus, dan restore
      // tetap benar walau file lama itu ketinggalan (lihat catatan di
      // restore()).
      final photoZipBytes = await PhotoStorageHelper.zipSemuaFoto();
      if (photoZipBytes != null) {
        await _uploadOrReplace(
          driveApi,
          _kPhotosFileName,
          photoZipBytes,
          _kPhotosMimeType,
        );
        ukuranBytes += photoZipBytes.length;
      }

      return (jumlahRecord: snapshot.jumlahRecord, ukuranBytes: ukuranBytes);
    } on drive.DetailedApiRequestError catch (e, st) {
      AppLogger.error(
        '[GoogleDriveBackupService] backup() DetailedApiRequestError: '
        '${e.status} ${e.message}',
        null,
        st,
      );
      throw DriveBackupException(
        'Gagal mengunggah backup ke Google Drive. Periksa koneksi '
        'internet lalu coba lagi.',
        cause: e,
      );
    } on DriveBackupException {
      rethrow;
    } catch (e, st) {
      AppLogger.error(
        '[GoogleDriveBackupService] backup() error tak terduga: $e '
        '(${e.runtimeType})',
        null,
        st,
      );
      throw DriveBackupException(
        'Gagal mengunggah backup ke Google Drive. Coba lagi.',
        cause: e,
      );
    } finally {
      client.close();
    }
  }

  /// Info file backup yang ada di Drive App Folder tanpa
  /// mengunduhnya penuh — dipakai UI Settings menampilkan "Backup
  /// tersedia: ... record, terakhir diubah ...", dan dipakai
  /// [SettingsProvider]/UI restore untuk menentukan apakah tombol
  /// restore perlu ditampilkan sama sekali. Null kalau belum pernah
  /// ada backup.
  Future<DriveBackupFile?> getRemoteBackupInfo() async {
    final client = await _authenticatedClient();
    try {
      final driveApi = drive.DriveApi(client);
      final file = await _findExistingBackupFile(driveApi);
      if (file == null) return null;

      // File info saja (tanpa isi) tidak memuat jumlah record — untuk
      // itu perlu unduh isinya. Ukurannya kecil (JSON teks, bukan
      // media), jadi diunduh sekalian di sini demi UX ("Backup
      // tersedia: 214 record") daripada menampilkan jumlah yang tidak
      // diketahui lalu berubah setelah restore dimulai.
      final snapshot = await _downloadSnapshot(driveApi, file.id!);
      return DriveBackupFile(
        id: file.id!,
        name: file.name ?? _kBackupFileName,
        modifiedTime: file.modifiedTime,
        jumlahRecord: snapshot.jumlahRecord,
      );
    } on DriveBackupException {
      rethrow;
    } catch (e, st) {
      AppLogger.error(
        '[GoogleDriveBackupService] getRemoteBackupInfo() error',
        e,
        st,
      );
      throw DriveBackupException(
        'Gagal memeriksa backup di Google Drive. Coba lagi.',
        cause: e,
      );
    } finally {
      client.close();
    }
  }

  /// Unduh dan validasi snapshot dari Drive App Folder, lalu ganti
  /// seluruh data bisnis lokal dalam satu transaction.
  ///
  /// PENTING: method ini MENGHAPUS seluruh data bisnis lokal yang ada
  /// (lewat [_replaceWithSnapshot]) sebelum insert ulang dari
  /// snapshot — bukan merge/append. Caller (UI Settings) bertanggung
  /// jawab menampilkan konfirmasi eksplisit ke user sebelum memanggil
  /// method ini kalau [hasLocalData] bernilai `true`; lihat dokumentasi
  /// [hasLocalData] untuk alasan desain kenapa penghapusan dilakukan
  /// di sini (bukan dicegah di sini) dan kenapa konfirmasinya
  /// ditempatkan di caller.
  ///
  /// [onProgress], kalau diberikan, dipanggil sinkron sebelum tiap
  /// tabel mulai ditulis ulang (mis. "Memulihkan data santri...") —
  /// UI Settings bisa memakainya untuk menampilkan dialog progress
  /// alih-alih spinner tak berlabel selama restore berjalan, karena
  /// untuk dataset besar proses ini bisa memakan waktu signifikan di
  /// device kelas bawah (lihat dokumentasi [_replaceWithSnapshot]).
  ///
  /// Melempar [DriveBackupException] kalau tidak ada backup, gagal
  /// unduh, atau file berformat versi yang tidak dikenali.
  ///
  /// Mengembalikan [BackupResult] — jumlah record yang dipulihkan DAN
  /// ukuran total bytes yang diunduh (JSON snapshot + zip foto kalau
  /// ada, Temuan 11 audit).
  Future<BackupResult> restore({
    void Function(String tahap)? onProgress,
  }) async {
    final client = await _authenticatedClient();
    try {
      final driveApi = drive.DriveApi(client);
      final file = await _findExistingBackupFile(driveApi);
      if (file == null) {
        throw const DriveBackupException(
          'Belum ada backup tersimpan di Google Drive untuk akun ini.',
        );
      }
      final snapshot = await _downloadSnapshot(driveApi, file.id!);
      await _replaceWithSnapshot(snapshot, onProgress: onProgress);
      var ukuranBytes = snapshot.ukuranBytes;

      // Foto dipulihkan SETELAH data bisnis berhasil ditimpa — kalau
      // _replaceWithSnapshot gagal di tengah jalan, restore() sudah
      // melempar exception sebelum sampai sini, jadi folder foto lokal
      // tidak ikut dibersihkan/ditimpa saat data bisnis sendiri gagal
      // dipulihkan.
      //
      // File maqra_photos.zip TIDAK WAJIB ada — backup lama (sebelum
      // fitur ini ada) atau instalasi yang memang belum pernah punya
      // foto sama sekali tidak akan punya file ini di Drive. Kedua
      // kasus itu BUKAN error: cukup skip, folder foto lokal sudah
      // dibersihkan oleh extractZipFoto hanya kalau file memang ada
      // (lihat di bawah) — kalau tidak ada file zip, foto lokal lama
      // (kalau ada, dari sebelum restore ini dipanggil) sengaja
      // dibiarkan apa adanya karena tidak ada dasar untuk
      // menghapusnya (bisa jadi foto itu justru masih valid, mis. zip
      // gagal ter-upload di backup terakhir tapi JSON berhasil).
      onProgress?.call('Memulihkan foto...');
      final photoFile = await _findExistingFile(driveApi, _kPhotosFileName);
      if (photoFile?.id != null) {
        final zipBytes = await _downloadRawBytes(driveApi, photoFile!.id!);
        await PhotoStorageHelper.extractZipFoto(zipBytes);
        ukuranBytes += zipBytes.length;
      }

      return (jumlahRecord: snapshot.jumlahRecord, ukuranBytes: ukuranBytes);
    } on DriveBackupException {
      rethrow;
    } catch (e, st) {
      AppLogger.error(
        '[GoogleDriveBackupService] restore() error tak terduga: $e '
        '(${e.runtimeType})',
        null,
        st,
      );
      throw DriveBackupException(
        'Gagal memulihkan backup dari Google Drive. Coba lagi.',
        cause: e,
      );
    } finally {
      client.close();
    }
  }

  /// Apakah database lokal sudah punya data bisnis sama sekali — UI
  /// (Settings) WAJIB memeriksa ini sebelum memanggil [restore], dan
  /// menampilkan dialog konfirmasi eksplisit ("Data lokal akan
  /// ditimpa...") kalau hasilnya `true`.
  ///
  /// Restore SENGAJA tidak auto-menghapus data lokal di dalam service
  /// ini: kasus paling umum (device baru/ganti HP) selalu punya
  /// database lokal kosong, jadi konfirmasi ini jarang muncul di
  /// praktiknya. Tapi untuk kasus tidak umum — restore terpanggil
  /// ulang tanpa sengaja saat data lokal sudah terisi — auto-wipe
  /// tanpa tanya justru paling berbahaya justru untuk skenario yang
  /// ingin dicegah oleh fitur backup ini sendiri (kehilangan data).
  ///
  /// Mengecek `halaqoh` DAN `setoranEntry` (bukan `halaqoh` saja) —
  /// `halaqoh` adalah tabel akar dan cukup untuk 99% kasus normal,
  /// tapi kalau semua halaqoh sudah terhapus permanen (lewat Sampah)
  /// sementara masih ada baris "yatim" tertinggal di tabel anak akibat
  /// bug lain yang belum ditemukan, cek tunggal ke `halaqoh` akan
  /// keliru mengembalikan `false` dan restore berjalan TANPA
  /// konfirmasi — padahal ada data lokal yang berpotensi hilang.
  /// Mengecek `setoranEntry` sebagai pengaman kedua membuat kasus ini
  /// jauh lebih kecil kemungkinannya lolos tanpa peringatan.
  Future<bool> hasLocalData() async {
    final halaqohRows = await (_database.select(
      _database.halaqoh,
    )..limit(1)).get();
    if (halaqohRows.isNotEmpty) return true;

    final setoranRows = await (_database.select(
      _database.setoranEntry,
    )..limit(1)).get();
    return setoranRows.isNotEmpty;
  }

  /// Cari satu file di Drive App Folder berdasarkan [fileName] persis
  /// — dipakai untuk kedua file yang dikelola service ini
  /// (`maqra_backup.json` dan `maqra_photos.zip`), bukan hardcode satu
  /// nama, supaya logic pencarian/upload-timpa yang sama bisa dipakai
  /// ulang untuk file foto (Fase 3) tanpa duplikasi.
  Future<drive.File?> _findExistingFile(
    drive.DriveApi driveApi,
    String fileName,
  ) async {
    final result = await _withRetry(
      () => driveApi.files.list(
        spaces: 'appDataFolder',
        q: "name = '$fileName'",
        $fields: 'files(id, name, modifiedTime)',
      ),
    );
    final files = result.files;
    if (files == null || files.isEmpty) return null;
    return files.first;
  }

  Future<drive.File?> _findExistingBackupFile(drive.DriveApi driveApi) =>
      _findExistingFile(driveApi, _kBackupFileName);

  /// Upload [bytes] sebagai [fileName] ke Drive App Folder — timpa
  /// file yang sudah ada (`files.update`) kalau sudah ada, atau buat
  /// baru (`files.create`) kalau belum. Dipakai untuk JSON snapshot
  /// maupun zip foto — keduanya punya semantik "selalu ditimpa" yang
  /// sama (lihat dokumentasi kelas ini).
  Future<void> _uploadOrReplace(
    drive.DriveApi driveApi,
    String fileName,
    List<int> bytes,
    String mimeType,
  ) async {
    final existingFileId = await _findExistingFile(
      driveApi,
      fileName,
    ).then((f) => f?.id);

    // `drive.Media` membungkus SATU `Stream` yang hanya bisa di-listen
    // sekali — kalau instance yang sama dipakai ulang di percobaan
    // retry ke-2/3, `MultipartMediaUploader` akan melempar
    // `StateError: Stream has already been listened to`, BUKAN
    // benar-benar mencoba upload ulang. Karena itu `media` baru
    // (`Stream.value(bytes)` baru) dibuat di dalam closure yang
    // diberikan ke [_withRetry], supaya setiap percobaan retry
    // memakai stream segar, bukan reuse yang sudah "habis".
    if (existingFileId != null) {
      await _withRetry(
        () => driveApi.files.update(
          drive.File(),
          existingFileId,
          uploadMedia: drive.Media(
            Stream.value(bytes),
            bytes.length,
            contentType: mimeType,
          ),
        ),
      );
    } else {
      await _withRetry(
        () => driveApi.files.create(
          drive.File()
            ..name = fileName
            ..parents = ['appDataFolder'],
          uploadMedia: drive.Media(
            Stream.value(bytes),
            bytes.length,
            contentType: mimeType,
          ),
        ),
      );
    }
  }

  /// Unduh isi mentah satu file dari Drive App Folder berdasarkan
  /// [fileId]. Dipakai untuk zip foto (isi tidak perlu di-parse JSON,
  /// beda dari [_downloadSnapshot]).
  Future<Uint8List> _downloadRawBytes(
    drive.DriveApi driveApi,
    String fileId,
  ) async {
    final media =
        await _withRetry(
              () => driveApi.files.get(
                fileId,
                downloadOptions: drive.DownloadOptions.fullMedia,
              ),
            )
            as drive.Media;
    final bytes = await media.stream.fold<List<int>>(
      <int>[],
      (previous, chunk) => previous..addAll(chunk),
    );
    return Uint8List.fromList(bytes);
  }

  Future<_BackupSnapshot> _downloadSnapshot(
    drive.DriveApi driveApi,
    String fileId,
  ) async {
    final media =
        await _withRetry(
              () => driveApi.files.get(
                fileId,
                downloadOptions: drive.DownloadOptions.fullMedia,
              ),
            )
            as drive.Media;
    final bytes = await media.stream.fold<List<int>>(
      <int>[],
      (previous, chunk) => previous..addAll(chunk),
    );
    final Map<String, dynamic> json;
    try {
      json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    } catch (e, st) {
      AppLogger.error(
        '[GoogleDriveBackupService] file backup rusak/tidak valid',
        e,
        st,
      );
      throw const DriveBackupException(
        'File backup di Google Drive rusak atau tidak valid.',
      );
    }

    final version = json['formatVersion'] as int?;
    // `version == null` BUKAN kasus "lebih baru" — field ini sudah ada
    // sejak format pertama kali dibuat (lihat _dumpToJson), jadi null
    // hanya berarti file rusak/tidak dikenali sama sekali (bukan
    // "dibuat versi Maqra yang lebih baru", yang secara teknis salah
    // dan membingungkan user disuruh "perbarui aplikasi" padahal
    // masalahnya bukan itu). Diperlakukan sebagai file tidak valid,
    // konsisten dengan validasi `requiredTables` di bawah.
    if (version == null) {
      throw const DriveBackupException(
        'Isi file backup tidak lengkap atau tidak valid.',
      );
    }
    if (version > kBackupFormatVersion) {
      throw const DriveBackupException(
        'File backup ini dibuat oleh versi Maqra yang lebih baru dan '
        'tidak bisa dipulihkan di versi ini. Perbarui aplikasi '
        'terlebih dahulu.',
      );
    }
    if (version < kBackupFormatVersion) {
      // Temuan 6 (audit): idealnya file versi lama dimigrasikan lewat
      // [_migrateSnapshotIfNeeded], bukan ditolak — tapi karena TIDAK
      // ADA dokumentasi maupun sample data v1 yang tersisa di
      // codebase ini yang menjelaskan APA yang sebenarnya berubah
      // antara formatVersion 1 dan 2 (kBackupFormatVersion baru
      // pernah naik sekali, tanpa jejak diff terpisah), menulis
      // transformasi field sekarang berarti menebak secara sepihak —
      // risikonya lebih besar dari menahan restore sama sekali
      // (silent data corruption vs penolakan eksplisit dengan pesan
      // jelas). [_migrateSnapshotIfNeeded] adalah kerangka siap isi
      // begitu diff v(N-1)->vN yang SEBENARNYA diketahui — pastikan
      // diisi SEBELUM kBackupFormatVersion naik berikutnya, selagi
      // diff-nya masih segar diingat/didokumentasikan, supaya masalah
      // yang sama tidak berulang untuk pengguna v2.
      throw const DriveBackupException(
        'File backup ini dibuat oleh versi Maqra lama dan belum memuat '
        'seluruh data. Buat backup baru dari perangkat asal terlebih dahulu.',
      );
    }

    // Passthrough hari ini (fromVersion selalu == kBackupFormatVersion
    // di titik ini, karena versi lebih lama sudah throw di atas) —
    // dipanggil di sini supaya letaknya sudah benar begitu blok
    // `throw` di atas nanti diganti jadi pemanggilan migrasi
    // sungguhan, bukan ditambahkan sebagai langkah terpisah belakangan.
    final tables = _migrateSnapshotIfNeeded(
      json['tables'] as Map<String, dynamic>? ?? {},
      version,
    );
    const requiredTables = <String>{
      'halaqoh',
      'pencatat',
      'santri',
      'setoranEntry',
      'kehadiran',
      'ujianKenaikan',
      'libur',
    };
    if (!requiredTables.every((table) => tables[table] is List)) {
      throw const DriveBackupException(
        'Isi file backup tidak lengkap atau tidak valid.',
      );
    }
    var jumlahRecord = 0;
    for (final rows in tables.values) {
      jumlahRecord += (rows as List).length;
    }

    // `tables` (hasil _migrateSnapshotIfNeeded) ditulis balik ke `json`
    // sebelum dikembalikan — supaya begitu migrasi sungguhan diisi
    // nanti, hasil transformasinya benar-benar dipakai oleh
    // [_replaceWithSnapshot] (yang membaca `snapshot.json['tables']`),
    // bukan diam-diam terbuang karena `json` asli (pra-migrasi) yang
    // dikembalikan.
    return _BackupSnapshot(
      json: {...json, 'tables': tables},
      jumlahRecord: jumlahRecord,
      // Ukuran file JSON SEBAGAIMANA DIUNDUH dari Drive (Temuan 11,
      // audit) — bukan re-encode `json`/`tables` hasil migrasi, supaya
      // angka ini benar-benar mencerminkan bytes yang lewat jaringan,
      // bukan ukuran representasi Dart setelah diproses ulang.
      ukuranBytes: bytes.length,
    );
  }

  Future<_BackupSnapshot> _dumpToJson() async {
    // Satu transaction read-only memastikan seluruh tabel konsisten
    // terhadap satu titik waktu yang sama, walau ada write lain yang
    // sedang berjalan bersamaan di thread lain.
    return _database.transaction(() async {
      final halaqohRows = await _database.select(_database.halaqoh).get();
      final pencatatRows = await _database.select(_database.pencatat).get();
      final santriRows = await _database.select(_database.santri).get();
      final setoranRows = await _database.select(_database.setoranEntry).get();
      final kehadiranRows = await _database.select(_database.kehadiran).get();
      final ujianKenaikanRows = await _database
          .select(_database.ujianKenaikan)
          .get();
      final liburRows = await _database.select(_database.libur).get();

      final tables = <String, dynamic>{
        'halaqoh': halaqohRows.map((r) => r.toJson()).toList(),
        'pencatat': pencatatRows.map((r) => r.toJson()).toList(),
        'santri': santriRows.map((r) => r.toJson()).toList(),
        'setoranEntry': setoranRows.map((r) => r.toJson()).toList(),
        'kehadiran': kehadiranRows.map((r) => r.toJson()).toList(),
        'ujianKenaikan': ujianKenaikanRows.map((r) => r.toJson()).toList(),
        'libur': liburRows.map((r) => r.toJson()).toList(),
      };

      final jumlahRecord = tables.values
          .map((rows) => (rows as List).length)
          .fold<int>(0, (a, b) => a + b);

      final json = {
        'formatVersion': kBackupFormatVersion,
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
        'tables': tables,
      };

      // Dihitung sekali di sini (Temuan 11, audit) supaya [backup]
      // tidak perlu jsonEncode ulang hanya untuk tahu ukurannya —
      // bytes yang sama ini juga yang dipakai [backup] untuk upload.
      final ukuranBytes = utf8.encode(jsonEncode(json)).length;

      return _BackupSnapshot(
        json: json,
        jumlahRecord: jumlahRecord,
        ukuranBytes: ukuranBytes,
      );
    });
  }

  /// Insert dalam urutan FK-aman: Halaqoh → Pencatat & Santri →
  /// SetoranEntry & Kehadiran. Dijalankan dalam satu transaction agar
  /// atomik — kalau ada baris yang gagal (mis. data korup sebagian),
  /// seluruh restore dibatalkan daripada meninggalkan database dalam
  /// state campuran sebagian-restored.
  ///
  /// Memakai `InsertMode.insertOrReplace`: karena UUID dibuat
  /// deterministik dari data asal (bukan re-generate), restore yang
  /// dipanggil dua kali dengan snapshot yang sama bersifat idempotent
  /// — tidak menghasilkan duplikat.
  ///
  /// Memakai `_database.batch(...)` per tabel (bukan `for...await
  /// into().insert()` satu-per-satu seperti sebelumnya) — drift's
  /// `batch()` API mengirim seluruh insert satu tabel sebagai satu
  /// prepared-statement batch, jauh lebih cepat untuk dataset besar
  /// (puluhan ribu pengguna, halaqoh yang sudah jalan bertahun-tahun
  /// bisa punya ribuan baris `setoranEntry`) sekaligus tetap atomik
  /// karena seluruh batch masih di dalam satu `_database.transaction()`
  /// yang sama.
  ///
  /// [onProgress], kalau diberikan, dipanggil sinkron tepat sebelum
  /// tiap tabel mulai ditulis ulang — UI pemanggil bisa memakainya
  /// untuk menampilkan progress ("Memulihkan data santri...") alih-
  /// alih spinner tak berlabel selama proses berjalan.
  Future<void> _replaceWithSnapshot(
    _BackupSnapshot snapshot, {
    void Function(String tahap)? onProgress,
  }) async {
    final tables = snapshot.json['tables'] as Map<String, dynamic>;

    await _database.transaction(() async {
      // Bersihkan tabel anak lebih dulu agar FK RESTRICT dari setoran dan
      // ujian ke pencatat tidak menghalangi penghapusan data lama.
      await _database.delete(_database.setoranEntry).go();
      await _database.delete(_database.kehadiran).go();
      await _database.delete(_database.ujianKenaikan).go();
      await _database.delete(_database.libur).go();
      await _database.delete(_database.santri).go();
      await _database.delete(_database.pencatat).go();
      await _database.delete(_database.halaqoh).go();

      onProgress?.call('Memulihkan data halaqoh...');
      await _database.batch((batch) {
        batch.insertAll(
          _database.halaqoh,
          (tables['halaqoh'] as List? ?? []).map(
            (row) => HalaqohData.fromJson(
              row as Map<String, dynamic>,
            ).toCompanion(true),
          ),
          mode: InsertMode.insertOrReplace,
        );
      });

      onProgress?.call('Memulihkan data pencatat...');
      await _database.batch((batch) {
        batch.insertAll(
          _database.pencatat,
          (tables['pencatat'] as List? ?? []).map(
            (row) => PencatatData.fromJson(
              row as Map<String, dynamic>,
            ).toCompanion(true),
          ),
          mode: InsertMode.insertOrReplace,
        );
      });

      onProgress?.call('Memulihkan data santri...');
      await _database.batch((batch) {
        batch.insertAll(
          _database.santri,
          (tables['santri'] as List? ?? []).map(
            (row) => SantriData.fromJson(
              row as Map<String, dynamic>,
            ).toCompanion(true),
          ),
          mode: InsertMode.insertOrReplace,
        );
      });

      onProgress?.call('Memulihkan riwayat setoran...');
      await _database.batch((batch) {
        batch.insertAll(
          _database.setoranEntry,
          (tables['setoranEntry'] as List? ?? []).map(
            (row) => SetoranEntryData.fromJson(
              row as Map<String, dynamic>,
            ).toCompanion(true),
          ),
          mode: InsertMode.insertOrReplace,
        );
      });

      onProgress?.call('Memulihkan data kehadiran...');
      await _database.batch((batch) {
        batch.insertAll(
          _database.kehadiran,
          (tables['kehadiran'] as List? ?? []).map(
            (row) => KehadiranData.fromJson(
              row as Map<String, dynamic>,
            ).toCompanion(true),
          ),
          mode: InsertMode.insertOrReplace,
        );
      });

      onProgress?.call('Memulihkan data ujian kenaikan...');
      await _database.batch((batch) {
        batch.insertAll(
          _database.ujianKenaikan,
          (tables['ujianKenaikan'] as List? ?? []).map(
            (row) => UjianKenaikanData.fromJson(
              row as Map<String, dynamic>,
            ).toCompanion(true),
          ),
          mode: InsertMode.insertOrReplace,
        );
      });

      onProgress?.call('Memulihkan data libur...');
      await _database.batch((batch) {
        batch.insertAll(
          _database.libur,
          (tables['libur'] as List? ?? []).map(
            (row) =>
                LiburData.fromJson(row as Map<String, dynamic>).toCompanion(true),
          ),
          mode: InsertMode.insertOrReplace,
        );
      });
    });
  }
}

class _BackupSnapshot {
  const _BackupSnapshot({
    required this.json,
    required this.jumlahRecord,
    required this.ukuranBytes,
  });

  final Map<String, dynamic> json;
  final int jumlahRecord;

  /// Ukuran JSON snapshot dalam bytes (Temuan 11, audit) — untuk
  /// [_dumpToJson] adalah ukuran yang AKAN diupload; untuk
  /// [_downloadSnapshot] adalah ukuran yang SUDAH diunduh dari Drive.
  /// TIDAK termasuk zip foto — itu dijumlahkan terpisah oleh
  /// pemanggil ([backup]/[restore]) karena foto adalah file terpisah
  /// dari JSON snapshot ini.
  final int ukuranBytes;
}

/// KERANGKA migrasi format backup — BELUM dipanggil dari mana pun
/// (lihat catatan di [GoogleDriveBackupService._downloadSnapshot]
/// kenapa v1 saat ini masih ditolak, bukan dimigrasikan).
///
/// Cara pakai begitu [kBackupFormatVersion] naik lagi (mis. ke 3) dan
/// diff struktur JSON-nya SUDAH diketahui/didokumentasikan dengan
/// jelas (bukan tebakan):
/// 1. Tulis transformasi untuk `fromVersion == <versi lama>` di bawah,
///    ubah `tables` sesuai field yang berubah.
/// 2. Panggil fungsi ini dari `_downloadSnapshot` MENGGANTIKAN
///    (bukan menambah di samping) blok
///    `if (version < kBackupFormatVersion) { throw ... }`.
/// 3. Tulis test dengan sample JSON v(N-1) nyata SEBELUM kode
///    transformasi, supaya assert-nya membuktikan hasil migrasi,
///    bukan cuma "tidak throw".
///
/// Menerima `tables` mentah (bukan `_BackupSnapshot` penuh) supaya
/// fungsi ini murni computational (tidak butuh akses database),
/// gampang di-unit-test dengan sample JSON tanpa perlu setup DB.
Map<String, dynamic> _migrateSnapshotIfNeeded(
  Map<String, dynamic> tables,
  int fromVersion,
) {
  // Belum ada transformasi apa pun — lihat dokumentasi di atas.
  // Ditinggalkan sebagai passthrough eksplisit (bukan dihapus) supaya
  // pemanggil berikutnya punya titik masuk yang jelas kapan
  // menambahkan `if (fromVersion < N) { ... }` per versi.
  return tables;
}

/// `http.Client` yang menerapkan [timeout] ke SETIAP request yang
/// dikirim lewat client ini — dipakai membungkus client asli (lihat
/// [GoogleDriveBackupService._authenticatedClient]) supaya
/// `drive.DriveApi` maupun panggilan langsung di
/// [GoogleDriveBackupService] otomatis gagal cepat dengan
/// [TimeoutException] alih-alih menggantung tanpa batas waktu kalau
/// koneksi lambat/putus (Temuan 10, audit). `close()` diteruskan ke
/// client asli, TIDAK menutup dirinya sendiri dua kali.
class _TimeoutClient extends http.BaseClient {
  _TimeoutClient(this._inner, this.timeout);

  final http.Client _inner;
  final Duration timeout;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    return _inner.send(request).timeout(timeout);
  }

  @override
  void close() {
    _inner.close();
  }
}

/// `http.Client` minimal yang menyisipkan header `Authorization:
/// Bearer TOKEN` ke setiap request — dipakai membungkus access
/// token dari [GoogleAuthService] agar bisa dipakai `drive.DriveApi`
/// (yang butuh `http.Client` generik, bukan token mentah).
class _BearerTokenClient extends http.BaseClient {
  _BearerTokenClient(this._accessToken);

  final String _accessToken;
  final http.Client _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer $_accessToken';
    return _inner.send(request);
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }
}
