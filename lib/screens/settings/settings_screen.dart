import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/local/database.dart';
import '../../data/repositories/backup_log_repository.dart';
import '../../providers/halaqoh_provider.dart';
import '../../providers/santri_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/google_auth_service.dart';
import '../../services/google_drive_backup_service.dart';
import '../../utils/app_snackbar.dart';
import '../../utils/app_theme.dart';
import '../../utils/photo_storage_helper.dart';
import '../../utils/timestamp.dart';
import '../../utils/ui_formatters.dart';
import '../../widgets/common/app_skeleton.dart';
import '../../widgets/common/backup_log_tile_skeleton.dart';
import '../../widgets/common/staggered_list_item.dart';
import 'bantuan_screen.dart';
import 'panduan_istilah_screen.dart';
import 'sampah_screen.dart';

/// Informasi publik aplikasi. Biarkan kosong sampai informasi resmi siap
/// dipublikasikan; field ini sengaja tidak mengambil data pribadi pengguna.
class _TentangAplikasiConfig {
  const _TentangAplikasiConfig._();

  static const String namaPengembang = 'Maftoehillah';

  // Nomor WhatsApp Bisnis resmi untuk bantuan pengguna, dalam format
  // yang ditampilkan ke user. Ini satu-satunya tempat nomor ini diisi —
  // [kontakBantuanWaNumber] di bawah menurunkannya otomatis, jadi kalau
  // nomor berubah cukup ubah di sini saja.
  static const String kontakBantuan = '+62 896-7632-3787';

  // Format internasional tanpa spasi/simbol untuk deep link wa.me, yang
  // tidak menerima format dengan spasi/tanda hubung. Diturunkan otomatis
  // dari [kontakBantuan] dengan membuang semua karakter selain digit
  // (mis. "+62 896-7632-3787" -> "6289676323787").
  static String get kontakBantuanWaNumber =>
      kontakBantuan.replaceAll(RegExp(r'[^0-9]'), '');

  // Tombol "Kebijakan Privasi" otomatis aktif & membuka URL ini lewat
  // _bukaTautanEksternal() begitu string di bawah tidak kosong —
  // tidak ada perubahan kode lain yang diperlukan.
  static const String urlKebijakanPrivasi =
      'https://maftoehillah.github.io/maqra-privacy-policy/';

  // Landing page aplikasi (bukan halaman kebijakan privasi) — berisi
  // ringkasan fitur, rujukan mushaf, dan info pengembang. Tombol
  // "Tentang Maqra'" di bawah otomatis aktif begitu string ini tidak
  // kosong, sama seperti pola urlKebijakanPrivasi di atas.
  static const String urlWebsite = 'https://maftoehillah.github.io/';
}

class _SettingsSoftCard extends StatelessWidget {
  const _SettingsSoftCard({required this.child, this.clipBehavior = Clip.none});

  final Widget child;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
        boxShadow: AppSurfaces.raisedShadows,
      ),
      child: Card(elevation: 0, clipBehavior: clipBehavior, child: child),
    );
  }
}

Widget _softSettingsIcon(IconData icon, Color color, {double size = 20}) {
  return Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      shape: BoxShape.circle,
      boxShadow: AppSurfaces.compactRaisedShadows,
    ),
    child: Icon(icon, color: color, size: size),
  );
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Di-cache di initState(), BUKAN dipanggil langsung di parameter
  // stream:/future: milik StreamBuilder/FutureBuilder di build(). Widget
  // ini rebuild tiap context.watch<SettingsProvider>() notify (ganti
  // nama ustadz, connect/disconnect akun Google, dsb) — kalau
  // streamAll()/getLatest() dipanggil ulang setiap rebuild,
  // StreamBuilder resubscribe ke stream baru dan FutureBuilder membuat
  // Future baru, sama-sama sempat balik ke state "tanpa data"
  // (ConnectionState.waiting / snapshot.data == null) sebelum data
  // lama muncul lagi — user melihat kedip "Belum pernah backup" atau
  // "0 backup tersimpan" sesaat walau datanya tidak benar-benar
  // berubah. _refreshLatestBackup() dipanggil manual setelah backup
  // atau restore selesai supaya "Terakhir: ..." tetap akurat tanpa
  // ikut jadi korban pola yang sama.
  late final Stream<List<BackupLogData>> _riwayatBackupStream;
  late Future<BackupLogData?> _latestBackupFuture;
  Future<DriveBackupFile?>? _backupDriveFuture;
  late bool _akunGoogleSebelumnyaTersambung;

  @override
  void initState() {
    super.initState();
    final backupLogRepository = context.read<BackupLogRepository>();
    _riwayatBackupStream = backupLogRepository.streamAll();
    _latestBackupFuture = backupLogRepository.getLatest();
    final settingsProvider = context.read<SettingsProvider>();
    _akunGoogleSebelumnyaTersambung = settingsProvider.isGoogleAccountConnected;
    if (_akunGoogleSebelumnyaTersambung) {
      _backupDriveFuture = settingsProvider.cekBackupTersedia();
    }
    // Tile "Akun Backup (Google Drive)" di halaman ini SENGAJA hanya
    // menampilkan status apa adanya dari
    // [SettingsProvider.isGoogleAccountConnected] — TIDAK memicu
    // percobaan silent-restore Google apa pun saat halaman ini dibuka.
    // Silent-restore (lihat dokumentasi
    // [SettingsProvider.ensureGoogleSessionRestored]) baru dicoba saat
    // user benar-benar menekan "Backup Sekarang" atau "Pulihkan dari
    // Backup" (lihat [_backupSekarang] dan [_pulihkanDariBackup]) —
    // supaya potensi popup account picker Android hanya muncul saat
    // user memang sedang melakukan aksi yang butuh Drive, bukan
    // sekadar melihat status di Settings.
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final settingsProvider = context.watch<SettingsProvider>();
    final tersambung = settingsProvider.isGoogleAccountConnected;
    if (tersambung == _akunGoogleSebelumnyaTersambung) return;

    _akunGoogleSebelumnyaTersambung = tersambung;
    _backupDriveFuture = tersambung
        ? settingsProvider.cekBackupTersedia()
        : null;
  }

  void _refreshLatestBackup() {
    setState(() {
      _latestBackupFuture = context.read<BackupLogRepository>().getLatest();
    });
  }

  void _refreshBackupDrive(SettingsProvider settingsProvider) {
    setState(() {
      _backupDriveFuture = settingsProvider.isGoogleAccountConnected
          ? settingsProvider.cekBackupTersedia()
          : null;
    });
  }

  Future<void> _showEditNamaSheet(SettingsProvider settingsProvider) async {
    // Nama diambil sebagai HASIL sheet (lewat Navigator.pop(result)),
    // BUKAN disimpan langsung di dalam sheet. Alasan: settingsProvider
    // .saveUstadzName() memanggil notifyListeners() secara sinkron —
    // kalau itu dipanggil SEBELUM sheet ditutup (seperti versi lama:
    // simpan dulu, baru pop()), _SettingsScreenState (parent, karena
    // context.watch<SettingsProvider>()) rebuild SAAT sheet masih
    // hidup di tree. Root cause bug asli: TextEditingController &
    // GlobalKey milik sheet cuma variabel lokal yang digantungkan ke
    // closure builder: — begitu parent rebuild sementara sheet-nya
    // sendiri belum benar-benar di-pop, Element diffing bisa
    // membangun ulang subtree sheet sebelum controller lama dispose
    // tuntas, menghasilkan "TextEditingController used after
    // disposed", "Duplicate GlobalKeys", dan efek ikutan lain yang
    // terlihat di logcat (RenderFlex overflow, '_dependents.isEmpty').
    //
    // Fix: sheet SELALU pop dirinya sendiri duluan (lewat
    // Navigator.pop(namaBaru) di dalam _EditNamaSheet), lifecycle
    // controller-nya dikelola State.dispose() milik _EditNamaSheet
    // sendiri (bukan variabel lokal + dispose manual di sini) — baru
    // SETELAH sheet benar-benar hilang dari tree (await selesai),
    // saveUstadzName() dipanggil di sini. notifyListeners() yang
    // dipicunya sekarang terjadi saat parent sudah tidak perlu
    // reconcile subtree sheet sama sekali, karena sheet-nya sudah
    // tidak ada.
    final namaBaru = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) =>
          _EditNamaSheet(namaAwal: settingsProvider.ustadzName),
    );

    if (namaBaru == null || !mounted) return;
    await settingsProvider.saveUstadzName(namaBaru);
    if (!mounted) return;
    AppSnackBar.success(context, 'Nama tersimpan.');
  }

  /// Tampilkan pilihan "Ganti Foto" / "Hapus Foto" (kalau sudah ada
  /// foto), lalu proses hasilnya SETELAH sheet benar-benar tertutup —
  /// pola yang sama seperti [_showEditNamaSheet] di atas, supaya
  /// notifyListeners() dari SettingsProvider tidak memicu rebuild
  /// _SettingsScreenState (context.watch) saat sheet masih ada di
  /// widget tree.
  ///
  /// ImagePicker dipanggil DI DALAM sheet (lewat _FotoProfilSheet),
  /// yang mem-pop dirinya sendiri dengan path sementara ImagePicker —
  /// BUKAN path permanen. Penyalinan ke folder aplikasi
  /// (PhotoStorageHelper.simpanFotoUstadz, yang butuh I/O) baru
  /// dilakukan di sini, setelah sheet hilang, sama seperti
  /// saveUstadzName() dipanggil setelah sheet nama hilang.
  Future<void> _showFotoProfilSheet(SettingsProvider settingsProvider) async {
    final hasil = await showModalBottomSheet<_FotoProfilSheetResult>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) => _FotoProfilSheet(
        adaFotoSaatIni: settingsProvider.ustadzPhotoPath != null,
      ),
    );

    if (hasil == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);

    if (hasil.hapus) {
      await settingsProvider.removeUstadzPhoto();
      if (!mounted) return;
      AppSnackBar.success(context, 'Foto dihapus.', messenger: messenger);
      return;
    }

    if (hasil.pickedPath != null) {
      final fotoPermanen = await PhotoStorageHelper.simpanFotoUstadz(
        sourcePath: hasil.pickedPath!,
      );
      if (!mounted) return;
      await settingsProvider.saveUstadzPhoto(fotoPermanen);
      if (!mounted) return;
      AppSnackBar.success(context, 'Foto tersimpan.', messenger: messenger);
    }
  }

  Future<void> _backupSekarang(SettingsProvider settingsProvider) async {
    // Guard "sedang proses" — WAJIB paling pertama, SEBELUM
    // ensureGoogleSessionRestored(), supaya double-tap tombol ini tidak
    // bisa memicu dua backup konkuren (lihat dokumentasi lengkap di
    // [SettingsProvider.mulaiBackupAtauRestore] untuk skenario race
    // yang dicegah — dua backup() paralel bisa menghasilkan file
    // duplikat di Drive App Folder).
    if (!settingsProvider.mulaiBackupAtauRestore()) return;
    try {
      // Coba pulihkan sesi Google secara silent DI SINI (bukan saat
      // Settings dibuka) — supaya user yang sebelumnya sudah pernah
      // connect tidak perlu tap "Hubungkan" manual dulu tiap kali mau
      // backup, tapi potensi popup account picker Android (lihat
      // dokumentasi [SettingsProvider.ensureGoogleSessionRestored])
      // hanya muncul saat user memang sedang menekan tombol ini, bukan
      // sekadar membuka halaman Settings.
      await settingsProvider.ensureGoogleSessionRestored();
      if (!mounted) return;

      if (!settingsProvider.isGoogleAccountConnected) {
        AppSnackBar.info(
          context,
          'Hubungkan akun Google Drive terlebih dahulu dari '
          '"Akun Backup (Google Drive)" di atas.',
        );
        return;
      }

      final messenger = ScaffoldMessenger.of(context);
      _showLoadingDialog('Mengunggah backup ke Google Drive...');
      try {
        final jumlahRecord = await settingsProvider.backupSekarang();
        if (!mounted) return;
        Navigator.of(context, rootNavigator: true).pop();
        _refreshLatestBackup();
        _refreshBackupDrive(settingsProvider);
        AppSnackBar.success(
          context,
          'Backup berhasil — $jumlahRecord record.',
          messenger: messenger,
        );
      } on DriveBackupException catch (e) {
        if (!mounted) return;
        Navigator.of(context, rootNavigator: true).pop();
        AppSnackBar.error(context, e.message, messenger: messenger);
      }
    } finally {
      // Selalu dipanggil, terlepas dari return awal (belum connect)
      // maupun sukses/gagal backup — supaya tile tidak selamanya
      // ter-disable. settingsProvider tidak bergantung pada `mounted`
      // (bukan turunan BuildContext), jadi aman dipanggil walau widget
      // ini sudah unmount.
      settingsProvider.selesaiBackupAtauRestore();
    }
  }

  Future<void> _pulihkanDariBackup(SettingsProvider settingsProvider) async {
    // Guard "sedang proses" — sama seperti [_backupSekarang], WAJIB
    // paling pertama sebelum ensureGoogleSessionRestored().
    if (!settingsProvider.mulaiBackupAtauRestore()) return;
    try {
      // Sama seperti [_backupSekarang]: coba pulihkan sesi Google
      // secara silent di sini, tepat saat user menekan aksi yang
      // butuh Drive.
      await settingsProvider.ensureGoogleSessionRestored();
      if (!mounted) return;

      if (!settingsProvider.isGoogleAccountConnected) {
        AppSnackBar.info(
          context,
          'Hubungkan akun Google Drive terlebih dahulu dari '
          '"Akun Backup (Google Drive)" di atas.',
        );
        return;
      }

      final messenger = ScaffoldMessenger.of(context);
      DriveBackupFile? info;
      _showLoadingDialog('Memeriksa backup di Google Drive...');
      try {
        info = await settingsProvider.cekBackupTersedia();
      } on DriveBackupException catch (e) {
        if (!mounted) return;
        Navigator.of(context, rootNavigator: true).pop();
        AppSnackBar.error(context, e.message, messenger: messenger);
        return;
      }
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      if (info == null) {
        AppSnackBar.info(
          context,
          'Belum ada backup tersimpan untuk akun ini.',
          messenger: messenger,
        );
        return;
      }

      final adaDataLokal = await settingsProvider.adaDataLokal();
      if (!mounted) return;

      final konfirmasi = await _showKonfirmasiRestoreDialog(
        info: info,
        adaDataLokal: adaDataLokal,
      );
      if (konfirmasi != true) return;
      if (!mounted) return;

      _showLoadingDialog('Memulihkan data dari Google Drive...');
      try {
        final jumlahRecord = await settingsProvider.restoreDariBackup();
        if (!mounted) return;
        Navigator.of(context, rootNavigator: true).pop();
        _refreshLatestBackup();
        AppSnackBar.success(
          context,
          'Berhasil dipulihkan — $jumlahRecord record.',
          messenger: messenger,
        );
      } on DriveBackupException catch (e) {
        if (!mounted) return;
        Navigator.of(context, rootNavigator: true).pop();
        AppSnackBar.error(context, e.message, messenger: messenger);
      }
    } finally {
      settingsProvider.selesaiBackupAtauRestore();
    }
  }

  /// Dialog konfirmasi sebelum benar-benar menimpa data lokal. SENGAJA
  /// selalu ditampilkan (bukan hanya saat [adaDataLokal] true) supaya
  /// user tahu persis apa yang akan terjadi sebelum menekan tombol —
  /// tapi teks & warna tombol berubah tegas kalau ada risiko nyata
  /// kehilangan data lokal.
  Future<bool?> _showKonfirmasiRestoreDialog({
    required DriveBackupFile info,
    required bool adaDataLokal,
  }) {
    final tanggal = info.modifiedTime == null
        ? '-'
        : UiFormatters.tanggalJamFromSeconds(
            AppTimestamp.fromDateTime(info.modifiedTime!),
          );

    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Pulihkan dari Backup?'),
          content: Text(
            adaDataLokal
                ? 'Backup ditemukan: ${info.jumlahRecord} record '
                      '(terakhir diubah $tanggal).\n\n'
                      'PERHATIAN: seluruh data operasional di perangkat ini '
                      '(halaqoh, pencatat, santri, setoran, kehadiran, '
                      'ujian, dan libur) akan diganti dengan isi backup.\n\n'
                      'Pengaturan aplikasi, akun Google, dan riwayat backup '
                      'tetap disimpan. Lanjutkan?'
                : 'Backup ditemukan: ${info.jumlahRecord} record '
                      '(terakhir diubah $tanggal).\n\n'
                      'Data operasional akan dipulihkan ke perangkat ini. '
                      'Pengaturan aplikasi, akun Google, dan riwayat backup '
                      'tidak berubah. Lanjutkan?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: adaDataLokal
                  ? FilledButton.styleFrom(backgroundColor: AppColors.warning)
                  : null,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Pulihkan'),
            ),
          ],
        );
      },
    );
  }

  void _showLoadingDialog(String message) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          content: Row(
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(width: 20),
              Expanded(child: Text(message)),
            ],
          ),
        );
      },
    );
  }

  Future<void> _handleAkunBackupTap(SettingsProvider settingsProvider) async {
    if (settingsProvider.isGoogleAccountConnected) {
      await _showKelolaAkunSheet(settingsProvider);
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    try {
      await settingsProvider.connectGoogleAccount();
      if (!mounted) return;
      _refreshBackupDrive(settingsProvider);
      AppSnackBar.success(
        context,
        'Google Drive tersambung sebagai '
        '${settingsProvider.connectedGoogleEmail ?? ''}.',
        messenger: messenger,
      );
    } on GoogleAuthException catch (e) {
      if (!mounted) return;
      AppSnackBar.error(context, e.message, messenger: messenger);
    }
  }

  Future<void> _showKelolaAkunSheet(SettingsProvider settingsProvider) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            24,
            24,
            MediaQuery.viewInsetsOf(sheetContext).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Akun Backup',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'Tersambung sebagai '
                '${settingsProvider.connectedGoogleEmail ?? '-'}.',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final navigator = Navigator.of(sheetContext);
                    final messenger = ScaffoldMessenger.of(context);
                    await settingsProvider.disconnectGoogleAccount();
                    if (!mounted) return;
                    navigator.pop();
                    _refreshBackupDrive(settingsProvider);
                    AppSnackBar.success(
                      context,
                      'Akun Google Drive diputuskan.',
                      messenger: messenger,
                    );
                  },
                  icon: const Icon(Icons.link_off),
                  label: const Text('Putuskan Sambungan'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showRiwayatBackup(BackupLogRepository backupLogRepository) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _RiwayatBackupScreen(repository: backupLogRepository),
      ),
    );
  }

  // Tile "Halaqoh Terarsip" (dan _showHalaqohTerarsip yang membukanya)
  // SUDAH DIHAPUS dari sini — digantikan tab "Terarsip" langsung di
  // Halaqoh Saya (lihat _HalaqohTerarsipTab di home_screen.dart), tempat
  // yang lebih wajar karena berdampingan langsung dengan tab Aktif.
  // Slot "Data" di Settings sekarang diisi tile "Sampah" (lihat
  // _showSampah di bawah dan _SettingsSampahTile pada build()).

  void _showSampah() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const SampahScreen()));
  }

  void _showBantuan() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const BantuanScreen()));
  }

  void _showPanduanIstilah() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PanduanIstilahScreen()),
    );
  }

  void _showTentangAplikasi() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            24,
            24,
            MediaQuery.viewInsetsOf(sheetContext).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tentang Aplikasi',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              FutureBuilder<PackageInfo>(
                future: PackageInfo.fromPlatform(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final info = snapshot.data!;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        info.appName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Versi ${info.version} (build ${info.buildNumber})',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Pencatat hafalan, kehadiran, dan rekap santri.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Rujukan Surah/Ayat/Halaman/Juz mengikuti Mushaf '
                        'Madinah standar 604 halaman (riwayat Hafs dari '
                        '\'Asim, hitungan Kufi, 6.236 ayat).',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Data disimpan di perangkat Anda dan dapat '
                        'dicadangkan ke Google Drive Anda.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (_TentangAplikasiConfig.namaPengembang.isNotEmpty ||
                          _TentangAplikasiConfig.kontakBantuan.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        if (_TentangAplikasiConfig.namaPengembang.isNotEmpty)
                          Text(
                            'Pengembang: '
                            '${_TentangAplikasiConfig.namaPengembang}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        if (_TentangAplikasiConfig.kontakBantuan.isNotEmpty)
                          InkWell(
                            onTap: () => _bukaWhatsAppBantuan(sheetContext),
                            child: Text(
                              'Kontak Bantuan & Laporkan Masalah: '
                              '${_TentangAplikasiConfig.kontakBantuan}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.primary,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                      ],
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 4,
                        runSpacing: 2,
                        children: [
                          // Landing page ditaruh sebelum Kebijakan Privasi
                          // supaya urutan bacanya wajar: kenalan dulu
                          // dengan aplikasinya, baru kebijakan privasinya.
                          TextButton(
                            onPressed:
                                _TentangAplikasiConfig.urlWebsite.isEmpty
                                ? null
                                : () => _bukaTautanEksternal(
                                    sheetContext,
                                    _TentangAplikasiConfig.urlWebsite,
                                  ),
                            child: const Text("Tentang Maqra'"),
                          ),
                          TextButton(
                            onPressed:
                                _TentangAplikasiConfig
                                    .urlKebijakanPrivasi
                                    .isEmpty
                                ? null
                                : () => _bukaTautanEksternal(
                                    sheetContext,
                                    _TentangAplikasiConfig.urlKebijakanPrivasi,
                                  ),
                            child: const Text('Kebijakan Privasi'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '© 2026 Maqra\'',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  /// Membuka WhatsApp Bisnis untuk kanal bantuan resmi Maqra' lewat
  /// deep link wa.me. Menggunakan [LaunchMode.externalApplication] supaya
  /// selalu berpindah ke aplikasi WhatsApp, bukan mencoba dibuka di dalam
  /// WebView aplikasi ini.
  Future<void> _bukaWhatsAppBantuan(BuildContext sheetContext) async {
    final uri = Uri.parse(
      'https://wa.me/${_TentangAplikasiConfig.kontakBantuanWaNumber}',
    );
    final berhasil = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!berhasil && sheetContext.mounted) {
      AppSnackBar.error(sheetContext, 'Tidak dapat membuka WhatsApp.');
    }
  }

  /// Membuka tautan eksternal (URL Kebijakan Privasi) di browser/aplikasi
  /// luar lewat [LaunchMode.externalApplication]. Tombolnya otomatis
  /// ter-nonaktifkan (onPressed: null) KALAU
  /// [_TentangAplikasiConfig.urlKebijakanPrivasi] kosong — saat ini URL
  /// sudah diisi (lihat konstanta tersebut), jadi tombol aktif dan method
  /// ini akan dipanggil normal; guard ini murni jaga-jaga untuk kondisi
  /// URL sengaja dikosongkan di masa depan.
  ///
  /// Tidak ada lagi kanal "Laporkan Masalah" terpisah — pelaporan masalah
  /// diarahkan lewat kontak WhatsApp bantuan yang sama (lihat
  /// [_bukaWhatsAppBantuan]).
  Future<void> _bukaTautanEksternal(BuildContext sheetContext, String url) async {
    final uri = Uri.tryParse(url);
    final berhasil = uri == null
        ? false
        : await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!berhasil && sheetContext.mounted) {
      AppSnackBar.error(sheetContext, 'Tidak dapat membuka tautan.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsProvider = context.watch<SettingsProvider>();
    final backupLogRepository = context.read<BackupLogRepository>();
    final initial = settingsProvider.ustadzName.isNotEmpty
        ? settingsProvider.ustadzName[0].toUpperCase()
        : 'U';

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
              boxShadow: AppSurfaces.raisedShadows,
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _showFotoProfilSheet(settingsProvider),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      DecoratedBox(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: AppSurfaces.compactRaisedShadows,
                        ),
                        child: CircleAvatar(
                          radius: 26,
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          // Sama seperti pola foto santri: cek
                          // existsSync supaya kalau file foto hilang
                          // karena alasan apa pun, tampilan jatuh ke
                          // inisial alih-alih crash.
                          backgroundImage:
                              settingsProvider.ustadzPhotoPath != null &&
                                  File(
                                    settingsProvider.ustadzPhotoPath!,
                                  ).existsSync()
                              ? FileImage(
                                  File(settingsProvider.ustadzPhotoPath!),
                                )
                              : null,
                          child:
                              settingsProvider.ustadzPhotoPath == null ||
                                  !File(
                                    settingsProvider.ustadzPhotoPath!,
                                  ).existsSync()
                              ? Text(
                                  initial,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.primary,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.camera_alt,
                              color: Colors.white,
                              size: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        settingsProvider.ustadzName.isEmpty
                            ? 'Ustadz/Ustadzah'
                            : settingsProvider.ustadzName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const _SettingsSectionTitle('Profil'),
          const SizedBox(height: 8),
          _SettingsSoftCard(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _SettingsTile(
                  icon: Icons.edit_outlined,
                  iconColor: AppColors.warning,
                  title: 'Edit Nama Profil',
                  subtitle: settingsProvider.ustadzName.isEmpty
                      ? 'Belum diisi'
                      : settingsProvider.ustadzName,
                  onTap: () => _showEditNamaSheet(settingsProvider),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const _SettingsSectionTitle('Backup Google Drive'),
          const SizedBox(height: 8),
          _SettingsSoftCard(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _SettingsTile(
                  icon: Icons.cloud_outlined,
                  iconColor: settingsProvider.isGoogleAccountConnected
                      ? AppColors.success
                      : AppColors.textSecondary,
                  title: 'Akun Backup (Google Drive)',
                  subtitle: settingsProvider.isGoogleAccountConnected
                      ? 'Tersambung: '
                            '${settingsProvider.connectedGoogleEmail ?? ''}'
                      : 'Belum terhubung — ketuk untuk hubungkan',
                  onTap: () => _handleAkunBackupTap(settingsProvider),
                ),
                const Divider(height: 1),
                FutureBuilder<BackupLogData?>(
                  future: _latestBackupFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const _SettingsTileSkeleton();
                    }
                    final latest = snapshot.data;
                    return _SettingsTile(
                      icon: Icons.sync_outlined,
                      iconColor: AppColors.primary,
                      title: 'Backup Sekarang',
                      subtitle: !settingsProvider.isGoogleAccountConnected
                          ? 'Hubungkan Akun Backup terlebih dahulu'
                          : latest == null
                          ? 'Belum pernah backup'
                          : 'Terakhir: '
                                '${UiFormatters.tanggalJamFromSeconds(latest.timestamp)}',
                      enabled:
                          settingsProvider.isGoogleAccountConnected &&
                          !settingsProvider.sedangBackupAtauRestore,
                      onTap: () => _backupSekarang(settingsProvider),
                    );
                  },
                ),
                const Divider(height: 1),
                FutureBuilder<DriveBackupFile?>(
                  future: _backupDriveFuture,
                  builder: (context, snapshot) {
                    if (settingsProvider.isGoogleAccountConnected &&
                        snapshot.connectionState == ConnectionState.waiting) {
                      return const _SettingsTileSkeleton();
                    }

                    final info = snapshot.data;
                    final tanggalBackup = info?.modifiedTime == null
                        ? null
                        : UiFormatters.tanggalJamFromSeconds(
                            AppTimestamp.fromDateTime(info!.modifiedTime!),
                          );
                    final pesanError = snapshot.error is DriveBackupException
                        ? (snapshot.error! as DriveBackupException).message
                        : 'Tidak dapat memeriksa backup tersimpan';
                    final subtitle = !settingsProvider.isGoogleAccountConnected
                        ? 'Hubungkan Akun Backup terlebih dahulu'
                        : snapshot.hasError
                        ? pesanError
                        : info == null
                        ? 'Belum ada backup di Google Drive'
                        : 'Tersedia: ${info.jumlahRecord} record • '
                              '${tanggalBackup ?? 'tanggal tidak tersedia'}';
                    return _SettingsTile(
                      icon: Icons.cloud_download_outlined,
                      iconColor: AppColors.accent,
                      title: 'Pulihkan dari Backup',
                      subtitle: subtitle,
                      enabled:
                          settingsProvider.isGoogleAccountConnected &&
                          !settingsProvider.sedangBackupAtauRestore,
                      onTap: () => _pulihkanDariBackup(settingsProvider),
                    );
                  },
                ),
                const Divider(height: 1),
                StreamBuilder<List<BackupLogData>>(
                  stream: _riwayatBackupStream,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const _SettingsTileSkeleton();
                    }
                    final jumlah = snapshot.data?.length ?? 0;
                    return _SettingsTile(
                      icon: Icons.history_outlined,
                      iconColor: AppColors.accent,
                      title: 'Riwayat Backup',
                      subtitle: '$jumlah backup tersimpan',
                      onTap: () => _showRiwayatBackup(backupLogRepository),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const _SettingsSectionTitle('Data'),
          const SizedBox(height: 8),
          _SettingsSoftCard(
            clipBehavior: Clip.antiAlias,
            child: _SettingsSampahTile(onTap: _showSampah),
          ),
          const SizedBox(height: 20),
          const _SettingsSectionTitle('Aplikasi'),
          const SizedBox(height: 8),
          _SettingsSoftCard(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _SettingsTile(
                  icon: Icons.help_outline,
                  iconColor: AppColors.primary,
                  title: 'Bantuan',
                  subtitle: 'Penjelasan tombol & ikon di tiap halaman',
                  onTap: _showBantuan,
                ),
                const Divider(height: 1),
                _SettingsTile(
                  icon: Icons.menu_book_outlined,
                  iconColor: AppColors.primary,
                  title: 'Panduan Istilah',
                  subtitle: 'Penjelasan istilah & format angka di setoran',
                  onTap: _showPanduanIstilah,
                ),
                const Divider(height: 1),
                _SettingsTile(
                  icon: Icons.info_outline,
                  iconColor: AppColors.textSecondary,
                  title: 'Tentang Aplikasi',
                  subtitle: 'Maqra',
                  onTap: _showTentangAplikasi,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Isi bottom sheet "Edit Nama Ustadz" — di-extract sebagai
/// StatefulWidget mandiri (bukan lagi variabel lokal `namaController`
/// + `formKey` di dalam method `_showEditNamaSheet`) supaya lifecycle
/// controller dikelola State.initState()/dispose() yang resmi, bukan
/// digantungkan ke closure `builder:` milik showModalBottomSheet.
///
/// Sheet ini TIDAK memanggil SettingsProvider.saveUstadzName() sama
/// sekali — hanya mem-pop dirinya sendiri dengan nama (trimmed) lewat
/// Navigator.pop(namaBaru) saat form valid. _SettingsScreenState yang
/// memanggil saveUstadzName() SETELAH sheet ini benar-benar tertutup
/// (lihat _showEditNamaSheet). Ini memastikan notifyListeners() dari
/// saveUstadzName() — yang memicu rebuild _SettingsScreenState lewat
/// `context.watch<SettingsProvider>()` — baru terjadi setelah subtree
/// sheet sudah tidak ada lagi di widget tree, bukan saat sheet masih
/// hidup dan berisiko ikut ter-reconcile di tengah proses simpan.
class _EditNamaSheet extends StatefulWidget {
  const _EditNamaSheet({required this.namaAwal});

  final String namaAwal;

  @override
  State<_EditNamaSheet> createState() => _EditNamaSheetState();
}

class _EditNamaSheetState extends State<_EditNamaSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaController;

  @override
  void initState() {
    super.initState();
    _namaController = TextEditingController(text: widget.namaAwal);
  }

  @override
  void dispose() {
    _namaController.dispose();
    super.dispose();
  }

  void _simpan() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_namaController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Edit Nama Ustadz',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _namaController,
              decoration: InputDecoration(
                labelText: 'Nama Ustadz / Ustadzah',
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(8),
                  child: _softSettingsIcon(
                    Icons.person_outline,
                    AppColors.primary,
                  ),
                ),
              ),
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Nama wajib diisi.' : null,
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _simpan,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Simpan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hasil dari [_FotoProfilSheet] — persis satu dari dua kemungkinan:
/// [pickedPath] terisi (user memilih foto baru dari galeri, path masih
/// sementara/cache ImagePicker) atau [hapus] true (user menekan "Hapus
/// Foto"). Kalau sheet ditutup tanpa aksi (back gesture/tap di luar),
/// showModalBottomSheet mengembalikan null dan _showFotoProfilSheet
/// tidak melakukan apa-apa.
class _FotoProfilSheetResult {
  const _FotoProfilSheetResult.dipilih(this.pickedPath) : hapus = false;
  const _FotoProfilSheetResult.hapus() : pickedPath = null, hapus = true;

  final String? pickedPath;
  final bool hapus;
}

/// Isi bottom sheet pilihan foto profil ustadz. Sengaja StatelessWidget
/// (bukan StatefulWidget seperti _EditNamaSheet) karena tidak ada
/// controller/state lokal yang perlu di-manage — ImagePicker dipanggil
/// langsung saat tombol ditekan, hasilnya langsung di-pop sebagai
/// result sheet. Lihat [_showFotoProfilSheet] untuk alasan penyalinan
/// file permanen sengaja TIDAK dilakukan di sini.
class _FotoProfilSheet extends StatelessWidget {
  const _FotoProfilSheet({required this.adaFotoSaatIni});

  final bool adaFotoSaatIni;

  Future<void> _pilihDariGaleri(BuildContext context) async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
    );
    if (image == null || !context.mounted) return;
    Navigator.of(context).pop(_FotoProfilSheetResult.dipilih(image.path));
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Foto Profil',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: _softSettingsIcon(
                Icons.photo_library_outlined,
                AppColors.primary,
              ),
              title: const Text('Pilih dari Galeri'),
              onTap: () => _pilihDariGaleri(context),
            ),
            if (adaFotoSaatIni)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: _softSettingsIcon(
                  Icons.delete_outline,
                  AppColors.warning,
                ),
                title: const Text('Hapus Foto'),
                onTap: () => Navigator.of(
                  context,
                ).pop(const _FotoProfilSheetResult.hapus()),
              ),
          ],
        ),
      ),
    );
  }
}

class _SettingsSectionTitle extends StatelessWidget {
  const _SettingsSectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.titleSmall?.copyWith(color: AppColors.textSecondary),
      ),
    );
  }
}

class _SettingsTileSkeleton extends StatelessWidget {
  const _SettingsTileSkeleton();

  @override
  Widget build(BuildContext context) {
    return const ListTile(
      leading: AppSkeleton(width: 40, height: 40, borderRadius: 20),
      title: AppSkeleton(width: 150, height: 16),
      subtitle: Padding(
        padding: EdgeInsets.only(top: 7),
        child: AppSkeleton(width: 210, height: 12),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: enabled ? onTap : null,
      leading: _softSettingsIcon(
        icon,
        enabled ? iconColor : AppColors.textSecondary,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: enabled ? AppColors.textPrimary : AppColors.textSecondary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: enabled
              ? AppColors.textSecondary
              : AppColors.textSecondary.withValues(alpha: 0.8),
        ),
      ),
      trailing: Icon(
        enabled ? Icons.chevron_right : Icons.lock_outline,
        color: AppColors.textSecondary,
      ),
    );
  }
}

/// Tile "Sampah" khusus (bukan `_SettingsTile` biasa) karena subtitle-nya
/// perlu jumlah item real-time gabungan dari dua stream (halaqoh & santri
/// yang di Sampah) — `_SettingsTile` cuma menerima subtitle statis String.
///
/// StatefulWidget (bukan Stateless) supaya kedua stream bisa di-cache di
/// [initState] — mengikuti pola yang sama dengan `_riwayatBackupStream`/
/// `_latestBackupFuture` di [_SettingsScreenState] (lihat dokumentasi
/// lengkap di sana). Tanpa ini, tile akan rebuild (dan membuat query
/// Drift BARU dari nol) setiap kali `SettingsScreen` rebuild akibat
/// `context.watch<SettingsProvider>()` — termasuk untuk perubahan yang
/// sama sekali tidak terkait Sampah (ganti nama ustadz, connect/
/// disconnect akun Google, dll) — menyebabkan badge jumlah item Sampah
/// sempat "kedip" ke skeleton loading tanpa alasan.
class _SettingsSampahTile extends StatefulWidget {
  const _SettingsSampahTile({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_SettingsSampahTile> createState() => _SettingsSampahTileState();
}

class _SettingsSampahTileState extends State<_SettingsSampahTile> {
  late final Stream<List<HalaqohData>> _halaqohSampahStream;
  late final Stream<List<SantriData>> _santriSampahStream;

  @override
  void initState() {
    super.initState();
    _halaqohSampahStream = context.read<HalaqohProvider>().streamSampahHalaqoh();
    _santriSampahStream = context.read<SantriProvider>().streamSampahSantri();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<HalaqohData>>(
      stream: _halaqohSampahStream,
      builder: (context, halaqohSnapshot) {
        return StreamBuilder<List<SantriData>>(
          stream: _santriSampahStream,
          builder: (context, santriSnapshot) {
            final loading =
                halaqohSnapshot.connectionState == ConnectionState.waiting ||
                santriSnapshot.connectionState == ConnectionState.waiting;
            if (loading) {
              return const _SettingsTileSkeleton();
            }
            final jumlahHalaqoh = halaqohSnapshot.data?.length ?? 0;
            final jumlahSantri = santriSnapshot.data?.length ?? 0;
            final totalItem = jumlahHalaqoh + jumlahSantri;
            return _SettingsTile(
              icon: Icons.delete_outline,
              iconColor: AppColors.textSecondary,
              title: 'Sampah',
              subtitle: totalItem == 0
                  ? 'Kosong'
                  : '$totalItem item menunggu dihapus permanen',
              onTap: widget.onTap,
            );
          },
        );
      },
    );
  }
}


/// Subtitle satu baris tile Riwayat Backup — Temuan 11 (audit):
/// tambahkan durasi & ukuran file setelah jumlah record + status,
/// kalau datanya ada. Baris lama (sebelum migrasi v14) punya
/// `durasiMs`/`ukuranBytes` NULL — bagian itu disembunyikan alih-alih
/// ditampilkan sebagai "0 dtk"/"0 B" yang keliru menyiratkan proses
/// instan/kosong.
String _subtitleRiwayat(BackupLogData log, bool sukses) {
  final bagian = <String>[
    '${log.jumlahRecord} record',
    sukses ? 'Sukses' : 'Gagal',
  ];
  if (log.durasiMs != null) {
    bagian.add(UiFormatters.durasiSingkat(log.durasiMs!));
  }
  if (log.ukuranBytes != null) {
    bagian.add(UiFormatters.ukuranSingkat(log.ukuranBytes!));
  }
  return bagian.join(' · ');
}

class _RiwayatBackupScreen extends StatelessWidget {
  const _RiwayatBackupScreen({required this.repository});

  final BackupLogRepository repository;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Backup')),
      body: StreamBuilder<List<BackupLogData>>(
        stream: repository.streamAll(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const BackupLogListSkeleton();
          }
          final logs = snapshot.data ?? const <BackupLogData>[];
          if (logs.isEmpty) {
            return const _EmptyRiwayatState();
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: logs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final log = logs[index];
              final sukses = log.status == 'sukses';
              return StaggeredListItem(
                // Fase E — QA Motion: key berbasis id log supaya
                // Flutter tetap mengaitkan State/animasi entrance ke
                // entri backup yang sama, apa pun posisinya saat
                // stream emit ulang (bukan cocok berdasarkan index).
                key: ValueKey(log.id),
                index: index,
                child: _SettingsSoftCard(
                  child: ListTile(
                    leading: _softSettingsIcon(
                      sukses ? Icons.check_circle_outline : Icons.error_outline,
                      sukses ? AppColors.success : AppColors.warning,
                    ),
                    title: Text(
                      UiFormatters.tanggalJamFromSeconds(log.timestamp),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      _subtitleRiwayat(log, sukses),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _EmptyRiwayatState extends StatelessWidget {
  const _EmptyRiwayatState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.history_outlined,
              color: AppColors.primary,
              size: 42,
            ),
            const SizedBox(height: 12),
            Text(
              'Belum ada riwayat backup',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Riwayat akan muncul setelah backup pertama berhasil '
              'dijalankan.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}