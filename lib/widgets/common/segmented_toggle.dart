import 'package:flutter/material.dart';

import '../../utils/app_motion.dart';
import '../../utils/app_theme.dart';

/// Toggle tersegmentasi generik (2+ opsi berdampingan, satu terpilih).
///
/// Fase B — Konsistensi Komponen (lihat Audit Motion & UX, Temuan 7):
/// sebelum widget ini ada, terdapat empat implementasi toggle
/// Mingguan/Bulanan yang identik secara visual namun dipelihara
/// terpisah — `_SegmentKertas` (di `rekap_kertas_halaqoh_screen.dart`,
/// `rekap_kertas_terpilih_screen.dart`, dan `rekap_kertas_santri_screen.dart`)
/// serta `_SegmentMultiHalaqoh` (`rekap_multi_halaqoh_screen.dart`).
/// Semuanya kini digantikan widget ini.
///
/// Catatan penting: tampilan widget ini SENGAJA berbeda dari
/// `_SegmentedToggle` privat di `form_setoran_screen.dart` (indikator
/// terpilih memenuhi seluruh latar segmen di sana vs. border+isi solid
/// di sini) — keduanya menyelesaikan kasus visual yang berbeda, jadi
/// tidak digabung dalam refactor ini. `SegmentedToggle<T>` di sini
/// khusus menggantikan pola border-outline milik keempat toggle
/// Mingguan/Bulanan yang identik.
///
/// Dipakai dengan generic [T] apa pun (biasanya enum) lewat [value],
/// [options] (urutan Map menentukan urutan tampil), dan [onChanged].
///
/// Revisi motion: sebelumnya setiap segmen adalah `AnimatedContainer`
/// independen yang meng-animasi warna latarnya sendiri-sendiri —
/// terlihat seperti dua kotak "berkedip" gantian, bukan satu gerakan
/// yang menyatu. Sekarang ada satu pill indikator (`AnimatedAlign`)
/// yang meluncur di lapisan bawah dari posisi segmen lama ke posisi
/// segmen baru, dengan label yang crossfade tipis di atasnya — kesan
/// akhirnya satu gerakan slide yang mulus, bukan dua transisi warna
/// terpisah.
class SegmentedToggle<T> extends StatelessWidget {
  const SegmentedToggle({
    required this.value,
    required this.options,
    required this.onChanged,
    super.key,
  });

  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final entries = options.entries.toList();
    final selectedIndex = entries.indexWhere((e) => e.key == value);
    final count = entries.length;

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
        boxShadow: AppSurfaces.compactRaisedShadows,
      ),
      child: Stack(
        children: [
          // Pill indikator — satu-satunya elemen yang bergerak. Posisinya
          // dihitung sebagai fraksi lebar (0..1) lalu digeser dengan
          // AnimatedAlign, jadi pergerakannya selalu meluncur horizontal
          // mengikuti lebar Stack ini apa pun ukurannya.
          AnimatedAlign(
            duration: AppMotion.normal,
            curve: AppMotion.emphasized,
            alignment: Alignment(
              count > 1 ? (selectedIndex / (count - 1)) * 2 - 1 : 0,
              0,
            ),
            child: FractionallySizedBox(
              widthFactor: 1 / count,
              child: Container(
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: AppSurfaces.compactRaisedShadows,
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < entries.length; i++)
                Expanded(
                  child: _Segment(
                    label: entries[i].value,
                    selected: i == selectedIndex,
                    onTap: () => onChanged(entries[i].key),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 38,
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: AppMotion.fast,
            curve: AppMotion.easeOut,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
            child: Text(label),
          ),
        ),
      ),
    );
  }
}
