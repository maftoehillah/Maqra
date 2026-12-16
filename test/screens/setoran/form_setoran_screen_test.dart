import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:maqra/data/local/database.dart';
import 'package:maqra/data/repositories/backup_log_repository.dart';
import 'package:maqra/data/repositories/halaqoh_repository.dart';
import 'package:maqra/data/repositories/kehadiran_repository.dart';
import 'package:maqra/data/repositories/pencatat_repository.dart';
import 'package:maqra/data/repositories/santri_repository.dart';
import 'package:maqra/data/repositories/setoran_repository.dart';
import 'package:maqra/providers/kehadiran_provider.dart';
import 'package:maqra/providers/pencatat_provider.dart';
import 'package:maqra/providers/settings_provider.dart';
import 'package:maqra/providers/setoran_provider.dart';
import 'package:maqra/screens/setoran/form_setoran_screen.dart';
import 'package:maqra/services/google_auth_service.dart';
import 'package:maqra/services/google_drive_backup_service.dart';
import 'package:maqra/services/quran_mapping_service.dart';

import '../../helpers/test_database.dart';

/// [GoogleAuthService] palsu — HANYA untuk widget test ini, supaya
/// [SettingsProvider] bisa dibuat tanpa menyentuh `google_sign_in`
/// method channel sungguhan (yang tidak tersedia di lingkungan test
/// dan akan melempar `MissingPluginException` kalau dipanggil).
/// `initialize()`/`attemptSilentSignIn()` di-override jadi no-op murni
/// — SettingsProvider.new memanggil `attemptSilentSignIn()`
/// (dibungkus `unawaited`) di constructor-nya, jadi override ini WAJIB
/// ada supaya tidak ada exception async tak tertangani yang membuat
/// test ini gagal karena alasan yang tidak berhubungan sama sekali
/// dengan yang sedang diuji (toggle Penuh/Sebagian).
class _FakeGoogleAuthService extends GoogleAuthService {
  _FakeGoogleAuthService() : super(googleSignIn: GoogleSignIn.instance);

  @override
  Future<void> initialize() async {}

  @override
  Future<void> attemptSilentSignIn() async {}
}

/// Test [FormSetoranScreen], fokus pada toggle Cakupan Halaman
/// (Penuh/Sebagian) yang relevan untuk satuan Halaman pada KEDUA
/// cakupan (Surah maupun Juz) — lihat catatan desain lengkap di
/// `_buildFieldHalaman` & `_buildQuranMappingPreview`.
///
/// DIPERBARUI (kembali) ke 2 toggle INDEPENDEN — Cakupan (Surah/Juz)
/// dan Satuan (Ayat/Halaman), lihat `_buildCakupanToggle`/
/// `_buildTipeInputToggle` di form_setoran_screen.dart — menggantikan
/// toggle gabungan "Mode Input" (Cepat/Presisi) yang sempat ada
/// sebelumnya. Alasan pembalikan: toggle gabungan mengunci Surah
/// selalu berpasangan dengan Ayat dan Juz selalu dengan Halaman,
/// sehingga 2 dari 4 kombinasi valid (Juz+Ayat, Surah+Halaman) tidak
/// bisa dipilih guru sama sekali walau skema/repository sudah
/// mendukungnya sejak awal — dianggap terlalu membatasi/rumit
/// dibanding manfaat penyederhanaannya. Perilaku yang diuji sekarang:
/// 1. Toggle Penuh/Sebagian muncul untuk satuan Halaman pada KEDUA
///    cakupan (Surah maupun Juz), tidak muncul untuk satuan Ayat.
/// 2. Field Halaman ter-disable saat Penuh dipilih.
/// 3. Preview batas otomatis muncul saat Penuh + Juz/Surah valid
///    diketik (untuk kedua cakupan).
/// 4. `_penuh` ter-reset ke false begitu pindah ke satuan Ayat, TIDAK
///    ter-reset saat cakupan (Surah/Juz) berpindah sendirian (karena
///    Penuh/Sebagian tetap relevan di kedua cakupan selama satuannya
///    masih Halaman — beda dari perilaku toggle gabungan sebelumnya).
///
/// QuranMappingService di-`init()` sungguhan dari asset (bukan fake)
/// — sama seperti pola `quran_mapping_service_test.dart`, karena
/// `testWidgets` sudah menyediakan `rootBundle` yang terisi. Ini WAJIB
/// untuk skenario preview batas: `_buildQuranMappingPreview` membaca
/// `context.watch<QuranMappingService>().isReady` dan memanggil
/// `juzRangeBoundary`/`surahRangeBoundary` sungguhan untuk menghitung
/// teks preview.
void main() {
  late AppDatabase db;
  late QuranMappingService mapping;
  late SantriData santri;
  late String halaqohNama;

  setUpAll(() async {
    mapping = QuranMappingService();
    await mapping.init();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();

    db = createTestDatabase();

    final halaqohRepo = HalaqohRepository(db);
    final santriRepo = SantriRepository(db);

    // buatHalaqohBaru sudah otomatis membuat 1 pencatat "utama" —
    // tidak perlu tambahPencatat terpisah (lihat catatan
    // HalaqohRepository.buatHalaqohBaru).
    final halaqoh = await halaqohRepo.buatHalaqohBaru(
      namaHalaqoh: 'Halaqoh Ar-Rahman',
      namaPencatatUtama: 'Ustadz Ahmad',
    );
    halaqohNama = halaqoh.nama;

    santri = await santriRepo.tambahSantri(
      halaqohId: halaqoh.id,
      nama: 'Ahmad Fauzan',
    );

    // SettingsProvider butuh 4 dependency ini di constructor-nya (lihat
    // main.dart untuk pola wiring yang sama) — GoogleAuthService
    // sengaja pakai fake di atas, sisanya aman pakai instance
    // sungguhan karena tidak pernah benar-benar dipanggil oleh test
    // ini (form hanya MEMBACA tipeInputSetoranTerakhir/
    // cakupanSetoranTerakhir dari SettingsProvider, tidak menyentuh
    // path backup Google Drive sama sekali).
    _settingsProviderFactory = () {
      final fakeAuth = _FakeGoogleAuthService();
      return SettingsProvider(
        preferences,
        BackupLogRepository(db),
        fakeAuth,
        GoogleDriveBackupService(database: db, googleAuthService: fakeAuth),
      );
    };
  });

  tearDown(() async {
    // Widget tree sudah di-unmount + di-pump oleh selesaikanForm()
    // yang dipanggil manual di baris terakhir setiap test (lihat
    // catatan lengkap di definisi selesaikanForm di bawah) — jadi
    // db.close() di sini aman, tidak akan lagi meninggalkan Timer
    // pending dari drift.
    await db.close();
  });

  Future<void> pumpForm(WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<QuranMappingService>.value(value: mapping),
          ChangeNotifierProvider(
            create: (_) => PencatatProvider(PencatatRepository(db)),
          ),
          ChangeNotifierProvider(
            create: (_) => SetoranProvider(SetoranRepository(db)),
          ),
          ChangeNotifierProvider(
            create: (_) => KehadiranProvider(KehadiranRepository(db)),
          ),
          ChangeNotifierProvider(create: (_) => _settingsProviderFactory()),
        ],
        child: MaterialApp(
          home: FormSetoranScreen(santri: santri, halaqohNama: halaqohNama),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // FormSetoranScreen punya StreamBuilder (_buildDicatatOlehDropdown)
  // yang subscribe ke stream drift (PencatatProvider.streamByHalaqoh).
  // drift menjadwalkan Timer(Duration.zero, ...) saat stream itu
  // di-cancel (StreamQueryStore.markAsClosed), dipicu saat
  // StreamBuilder dispose bersama widget tree.
  //
  // testWidgets() SENDIRI yang meng-unmount widget tree begitu body
  // test selesai (BUKAN tearDown/addTearDown — keduanya baru jalan
  // SETELAH testWidgets menyelesaikan _verifyInvariants-nya sendiri,
  // jadi addTearDown TERLALU TERLAMBAT untuk masalah ini, itu sebabnya
  // percobaan fix sebelumnya via addTearDown masih gagal dengan error
  // yang sama persis). Satu-satunya tempat yang tepat waktu adalah DI
  // DALAM body test itu sendiri, sebelum ia return — panggil helper
  // ini di baris TERAKHIR setiap test yang memakai pumpForm().
  //
  // flutter_test menjalankan test di dalam FakeAsync — Timer (walau
  // Duration.zero) hanya benar-benar dieksekusi kalau fake clock
  // di-maju-kan lewat pump(duration); pump() TANPA argumen (Duration.
  // zero) tidak cukup. Unmount dulu (ganti widget kosong) supaya
  // StreamBuilder.dispose() terpicu SEKARANG (bukan menunggu unmount
  // otomatis di akhir testWidgets), baru pump dengan durasi eksplisit
  // supaya Timer yang dijadwalkan benar-benar tuntas sebelum test ini
  // return.
  Future<void> selesaikanForm(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  /// Toggle field Halaman yang cocok di kedua cakupan (Surah/Juz) —
  /// hint teks-nya sama persis ("contoh: 1 atau 1 - 4") terlepas dari
  /// cakupan yang aktif, jadi predicate ini re-usable untuk keduanya.
  Finder findFieldHalamanAktif() => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.hintText == 'contoh: 1 atau 1 - 4',
  );

  /// Label "Halaman" milik toggle Penuh/Sebagian di [_buildFieldHalaman]
  /// — BUKAN find.text('Halaman') polos, karena literal text itu juga
  /// dipakai sebagai salah satu opsi toggle Satuan (Ayat/Halaman) di
  /// [_buildTipeInputToggle] dan keduanya sama-sama tampil di layar
  /// saat satuan aktif = Halaman (menyebabkan findsOneWidget gagal
  /// karena ambigu, dua match). Dibedakan lewat fontSize: 13 (label
  /// field, lihat _buildFieldHalaman) vs fontSize: 12 (opsi
  /// _SegmentedToggle, lihat _SegmentedToggle.build).
  Finder findLabelToggleHalaman() => find.byWidgetPredicate(
    (w) =>
        w is Text &&
        w.data == 'Halaman' &&
        w.style?.fontSize == 13,
  );

  /// Opsi toggle _SegmentedToggle (Cakupan: Surah/Juz, Satuan:
  /// Ayat/Halaman) — BUKAN find.text(text) polos. Setiap opsi toggle
  /// berbagi literal text yang sama dengan label field di bawahnya
  /// (mis. opsi "Ayat" di toggle Satuan vs label field "Ayat" dari
  /// _buildFieldAyat; opsi "Juz"/"Surah" di toggle Cakupan vs label
  /// field _buildFieldJuz/_buildFieldSurah) — begitu field yang
  /// berkorespondensi tampil di layar, find.text(text) polos jadi
  /// ambigu (findsNWidgets(2)) dan bikin ensureVisible/tap meleset key
  /// element. Dibedakan lewat fontSize: 12, unik untuk opsi
  /// _SegmentedToggle (lihat _SegmentedToggle.build) — label field
  /// selalu fontSize: 13 (lihat _FieldLabel/_buildFieldHalaman).
  Finder findToggleOption(String text) => find.byWidgetPredicate(
    (w) => w is Text && w.data == text && w.style?.fontSize == 12,
  );

  /// Header collapsible "Format Setoran" (di dalam
  /// _CollapsibleFormatSection) — BUKAN find.text('Format Setoran')
  /// polos, karena literal text yang sama juga dipakai oleh
  /// _FormSectionTitle('Format Setoran') (judul section besar yang
  /// membungkus Jenis Setoran + _CollapsibleFormatSection, lihat
  /// pemanggilannya di build()), dan keduanya sama-sama tampil
  /// bersamaan. Dibedakan lewat fontSize: 13 (header collapsible,
  /// lihat _CollapsibleFormatSectionState.build) vs fontSize: 12
  /// (_FormSectionTitle.build).
  Finder findHeaderFormatSetoran() => find.byWidgetPredicate(
    (w) => w is Text && w.data == 'Format Setoran' && w.style?.fontSize == 13,
  );

  /// Buka section collapsible "Format Setoran" (lihat
  /// _CollapsibleFormatSection, _expanded: false secara default setiap
  /// form dibuka — SENGAJA tidak dibaca dari SettingsProvider) — WAJIB
  /// dipanggil sebelum berinteraksi dengan toggle Cakupan
  /// (_buildCakupanToggle) atau Satuan (_buildTipeInputToggle), karena
  /// keduanya hanya benar-benar ada di widget tree (bukan cuma
  /// tersembunyi visual) setelah section ini dibuka — child
  /// AnimatedSize-nya adalah SizedBox kosong saat collapsed. Toggle
  /// Penuh/Sebagian (_buildFieldHalaman) TIDAK terpengaruh section ini
  /// — dia dirender terpisah di luar _CollapsibleFormatSection, jadi
  /// tidak perlu expand untuk mengaksesnya.
  Future<void> expandFormatSection(WidgetTester tester) async {
    await tester.ensureVisible(findHeaderFormatSetoran());
    await tester.pumpAndSettle();
    await tester.tap(findHeaderFormatSetoran());
    await tester.pumpAndSettle();
  }



  group('Toggle Penuh/Sebagian — visibilitas', () {
    testWidgets(
      'toggle Penuh/Sebagian TIDAK muncul saat Satuan = Ayat',
      (tester) async {
        await pumpForm(tester);

        // Default late-init: _cakupan = juz, _tipeInput = perHalaman
        // (lihat SettingsProvider.cakupanSetoranTerakhir/
        // tipeInputSetoranTerakhir, default kalau belum pernah
        // disimpan) — pindah ke Satuan "Ayat" dulu supaya toggle
        // Penuh/Sebagian (yang hanya relevan untuk Halaman) dipastikan
        // tidak tampil, terlepas dari cakupan mana pun yang aktif.
        // Toggle Satuan ada di dalam section "Format Setoran" (default
        // collapsed) — buka dulu.
        await expandFormatSection(tester);
        await tester.ensureVisible(findToggleOption('Ayat'));
        await tester.pumpAndSettle();
        await tester.tap(findToggleOption('Ayat'));
        await tester.pumpAndSettle();

        expect(findLabelToggleHalaman(), findsNothing);
        expect(find.text('Sebagian'), findsNothing);
        expect(find.text('Penuh'), findsNothing);

        await selesaikanForm(tester);
      },
    );

    testWidgets(
      'toggle Penuh/Sebagian MUNCUL untuk Surah+Halaman',
      (tester) async {
        await pumpForm(tester);

        // Default awal sekarang Juz+Halaman (lihat
        // SettingsProvider.cakupanSetoranTerakhir) — pindah ke Surah
        // dulu supaya test ini benar-benar menguji cakupan Surah, bukan
        // kebetulan Juz yang sama-sama satuan Halaman.
        await expandFormatSection(tester);
        await tester.ensureVisible(findToggleOption('Surah'));
        await tester.pumpAndSettle();
        await tester.tap(findToggleOption('Surah'));
        await tester.pumpAndSettle();

        // Cakupan Surah, satuan Halaman — toggle Penuh/Sebagian relevan
        // untuk satuan Halaman pada KEDUA cakupan (digeneralisasi dari
        // sebelumnya yang khusus Juz), jadi harus tampil.
        expect(findLabelToggleHalaman(), findsOneWidget);
        expect(find.text('Sebagian'), findsOneWidget);
        expect(find.text('Penuh'), findsOneWidget);

        await selesaikanForm(tester);
      },
    );

    testWidgets(
      'toggle Penuh/Sebagian MUNCUL untuk Juz+Halaman',
      (tester) async {
        await pumpForm(tester);

        // Toggle Cakupan ada di dalam section "Format Setoran" (default
        // collapsed) — buka dulu. Cakupan Juz + satuan Halaman sudah
        // jadi default awal sekarang (lihat SettingsProvider.
        // cakupanSetoranTerakhir), tapi tetap toggle eksplisit di sini
        // supaya test ini tidak diam-diam bergantung pada default yang
        // bisa berubah lagi di masa depan.
        await expandFormatSection(tester);

        // Pindah Cakupan ke Juz — Satuan tetap default Halaman.
        await tester.ensureVisible(findToggleOption('Juz'));
        await tester.pumpAndSettle();
        await tester.tap(findToggleOption('Juz'));
        await tester.pumpAndSettle();

        expect(findLabelToggleHalaman(), findsOneWidget);
        expect(find.text('Sebagian'), findsOneWidget);
        expect(find.text('Penuh'), findsOneWidget);

        await selesaikanForm(tester);
      },
    );

    testWidgets(
      'toggle Penuh/Sebagian TIDAK muncul untuk Juz+Ayat',
      (tester) async {
        await pumpForm(tester);

        // Toggle Cakupan/Satuan ada di dalam section "Format Setoran"
        // (default collapsed) — buka dulu.
        await expandFormatSection(tester);

        // Pindah Cakupan ke Juz DAN Satuan ke Ayat — dua toggle
        // independen, keduanya harus bisa diubah terpisah.
        await tester.ensureVisible(findToggleOption('Juz'));
        await tester.pumpAndSettle();
        await tester.tap(findToggleOption('Juz'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(findToggleOption('Ayat'));
        await tester.pumpAndSettle();
        await tester.tap(findToggleOption('Ayat'));
        await tester.pumpAndSettle();

        expect(findLabelToggleHalaman(), findsNothing);
        expect(find.text('Sebagian'), findsNothing);
        expect(find.text('Penuh'), findsNothing);

        await selesaikanForm(tester);
      },
    );
  });

  testWidgets('field Halaman ter-disable saat Penuh dipilih', (tester) async {
    await pumpForm(tester);

    // Default awal sekarang Juz+Halaman (lihat SettingsProvider.
    // cakupanSetoranTerakhir) — pindah ke Surah dulu supaya test ini
    // benar-benar menguji cakupan Surah ("Otomatis dari batas Surah"),
    // bukan default yang sekarang sudah berubah.
    await expandFormatSection(tester);
    await tester.ensureVisible(findToggleOption('Surah'));
    await tester.pumpAndSettle();
    await tester.tap(findToggleOption('Surah'));
    await tester.pumpAndSettle();

    // Sebelum tap "Penuh": field Halaman (hint "contoh: 1 atau 1 - 4")
    // masih enabled. TextFormField sendiri TIDAK punya getter public
    // `decoration`/`enabled` (itu detail internal FormField) — yang
    // benar-benar dirender & punya properti ini adalah TextField di
    // dalamnya, jadi predicate harus mengecek TextField, bukan
    // TextFormField. Di cakupan Surah, field Surah (autocomplete)
    // TIDAK memakai hint yang sama, jadi predicate ini unik milik
    // field Halaman di sini (beda dari cakupan Juz yang field Juz-nya
    // kebetulan pakai hint sama — lihat catatan test lain kalau ada).
    final halamanFieldSebelum = tester.widget<TextField>(
      findFieldHalamanAktif(),
    );
    expect(halamanFieldSebelum.enabled, isTrue);

    // Toggle "Penuh" bisa ter-scroll keluar viewport ListView setelah
    // beberapa AnimatedSwitcher berganti isi — ensureVisible dulu
    // supaya tap tidak meleset (dibanding cuma tester.tap polos yang
    // menghitung offset dari posisi widget SAAT INI walau posisi itu
    // ada di luar batas viewport yang ter-render).
    await tester.ensureVisible(find.text('Penuh'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Penuh'));
    await tester.pumpAndSettle();

    // Setelah Penuh: hint berubah jadi "Otomatis dari batas Surah" DAN
    // field itu sendiri (enabled: !_penuh di source) harus false — dua
    // assert ini bersama membuktikan field benar-benar ter-disable,
    // bukan cuma hint-nya yang berubah.
    expect(find.text('Otomatis dari batas Surah'), findsOneWidget);
    final halamanFieldSesudah = tester.widget<TextField>(
      find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText == 'Otomatis dari batas Surah',
      ),
    );
    expect(halamanFieldSesudah.enabled, isFalse);

    await selesaikanForm(tester);
  });

  testWidgets(
    'preview batas otomatis muncul saat Penuh + Juz valid (cakupan Juz)',
    (tester) async {
      await pumpForm(tester);

      // Toggle Cakupan ada di dalam section "Format Setoran" (default
      // collapsed) — buka dulu.
      await expandFormatSection(tester);

      // Pindah Cakupan ke Juz dulu — Satuan tetap default Halaman.
      await tester.ensureVisible(findToggleOption('Juz'));
      await tester.pumpAndSettle();
      await tester.tap(findToggleOption('Juz'));
      await tester.pumpAndSettle();

      // Sebelum juz diketik: belum ada preview.
      expect(find.textContaining('otomatis'), findsNothing);

      await tester.ensureVisible(find.text('Penuh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Penuh'));
      await tester.pumpAndSettle();

      // Setelah Penuh, field Halaman hint-nya berubah jadi "Otomatis
      // dari batas Juz" — jadi hint "contoh: 1 atau 1 - 4" di titik
      // ini SATU-SATUNYA milik field Juz, aman dicari langsung tanpa
      // ambigu dengan field Halaman.
      final juzField = findFieldHalamanAktif();
      // findFieldHalamanAktif tidak lagi cocok field Halaman (sudah
      // disable+hint beda), tapi field Juz tetap pakai hint yang sama
      // — nama variabel di sini merujuk field Juz, bukan Halaman.
      expect(juzField, findsOneWidget);

      await tester.enterText(juzField, '1');
      await tester.pumpAndSettle();

      // Juz 1 mushaf Madinah 604 halaman = halaman 1-21 (lihat catatan
      // fakta di quran_mapping_service_test.dart).
      expect(find.textContaining('Hal. 1-21'), findsOneWidget);
      expect(find.textContaining('otomatis'), findsOneWidget);

      await selesaikanForm(tester);
    },
  );

  testWidgets(
    'preview batas otomatis muncul saat Penuh + Surah valid (cakupan '
    'Surah)',
    (tester) async {
      await pumpForm(tester);

      // Default awal sekarang Juz+Halaman (lihat SettingsProvider.
      // cakupanSetoranTerakhir) — pindah ke Surah dulu.
      await expandFormatSection(tester);
      await tester.ensureVisible(findToggleOption('Surah'));
      await tester.pumpAndSettle();
      await tester.tap(findToggleOption('Surah'));
      await tester.pumpAndSettle();

      expect(find.textContaining('otomatis'), findsNothing);

      await tester.ensureVisible(find.text('Penuh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Penuh'));
      await tester.pumpAndSettle();

      // Field Surah pakai autocomplete (_SurahAutocompleteField), yang
      // fieldViewBuilder-nya set hint literal "contoh: Al-Baqarah" —
      // dicari lewat hint itu, bukan lewat "TextField enabled generik",
      // karena field Catatan Tambahan (_buildCatatanField) juga selalu
      // enabled dan ikut ke-match kalau predicate-nya cuma "enabled".
      final surahField = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == 'contoh: Al-Baqarah',
      );
      expect(surahField, findsOneWidget);

      await tester.enterText(surahField, 'Al-Fatihah');
      await tester.pumpAndSettle();

      // Al-Fatihah = surah pertama mushaf, SELALU mulai di halaman 1
      // (lihat catatan fakta yang sama di quran_mapping_service_test.dart
      // grup surahBoundary).
      expect(find.textContaining('Hal. 1-'), findsOneWidget);
      expect(find.textContaining('otomatis'), findsOneWidget);

      await selesaikanForm(tester);
    },
  );

  group('preview batas otomatis — rentang wrap-around mushaf', () {
    // Ketiga test di grup ini menutup celah bug yang sama:
    // _buildQuranMappingPreview sebelumnya memanggil
    // juzRangeBoundary/surahRangeBoundary/surahAyatDariRentangHalaman
    // langsung dengan (dari, sampai) mentah, yang menolak/null-safe
    // diam untuk rentang menurun (mis. Juz "30 - 1", Surah "An-Naba -
    // Al-Baqarah") — preview kosong walau SetoranRepository.catatSetoran
    // MENERIMA rentang itu (dipecah 2 baris lewat MushafConstants.
    // splitJuzWrap/splitSurahWrap/splitHalamanWrap). Sekarang preview
    // ikut memecah dulu, jadi pencatat lihat kedua segmen SEBELUM
    // menekan Simpan, bukan setelah gagal atau tersimpan tanpa sadar.
    testWidgets(
      'preview 2 segmen muncul saat Penuh + Juz wrap "30 - 1" (cakupan Juz)',
      (tester) async {
        await pumpForm(tester);

        await expandFormatSection(tester);
        await tester.ensureVisible(findToggleOption('Juz'));
        await tester.pumpAndSettle();
        await tester.tap(findToggleOption('Juz'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Penuh'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Penuh'));
        await tester.pumpAndSettle();

        final juzField = findFieldHalamanAktif();
        expect(juzField, findsOneWidget);

        await tester.enterText(juzField, '30 - 1');
        await tester.pumpAndSettle();

        // Juz 30 = Hal. 582-604, Juz 1 = Hal. 1-21 (mushaf Madinah 604
        // halaman) — dua segmen menaik terpisah, BUKAN satu preview
        // kosong seperti sebelum perbaikan.
        expect(find.textContaining('Juz 30 · Hal. 582-604'), findsOneWidget);
        expect(find.textContaining('Juz 1 · Hal. 1-21'), findsOneWidget);
        expect(find.textContaining('lalu'), findsOneWidget);

        await selesaikanForm(tester);
      },
    );

    testWidgets(
      'preview 2 segmen muncul saat Penuh + Surah wrap "An-Naba - '
      'Al-Baqarah" (cakupan Surah)',
      (tester) async {
        await pumpForm(tester);

        // Default awal sekarang Juz+Halaman (lihat SettingsProvider.
        // cakupanSetoranTerakhir) — pindah ke Surah dulu.
        await expandFormatSection(tester);
        await tester.ensureVisible(findToggleOption('Surah'));
        await tester.pumpAndSettle();
        await tester.tap(findToggleOption('Surah'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Penuh'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Penuh'));
        await tester.pumpAndSettle();

        final surahField = find.byWidgetPredicate(
          (w) =>
              w is TextField && w.decoration?.hintText == 'contoh: Al-Baqarah',
        );
        expect(surahField, findsOneWidget);

        await tester.enterText(surahField, 'An-Naba - Al-Baqarah');
        await tester.pumpAndSettle();

        // An-Naba (surah 78, awal Juz 30) mulai di Hal. 582; Al-Baqarah
        // (surah 2) berakhir sebelum Juz 3 mulai. Cukup pastikan DUA
        // segmen batas muncul (bukan satu preview kosong).
        expect(find.textContaining('Hal. 582-'), findsOneWidget);
        expect(find.textContaining('lalu'), findsOneWidget);

        await selesaikanForm(tester);
      },
    );

    testWidgets(
      'preview 2 segmen muncul saat Sebagian + Halaman wrap "600 - 10" '
      '(cakupan Juz)',
      (tester) async {
        await pumpForm(tester);

        await expandFormatSection(tester);
        await tester.ensureVisible(findToggleOption('Juz'));
        await tester.pumpAndSettle();
        await tester.tap(findToggleOption('Juz'));
        await tester.pumpAndSettle();

        // Cakupan Juz + satuan Halaman/Sebagian: field Juz DAN field
        // Halaman sama-sama pakai hint generik "contoh: 1 atau 1 - 4"
        // pada state ini (beda dari kasus Penuh di atas, yang membuat
        // field Halaman disable+hint berubah sehingga hint itu jadi
        // unik milik field Juz) — findFieldHalamanAktif() sengaja
        // findsNWidgets(2) di sini. Field Juz dirender LEBIH DULU
        // (_buildFieldJuz sebelum _buildFieldHalaman, lihat urutan di
        // build()), jadi indeks 1 = field Halaman.
        final halamanFieldKandidat = findFieldHalamanAktif();
        expect(halamanFieldKandidat, findsNWidgets(2));
        final halamanField = halamanFieldKandidat.at(1);

        await tester.enterText(halamanField, '600 - 10');
        await tester.pumpAndSettle();

        // Hal. 600 ada di dalam An-Naba..An-Nas (Juz 30); Hal. 10 ada
        // di dalam Al-Baqarah (Juz 1) — dua segmen surah/juz terpisah
        // digabung "; lalu", BUKAN preview kosong (yang terjadi sebelum
        // perbaikan karena surahAyatDariRentangHalaman null-safe diam
        // untuk halamanSampai < halamanDari).
        expect(find.textContaining('lalu'), findsOneWidget);
        expect(find.textContaining('Juz 30'), findsOneWidget);
        expect(find.textContaining('Juz 1'), findsOneWidget);

        await selesaikanForm(tester);
      },
    );
  });

  group('_penuh reset saat pindah Satuan', () {
    testWidgets(
      'reset ke Sebagian saat pindah Halaman -> Ayat -> Halaman '
      '(cakupan Surah tetap, TIDAK berubah)',
      (tester) async {
        await pumpForm(tester);

        // Default awal sekarang Juz+Halaman (lihat SettingsProvider.
        // cakupanSetoranTerakhir) — pindah ke Surah dulu, supaya test
        // ini tetap menguji cakupan Surah spesifik seperti judulnya,
        // lalu langsung ke toggle Penuh.
        await expandFormatSection(tester);
        await tester.ensureVisible(findToggleOption('Surah'));
        await tester.pumpAndSettle();
        await tester.tap(findToggleOption('Surah'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Penuh'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Penuh'));
        await tester.pumpAndSettle();
        expect(find.text('Otomatis dari batas Surah'), findsOneWidget);

        // Pindah Satuan -> Ayat — toggle Penuh hilang sama sekali
        // (tidak relevan untuk satuan Ayat, terlepas dari cakupan).
        // Section "Format Setoran" sudah terbuka dari langkah di atas.
        await tester.ensureVisible(findToggleOption('Ayat'));
        await tester.pumpAndSettle();
        await tester.tap(findToggleOption('Ayat'));
        await tester.pumpAndSettle();

        expect(findLabelToggleHalaman(), findsNothing);
        expect(find.text('Otomatis dari batas Surah'), findsNothing);

        // Balik lagi ke satuan Halaman — harus kembali ke Sebagian
        // (bukan "nyangkut" true dari sebelumnya).
        await tester.ensureVisible(findToggleOption('Halaman'));
        await tester.pumpAndSettle();
        await tester.tap(findToggleOption('Halaman'));
        await tester.pumpAndSettle();

        expect(findLabelToggleHalaman(), findsOneWidget);
        expect(find.text('Otomatis dari batas Surah'), findsNothing);
        // Field Halaman kembali ke hint normal (bukan lagi "Otomatis
        // dari batas Surah") — bukti _penuh benar-benar balik ke
        // false, bukan cuma toggle-nya yang hilang dari tampilan.
        expect(findFieldHalamanAktif(), findsWidgets);

        await selesaikanForm(tester);
      },
    );

    testWidgets(
      '_penuh TIDAK ter-reset saat cakupan (Surah/Juz) berpindah '
      'sendirian, satuan tetap Halaman (beda dari toggle gabungan '
      'sebelumnya)',
      (tester) async {
        await pumpForm(tester);

        // Default awal sekarang Juz+Halaman (lihat SettingsProvider.
        // cakupanSetoranTerakhir) — pindah ke Surah dulu supaya test
        // ini bisa memverifikasi Penuh tetap aktif saat BERPINDAH KE
        // Juz (arah perpindahan yang dites di sini).
        await expandFormatSection(tester);
        await tester.ensureVisible(findToggleOption('Surah'));
        await tester.pumpAndSettle();
        await tester.tap(findToggleOption('Surah'));
        await tester.pumpAndSettle();

        // Aktifkan Penuh.
        await tester.ensureVisible(find.text('Penuh'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Penuh'));
        await tester.pumpAndSettle();
        expect(find.text('Otomatis dari batas Surah'), findsOneWidget);

        // Pindah Cakupan -> Juz, TANPA menyentuh toggle Satuan sama
        // sekali — Penuh harus TETAP aktif (dua toggle independen),
        // cuma label batasnya yang berubah mengikuti cakupan baru.
        // Section "Format Setoran" sudah terbuka dari langkah di atas.
        await tester.ensureVisible(findToggleOption('Juz'));
        await tester.pumpAndSettle();
        await tester.tap(findToggleOption('Juz'));
        await tester.pumpAndSettle();

        expect(findLabelToggleHalaman(), findsOneWidget);
        expect(find.text('Penuh'), findsOneWidget);
        expect(find.text('Otomatis dari batas Juz'), findsOneWidget);
        expect(find.text('Otomatis dari batas Surah'), findsNothing);

        await selesaikanForm(tester);
      },
    );
  });
}

late SettingsProvider Function() _settingsProviderFactory;
