import 'package:flutter/material.dart';

import '../../utils/app_motion.dart';
import '../../utils/app_theme.dart';

/// Bottom bar dengan tombol bulat "+" mengambang di tengah (notch),
/// dipasang manual sebagai `bottomNavigationBar` di setiap Scaffold
/// halaman utama (Home, Daftar Santri) — bukan lewat satu shell
/// navigator bersama, karena halaman-halaman itu berada di level
/// Navigator yang berbeda (root vs push biasa via MaterialPageRoute).
///
/// Tombol "Beranda" & "Pengaturan" selalu berfungsi sama di halaman
/// manapun bar ini dipasang: [onBerandaTap] biasanya `pop()` satu
/// langkah kalau sedang tidak di Home, dan [onPengaturanTap] selalu
/// push ke SettingsScreen. Tombol tengah aksinya sepenuhnya
/// kontekstual lewat [centerIcon]/[centerTooltip]/[onCenterTap] —
/// "Tambah Halaqoh" di Home, "Tambah Santri" di Daftar Santri, dst.
///
/// Bar ini murni presentational; visibilitasnya (disembunyikan saat
/// mode pilih santri aktif) diatur oleh pemanggil lewat kondisi biasa
/// (mis. `bottomNavigationBar: sedangPilih ? null : NotchedBottomBar(...)`)
/// bukan lewat parameter di sini, supaya transisi hilang/muncul
/// sepenuhnya ditentukan oleh Scaffold pemanggil.
class NotchedBottomBar extends StatelessWidget {
  const NotchedBottomBar({
    required this.centerIcon,
    required this.centerTooltip,
    required this.onCenterTap,
    required this.onBerandaTap,
    required this.onPengaturanTap,
    this.berandaSelected = false,
    this.pengaturanSelected = false,
    super.key,
  });

  final IconData centerIcon;
  final String centerTooltip;
  final VoidCallback onCenterTap;
  final VoidCallback onBerandaTap;
  final VoidCallback onPengaturanTap;

  /// True kalau sedang berada persis di tab/halaman Beranda atau
  /// Pengaturan — dipakai untuk menyorot ikon yang aktif. Keduanya
  /// sengaja bisa false bersamaan (mis. saat di Daftar Santri, yang
  /// bukan salah satu dari dua tab utama itu).
  final bool berandaSelected;
  final bool pengaturanSelected;

  static const double _barHeight = 64;
  static const double _notchButtonSize = 56;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _barHeight + _notchButtonSize / 2,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SizedBox(
                  height: _barHeight,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(
                        AppSurfaces.cardRadius,
                      ),
                      boxShadow: AppSurfaces.raisedShadows,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _NavIcon(
                            icon: Icons.home_outlined,
                            selectedIcon: Icons.home,
                            label: 'Beranda',
                            selected: berandaSelected,
                            onTap: onBerandaTap,
                          ),
                        ),
                        const SizedBox(width: _notchButtonSize),
                        Expanded(
                          child: _NavIcon(
                            icon: Icons.settings_outlined,
                            selectedIcon: Icons.settings,
                            label: 'Pengaturan',
                            selected: pengaturanSelected,
                            onTap: onPengaturanTap,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: _barHeight - _notchButtonSize / 2,
            child: Tooltip(
              message: centerTooltip,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: AppSurfaces.raisedShadows,
                ),
                child: Material(
                  color: AppColors.primary,
                  shape: const CircleBorder(),
                  child: InkWell(
                    onTap: onCenterTap,
                    customBorder: const CircleBorder(),
                    child: SizedBox(
                      width: _notchButtonSize,
                      height: _notchButtonSize,
                      child: Icon(centerIcon, color: Colors.white, size: 26),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavIcon extends StatelessWidget {
  const _NavIcon({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.textSecondary;
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: AppMotion.fast,
            curve: AppMotion.easeOut,
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.primary.withAlpha(26)
                  : AppColors.surfaceMuted,
              shape: BoxShape.circle,
              boxShadow: AppSurfaces.compactRaisedShadows,
            ),
            child: Center(
              child: AnimatedSwitcher(
                duration: AppMotion.fast,
                child: Icon(
                  selected ? selectedIcon : icon,
                  key: ValueKey(selected),
                  color: color,
                  size: 22,
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          AnimatedDefaultTextStyle(
            duration: AppMotion.fast,
            curve: AppMotion.easeOut,
            style: TextStyle(color: color, fontSize: 12),
            child: Text(label),
          ),
        ],
      ),
    );
  }
}
