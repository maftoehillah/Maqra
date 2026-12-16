import 'package:flutter/material.dart';

import '../../utils/app_motion.dart';

/// Staggered entrance (fade + slide-up) untuk item `ListView` — Fase C
/// (Perceived Performance), lihat Audit Motion & UX Temuan 13 & Rencana
/// Aksi bagian "Peningkatan Sedang".
///
/// Dipakai membungkus setiap item di `itemBuilder`, dengan [index]
/// dioper apa adanya dari builder — delay antar item dihitung otomatis
/// (`index * _stagger`, dibatasi [maxDelaySteps] supaya list panjang
/// tidak membuat item ke-50 baru muncul detik ke-10).
///
/// Animasi hanya berjalan SEKALI per instance widget (saat pertama kali
/// masuk pohon widget) — rebuild berikutnya (mis. StreamBuilder emit
/// data baru dengan urutan sama) tidak mengulang animasi dari awal,
/// karena `AnimationController` cuma dibuat di `initState`.
class StaggeredListItem extends StatefulWidget {
  const StaggeredListItem({
    required this.index,
    required this.child,
    this.maxDelaySteps = 12,
    this.startDelay = Duration.zero,
    super.key,
  });

  final int index;
  final Widget child;

  /// Batas atas kelipatan delay — item ke-13 dst tetap mulai di delay
  /// yang sama dengan item ke-12, supaya list panjang tidak terasa
  /// lambat memuat seluruhnya.
  final int maxDelaySteps;

  /// Delay tambahan SEBELUM stagger per-item mulai dihitung. Default
  /// nol (perilaku lama, tidak berubah) — dipakai di sebagian besar
  /// layar yang masuk lewat `MaterialPageRoute` biasa/instan.
  ///
  /// Isi dengan `AppMotion.large` (atau durasi transisi page-level yang
  /// relevan) di layar yang dibuka lewat animasi besar seperti
  /// Container Transform (`OpenContainer`) — mis. DaftarSantriScreen.
  /// Tanpa ini, entrance list (fade+slide) langsung berjalan bersamaan
  /// dengan animasi container transform yang sedang berlangsung, dua
  /// animasi besar berebut frame di waktu yang sama sehingga transisi
  /// terasa ramai/kurang mulus alih-alih satu gerakan yang menyatu.
  final Duration startDelay;

  @override
  State<StaggeredListItem> createState() => _StaggeredListItemState();
}

class _StaggeredListItemState extends State<StaggeredListItem>
    with SingleTickerProviderStateMixin {
  static const _stagger = Duration(milliseconds: 30);
  static const _itemDuration = Duration(milliseconds: 260);

  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _itemDuration);
    _fade = CurvedAnimation(parent: _controller, curve: AppMotion.easeOut);
    _slide =
        Tween<Offset>(
          begin: const Offset(0, 0.06),
          end: Offset.zero,
        ).animate(
          CurvedAnimation(parent: _controller, curve: AppMotion.easeOut),
        );

    final steps = widget.index.clamp(0, widget.maxDelaySteps);
    final delay = widget.startDelay + (_stagger * steps);
    if (delay == Duration.zero) {
      _controller.forward();
    } else {
      Future.delayed(delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}