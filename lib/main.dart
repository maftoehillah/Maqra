import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/local/database.dart';
import 'data/repositories/backup_log_repository.dart';
import 'data/repositories/halaqoh_repository.dart';
import 'data/repositories/kehadiran_repository.dart';
import 'data/repositories/libur_repository.dart';
import 'data/repositories/pencatat_repository.dart';
import 'data/repositories/santri_repository.dart';
import 'data/repositories/setoran_repository.dart';
import 'data/repositories/ujian_kenaikan_repository.dart';
import 'providers/halaqoh_provider.dart';
import 'providers/kehadiran_provider.dart';
import 'providers/libur_provider.dart';
import 'providers/pencatat_provider.dart';
import 'providers/santri_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/setoran_provider.dart';
import 'providers/ujian_kenaikan_provider.dart';
import 'screens/home/home_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'services/google_auth_service.dart';
import 'services/google_drive_backup_service.dart';
import 'services/quran_mapping_service.dart';
import 'utils/app_logger.dart';
import 'utils/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  final database = AppDatabase();

  // Auto-purge Sampah: hapus permanen sungguhan (CASCADE) semua
  // halaqoh & santri yang sudah lewat masa tenggang 30 hari di Sampah.
  // Dijalankan sekali tiap app start, SEBELUM runApp — supaya halaman
  // Sampah dan badge jumlah item selalu menampilkan state yang sudah
  // bersih dari item kedaluwarsa sejak frame pertama, bukan menunggu
  // refresh berikutnya.
  //
  // Urutan penting: HalaqohRepository dulu, baru SantriRepository.
  // Halaqoh kedaluwarsa yang di-purge duluan otomatis ikut menghapus
  // (CASCADE) santri di dalamnya yang juga kedaluwarsa dalam paket yang
  // sama, jadi SantriRepository.purgeSampahKedaluwarsa (yang hanya
  // menangani santri independen) tidak perlu kerja dua kali untuk
  // baris yang sama.
  //
  // PENGAMAN KRITIS: kedua purge ini dipanggil SEBELUM runApp(), jadi
  // exception apa pun yang lolos dari sini akan membuat APLIKASI GAGAL
  // START SAMA SEKALI, permanen, di setiap cold start berikutnya —
  // tidak ada layar error, tidak ada jalur recovery dari UI (app tidak
  // pernah sampai runApp). HalaqohRepository.purgeSampahKedaluwarsa
  // sendiri sudah membungkus tiap item dengan try/catch (lihat
  // catatan lengkap di sana), tapi try/catch di sini adalah lapis
  // pengaman KEDUA untuk jenis kegagalan lain yang belum
  // teridentifikasi (mis. I/O error, database locked) — startup app
  // TIDAK BOLEH pernah bergantung pada auto-purge berhasil sempurna.
  final halaqohRepository = HalaqohRepository(database);
  final santriRepository = SantriRepository(database);
  try {
    await halaqohRepository.purgeSampahKedaluwarsa();
    await santriRepository.purgeSampahKedaluwarsa();
  } catch (e) {
    AppLogger.log('Auto-purge Sampah gagal saat startup, dilewati: $e');
  }

  // Muat dataset pemetaan surah/ayat/juz/halaman SEKALI di startup,
  // sebelum runApp — lihat QuranMappingService untuk alasan lengkap.
  // ~187KB, parse instan (<50ms di device kelas bawah), jadi aman
  // dijadikan blocking await di sini alih-alih lazy-load yang
  // menambah kompleksitas (loading state) di tiap widget pemakainya
  // demi manfaat yang tidak sepadan.
  final quranMappingService = QuranMappingService();
  await quranMappingService.init();

  runApp(
    MyApp(
      database: database,
      halaqohRepository: halaqohRepository,
      santriRepository: santriRepository,
      preferences: preferences,
      quranMappingService: quranMappingService,
      ownsDatabase: true,
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({
    required this.database,
    required this.preferences,
    this.ownsDatabase = false,
    this.halaqohRepository,
    this.santriRepository,
    this.quranMappingService,
    super.key,
  });

  final AppDatabase database;
  final SharedPreferences preferences;
  final bool ownsDatabase;

  // Nullable + fallback di build(): constructor lama (dipakai test
  // widget yang sudah ada) tidak selalu menyediakan dua field ini,
  // jadi tetap dibuat baru di build() kalau tidak diberikan —
  // repository ini stateless (cuma bungkus AppDatabase), jadi aman
  // dibuat ulang.
  final HalaqohRepository? halaqohRepository;
  final SantriRepository? santriRepository;

  // Nullable dengan alasan SAMA seperti dua field di atas, TAPI beda
  // konsekuensi: instance fallback di build() TIDAK di-init (lihat
  // QuranMappingService.init) karena constructor widget bukan tempat
  // yang tepat untuk async work. Widget test yang tidak menyediakan
  // ini otomatis dapat service dengan isReady == false — semua method
  // lookup mengembalikan null/kosong dengan aman (lihat catatan
  // kontrak "belum isReady" di tiap method QuranMappingService),
  // BUKAN throw — jadi test yang tidak peduli fitur mapping ini tetap
  // jalan tanpa perlu di-setup ulang satu per satu.
  final QuranMappingService? quranMappingService;

  @override
  Widget build(BuildContext context) {
    final hasUstadzName =
        (preferences.getString(SettingsProvider.ustadzNameKey) ?? '')
            .trim()
            .isNotEmpty;

    return MultiProvider(
      providers: [
        Provider<AppDatabase>(
          create: (_) => database,
          dispose: (_, db) {
            if (ownsDatabase) db.close();
          },
        ),
        Provider<SharedPreferences>.value(value: preferences),
        Provider(
          create: (_) => halaqohRepository ?? HalaqohRepository(database),
        ),
        Provider(
          create: (_) => santriRepository ?? SantriRepository(database),
        ),
        Provider(create: (_) => PencatatRepository(database)),
        Provider(create: (_) => SetoranRepository(database)),
        Provider(create: (_) => BackupLogRepository(database)),
        Provider(create: (_) => KehadiranRepository(database)),
        Provider(create: (_) => UjianKenaikanRepository(database)),
        Provider(create: (_) => LiburRepository(database)),
        Provider<GoogleAuthService>(
          create: (_) => GoogleAuthService(),
          dispose: (_, service) => service.dispose(),
        ),
        Provider<GoogleDriveBackupService>(
          create: (context) => GoogleDriveBackupService(
            database: database,
            googleAuthService: context.read<GoogleAuthService>(),
          ),
        ),
        Provider<QuranMappingService>(
          create: (_) => quranMappingService ?? QuranMappingService(),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              HalaqohProvider(context.read<HalaqohRepository>()),
        ),
        ChangeNotifierProvider(
          create: (context) => SantriProvider(context.read<SantriRepository>()),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              KehadiranProvider(context.read<KehadiranRepository>()),
        ),
        ChangeNotifierProvider(
          create: (context) => UjianKenaikanProvider(
            context.read<UjianKenaikanRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => LiburProvider(context.read<LiburRepository>()),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              PencatatProvider(context.read<PencatatRepository>()),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              SetoranProvider(context.read<SetoranRepository>()),
        ),
        ChangeNotifierProvider(
          create: (context) => SettingsProvider(
            preferences,
            context.read<BackupLogRepository>(),
            context.read<GoogleAuthService>(),
            context.read<GoogleDriveBackupService>(),
          ),
        ),
      ],
      child: MaterialApp(
        title: 'Maqra',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        // Bahasa Indonesia untuk widget bawaan Flutter — terutama
        // kalender showDatePicker (lihat FormSetoranScreen,
        // KelolaLiburScreen, dll) yang tanpa ini defaultnya tampil
        // dalam bahasa Inggris ("January", "Mon Tue Wed"...) meskipun
        // seluruh teks UI kustom app sudah bahasa Indonesia.
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('id')],
        locale: const Locale('id'),
        home: hasUstadzName ? const HomeScreen() : const OnboardingScreen(),
      ),
    );
  }
}
