import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/local/database.dart';
import '../../providers/halaqoh_provider.dart';
import '../../providers/libur_provider.dart';
import '../../providers/santri_provider.dart';
import '../../utils/app_theme.dart';
import '../../widgets/common/app_skeleton.dart';
import '../../widgets/common/halaqoh_card.dart';
import '../../widgets/common/halaqoh_card_skeleton.dart';
import '../../widgets/common/staggered_list_item.dart';
import 'kelola_libur_screen.dart';

/// Layar daftar halaqoh untuk masuk ke riwayat libur SATU halaqoh
/// tertentu — dibuka lewat tombol "Kelola libur" di AppBar Home
/// (`HomeScreen`), dengan `Navigator.push` biasa (transisi slide
/// bawaan Flutter).
///
/// Sebelumnya layar ini mode centang massal (pilih beberapa halaqoh,
/// catat libur identik ke semuanya sekaligus). Diganti total jadi list
/// navigasi biasa — tap satu halaqoh langsung membuka
/// [KelolaLiburScreen] untuk halaqoh itu — supaya alurnya sama persis
/// dengan tombol "Kelola libur" di AppBar `DaftarSantriScreen`: pilih
/// halaqoh dulu (kalau belum di dalam satu halaqoh spesifik), lalu
/// kelola riwayat libur (tambah/edit/hapus satu per satu) di
/// [KelolaLiburScreen], bukan form terpisah untuk "libur massal".
class PilihHalaqohLiburScreen extends StatefulWidget {
  const PilihHalaqohLiburScreen({super.key});

  @override
  State<PilihHalaqohLiburScreen> createState() =>
      _PilihHalaqohLiburScreenState();
}

class _PilihHalaqohLiburScreenState extends State<PilihHalaqohLiburScreen> {
  // Di-cache di initState — instance Stream baru tiap rebuild bikin
  // StreamBuilder resubscribe di waktu tak terduga (pola sama dengan
  // KelolaLiburScreen/KelolaPencatatScreen/HomeScreen).
  late final Stream<List<HalaqohData>> _halaqohStream;

  @override
  void initState() {
    super.initState();
    _halaqohStream = context.read<HalaqohProvider>().streamActiveHalaqoh();
  }

  void _bukaKelolaLibur(HalaqohData halaqoh) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => KelolaLiburScreen(halaqoh: halaqoh),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Libur')),
      body: StreamBuilder<List<HalaqohData>>(
        stream: _halaqohStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            // Bukan HalaqohListSkeleton siap-pakai — widget itu paddingnya
            // dikunci untuk layar ber-FAB (HomeScreen). Layar ini tidak
            // punya FAB, jadi susun manual dari HalaqohCardSkeleton dengan
            // padding yang sama persis dengan ListView.separated asli di
            // bawah (Fase E2 audit motion, Temuan "loading-state
            // inconsistency").
            return ShimmerGroup(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                itemCount: 4,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, _) => const HalaqohCardSkeleton(),
              ),
            );
          }
          final halaqohList = snapshot.data ?? const <HalaqohData>[];

          if (halaqohList.isEmpty) {
            return const _EmptyHalaqoh();
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: halaqohList.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final halaqoh = halaqohList[index];
              return StaggeredListItem(
                // Sama seperti pola di HomeScreen (_HalaqohListItem):
                // key di level StaggeredListItem/itemBuilder supaya
                // Flutter mencocokkan ITEM LIST berdasarkan identitas
                // halaqoh (bukan posisi index) saat list berubah antar
                // rebuild. Terpisah dari key konstruktor
                // _HalaqohLiburListItem di bawah — itu untuk menjaga
                // State/stream internal widget itu sendiri (jumlah
                // santri) tetap stabil.
                key: ValueKey(halaqoh.id),
                index: index,
                child: _HalaqohLiburListItem(
                  key: ValueKey(halaqoh.id),
                  halaqoh: halaqoh,
                  onTap: () => _bukaKelolaLibur(halaqoh),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _EmptyHalaqoh extends StatelessWidget {
  const _EmptyHalaqoh();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.groups_outlined,
              size: 48,
              color: AppColors.textSecondary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 12),
            const Text(
              'Belum ada halaqoh aktif',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Item kartu halaqoh untuk layar pilih libur — StatefulWidget
/// tersendiri (bukan dibangun inline di `itemBuilder`) supaya stream
/// jumlah santri per halaqoh punya identitas State yang stabil lewat
/// `key: ValueKey(halaqoh.id)` di pemanggil, sama pola dengan
/// `_HalaqohListItem` di HomeScreen dan versi sebelumnya file ini.
class _HalaqohLiburListItem extends StatefulWidget {
  const _HalaqohLiburListItem({
    required super.key,
    required this.halaqoh,
    required this.onTap,
  });

  final HalaqohData halaqoh;
  final VoidCallback onTap;

  @override
  State<_HalaqohLiburListItem> createState() => _HalaqohLiburListItemState();
}

class _HalaqohLiburListItemState extends State<_HalaqohLiburListItem> {
  late Stream<List<SantriData>> _santriStream;
  late Stream<bool> _liburStream;

  @override
  void initState() {
    super.initState();
    _subscribeStream();
  }

  @override
  void didUpdateWidget(covariant _HalaqohLiburListItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.halaqoh.id != widget.halaqoh.id) {
      _subscribeStream();
    }
  }

  void _subscribeStream() {
    _santriStream = context.read<SantriProvider>().streamByHalaqoh(
      widget.halaqoh.id,
    );
    // Sama seperti badge "Libur" di kartu halaqoh Home
    // (_HalaqohListItemState) — kartu di layar pilih-halaqoh-untuk-
    // kelola-libur ini juga harus menampilkan status libur hari ini,
    // bukan cuma "Aktif" statis, supaya user langsung tahu halaqoh
    // mana yang sedang libur sebelum masuk ke KelolaLiburScreen.
    _liburStream = context.read<LiburProvider>().streamAdaLiburGlobalPadaTanggal(
      halaqohId: widget.halaqoh.id,
      tanggal: DateTime.now(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<SantriData>>(
      stream: _santriStream,
      builder: (context, santriSnapshot) {
        return StreamBuilder<bool>(
          stream: _liburStream,
          builder: (context, liburSnapshot) {
            return HalaqohCard(
              halaqoh: widget.halaqoh,
              jumlahSantri: santriSnapshot.data?.length ?? 0,
              // terakhirSetoranTimestamp sengaja dibiarkan null — layar
              // ini untuk memilih halaqoh yang mau dikelola liburnya,
              // bukan meninjau aktivitas setoran, jadi info itu kurang
              // relevan di sini (beda konteks dengan kartu di Home).
              // HalaqohCard sudah valid menampilkan fallback tanggal dari
              // `halaqoh.updatedAt`.
              isLiburHariIni: liburSnapshot.data ?? false,
              onTap: widget.onTap,
            );
          },
        );
      },
    );
  }
}
