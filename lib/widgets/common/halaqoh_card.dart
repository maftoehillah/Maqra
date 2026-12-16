import 'package:flutter/material.dart';

import '../../data/local/database.dart';
import '../../utils/app_motion.dart';
import '../../utils/app_theme.dart';
import '../../utils/ui_formatters.dart';

/// Item transisi kustom untuk [AnimatedSwitcher] yang dipakai
/// menukar badge+menu ⇄ checkbox di pojok kanan atas kartu (lihat
/// pemakaian di `build()` di bawah) — gabungan fade & scale ringan
/// supaya perubahan terasa "tumbuh" alih-alih cuma memudar rata,
/// yang jauh lebih terasa untuk elemen kecil seperti checkbox/badge.
Widget _fadeScaleTransitionBuilder(Widget child, Animation<double> animation) {
  return FadeTransition(
    opacity: animation,
    child: ScaleTransition(
      scale: Tween<double>(begin: 0.85, end: 1).animate(animation),
      child: child,
    ),
  );
}

class HalaqohCard extends StatelessWidget {
  const HalaqohCard({
    required this.halaqoh,
    required this.jumlahSantri,
    this.terakhirSetoranTimestamp,
    this.onTap,
    this.onEdit,
    this.onArsipkan,
    this.onAktifkanKembali,
    this.onHapusPermanen,
    this.isArchived = false,
    this.isLiburHariIni = false,
    this.selectionMode = false,
    this.selected = false,
    super.key,
  });

  final HalaqohData halaqoh;
  final int jumlahSantri;

  /// Unix timestamp setoran terakhir (ziyadah/murojaah) di halaqoh ini.
  /// Null berarti belum ada setoran sama sekali — dalam kondisi itu kita
  /// fallback ke `halaqoh.updatedAt` (kapan halaqoh dibuat/terakhir
  /// diedit), karena "belum pernah diisi" tetap butuh tanggal acuan
  /// untuk ditampilkan.
  final int? terakhirSetoranTimestamp;

  /// Saat [selectionMode] true, ini dipakai sebagai toggle centang
  /// (dipanggil juga oleh tap di badan kartu, bukan cuma checkbox-nya),
  /// bukan navigasi ke [DaftarSantriScreen] — persis pola item santri
  /// di `_SantriAktifTab` (Daftar Santri) saat mode pilih rekap aktif.
  final VoidCallback? onTap;

  /// Dipanggil saat pencatat memilih "Arsipkan" dari menu titik tiga.
  /// Konfirmasi (dialog "yakin?") jadi tanggung jawab pemanggil, bukan
  /// widget kartu ini — supaya kartu tetap murni presentational. Menu
  /// disembunyikan (null) kalau pemanggil tidak menyediakan aksi ini.
  final VoidCallback? onArsipkan;

  /// Dipanggil saat pencatat memilih "Edit Halaqoh" dari menu titik
  /// tiga — beda dari [onArsipkan]/[onHapusPermanen], ini tidak butuh
  /// konfirmasi (bukan aksi destruktif), langsung buka form edit.
  final VoidCallback? onEdit;

  /// Dipanggil saat pencatat memilih "Aktifkan Kembali" dari menu titik
  /// tiga — dipakai di layar Halaqoh Terarsip.
  final VoidCallback? onAktifkanKembali;

  /// Dipanggil saat pencatat memilih "Hapus" dari menu titik tiga.
  /// Sengaja opsi terpisah dari [onArsipkan] (bukan pengganti). Sejak
  /// fitur Sampah, ini BUKAN hapus permanen instan — memindahkan
  /// halaqoh ke Sampah (bisa dipulihkan 30 hari) — lihat
  /// [HalaqohRepository.pindahkanKeSampahHalaqoh]. Konfirmasi tetap
  /// tanggung jawab pemanggil.
  final VoidCallback? onHapusPermanen;

  /// Ubah badge status jadi "Terarsip" (abu-abu) alih-alih "Aktif"
  /// (hijau) — dipakai saat kartu ini ditampilkan di tab "Terarsip"
  /// pada layar Beranda (Halaqoh Saya).
  final bool isArchived;

  /// True kalau halaqoh ini punya libur GLOBAL yang mencakup hari ini
  /// (lihat `LiburProvider.streamAdaLiburGlobalPadaTanggal`) — badge
  /// status berubah jadi "Libur" (oranye) menggantikan "Aktif" (hijau)
  /// selama kondisi ini true. Diabaikan kalau [isArchived] true —
  /// halaqoh yang sudah diarsipkan tetap menampilkan "Terarsip" apa
  /// pun status liburnya, karena arsip levelnya lebih tinggi daripada
  /// jadwal libur harian.
  final bool isLiburHariIni;

  /// True saat Home sedang dalam mode pilih halaqoh untuk rekap
  /// (dipicu FAB Rekap → pilih jenis rekap) — menampilkan checkbox di
  /// sisi kiri menggantikan menu titik tiga, dan [onTap] jadi toggle
  /// centang alih-alih navigasi ke Daftar Santri. Sama persis polanya
  /// dengan mode pilih santri di `_SantriAktifTab`.
  final bool selectionMode;

  /// Status centang kartu ini saat [selectionMode] true.
  final bool selected;

  /// Label badge status — prioritas Terarsip > Libur > Aktif (lihat
  /// catatan [isLiburHariIni] untuk alasan urutan ini).
  String get _badgeLabel {
    if (isArchived) return 'Terarsip';
    if (isLiburHariIni) return 'Libur';
    return 'Aktif';
  }

  /// Warna badge, selaras dengan [_badgeLabel]: abu-abu (terarsip),
  /// oranye/warning (libur), atau hijau/success (aktif).
  Color get _badgeColor {
    if (isArchived) return AppColors.textSecondary;
    if (isLiburHariIni) return AppColors.warning;
    return AppColors.success;
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
        boxShadow: AppSurfaces.raisedShadows,
      ),
      child: Card(
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            halaqoh.nama,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if ((halaqoh.pondok ?? '').isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              halaqoh.pondok!,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                    AnimatedSwitcher(
                      duration: AppMotion.normal,
                      switchInCurve: AppMotion.easeOut,
                      switchOutCurve: AppMotion.easeOut,
                      transitionBuilder: _fadeScaleTransitionBuilder,
                      // key beda antara mode checkbox vs mode
                      // badge+menu supaya AnimatedSwitcher mendeteksi ini
                      // sebagai child BARU (bukan update child lama) dan
                      // benar-benar menjalankan transisi keluar-masuk,
                      // bukan diam karena dianggap widget yang sama.
                      child: selectionMode
                          ? Checkbox(
                              key: const ValueKey('checkbox'),
                              value: selected,
                              onChanged: (_) => onTap?.call(),
                            )
                          : Row(
                              key: const ValueKey('badge_menu'),
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _badgeColor.withAlpha(28),
                                    borderRadius: BorderRadius.circular(99),
                                    boxShadow: AppSurfaces.compactRaisedShadows,
                                  ),
                                  child: AnimatedSwitcher(
                                    duration: AppMotion.fast,
                                    child: Text(
                                      _badgeLabel,
                                      key: ValueKey(_badgeLabel),
                                      style: TextStyle(
                                        color: _badgeColor,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ),
                                if (onEdit != null ||
                                    onArsipkan != null ||
                                    onAktifkanKembali != null ||
                                    onHapusPermanen != null) ...[
                                  const SizedBox(width: 4),
                                  PopupMenuButton<void>(
                                    tooltip: 'Opsi halaqoh',
                                    padding: EdgeInsets.zero,
                                    icon: Container(
                                      width: 32,
                                      height: 32,
                                      decoration: const BoxDecoration(
                                        color: AppColors.surfaceMuted,
                                        shape: BoxShape.circle,
                                        boxShadow:
                                            AppSurfaces.compactRaisedShadows,
                                      ),
                                      child: const Icon(
                                        Icons.more_vert,
                                        size: 20,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    itemBuilder: (context) => [
                                      if (onEdit != null)
                                        PopupMenuItem<void>(
                                          onTap: onEdit,
                                          child: const Row(
                                            children: [
                                              Icon(
                                                Icons.edit_outlined,
                                                size: 18,
                                                color: AppColors.primary,
                                              ),
                                              SizedBox(width: 10),
                                              Text('Edit Halaqoh'),
                                            ],
                                          ),
                                        ),
                                      if (onArsipkan != null)
                                        PopupMenuItem<void>(
                                          onTap: onArsipkan,
                                          child: const Row(
                                            children: [
                                              Icon(
                                                Icons.archive_outlined,
                                                size: 18,
                                                color: AppColors.textSecondary,
                                              ),
                                              SizedBox(width: 10),
                                              Text('Arsipkan Halaqoh'),
                                            ],
                                          ),
                                        ),
                                      if (onAktifkanKembali != null)
                                        PopupMenuItem<void>(
                                          onTap: onAktifkanKembali,
                                          child: const Row(
                                            children: [
                                              Icon(
                                                Icons.unarchive_outlined,
                                                size: 18,
                                                color: AppColors.primary,
                                              ),
                                              SizedBox(width: 10),
                                              Text('Aktifkan Kembali'),
                                            ],
                                          ),
                                        ),
                                      if (onHapusPermanen != null)
                                        PopupMenuItem<void>(
                                          onTap: onHapusPermanen,
                                          child: const Row(
                                            children: [
                                              Icon(
                                                Icons.delete_outline,
                                                size: 18,
                                                color: Colors.red,
                                              ),
                                              SizedBox(width: 10),
                                              Text(
                                                'Hapus',
                                                style: TextStyle(
                                                  color: Colors.red,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _infoIcon(Icons.groups_outlined),
                    const SizedBox(width: 8),
                    Text('$jumlahSantri santri'),
                    const Spacer(),
                    _infoIcon(Icons.schedule_outlined),
                    const SizedBox(width: 8),
                    Text(
                      'Terakhir ${UiFormatters.shortDateFromSeconds(terakhirSetoranTimestamp ?? halaqoh.updatedAt)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoIcon(IconData icon) {
    return Container(
      width: 30,
      height: 30,
      decoration: const BoxDecoration(
        color: AppColors.surfaceMuted,
        shape: BoxShape.circle,
        boxShadow: AppSurfaces.compactRaisedShadows,
      ),
      child: Icon(icon, size: 16, color: AppColors.textSecondary),
    );
  }
}
