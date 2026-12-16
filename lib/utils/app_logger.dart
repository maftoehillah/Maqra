import 'package:flutter/foundation.dart';

/// Wrapper log internal Maqra — pengganti `debugPrint`/`print` langsung.
///
/// Kenapa ini perlu (bukan cuma pakai `debugPrint` polos): `debugPrint`
/// TIDAK otomatis di-strip Dart compiler di build release — namanya
/// mengandung "debug" tapi itu cuma penamaan, isinya tetap jalan dan
/// tampil di logcat release APK/AAB kecuali dibungkus pengecekan
/// `kReleaseMode` secara eksplisit seperti di sini. Yang BENAR-BENAR
/// otomatis di-strip Dart di release hanya `assert(...)`.
///
/// [kReleaseMode] adalah konstanta compile-time dari
/// `package:flutter/foundation.dart` — karena `if (kReleaseMode) return;`
/// ini bisa dievaluasi saat compile time, R8/Dart AOT compiler akan
/// men-tree-shake seluruh isi method ini di build release, bukan cuma
/// skip saat runtime. Jadi selain tidak tampil di logcat, string log itu
/// sendiri (yang kadang berisi detail teknis internal) tidak ikut
/// masuk ke binary release sama sekali.
class AppLogger {
  const AppLogger._();

  /// Log biasa — dipakai untuk debugPrint(...) yang selama ini tersebar
  /// di service/repository (mis. GoogleDriveBackupService).
  static void log(String message) {
    if (kReleaseMode) return;
    debugPrint(message);
  }

  /// Log error + stack trace opsional — dipakai di blok catch yang
  /// selama ini menulis dua baris debugPrint terpisah (pesan error lalu
  /// stacktrace).
  static void error(String message, [Object? error, StackTrace? st]) {
    if (kReleaseMode) return;
    debugPrint(message);
    if (error != null) debugPrint('  -> $error');
    if (st != null) debugPrint('  -> $st');
  }
}
