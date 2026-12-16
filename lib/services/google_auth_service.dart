import 'dart:async';

import 'package:google_sign_in/google_sign_in.dart';

import '../utils/app_logger.dart';

/// Dilempar ketika operasi autentikasi/otorisasi Google gagal —
/// membungkus error teknis dari `google_sign_in` supaya UI (Settings)
/// bisa menampilkan pesan yang ramah tanpa perlu tahu detail platform.
class GoogleAuthException implements Exception {
  const GoogleAuthException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

/// Scope paling sempit untuk backup: hanya akses ke Drive App Folder
/// (folder tersembunyi khusus app, bukan seluruh Drive user). Dipilih
/// supaya tidak butuh proses verifikasi "sensitive scope" dari Google
/// dan user tidak pernah melihat file/sampah app di Drive utamanya.
const List<String> kDriveAppFolderScopes = <String>[
  'https://www.googleapis.com/auth/drive.appdata',
];

/// Web Client ID dari Google Cloud Console (tipe "Web application"),
/// BUKAN Android Client ID. Wajib diteruskan ke `initialize()` di
/// Android — tanpa ini, `google_sign_in` 7.x melempar
/// `GoogleSignInExceptionCode.clientConfigurationError` dengan pesan
/// "serverClientId must be provided on Android".
///
/// Ini Client ID publik (bukan client_secret) — aman ditaruh di kode
/// aplikasi. client_secret dari file JSON client web TIDAK dipakai
/// dan TIDAK BOLEH ditaruh di project mobile.
const String _kServerClientId =
    '755107234595-t6sr3kp7j0v6olq0lh7khehk56a6pqmk.apps.googleusercontent.com';

/// Android Client ID dari Google Cloud Console (tipe "Android",
/// client "Maqra Android Play Signing" — terdaftar dengan package
/// `com.maftoehillah.maqra` + SHA-1 App Signing Key dari Play
/// Console, BUKAN SHA-1 upload key lokal).
///
/// Secara teori `google_sign_in` 7.x di Android bisa auto-resolve
/// Android client ini murni dari kombinasi package name + SHA-1 APK
/// yang berjalan, tanpa perlu dipass eksplisit di kode (beda dengan
/// iOS yang wajib eksplisit). Di praktik, ada laporan kasus
/// "[16] Account reauth failed" — persis GoogleSignInExceptionCode
/// .canceled yang muncul TEPAT SETELAH user memilih akun di Credential
/// Manager — pada build yang didistribusikan lewat Play App Signing,
/// yang hilang setelah `clientId` Android di-pass eksplisit bersamaan
/// dengan `serverClientId`. Baris ini workaround untuk kasus itu.
const String _kAndroidClientId =
    '755107234595-rch0t2b5sh9scgdp1r1ip2mushb2t3hv.apps.googleusercontent.com';

/// Wrapper tunggal untuk siklus hidup Google Sign-In di Maqra:
/// inisialisasi, sign-in, sign-out, cek status, dan permintaan
/// otorisasi scope `drive.appdata`.
///
/// Fase 1 fondasi ini HANYA menangani identitas & izin akun — belum
/// ada logic backup sungguhan (itu Fase 4, `GoogleDriveBackupService`).
///
/// Pakai package `google_sign_in` versi 7.x: API memisahkan
/// autentikasi (identitas — `authenticate()`) dari otorisasi
/// (izin scope — `authorizationClient`). `initialize()` WAJIB
/// dipanggil sekali sebelum method lain dipakai, kalau tidak akan
/// throw `StateError` dari package.
class GoogleAuthService {
  GoogleAuthService({GoogleSignIn? googleSignIn})
    : _googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  final GoogleSignIn _googleSignIn;

  bool _initialized = false;
  GoogleSignInAccount? _currentUser;

  final _authStateController = StreamController<GoogleSignInAccount?>.broadcast();

  /// Stream status login — dipakai UI Settings untuk update tampilan
  /// email akun tersambung secara reaktif tanpa polling manual.
  Stream<GoogleSignInAccount?> get authStateChanges => _authStateController.stream;

  /// Akun yang sedang login, null kalau belum sign-in.
  GoogleSignInAccount? get currentUser => _currentUser;

  bool get isSignedIn => _currentUser != null;

  /// Email akun yang terhubung, dipakai untuk teks
  /// "Akun Backup (Google Drive)" di Settings. Null kalau belum login.
  String? get connectedEmail => _currentUser?.email;

  /// Wajib dipanggil sekali (mis. di `main()` sebelum `runApp`, atau
  /// lazy di awal `signIn()`) sebelum method lain di service ini
  /// dipakai. Idempotent — aman dipanggil berkali-kali.
  ///
  /// SENGAJA TIDAK memicu percobaan silent-restore
  /// (`attemptLightweightAuthentication`) — lihat [attemptSilentSignIn]
  /// untuk alasannya. `initialize()` di sini murni menyiapkan plugin +
  /// listener event, tanpa efek samping UI apa pun.
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      await _googleSignIn.initialize(
        serverClientId: _kServerClientId,
        clientId: _kAndroidClientId,
      );
      _googleSignIn.authenticationEvents
          .listen(_handleAuthEvent)
          .onError(_handleAuthError);
      _initialized = true;
    } catch (e, st) {
      AppLogger.error('[GoogleAuthService] initialize() GAGAL', e, st);
      // Gagal total (mis. platform channel tidak tersedia sama sekali,
      // seperti pada widget test tanpa mock) — jangan lempar exception
      // yang bisa merusak startup app; cukup tandai belum ter-init
      // supaya percobaan berikutnya (mis. saat user tap tombol
      // connect) bisa retry dan melempar error yang lebih jelas.
      _initialized = false;
      rethrow;
    }
  }

  /// Coba pulihkan sesi login sebelumnya TANPA UI (silent), lalu
  /// verifikasi scope `drive.appdata` masih valid untuk akun yang
  /// terpulihkan itu.
  ///
  /// CATATAN PENTING: meski namanya "silent"/"lightweight",
  /// `attemptLightweightAuthentication()` di Android TIDAK selalu
  /// benar-benar tanpa UI. Kalau perangkat punya lebih dari satu akun
  /// Google tersimpan di Credential Manager, Android kadang tetap
  /// menampilkan account picker karena sistem tidak bisa menentukan
  /// sendiri akun mana yang harus dipulihkan. Ini trade-off yang
  /// disengaja diterima oleh pemanggil ([SettingsProvider]) supaya
  /// user tidak perlu tap "Hubungkan" ulang tiap buka app — lihat
  /// komentar di pemanggil untuk alasan lengkapnya.
  ///
  /// Verifikasi scope di akhir PENTING: `attemptLightweightAuthentication`
  /// hanya memulihkan IDENTITAS (siapa akunnya), bukan menjamin izin
  /// akses Drive App Folder-nya masih ada — kalau izin itu ternyata
  /// sudah dicabut user dari luar app, tanpa verifikasi ini status di
  /// UI akan tetap bilang "Tersambung" padahal backup akan gagal
  /// terus (persis bug yang sama seperti alur [signIn] sebelum
  /// diperbaiki). Kalau verifikasi gagal, rollback status login
  /// supaya UI akurat dan user tahu harus tap "Hubungkan" lagi.
  Future<void> attemptSilentSignIn() async {
    await initialize();
    try {
      await _googleSignIn.attemptLightweightAuthentication();
      // authenticationEvents adalah stream terpisah — _currentUser
      // di-set oleh listener-nya (_handleAuthEvent), bukan langsung
      // dari return value di atas. Beri jeda satu event-loop supaya
      // listener sempat jalan duluan sebelum kita baca _currentUser;
      // tanpa ini ada risiko kecil verifikasi scope di bawah ke-skip
      // karena _currentUser masih null padahal event SignIn sedang
      // "dalam perjalanan".
      await Future<void>.delayed(Duration.zero);
      final account = _currentUser;
      if (account != null) {
        final authorized = await hasDriveAppFolderAccess();
        if (!authorized) {
          await _rollbackFailedSignIn();
        }
      }
    } catch (e, st) {
      AppLogger.error('[GoogleAuthService] attemptSilentSignIn() GAGAL', e, st);
      // Sama seperti _handleAuthError — kegagalan silent restore
      // bukan hal fatal, cukup dianggap "belum login".
    }
  }

  void _handleAuthEvent(GoogleSignInAuthenticationEvent event) {
    switch (event) {
      case GoogleSignInAuthenticationEventSignIn():
        _currentUser = event.user;
        _authStateController.add(_currentUser);
      case GoogleSignInAuthenticationEventSignOut():
        _currentUser = null;
        _authStateController.add(null);
    }
  }

  void _handleAuthError(Object error) {
    AppLogger.log('[GoogleAuthService] authenticationEvents error: $error '
        '(${error.runtimeType})');
    // Stream authenticationEvents melempar error kalau proses
    // autentikasi (baik lightweight maupun interaktif) gagal di luar
    // pembatalan normal user. Perlakukan sebagai "belum login" —
    // tidak fatal, UI tetap tampilkan tombol "Hubungkan".
    _currentUser = null;
    _authStateController.add(null);
  }

  /// Memicu UI pemilihan akun Google (account picker / Credential
  /// Manager sheet), lalu langsung minta otorisasi scope
  /// `drive.appdata` supaya setelah method ini selesai, app sudah
  /// siap dipakai untuk operasi Drive App Folder (Fase 4).
  ///
  /// PENTING: `_currentUser` (dan status `isSignedIn`/UI "Tersambung")
  /// baru di-set setelah OTORISASI DRIVE juga berhasil — bukan cuma
  /// setelah identitas Google berhasil dipilih. `authenticate()`
  /// memicu event `SignIn` di `authenticationEvents` duluan (identitas
  /// saja, belum tentu scope Drive-nya diberi izin); kalau step
  /// otorisasi setelahnya gagal/ditolak dan kita biarkan status itu
  /// apa adanya, Settings akan menampilkan "Tersambung: email@..."
  /// padahal `getDriveAccessToken()` akan selalu null dan backup akan
  /// gagal terus. Makanya di sini kita rollback eksplisit
  /// (`signOut()`) kalau otorisasi gagal, supaya status di UI selalu
  /// akurat: "Tersambung" HANYA kalau backup benar-benar bisa jalan.
  ///
  /// Melempar [GoogleAuthException] kalau user membatalkan atau
  /// terjadi error lain.
  Future<GoogleSignInAccount> signIn() async {
    await initialize();
    GoogleSignInAccount? account;
    try {
      account = await _googleSignIn.authenticate();
      await _authorizeDriveAppFolder(account);
      return account;
    } on GoogleSignInException catch (e, st) {
      AppLogger.error(
        '[GoogleAuthService] signIn() GoogleSignInException: '
        'code=${e.code} description=${e.description} details=${e.details}',
        null,
        st,
      );
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const GoogleAuthException('Sign-in dibatalkan.');
      }
      throw GoogleAuthException(
        'Gagal sign-in ke Google. Coba lagi.',
        cause: e,
      );
    } on GoogleAuthException {
      // Dilempar dari _authorizeDriveAppFolder(): identitas Google
      // berhasil, tapi izin scope Drive ditolak/gagal. Rollback
      // supaya UI tidak salah menampilkan "Tersambung".
      await _rollbackFailedSignIn();
      rethrow;
    } catch (e, st) {
      AppLogger.error(
        '[GoogleAuthService] signIn() error tak terduga: $e '
        '(${e.runtimeType})',
        null,
        st,
      );
      await _rollbackFailedSignIn();
      throw GoogleAuthException(
        'Gagal sign-in ke Google. Coba lagi.',
        cause: e,
      );
    }
  }

  /// Batalkan status login yang terlanjur ter-set oleh event `SignIn`
  /// dari `authenticationEvents` saat otorisasi Drive di [signIn]
  /// gagal setelah identitas berhasil dipilih. Kegagalan sign-out di
  /// sini tidak fatal — minimal `_currentUser` tetap dipaksa null di
  /// sisi lokal supaya `isSignedIn` langsung akurat walau panggilan
  /// sign-out ke plugin gagal.
  Future<void> _rollbackFailedSignIn() async {
    try {
      await _googleSignIn.signOut();
    } catch (e, st) {
      AppLogger.error('[GoogleAuthService] _rollbackFailedSignIn() GAGAL', e, st);
    } finally {
      _currentUser = null;
      _authStateController.add(null);
    }
  }

  /// Minta izin scope `drive.appdata` untuk akun yang sudah login.
  /// Dipanggil otomatis dari [signIn], tapi diekspos terpisah supaya
  /// bisa dipanggil ulang kalau otorisasi ternyata sudah dicabut user
  /// dari luar app (mis. dari halaman keamanan akun Google-nya).
  Future<void> _authorizeDriveAppFolder(GoogleSignInAccount account) async {
    try {
      final existing = await account.authorizationClient
          .authorizationForScopes(kDriveAppFolderScopes);
      if (existing != null) return;

      await account.authorizationClient.authorizeScopes(
        kDriveAppFolderScopes,
      );
    } catch (e, st) {
      AppLogger.error('[GoogleAuthService] _authorizeDriveAppFolder() GAGAL', e, st);
      throw GoogleAuthException(
        'Sign-in berhasil, tapi izin akses Drive App Folder ditolak. '
        'Backup tidak akan berfungsi sampai izin diberikan.',
        cause: e,
      );
    }
  }

  /// Cek apakah scope `drive.appdata` sudah diotorisasi untuk user
  /// yang sedang login, tanpa memicu UI. Berguna sebelum menjalankan
  /// operasi backup (Fase 4) untuk memastikan otorisasi masih valid.
  Future<bool> hasDriveAppFolderAccess() async {
    final account = _currentUser;
    if (account == null) return false;
    try {
      final authorization = await account.authorizationClient
          .authorizationForScopes(kDriveAppFolderScopes);
      return authorization != null;
    } catch (_) {
      return false;
    }
  }

  /// Access token OAuth untuk scope `drive.appdata`, dipakai
  /// [GoogleDriveBackupService] membangun HTTP client terautentikasi
  /// untuk `googleapis`. SENGAJA tidak di-cache di service ini —
  /// access token dari Google kedaluwarsa dalam 1 jam, jadi setiap
  /// operasi backup/restore harus minta token segar. Mengembalikan
  /// null kalau belum login atau otorisasi ditolak/dicabut, supaya
  /// pemanggil (bukan service ini) yang memutuskan cara menampilkan
  /// error ke user — konsisten dengan method lain di service ini yang
  /// tidak melempar exception untuk kondisi "belum siap".
  Future<String?> getDriveAccessToken() async {
    final account = _currentUser;
    if (account == null) return null;
    try {
      final authorization =
          await account.authorizationClient.authorizationForScopes(
                kDriveAppFolderScopes,
              ) ??
          await account.authorizationClient.authorizeScopes(
            kDriveAppFolderScopes,
          );
      return authorization.accessToken;
    } catch (e, st) {
      AppLogger.error('[GoogleAuthService] getDriveAccessToken() GAGAL', e, st);
      return null;
    }
  }

  Future<void> signOut() async {
    await initialize();
    await _googleSignIn.signOut();
  }

  void dispose() {
    _authStateController.close();
  }
}
