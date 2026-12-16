import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/local/database.dart';
import '../data/repositories/backup_log_repository.dart';
import '../data/repositories/setoran_repository.dart';
import '../services/google_auth_service.dart';
import '../services/google_drive_backup_service.dart';
import '../utils/photo_storage_helper.dart';

class SettingsProvider extends ChangeNotifier {
  SettingsProvider(
    this._preferences,
    this._backupLogRepository,
    this._googleAuthService,
    this._backupService,
  ) {
    _authSubscription = _googleAuthService.authStateChanges.listen((_) {
      notifyListeners();
    });
    // SENGAJA TIDAK memanggil attemptSilentSignIn() di sini.
    //
    // SettingsProvider dibuat di MultiProvider root (lihat main.dart),
    // jadi constructor ini jalan di awal SETIAP cold start app — bukan
    // cuma saat user membuka halaman Settings. attemptSilentSignIn()
    // memanggil attemptLightweightAuthentication() yang "silent"
    // secara desain, tapi di Android dengan lebih dari satu akun
    // Google tersimpan di Credential Manager, sistem KADANG tetap
    // menampilkan account picker karena tidak bisa menentukan sendiri
    // akun mana yang harus dipulihkan. Kalau dipanggil dari sini,
    // popup itu bisa muncul tiba-tiba di layar manapun user buka
    // duluan (mis. langsung ke Halaqoh), bukan cuma saat user memang
    // sedang mikirin soal akun backup — pengalaman yang mengganggu
    // dan tidak terduga.
    //
    // Sebagai gantinya, silent-restore dipicu lazy lewat
    // [ensureGoogleSessionRestored], dipanggil dari
    // `SettingsScreen._backupSekarang`/`_pulihkanDariBackup` — tepat
    // saat user menekan aksi yang memang butuh sesi Drive. Sekadar
    // membuka halaman Settings TIDAK memicu apa pun; tile "Akun
    // Backup" di sana murni menampilkan status apa adanya. Kalau user
    // tidak pernah menekan Backup/Pulihkan di sesi itu, silent-restore
    // tidak pernah jalan; fitur "auto-tersambung lagi" tetap ada,
    // hanya ditunda sampai benar-benar dibutuhkan.
  }

  static const ustadzNameKey = 'ustadz_name';
  static const ustadzPhotoPathKey = 'ustadz_photo_path';

  // Satuan (Ayat/Halaman) terakhir dipakai di form Tambah Setoran —
  // lihat [tipeInputSetoranTerakhir]. Disimpan sebagai String (bukan
  // index int) supaya urutan enum TipeInputSetoran boleh berubah di
  // masa depan tanpa diam-diam salah baca preferensi lama.
  //
  // Nama key ini historis dari periode singkat toggle "Mode Input"
  // (Cepat/Presisi) sempat menggantikan 2 toggle terpisah — periode itu
  // sudah DIBALIK (lihat keputusan desain "kombinasi cakupan+satuan
  // yang tidak bisa di-mix, terlalu rumit"): form sekarang kembali
  // punya 2 toggle independen (Cakupan & Satuan, lihat
  // _buildCakupanToggle/_buildTipeInputToggle di
  // form_setoran_screen.dart), masing-masing disimpan langsung lewat
  // [saveTipeInputSetoranTerakhir]/[saveCakupanSetoranTerakhir] setiap
  // toggle-nya diubah. Nama key TIDAK diganti supaya preferensi yang
  // sudah tersimpan di perangkat user existing tetap terbaca
  // (mengganti nama key = kehilangan preferensi lama secara diam-diam).
  static const tipeInputSetoranTerakhirKey = 'tipe_input_setoran_terakhir';

  // Cakupan (Surah/Juz) terakhir dipakai di form Tambah Setoran — lihat
  // [cakupanSetoranTerakhir] dan catatan historis key di atas
  // ([tipeInputSetoranTerakhirKey]) yang berlaku sama di sini.
  static const cakupanSetoranTerakhirKey = 'cakupan_setoran_terakhir';

  final SharedPreferences _preferences;
  final BackupLogRepository _backupLogRepository;
  final GoogleAuthService _googleAuthService;
  final GoogleDriveBackupService _backupService;
  late final StreamSubscription<GoogleSignInAccount?> _authSubscription;

  // Guard supaya attemptSilentSignIn() di [ensureGoogleSessionRestored]
  // cuma benar-benar jalan SEKALI per sesi app, walau method itu
  // dipanggil ulang tiap kali SettingsScreen dibuka (mis. user keluar
  // masuk Settings berkali-kali). Tanpa guard ini, tiap buka Settings
  // berpotensi memicu account picker Android lagi (lihat catatan di
  // constructor) — bukan cuma sekali di awal sesi seperti yang
  // diinginkan.
  bool _googleSessionRestoreAttempted = false;

  // Guard "sedang proses" untuk backup DAN restore (satu flag gabungan
  // karena keduanya sama-sama operasi Drive yang tidak boleh tumpang
  // tindih — restore yang jalan bersamaan dengan backup, atau backup
  // dobel, sama-sama berisiko). Dicek SEJAK AWAL alur di UI (Settings)
  // — SEBELUM `ensureGoogleSessionRestored()` dipanggil — bukan hanya
  // di dalam [backupSekarang]/[restoreDariBackup] saja. Ini penting:
  // tanpa guard di titik seawal ini, window antara user menekan tombol
  // dan dialog loading benar-benar tampil (yang mencakup
  // `ensureGoogleSessionRestored` + persiapan lain) tetap jadi celah
  // race kalau user tap tombol dua kali cepat — walau
  // [backupSekarang]/[restoreDariBackup] sendiri sudah dijaga, kedua
  // panggilan itu bisa SAMA-SAMA lolos masuk sebelum salah satu sempat
  // men-set flag ini.
  //
  // Dampak konkret tanpa guard ini: `GoogleDriveBackupService.backup()`
  // melakukan cek "apakah sudah ada file backup" lalu create/update
  // sebagai dua langkah terpisah (TOCTOU) — dua panggilan `backup()`
  // konkuren bisa sama-sama mendapati belum ada file lalu SAMA-SAMA
  // memanggil create(), menghasilkan dua file backup duplikat di Drive
  // App Folder.
  bool _sedangBackupAtauRestore = false;

  /// Apakah backup atau restore sedang berjalan — UI (Settings) WAJIB
  /// menonaktifkan tile "Backup Sekarang"/"Pulihkan dari Backup" kalau
  /// ini `true`, di atas kondisi [isGoogleAccountConnected] yang sudah
  /// ada, untuk mencegah double-tap memicu dua proses Drive sekaligus.
  bool get sedangBackupAtauRestore => _sedangBackupAtauRestore;

  String get ustadzName => _preferences.getString(ustadzNameKey) ?? '';

  bool get hasCompletedOnboarding => ustadzName.trim().isNotEmpty;

  /// Path lokal foto profil ustadz/ustadzah, atau null kalau belum ada
  /// foto yang dipilih. Path ini menunjuk ke file permanen di dalam
  /// folder aplikasi sendiri — lihat [PhotoStorageHelper.simpanFotoUstadz].
  /// UI (onboarding/settings) yang bertanggung jawab memeriksa
  /// `File(path).existsSync()` sebelum menampilkan, sama seperti pola
  /// foto santri.
  String? get ustadzPhotoPath => _preferences.getString(ustadzPhotoPathKey);

  /// Satuan (Per Ayat/Per Halaman) terakhir dipakai di form Tambah
  /// Setoran — global untuk semua halaqoh (bukan per-halaqoh), karena
  /// satu ustadz biasanya konsisten pakai satu mode input untuk seluruh
  /// santri yang dipegangnya.
  ///
  /// SEKARANG dibaca sekali oleh `FormSetoranScreen.initState` sebagai
  /// nilai awal toggle Satuan, dan diperbarui setiap kali pencatat
  /// mengganti toggle itu langsung (lihat
  /// `_FormSetoranScreenState._gantiTipeInput`). Default `perHalaman`
  /// kalau belum pernah disimpan — sama seperti default lama sebelum
  /// preferensi ini ada, supaya perilaku user existing tidak berubah
  /// tiba-tiba setelah update app.
  TipeInputSetoran get tipeInputSetoranTerakhir {
    final saved = _preferences.getString(tipeInputSetoranTerakhirKey);
    return saved == TipeInputSetoran.perAyat.value
        ? TipeInputSetoran.perAyat
        : TipeInputSetoran.perHalaman;
  }

  /// Simpan satuan yang baru aktif di form Tambah Setoran — dipanggil
  /// dari `_gantiTipeInput` setiap kali toggle Satuan diubah langsung
  /// oleh pencatat, supaya pilihan yang sedang aktif di layar selalu
  /// jadi default berikutnya walau form ini dibatalkan tanpa disimpan.
  Future<void> saveTipeInputSetoranTerakhir(TipeInputSetoran tipeInput) async {
    await _preferences.setString(
      tipeInputSetoranTerakhirKey,
      tipeInput.value,
    );
  }

  /// Cakupan (Surah/Juz) terakhir dipakai di form Tambah Setoran —
  /// disimpan sebagai preferensi TERPISAH dari [tipeInputSetoranTerakhir]
  /// (dua toggle independen, lihat catatan historis key di atas) sejak
  /// awal, dan tetap independen sekarang. Default `juz` kalau belum
  /// pernah disimpan (instalasi baru) — dipilih karena satuan Halaman
  /// (default [tipeInputSetoranTerakhir]) lebih alami dipasangkan
  /// dengan Juz daripada Surah: pencatat yang menghafal per-halaman
  /// biasanya menyebut posisi hafalan dalam istilah Juz ("Juz 5 halaman
  /// sekian"), bukan Surah. User existing yang sudah pernah menyimpan
  /// preferensi Surah TIDAK terpengaruh perubahan default ini — hanya
  /// mempengaruhi instalasi baru yang belum pernah menyentuh toggle ini
  /// sama sekali.
  CakupanSetoran get cakupanSetoranTerakhir {
    final saved = _preferences.getString(cakupanSetoranTerakhirKey);
    return saved == CakupanSetoran.surah.value
        ? CakupanSetoran.surah
        : CakupanSetoran.juz;
  }

  /// Simpan cakupan yang baru aktif — dipanggil dari `_gantiCakupan`
  /// setiap kali toggle Cakupan diubah langsung oleh pencatat, sama
  /// pola dengan [saveTipeInputSetoranTerakhir].
  Future<void> saveCakupanSetoranTerakhir(CakupanSetoran cakupan) async {
    await _preferences.setString(cakupanSetoranTerakhirKey, cakupan.value);
  }

  Stream<List<BackupLogData>> streamBackupLogs() =>
      _backupLogRepository.streamAll();

  Future<void> saveUstadzName(String name) async {
    await _preferences.setString(ustadzNameKey, name.trim());
    notifyListeners();
  }

  /// Simpan path foto profil ustadz yang sudah disalin ke folder
  /// aplikasi sendiri (hasil [PhotoStorageHelper.simpanFotoUstadz]).
  /// Caller (UI) bertanggung jawab memanggil helper itu dulu — provider
  /// ini hanya menyimpan path-nya, sama seperti pola nama.
  Future<void> saveUstadzPhoto(String photoPath) async {
    await _preferences.setString(ustadzPhotoPathKey, photoPath);
    notifyListeners();
  }

  /// Hapus foto profil ustadz — baik dari SharedPreferences maupun file
  /// fisiknya di storage (lewat [PhotoStorageHelper.hapusFotoUstadz]).
  Future<void> removeUstadzPhoto() async {
    await PhotoStorageHelper.hapusFotoUstadz();
    await _preferences.remove(ustadzPhotoPathKey);
    notifyListeners();
  }

  /// Coba pulihkan sesi login Google sebelumnya secara silent, TANPA
  /// user perlu tap "Hubungkan" ulang tiap buka app — cukup sign-in
  /// sekali, sesi berikutnya otomatis "Tersambung" lagi.
  ///
  /// SENGAJA TIDAK dipanggil otomatis di constructor provider ini
  /// ATAUPUN saat halaman Settings dibuka — dipanggil HANYA secara
  /// eksplisit oleh `SettingsScreen._backupSekarang` dan
  /// `_pulihkanDariBackup`, di awal masing-masing method, SEBELUM
  /// method itu memeriksa [isGoogleAccountConnected]. Tile "Akun
  /// Backup (Google Drive)" sendiri TIDAK memicu ini — tile itu murni
  /// menampilkan status apa adanya, tanpa efek samping apa pun saat
  /// dilihat/dibuka.
  ///
  /// Alasan ditunda sejauh ini (bukan cuma ditunda ke Settings, tapi
  /// ke titik user benar-benar menekan Backup/Pulihkan): potensi popup
  /// account picker Android (lihat catatan lengkap di riwayat git
  /// constructor sebelumnya) idealnya hanya muncul saat user memang
  /// sedang melakukan aksi yang butuh Drive, bukan sekadar melihat
  /// status di halaman Settings.
  ///
  /// Aman dipanggil berkali-kali (idempotent per sesi app) — percobaan
  /// silent-restore hanya benar-benar dijalankan sekali per sesi app;
  /// pemanggilan berikutnya (mis. user pencet Backup lagi) langsung
  /// no-op supaya tidak memicu account picker berulang-ulang.
  ///
  /// PENTING (lihat [sedangBackupAtauRestore]): method ini SENGAJA
  /// TIDAK melempar/menahan apa pun kalau backup/restore lain sedang
  /// berjalan — pengecekan flag itu adalah tanggung jawab CALLER
  /// (`SettingsScreen._backupSekarang`/`_pulihkanDariBackup`), harus
  /// dilakukan SEBELUM memanggil method ini sama sekali, karena method
  /// ini sendiri adalah bagian dari window race yang perlu dijaga.
  Future<void> ensureGoogleSessionRestored() async {
    if (_googleSessionRestoreAttempted) return;
    _googleSessionRestoreAttempted = true;
    await _googleAuthService.attemptSilentSignIn();
  }

  /// Tandai backup/restore mulai berjalan — WAJIB dipanggil oleh UI
  /// (Settings) sebagai LANGKAH PERTAMA di `_backupSekarang`/
  /// `_pulihkanDariBackup`, SEBELUM `ensureGoogleSessionRestored()`
  /// ataupun pengecekan lain apa pun. Mengembalikan `false` (dan TIDAK
  /// mengubah apa pun) kalau sudah ada proses berjalan — caller WAJIB
  /// berhenti (return) begitu menerima `false`, supaya double-tap tidak
  /// bisa memicu dua backup/restore konkuren. Lihat dokumentasi lengkap
  /// di [_sedangBackupAtauRestore] untuk skenario race yang dicegah.
  bool mulaiBackupAtauRestore() {
    if (_sedangBackupAtauRestore) return false;
    _sedangBackupAtauRestore = true;
    notifyListeners();
    return true;
  }

  /// Tandai backup/restore selesai (sukses maupun gagal) — WAJIB
  /// dipanggil di blok `finally` oleh caller yang sebelumnya menerima
  /// `true` dari [mulaiBackupAtauRestore], supaya tile tidak
  /// selama-lamanya ter-disable kalau backup/restore gagal di tengah
  /// jalan.
  void selesaiBackupAtauRestore() {
    _sedangBackupAtauRestore = false;
    notifyListeners();
  }

  /// Status akun Google yang terhubung untuk backup — dipakai tile
  /// "Akun Backup (Google Drive)" di Settings.
  bool get isGoogleAccountConnected => _googleAuthService.isSignedIn;

  String? get connectedGoogleEmail => _googleAuthService.connectedEmail;

  /// Memicu account picker Google lalu minta izin akses Drive App
  /// Folder. Melempar [GoogleAuthException] kalau dibatalkan/gagal —
  /// UI (Settings) yang menangkap untuk tampilkan pesan.
  Future<void> connectGoogleAccount() async {
    await _googleAuthService.signIn();
    notifyListeners();
  }

  Future<void> disconnectGoogleAccount() async {
    await _googleAuthService.signOut();
    notifyListeners();
  }

  /// Jalankan backup penuh ke Google Drive App Folder, lalu catat
  /// hasilnya ke [BackupLogRepository] — sukses maupun gagal, supaya
  /// "Riwayat Backup" dan label "Terakhir: ..." selalu akurat.
  ///
  /// Durasi diukur dengan [Stopwatch] MELIPUTI seluruh proses (termasuk
  /// kegagalan) — Temuan 11 (audit): dicatat baik saat sukses maupun
  /// gagal, supaya laporan pengguna ("backup lama sekali lalu gagal")
  /// tetap punya angka durasi di log, bukan hanya saat sukses.
  ///
  /// Melempar [DriveBackupException] kalau gagal (setelah tetap
  /// mencatat entry "gagal" ke log) — UI (Settings) yang menangkap
  /// untuk tampilkan pesan ke user.
  Future<int> backupSekarang() async {
    final stopwatch = Stopwatch()..start();
    try {
      final hasil = await _backupService.backup();
      await _backupLogRepository.catatBackup(
        status: BackupStatus.sukses,
        jumlahRecord: hasil.jumlahRecord,
        durasiMs: stopwatch.elapsedMilliseconds,
        ukuranBytes: hasil.ukuranBytes,
      );
      return hasil.jumlahRecord;
    } on DriveBackupException {
      await _backupLogRepository.catatBackup(
        status: BackupStatus.gagal,
        jumlahRecord: 0,
        durasiMs: stopwatch.elapsedMilliseconds,
      );
      rethrow;
    }
  }

  /// Info backup yang tersimpan di Drive App Folder untuk akun yang
  /// sedang login — null kalau belum pernah ada backup. Dipakai UI
  /// restore untuk menampilkan pratinjau ("214 record, terakhir
  /// diubah ...") sebelum user menekan konfirmasi pulihkan.
  Future<DriveBackupFile?> cekBackupTersedia() =>
      _backupService.getRemoteBackupInfo();

  /// Apakah database lokal sudah berisi data — UI WAJIB memeriksa ini
  /// sebelum memanggil [restoreDariBackup] dan menampilkan dialog
  /// konfirmasi eksplisit kalau `true`. Lihat dokumentasi
  /// [GoogleDriveBackupService.hasLocalData] untuk alasan desainnya.
  Future<bool> adaDataLokal() => _backupService.hasLocalData();

  /// Unduh & pulihkan backup terbaru dari Drive App Folder ke
  /// database lokal, lalu catat hasilnya ke [BackupLogRepository] —
  /// sukses maupun gagal, sama seperti [backupSekarang]. Restore
  /// adalah operasi paling berisiko di seluruh fitur ini (menghapus
  /// SEMUA data lokal lalu ganti dengan data dari Drive), jadi jejak
  /// audit "kapan restore terakhir + berapa record" penting untuk
  /// debugging laporan pengguna nantinya.
  ///
  /// TIDAK menghapus data lokal yang sudah ada sebelum insert — lihat
  /// [adaDataLokal].
  ///
  /// Durasi diukur dengan [Stopwatch] — lihat catatan yang sama di
  /// [backupSekarang] (Temuan 11, audit).
  ///
  /// Melempar [DriveBackupException] kalau gagal (setelah tetap
  /// mencatat entry "gagal" ke log) — UI (Settings) yang menangkap
  /// untuk tampilkan pesan ke user.
  Future<int> restoreDariBackup({
    void Function(String tahap)? onProgress,
  }) async {
    final stopwatch = Stopwatch()..start();
    try {
      final hasil = await _backupService.restore(onProgress: onProgress);
      await _backupLogRepository.catatRestore(
        status: BackupStatus.sukses,
        jumlahRecord: hasil.jumlahRecord,
        durasiMs: stopwatch.elapsedMilliseconds,
        ukuranBytes: hasil.ukuranBytes,
      );
      return hasil.jumlahRecord;
    } on DriveBackupException {
      await _backupLogRepository.catatRestore(
        status: BackupStatus.gagal,
        jumlahRecord: 0,
        durasiMs: stopwatch.elapsedMilliseconds,
      );
      rethrow;
    }
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }
}
