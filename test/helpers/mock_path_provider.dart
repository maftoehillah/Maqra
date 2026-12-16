import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Mock MethodChannel `path_provider` supaya `getApplicationDocumentsDirectory()`
/// bisa dipanggil di test tanpa platform asli — mengarahkannya ke direktori
/// temp lokal yang sungguhan (bukan sekadar stub kosong), supaya kode yang
/// betulan menulis/membaca file (mis. [PhotoStorageHelper] dipanggil tanpa
/// `baseDir` eksplisit lewat repository) tetap berfungsi dengan file system
/// nyata selama test berjalan.
///
/// WAJIB dipanggil di `setUpAll` (bukan `setUp`) — cukup sekali per file test,
/// dan cukup panggil `TestWidgetsFlutterBinding.ensureInitialized()` sekali di
/// awal `main()`.
///
/// Direktori temp dibuat via [Directory.systemTemp] dan TIDAK otomatis
/// dibersihkan oleh helper ini — kalau test peduli isi filesystem-nya,
/// bersihkan sendiri lewat `tearDown`/`tearDownAll`.
Future<Directory> mockPathProvider() async {
  final tempDir = await Directory.systemTemp.createTemp(
    'maqra_test_docs_',
  );

  const channel = MethodChannel('plugins.flutter.io/path_provider');
  TestWidgetsFlutterBinding.ensureInitialized()
      .defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
    switch (methodCall.method) {
      case 'getApplicationDocumentsDirectory':
      case 'getApplicationSupportDirectory':
        return tempDir.path;
      default:
        return null;
    }
  });

  return tempDir;
}
