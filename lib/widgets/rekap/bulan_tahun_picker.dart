import 'package:flutter/material.dart';

import '../../utils/app_motion.dart';
import '../../utils/app_theme.dart';

/// Nama bulan Indonesia, disingkat 3 huruf — dipakai grid bulan di
/// [showBulanTahunSheet]. Duplikat sengaja dari daftar nama bulan
/// penuh yang sudah ada di beberapa layar rekap (mis.
/// `rekap_kertas_halaqoh_screen.dart`) karena kebutuhannya beda:
/// singkatan 3 huruf khusus label chip grid, bukan nama penuh label
/// "Juli 2026" di atas tabel.
const _namaBulanSingkat = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// Nama bulan Indonesia lengkap — dipakai label pill
/// [BulanTahunPicker] ("Juli 2026").
const namaBulanLengkap = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

/// Satu bulan+tahun terpilih — dipakai sebagai state periode di
/// layar-layar rekap kertas (Santri, Halaqoh/Multi-Halaqoh, Terpilih),
/// menggantikan `DateTime.now()` hardcode yang dipakai sebelumnya.
///
/// Sengaja bukan `DateTime` biasa supaya tidak ada ambiguitas field
/// `day` (selalu berarti "bulan ini", tanggal 1 s.d. akhir bulan),
/// dan supaya perbandingan dua periode (`==`) tidak bergantung pada
/// jam/menit/detik seperti `DateTime`.
@immutable
class BulanTahun {
  const BulanTahun({required this.bulan, required this.tahun})
    : assert(bulan >= 1 && bulan <= 12, 'bulan harus 1-12');

  /// 1 = Januari, 12 = Desember.
  final int bulan;
  final int tahun;

  /// Bulan+tahun berjalan (hari ini) — dipakai sebagai nilai awal
  /// default di semua layar rekap, menggantikan perilaku lama yang
  /// selalu bulan berjalan tanpa bisa diganti.
  factory BulanTahun.sekarang() {
    final sekarang = DateTime.now();
    return BulanTahun(bulan: sekarang.month, tahun: sekarang.year);
  }

  /// Rentang tanggal (hari pertama s.d. hari terakhir) bulan ini —
  /// dipakai langsung menggantikan `_rentang`/`rentang` getter yang
  /// dulu dihitung inline dari `DateTime.now()` di setiap layar rekap.
  ({DateTime dari, DateTime sampai}) get rentang {
    final dari = DateTime(tahun, bulan, 1);
    final sampai = DateTime(tahun, bulan + 1, 0);
    return (dari: dari, sampai: sampai);
  }

  /// "Juli 2026" — label ringkas dipakai pill dan (lewat
  /// `_labelBulanTahun` masing-masing layar) label di atas tabel rekap.
  String get label => '${namaBulanLengkap[bulan - 1]} $tahun';

  BulanTahun tambahBulan(int delta) {
    final totalBulan = (bulan - 1) + delta;
    final bulanBaru = totalBulan % 12; // Dart: selalu 0-11 untuk pembagi positif
    final tahunBaru = tahun + (totalBulan - bulanBaru) ~/ 12;
    return BulanTahun(bulan: bulanBaru + 1, tahun: tahunBaru);
  }

  BulanTahun gantiTahun(int tahunBaru) =>
      BulanTahun(bulan: bulan, tahun: tahunBaru);

  @override
  bool operator ==(Object other) =>
      other is BulanTahun && other.bulan == bulan && other.tahun == tahun;

  @override
  int get hashCode => Object.hash(bulan, tahun);
}

/// Pill periode bulan+tahun (Varian B) — tap untuk buka
/// [showBulanTahunSheet]. Dipasang di atas konten (di bawah AppBar)
/// pada layar-layar rekap kertas (Santri, Halaqoh/Multi-Halaqoh,
/// Terpilih), menggantikan periode bulan berjalan yang sebelumnya
/// tidak bisa diganti sama sekali.
class BulanTahunPicker extends StatelessWidget {
  const BulanTahunPicker({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final BulanTahun value;
  final ValueChanged<BulanTahun> onChanged;

  Future<void> _bukaSheet(BuildContext context) async {
    final hasil = await showBulanTahunSheet(context, awal: value);
    if (hasil != null) onChanged(hasil);
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _bukaSheet(context),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.border, width: 0.5),
              borderRadius: BorderRadius.circular(20),
              boxShadow: AppSurfaces.compactRaisedShadows,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 15,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  value.label,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.keyboard_arrow_down,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Membuka bottom sheet pilih bulan+tahun (grid 3 kolom x 4 baris +
/// navigasi tahun panah kiri/kanan) — Varian B dari mockup desain.
/// Mengembalikan [BulanTahun] yang dipilih, atau `null` kalau sheet
/// ditutup tanpa memilih (swipe-down / tap di luar).
Future<BulanTahun?> showBulanTahunSheet(
  BuildContext context, {
  required BulanTahun awal,
}) {
  return showModalBottomSheet<BulanTahun>(
    context: context,
    builder: (sheetContext) => _BulanTahunSheetContent(awal: awal),
  );
}

class _BulanTahunSheetContent extends StatefulWidget {
  const _BulanTahunSheetContent({required this.awal});

  final BulanTahun awal;

  @override
  State<_BulanTahunSheetContent> createState() =>
      _BulanTahunSheetContentState();
}

class _BulanTahunSheetContentState extends State<_BulanTahunSheetContent> {
  late int _tahunTampil = widget.awal.tahun;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () => setState(() => _tahunTampil--),
                    icon: const Icon(Icons.chevron_left),
                    color: AppColors.textPrimary,
                    tooltip: 'Tahun sebelumnya',
                  ),
                  Text(
                    '$_tahunTampil',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _tahunTampil++),
                    icon: const Icon(Icons.chevron_right),
                    color: AppColors.textPrimary,
                    tooltip: 'Tahun berikutnya',
                  ),
                ],
              ),
              const SizedBox(height: 4),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.7,
                children: [
                  for (var bulan = 1; bulan <= 12; bulan++)
                    _ChipBulan(
                      label: _namaBulanSingkat[bulan - 1],
                      terpilih:
                          bulan == widget.awal.bulan &&
                          _tahunTampil == widget.awal.tahun,
                      onTap: () => Navigator.of(context).pop(
                        BulanTahun(bulan: bulan, tahun: _tahunTampil),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChipBulan extends StatelessWidget {
  const _ChipBulan({
    required this.label,
    required this.terpilih,
    required this.onTap,
  });

  final String label;
  final bool terpilih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.easeOut,
          decoration: BoxDecoration(
            color: terpilih ? AppColors.primary : AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
            border: terpilih
                ? null
                : Border.all(color: AppColors.border, width: 0.5),
            boxShadow: terpilih ? AppSurfaces.compactRaisedShadows : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: terpilih ? FontWeight.w600 : FontWeight.w500,
              color: terpilih ? Colors.white : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}