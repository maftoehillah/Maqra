import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/local/database.dart';
import '../../providers/halaqoh_provider.dart';
import '../../utils/app_theme.dart';

/// Bottom sheet pilih halaqoh (multi-select), khusus dipanggil dari FAB
/// Rekap di Home — sebelum sheet jenis rekap ([showRekapPilihanSheet])
/// muncul, sebab dari Home belum diketahui halaqoh mana yang mau
/// direkap (beda dari FAB Rekap di Daftar Santri, yang halaqohnya
/// sudah pasti dari konteks halaman).
///
/// User bisa mencentang satu atau beberapa halaqoh sekaligus lalu
/// menekan "Lanjut" — kalau cuma satu yang dicentang, alur berikutnya
/// (lihat `HomeScreen._mulaiRekap`) membuka [RekapKertasHalaqohScreen]
/// langsung seperti sebelumnya; kalau lebih dari satu, membuka
/// `RekapMultiHalaqohScreen` dengan satu tab per halaqoh.
///
/// Mengembalikan `List<HalaqohData>` yang dicentang (tidak pernah
/// kosong kalau "Lanjut" ditekan, karena tombolnya dinonaktifkan saat
/// belum ada centang), atau `null` kalau sheet ditutup tanpa menekan
/// "Lanjut" (swipe-down / tap di luar).
Future<List<HalaqohData>?> showRekapHalaqohPilihSheet(BuildContext context) {
  return showModalBottomSheet<List<HalaqohData>>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => const _RekapHalaqohPilihSheetContent(),
  );
}

class _RekapHalaqohPilihSheetContent extends StatefulWidget {
  const _RekapHalaqohPilihSheetContent();

  @override
  State<_RekapHalaqohPilihSheetContent> createState() =>
      _RekapHalaqohPilihSheetContentState();
}

class _RekapHalaqohPilihSheetContentState
    extends State<_RekapHalaqohPilihSheetContent> {
  final Set<String> _dicentang = {};

  /// Daftar halaqoh terbaru dari [StreamBuilder] — disimpan di sini
  /// (bukan di-query ulang lewat `.first` saat "Lanjut" ditekan) supaya
  /// hasil yang dikembalikan pasti konsisten dengan apa yang user lihat
  /// dan centang di layar, tanpa subscribe stream kedua.
  List<HalaqohData> _halaqohList = const [];

  // Di-cache di initState (bukan dibuat inline di StreamBuilder) —
  // sebelumnya `stream:` memanggil streamActiveHalaqoh() langsung di
  // build(), sehingga setiap kali _toggle() memanggil setState (tiap
  // centang/uncentang checkbox — sama sekali tidak berhubungan dengan
  // data halaqoh itu sendiri), seluruh daftar checkbox kedip balik ke
  // "memuat" sesaat karena Stream baru diresubscribe.
  late final Stream<List<HalaqohData>> _halaqohStream;

  @override
  void initState() {
    super.initState();
    _halaqohStream = context.read<HalaqohProvider>().streamActiveHalaqoh();
  }

  void _toggle(HalaqohData halaqoh) {
    setState(() {
      if (_dicentang.contains(halaqoh.id)) {
        _dicentang.remove(halaqoh.id);
      } else {
        _dicentang.add(halaqoh.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      minChildSize: 0.3,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pilih Halaqoh',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Centang satu atau beberapa halaqoh yang ingin direkap.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: StreamBuilder<List<HalaqohData>>(
                  stream: _halaqohStream,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final halaqohList = snapshot.data ?? const <HalaqohData>[];
                    _halaqohList = halaqohList;
                    if (halaqohList.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.all(28),
                        child: Text(
                          'Belum ada halaqoh aktif untuk direkap.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      );
                    }
                    return ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
                      itemCount: halaqohList.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final halaqoh = halaqohList[index];
                        final dicentang = _dicentang.contains(halaqoh.id);
                        return CheckboxListTile(
                          value: dicentang,
                          onChanged: (_) => _toggle(halaqoh),
                          controlAffinity: ListTileControlAffinity.leading,
                          secondary: DecoratedBox(
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: AppSurfaces.compactRaisedShadows,
                            ),
                            child: const CircleAvatar(
                              backgroundColor: AppColors.surfaceMuted,
                              foregroundColor: AppColors.primary,
                              child: Icon(Icons.groups_outlined, size: 20),
                            ),
                          ),
                          title: Text(halaqoh.nama),
                          subtitle: (halaqoh.pondok ?? '').isNotEmpty
                              ? Text(halaqoh.pondok!)
                              : null,
                        );
                      },
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _dicentang.isEmpty
                        ? null
                        : () {
                            final terpilih = _halaqohList
                                .where((h) => _dicentang.contains(h.id))
                                .toList();
                            Navigator.of(context).pop(terpilih);
                          },
                    child: Text(
                      _dicentang.isEmpty
                          ? 'Lanjut'
                          : 'Lanjut (${_dicentang.length})',
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
