import 'package:flutter/material.dart';

import '../../utils/app_motion.dart';

/// Icon tombol aksi (FAB/Button) yang bertukar mulus antara ikon diam
/// dan indikator "sedang berjalan", dipakai di semua tombol
/// Buat PDF/Kirim di alur rekap: `rekap_kertas_santri_screen.dart`,
/// `rekap_kertas_halaqoh_screen.dart`, `rekap_kertas_terpilih_screen.dart`,
/// dan `rekap_multi_halaqoh_screen.dart`.
///
/// Revisi motion: sebelumnya keempat tempat itu menukar ikon diam dengan
/// `CircularProgressIndicator` yang berputar tanpa henti ("kipas") dan
/// tanpa transisi masuk/keluar — ikon lama hilang seketika, indikator
/// baru muncul seketika. Sekarang pergantiannya satu crossfade+scale
/// (`AnimatedSwitcher`), dan status "sedang berjalan" sendiri berupa
/// tiga titik yang berdenyut bergiliran dari kiri ke kanan — kesannya
/// progres yang tenang, bukan sesuatu yang berputar di tempat.
class LoadingActionIcon extends StatefulWidget {
  const LoadingActionIcon({
    required this.loading,
    required this.icon,
    this.dotColor = Colors.white,
    super.key,
  });

  final bool loading;
  final IconData icon;
  final Color dotColor;

  @override
  State<LoadingActionIcon> createState() => _LoadingActionIconState();
}

class _LoadingActionIconState extends State<LoadingActionIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dotsController;

  @override
  void initState() {
    super.initState();
    _dotsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (widget.loading) _dotsController.repeat();
  }

  @override
  void didUpdateWidget(LoadingActionIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loading && !_dotsController.isAnimating) {
      _dotsController.repeat();
    } else if (!widget.loading && _dotsController.isAnimating) {
      _dotsController.stop();
    }
  }

  @override
  void dispose() {
    _dotsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppMotion.normal,
      switchInCurve: AppMotion.emphasized,
      switchOutCurve: AppMotion.easeOut,
      transitionBuilder: (child, animation) => ScaleTransition(
        scale: animation,
        child: FadeTransition(opacity: animation, child: child),
      ),
      child: widget.loading
          ? SizedBox(
              key: const ValueKey('loading'),
              width: 22,
              height: 20,
              child: AnimatedBuilder(
                animation: _dotsController,
                builder: (context, _) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(3, (i) {
                      // Setiap titik berdenyut dengan fase yang digeser,
                      // menghasilkan efek "berjalan" halus dari kiri ke
                      // kanan, bukan satu bentuk yang berputar di tempat.
                      final t = (_dotsController.value - i * 0.2) % 1.0;
                      final scale =
                          0.5 + 0.5 * (1 - (t - 0.5).abs() * 2).clamp(0.0, 1.0);
                      return Transform.scale(
                        scale: scale,
                        child: Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: widget.dotColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      );
                    }),
                  );
                },
              ),
            )
          : Icon(widget.icon, key: const ValueKey('idle')),
    );
  }
}

/// Alias khusus tombol "Buat PDF" — titik berdenyut memakai warna
/// putih (dipakai di atas FAB/FilledButton berlatar `AppColors.primary`)
/// kecuali [dotColor] di-override, mis. saat tombolnya `OutlinedButton`
/// berlatar terang.
class PdfFabIcon extends StatelessWidget {
  const PdfFabIcon({
    required this.sedangMembuatPdf,
    this.dotColor = Colors.white,
    super.key,
  });

  final bool sedangMembuatPdf;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    return LoadingActionIcon(
      loading: sedangMembuatPdf,
      icon: Icons.picture_as_pdf_outlined,
      dotColor: dotColor,
    );
  }
}
