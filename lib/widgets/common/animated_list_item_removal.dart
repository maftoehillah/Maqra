import 'package:flutter/material.dart';

import '../../utils/app_motion.dart';

/// Wrapper diff-aware untuk animasi "keluar" (shrink + fade) saat item
/// hilang dari snapshot list yang datang lewat `Stream`/`StreamBuilder` —
/// Fase E5 (lihat Rencana Perbaikan Motion & UX, Temuan 10 & 11).
///
/// Konteks masalah: layar seperti `SampahScreen` membangun ulang seluruh
/// `ListView` setiap kali stream (Drift) emit snapshot baru. Saat item
/// dipulihkan/dihapus permanen, item itu langsung LENYAP dari frame
/// berikutnya — tidak ada transisi, item lain di bawahnya langsung
/// "lompat" naik mengisi celah.
///
/// SENGAJA BUKAN migrasi ke `AnimatedList`: `AnimatedList` butuh manajemen
/// diff manual di titik yang men-trigger `removeItem` (insert/remove index
/// harus dipanggil eksplisit, bukan cukup emit list baru dari Stream) —
/// itu perubahan arsitektural yang lebih besar dan lebih berisiko
/// terhadap pola Stream-based yang sudah berjalan stabil di seluruh app.
/// Pendekatan di sini murni observasional: `AnimatedListItemGroup`
/// membandingkan snapshot lama vs baru berdasarkan `key`, lalu MENAHAN
/// item yang hilang di tree sebentar (dengan animasi shrink+fade) sebelum
/// benar-benar dilepas dari state lokal. Stream tetap sumber kebenaran
/// tunggal; wrapper ini hanya menunda kapan sebuah item lokal berhenti
/// dirender.
///
/// Cara pakai — bungkus SELURUH kumpulan item (bukan satu-satu manual):
/// ```dart
/// AnimatedListItemGroup<HalaqohData>(
///   items: halaqohList,
///   keyOf: (h) => h.id,
///   itemBuilder: (context, halaqoh, index) => _SampahHalaqohTile(
///     halaqoh: halaqoh,
///   ),
/// )
/// ```
/// `AnimatedListItemGroup` menghasilkan `Column` berisi item lama+baru
/// selama transisi, masing-masing dibungkus [AnimatedListItemRemoval] —
/// pemanggil tidak perlu menyusun `for`-loop manual lagi untuk bagian ini.
class AnimatedListItemGroup<T> extends StatefulWidget {
  const AnimatedListItemGroup({
    required this.items,
    required this.keyOf,
    required this.itemBuilder,
    this.header,
    this.spacing = 10,
    super.key,
  });

  /// Snapshot list TERBARU dari Stream/Provider. Setiap rebuild dengan
  /// list baru, widget ini men-diff terhadap snapshot sebelumnya
  /// berdasarkan [keyOf].
  final List<T> items;

  /// Identitas stabil tiap item (biasanya `.id`) — dipakai untuk
  /// mencocokkan item mana yang bertahan, baru, atau hilang antar
  /// snapshot. HARUS unik dan stabil selama hidup item tersebut.
  final String Function(T item) keyOf;

  /// Builder konten tiap item (tile biasa, tanpa perlu tahu soal
  /// animasi keluar — itu ditangani wrapper ini).
  final Widget Function(BuildContext context, T item, int index) itemBuilder;

  /// Header opsional (mis. judul section "Halaqoh") yang dirender di
  /// atas list. PENTING dipakai lewat parameter ini alih-alih parent
  /// merender judul sendiri berdasar `list.isEmpty` mentah — kalau
  /// parent yang memutuskan, judul akan lenyap SEBELUM item terakhir
  /// selesai animasi keluar (karena parent hanya tahu snapshot stream
  /// terbaru, bukan animasi lokal yang masih berjalan di grup ini).
  /// Header ikut collapse halus bersama grup lewat [AnimatedSize]
  /// ketika grup benar-benar kosong (dua-duanya nol, bukan cuma
  /// [items]).
  final Widget? header;

  /// Jarak vertikal antar item.
  final double spacing;

  @override
  State<AnimatedListItemGroup<T>> createState() =>
      _AnimatedListItemGroupState<T>();
}

class _AnimatedListItemGroupState<T> extends State<AnimatedListItemGroup<T>> {
  // Daftar lokal yang dirender — superset dari widget.items selama ada
  // item yang sedang animasi keluar (item itu tetap di sini sampai
  // _handleRemoved memanggil setState untuk benar-benar membuangnya).
  late List<T> _displayed;

  // Key dari item yang sedang dalam proses animasi keluar di frame ini.
  final Set<String> _removingKeys = {};

  @override
  void initState() {
    super.initState();
    _displayed = List.of(widget.items);
  }

  @override
  void didUpdateWidget(covariant AnimatedListItemGroup<T> oldWidget) {
    super.didUpdateWidget(oldWidget);

    final newKeys = widget.items.map(widget.keyOf).toSet();
    final displayedKeys = _displayed.map(widget.keyOf).toSet();

    // Item baru dari stream yang belum ada di _displayed (mis. baru
    // ditambahkan ke Sampah dari layar lain) — masuk langsung tanpa
    // animasi keluar tentunya, StaggeredListItem di itemBuilder pemanggil
    // yang menangani animasi masuknya.
    final tambahan = widget.items.where(
      (item) => !displayedKeys.contains(widget.keyOf(item)),
    );

    // Item yang sebelumnya tampil tapi sudah tidak ada di snapshot baru
    // → tandai sebagai "sedang menghilang", TAPI tetap di _displayed
    // sampai animasinya selesai (_handleRemoved).
    for (final key in displayedKeys.difference(newKeys)) {
      _removingKeys.add(key);
    }

    setState(() {
      _displayed = [
        // Item yang masih ada di snapshot baru dipakai versi TERBARU
        // (field-nya mungkin berubah, mis. deletedAt), urutan mengikuti
        // urutan _displayed lama supaya item yang sedang shrink tidak
        // melompat posisi.
        for (final old in _displayed)
          if (newKeys.contains(widget.keyOf(old)))
            widget.items.firstWhere(
              (item) => widget.keyOf(item) == widget.keyOf(old),
            )
          else
            old,
        ...tambahan,
      ];
    });
  }

  void _handleRemoved(String key) {
    if (!mounted) return;
    setState(() {
      _removingKeys.remove(key);
      _displayed.removeWhere((item) => widget.keyOf(item) == key);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_displayed.isEmpty) {
      // Grup benar-benar kosong (tidak ada item, termasuk yang sedang
      // animasi keluar) — collapse total termasuk header, dibungkus
      // AnimatedSize supaya transisi terakhir (item terakhir selesai
      // menghilang -> header ikut lenyap) tetap halus, bukan lompatan
      // instan menghapus judul section.
      return const AnimatedSize(
        duration: AppMotion.normal,
        curve: AppMotion.easeInOut,
        alignment: Alignment.topCenter,
        child: SizedBox.shrink(),
      );
    }
    return AnimatedSize(
      duration: AppMotion.normal,
      curve: AppMotion.easeInOut,
      alignment: Alignment.topCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.header != null) widget.header!,
          for (var i = 0; i < _displayed.length; i++)
            Padding(
              key: ValueKey(widget.keyOf(_displayed[i])),
              padding: EdgeInsets.only(
                bottom: i == _displayed.length - 1 ? 0 : widget.spacing,
              ),
              child: AnimatedListItemRemoval(
                removing: _removingKeys.contains(widget.keyOf(_displayed[i])),
                onRemoved: () => _handleRemoved(widget.keyOf(_displayed[i])),
                child: widget.itemBuilder(context, _displayed[i], i),
              ),
            ),
        ],
      ),
    );
  }
}

/// Wrapper animasi keluar untuk satu item. Dipakai internal oleh
/// [AnimatedListItemGroup] — dapat juga dipakai langsung kalau pemanggil
/// sudah mengelola diff list-nya sendiri.
///
/// Saat [removing] berubah dari `false` ke `true`, item mengecil
/// (`SizeTransition`, curve [AppMotion.easeInOut] supaya dua-arah simetris
/// dengan Fase E4) sambil memudar (`FadeTransition`), lalu memanggil
/// [onRemoved] tepat setelah animasi selesai supaya pemanggil boleh
/// membuang item dari state-nya di titik itu — bukan lebih awal, supaya
/// tidak ada "lompatan" mendadak sebelum animasi tuntas.
class AnimatedListItemRemoval extends StatefulWidget {
  const AnimatedListItemRemoval({
    required this.removing,
    required this.onRemoved,
    required this.child,
    super.key,
  });

  final bool removing;
  final VoidCallback onRemoved;
  final Widget child;

  @override
  State<AnimatedListItemRemoval> createState() =>
      _AnimatedListItemRemovalState();
}

class _AnimatedListItemRemovalState extends State<AnimatedListItemRemoval>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  // Keduanya 1 -> 0 seiring _controller berjalan dari 0 -> 1 (mulai
  // animasi keluar): tampil penuh selama item masih normal, mengecil
  // (height factor) SEKALIGUS memudar tepat saat proses menghilang
  // dimulai — dua animasi dikontrol satu Animation yang sama supaya
  // selalu sinkron, tidak ada risiko drift antara ukuran & opacity.
  late final Animation<double> _shrink;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: AppMotion.normal);
    _shrink = Tween<double>(begin: 1, end: 0).animate(
      CurvedAnimation(parent: _controller, curve: AppMotion.easeInOut),
    );
    if (widget.removing) {
      // Item sudah datang dalam kondisi "removing" (jarang terjadi,
      // tapi dijaga supaya konsisten) — langsung mulai dari kondisi
      // tampil penuh lalu animasi keluar di frame berikutnya.
      WidgetsBinding.instance.addPostFrameCallback((_) => _startExit());
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedListItemRemoval oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.removing && !oldWidget.removing) {
      _startExit();
    }
  }

  void _startExit() {
    _controller.forward().whenComplete(() {
      if (mounted) widget.onRemoved();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizeTransition(
      sizeFactor: _shrink,
      alignment: Alignment.topCenter,
      child: FadeTransition(opacity: _shrink, child: widget.child),
    );
  }
}
