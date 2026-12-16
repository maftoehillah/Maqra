import 'package:flutter/material.dart';

import '../../utils/app_theme.dart';

/// Blok shimmer dasar untuk skeleton loading — Fase C (Perceived
/// Performance), lihat Audit Motion & UX Temuan 6 & 13.
///
/// Sengaja pure-Flutter (tidak menambah dependency `shimmer` dari
/// pub.dev) — cukup satu [AnimationController] looping yang
/// menggeser [LinearGradient] lewat [ShaderMask], supaya semua
/// turunan skeleton (card, tile, dsb.) tinggal menyusun kotak
/// [AppSkeleton] tanpa masing-masing punya animasi sendiri (selaras
/// dengan prinsip AppMotion: satu sumber animasi, bukan tambalan
/// per-komponen).
///
/// Dipakai sebagai building block oleh skeleton bentuk spesifik
/// (mis. [HalaqohCardSkeleton], [SantriTileSkeleton]) — lihat file-file
/// terkait di folder yang sama.
class AppSkeleton extends StatefulWidget {
  const AppSkeleton({
    required this.width,
    required this.height,
    this.borderRadius = 8,
    super.key,
  });

  final double width;
  final double height;
  final double borderRadius;

  @override
  State<AppSkeleton> createState() => _AppSkeletonState();
}

/// Satu [AnimationController] per pohon skeleton di-share lewat
/// [_ShimmerClock] (InheritedWidget) supaya seluruh kotak shimmer di
/// satu kartu/list bergerak sinkron, bukan berkedip acak satu sama
/// lain — lihat [ShimmerGroup].
class _AppSkeletonState extends State<AppSkeleton> {
  @override
  Widget build(BuildContext context) {
    final clock = _ShimmerClock.maybeOf(context);
    if (clock == null) {
      // Fallback: dipakai berdiri sendiri tanpa ShimmerGroup — tetap
      // tampil sebagai kotak statis abu-abu, tidak crash.
      return _staticBox();
    }
    return AnimatedBuilder(
      animation: clock.controller,
      builder: (context, _) {
        final t = clock.controller.value;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            // Gradient sempit yang bergerak dari kiri ke kanan
            // melintasi lebar widget — offset digeser lewat `t`
            // (0..1, looping) supaya highlight terasa "menyapu".
            return LinearGradient(
              colors: [
                AppColors.surfaceMuted,
                AppColors.highlight.withAlpha(150),
                AppColors.surfaceMuted,
              ],
              stops: const [0.35, 0.5, 0.65],
              begin: Alignment(-1 - t * 2, 0),
              end: Alignment(1 - t * 2, 0),
            ).createShader(bounds);
          },
          child: _staticBox(color: AppColors.surfaceMuted),
        );
      },
    );
  }

  Widget _staticBox({Color? color}) {
    return Container(
      width: widget.width == double.infinity ? null : widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: color ?? AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(widget.borderRadius),
      ),
    );
  }
}

/// Permukaan kartu untuk skeleton agar placeholder memiliki kedalaman yang
/// sama dengan konten yang akan menggantikannya.
class SkeletonCardSurface extends StatelessWidget {
  const SkeletonCardSurface({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
        boxShadow: AppSurfaces.raisedShadows,
      ),
      child: Card(elevation: 0, child: child),
    );
  }
}

/// Membungkus satu grup skeleton (mis. satu kartu, atau satu item
/// list) supaya semua [AppSkeleton] di dalamnya berbagi satu
/// [AnimationController] shimmer yang sama — dipakai satu kali di
/// level atas tempat skeleton dirender (biasanya langsung menggantikan
/// `Center(child: CircularProgressIndicator())` lama), bukan per-kartu,
/// supaya seluruh layar shimmer serempak.
class ShimmerGroup extends StatefulWidget {
  const ShimmerGroup({required this.child, super.key});

  final Widget child;

  @override
  State<ShimmerGroup> createState() => _ShimmerGroupState();
}

class _ShimmerGroupState extends State<ShimmerGroup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _ShimmerClock(controller: _controller, child: widget.child);
  }
}

class _ShimmerClock extends InheritedWidget {
  const _ShimmerClock({required this.controller, required super.child});

  final AnimationController controller;

  static _ShimmerClock? maybeOf(BuildContext context) {
    return context.getInheritedWidgetOfExactType<_ShimmerClock>();
  }

  @override
  bool updateShouldNotify(_ShimmerClock oldWidget) => false;
}
