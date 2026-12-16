import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../data/local/database.dart';
import '../../data/repositories/rekap_kertas.dart';
import '../../providers/halaqoh_provider.dart';
import '../../providers/santri_provider.dart';
import '../../utils/app_motion.dart';
import '../../utils/app_snackbar.dart';
import '../../utils/app_theme.dart';
import '../../utils/ui_formatters.dart';
import '../../utils/photo_storage_helper.dart';
import '../../widgets/common/empty_state_action_hint.dart';
import '../../widgets/common/notched_bottom_bar.dart';
import '../../widgets/common/santri_tile_skeleton.dart';
import '../../widgets/common/staggered_list_item.dart';
import '../../widgets/rekap/rekap_pilihan_sheet.dart';
import '../rekap/rekap_kertas_terpilih_screen.dart';
import '../santri/profil_santri_screen.dart';
import '../settings/settings_screen.dart';
import 'kelola_libur_screen.dart';
import 'kelola_pencatat_screen.dart';

Widget _softSantriIcon(
  IconData icon, {
  Color color = AppColors.primary,
  double iconSize = 20,
}) {
  return DecoratedBox(
    decoration: BoxDecoration(
      color: color.withAlpha(18),
      shape: BoxShape.circle,
      boxShadow: AppSurfaces.compactRaisedShadows,
    ),
    child: Center(
      child: Icon(icon, color: color, size: iconSize),
    ),
  );
}

Widget _softSantriFieldIcon(IconData icon) {
  return SizedBox(
    width: 48,
    height: 48,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: _softSantriIcon(icon),
    ),
  );
}

class DaftarSantriScreen extends StatefulWidget {
  const DaftarSantriScreen({required this.halaqoh, super.key});

  final HalaqohData halaqoh;

  @override
  State<DaftarSantriScreen> createState() => _DaftarSantriScreenState();
}

/// Sengaja `TabController` manual (bukan `DefaultTabController`) karena
/// `_rekapModeAktif`/`_query` di state ini perlu direset saat pindah tab —
/// listener perpindahan tab hanya bisa didapat dari controller yang
/// dipegang sendiri.
class _DaftarSantriScreenState extends State<DaftarSantriScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _searchController = TextEditingController();
  final Set<String> _selectedSantriIds = {};

  /// Null berarti tidak sedang dalam mode pilih santri untuk rekap.
  /// Non-null menandakan salah satu jenis rekap (Ziyadah / Murojaah /
  /// Semua) sudah dipilih lewat FAB Rekap + [showRekapPilihanSheet],
  /// dan menentukan jenis rekap yang akan dibuka saat "Kirim" ditekan.
  ModeRekapKertas? _rekapModeAktif;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) return;
      // Reset mode pilih & pencarian saat pindah tab — mencegah state
      // "sedang memilih santri untuk rekap" nyangkut dari tab Aktif ke
      // tab Terarsip, tempat aksi itu tidak relevan.
      setState(() {
        _rekapModeAktif = null;
        _selectedSantriIds.clear();
      });
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _showTambahSantriSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      // `_TambahSantriSheet` adalah StatefulWidget sendiri, jadi
      // TextEditingController-nya dibuat di initState() dan di-dispose di
      // dispose() oleh framework sendiri, sinkron dengan lifecycle sheet
      // yang sebenarnya (termasuk animasi penutupan). Sebelumnya
      // controller dibuat di method ini dan di-dispose manual tepat
      // setelah await showModalBottomSheet — padahal Future itu resolve
      // begitu Navigator.pop() dipanggil, sementara sheet masih memutar
      // animasi penutupan dan TextFormField-nya masih ter-attach 1-2
      // frame lagi. Dispose di titik itu menyebabkan "used after being
      // disposed" dan merusak build scope.
      builder: (sheetContext) =>
          _TambahSantriSheet(halaqohId: widget.halaqoh.id),
    );
  }

  void _toggleSelection(String id) {
    setState(() {
      if (!_selectedSantriIds.add(id)) {
        _selectedSantriIds.remove(id);
      }
    });
  }

  /// "Pilih Semua" / "Batalkan Semua" — bertindak atas santri yang
  /// SEDANG TAMPIL di layar saat itu ([idTampil], hasil filter
  /// pencarian aktif kalau ada), bukan seluruh santri di halaqoh ini.
  /// Kalau semua yang tampil sudah tercentang, aksi berikutnya
  /// membatalkan semuanya (toggle) — bukan cuma satu arah "pilih
  /// semua" yang tidak bisa dibalik lewat tombol yang sama.
  void _toggleSelectAll(List<String> idTampil) {
    setState(() {
      final semuaTerpilih =
          idTampil.isNotEmpty && idTampil.every(_selectedSantriIds.contains);
      if (semuaTerpilih) {
        _selectedSantriIds.removeAll(idTampil);
      } else {
        _selectedSantriIds.addAll(idTampil);
      }
    });
  }

  /// Konfirmasi arsip & dialog pindah halaqoh sekarang dipanggil
  /// langsung dari menu titik tiga (`PopupMenuButton`) di setiap item
  /// santri pada tab Aktif — bukan lagi lewat bottom sheet aksi
  /// perantara yang muncul saat long-press.

  Future<void> _konfirmasiArsipkanSantri(SantriData santri) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Arsipkan Santri?'),
        content: Text(
          '"${santri.nama}" akan disembunyikan dari daftar (mis. karena '
          'lulus/pindah). Riwayat setoran tetap tersimpan dan tidak hilang.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Arsipkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<SantriProvider>().arsipkanSantri(santri.id);
      if (!mounted) return;
      AppSnackBar.success(
        context,
        '"${santri.nama}" diarsipkan.',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  Future<void> _konfirmasiAktifkanKembaliSantri(SantriData santri) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Aktifkan Kembali Santri?'),
        content: Text(
          '"${santri.nama}" akan muncul kembali di daftar santri aktif.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Aktifkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<SantriProvider>().aktifkanKembaliSantri(santri.id);
      if (!mounted) return;
      AppSnackBar.success(
        context,
        '"${santri.nama}" diaktifkan kembali.',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  /// Dialog konfirmasi hapus — dipakai dari TIGA tempat: menu titik-tiga
  /// item santri di tab Aktif, tombol hapus di tab Terarsip, dan menu
  /// Profil Santri. [tampilkanSaranArsip] mengontrol apakah pesan
  /// menyarankan "gunakan Arsipkan saja" — hanya relevan kalau dipanggil
  /// dari konteks santri yang MASIH aktif (saran itu tidak masuk akal
  /// kalau santri sudah diarsipkan).
  ///
  /// Sejak fitur Sampah: ini BUKAN hapus permanen instan lagi — santri
  /// dipindah ke Sampah dan bisa dipulihkan dalam 30 hari sebelum
  /// auto-purge. Foto profil SENGAJA tidak dihapus di sini —
  /// [PhotoStorageHelper.hapusFotoSantri] baru dipanggil saat purge
  /// sungguhan, supaya foto masih ada kalau santri dipulihkan.
  Future<void> _konfirmasiHapusPermanenSantri(
    SantriData santri, {
    bool tampilkanSaranArsip = false,
  }) async {
    final pesanDasar =
        '"${santri.nama}" akan dipindah ke Sampah dan dihapus permanen '
        'dalam 30 hari. Sebelum itu, kamu masih bisa memulihkannya lewat '
        'halaman Sampah di Pengaturan.';
    final saranArsip =
        '\n\nUntuk santri lulus/pindah, gunakan "Arsipkan" saja.';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Santri?'),
        content: Text(
          tampilkanSaranArsip ? '$pesanDasar$saranArsip' : pesanDasar,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<SantriProvider>().pindahkanKeSampah(santri.id);
      if (!mounted) return;
      AppSnackBar.success(
        context,
        '"${santri.nama}" dipindah ke Sampah.',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  Future<void> _showPindahHalaqohDialog(SantriData santri) async {
    final halaqohProvider = context.read<HalaqohProvider>();
    final halaqohTujuan = await showDialog<HalaqohData>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Pindahkan "${santri.nama}"'),
        content: SizedBox(
          width: double.maxFinite,
          child: StreamBuilder<List<HalaqohData>>(
            stream: halaqohProvider.streamActiveHalaqoh(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SizedBox(
                  height: 80,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final pilihan = (snapshot.data ?? const <HalaqohData>[])
                  .where((h) => h.id != widget.halaqoh.id)
                  .toList();
              if (pilihan.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Tidak ada halaqoh aktif lain untuk dipilih sebagai '
                    'tujuan.',
                  ),
                );
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < pilihan.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        pilihan[i].nama,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: (pilihan[i].pondok ?? '').isNotEmpty
                          ? Text(
                              pilihan[i].pondok!,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            )
                          : null,
                      onTap: () => Navigator.of(dialogContext).pop(pilihan[i]),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
        ],
      ),
    );
    if (halaqohTujuan == null || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Pindah'),
        content: Text(
          '"${santri.nama}" akan dipindahkan ke "${halaqohTujuan.nama}". '
          'Seluruh riwayat setoran ikut pindah, sehingga rekap grup di '
          'halaqoh baru akan mencakup riwayat lama santri ini juga.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Pindahkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<SantriProvider>().pindahkanSantri(
        santriId: santri.id,
        halaqohIdBaru: halaqohTujuan.id,
      );
      if (!mounted) return;
      AppSnackBar.success(
        context,
        '"${santri.nama}" dipindahkan ke "${halaqohTujuan.nama}".',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  /// Alur FAB Rekap di halaman ini: halaqoh sudah pasti dari konteks
  /// halaman (beda dari FAB Rekap di Home yang perlu pilih halaqoh
  /// dulu), jadi langsung munculkan sheet jenis rekap lalu masuk mode
  /// pilih santri di tab Aktif.
  Future<void> _mulaiRekap() async {
    final mode = await showRekapPilihanSheet(context);
    if (mode == null || !mounted) return;
    if (_tabController.index != 0) _tabController.animateTo(0);
    setState(() {
      _rekapModeAktif = mode;
      _selectedSantriIds.clear();
    });
  }

  void _openSettings() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final sedangPilihSantri = _rekapModeAktif != null;

    // canPop: false saat mode pilih aktif — back gesture/tombol hardware
    // di-intercept lewat onPopInvokedWithResult, supaya menekan back
    // saat sedang memilih santri untuk rekap MEMBATALKAN mode pilih
    // dulu (sama seperti tombol "Batal" di toolbar), bukan langsung
    // keluar dari layar Daftar Santri ini.
    return PopScope(
      canPop: !sedangPilihSantri,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        setState(() {
          _rekapModeAktif = null;
          _selectedSantriIds.clear();
        });
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.halaqoh.nama),
          actions: [
            IconButton(
              tooltip: 'Kelola libur',
              icon: SizedBox(
                width: 36,
                height: 36,
                child: _softSantriIcon(Icons.event_busy_outlined),
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => KelolaLiburScreen(halaqoh: widget.halaqoh),
                  ),
                );
              },
            ),
            IconButton(
              tooltip: 'Kelola pencatat',
              icon: SizedBox(
                width: 36,
                height: 36,
                child: _softSantriIcon(Icons.badge_outlined),
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        KelolaPencatatScreen(halaqoh: widget.halaqoh),
                  ),
                );
              },
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(text: 'Aktif'),
              Tab(text: 'Terarsip'),
            ],
          ),
        ),
        // GestureDetector pembungkus TabBarView: search field di tab
        // "Aktif" adalah TextField biasa yang duduk di body (bukan
        // SearchDelegate/overlay), jadi Flutter tidak otomatis
        // menutup keyboard/unfocus saat area lain di layar disentuh.
        // onTap kosong di sini sengaja dipasang supaya tap di area
        // manapun pada body (list santri, ruang kosong, dsb.) melepas
        // fokus TextField tanpa perlu balik/tekan back dulu. HitTestBehavior
        // .opaque supaya area kosong (bukan cuma widget bergambar/teks)
        // tetap ikut menangkap tap ini.
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => FocusScope.of(context).unfocus(),
          child: TabBarView(
            controller: _tabController,
            children: [
              _SantriAktifTab(
                halaqoh: widget.halaqoh,
                searchController: _searchController,
                query: _query,
                onQueryChanged: (value) => setState(() => _query = value),
                rekapModeAktif: _rekapModeAktif,
                selectedSantriIds: _selectedSantriIds,
                onBatalkanRekap: () {
                  setState(() {
                    _rekapModeAktif = null;
                    _selectedSantriIds.clear();
                  });
                },
                onToggleSelection: _toggleSelection,
                onToggleSelectAll: _toggleSelectAll,
                onPindahHalaqoh: _showPindahHalaqohDialog,
                onArsipkanSantri: _konfirmasiArsipkanSantri,
                onHapusPermanen: (santri) => _konfirmasiHapusPermanenSantri(
                  santri,
                  tampilkanSaranArsip: true,
                ),
              ),
              _SantriTerarsipTab(
                halaqoh: widget.halaqoh,
                onAktifkanKembali: _konfirmasiAktifkanKembaliSantri,
                onHapusPermanen: _konfirmasiHapusPermanenSantri,
              ),
            ],
          ),
        ),
        floatingActionButton: sedangPilihSantri
            ? FloatingActionButton.extended(
                onPressed: _selectedSantriIds.isEmpty
                    ? null
                    : () {
                        final mode = _rekapModeAktif!;
                        final santriIds = _selectedSantriIds.toList();
                        setState(() {
                          _rekapModeAktif = null;
                          _selectedSantriIds.clear();
                        });
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => RekapKertasTerpilihScreen(
                              santriIds: santriIds,
                              mode: mode,
                              halaqohNama: widget.halaqoh.nama,
                            ),
                          ),
                        );
                      },
                icon: const Icon(Icons.send_outlined),
                label: Text('Kirim (${_selectedSantriIds.length})'),
              )
            : FloatingActionButton(
                onPressed: _mulaiRekap,
                tooltip: 'Rekap',
                child: const Icon(Icons.summarize_outlined),
              ),
        bottomNavigationBar: sedangPilihSantri
            ? null
            : NotchedBottomBar(
                centerIcon: Icons.add,
                centerTooltip: 'Tambah santri',
                onCenterTap: _showTambahSantriSheet,
                onBerandaTap: () => Navigator.of(context).pop(),
                onPengaturanTap: _openSettings,
              ),
      ),
    );
  }
}

/// Tab "Aktif" — daftar santri aktif dengan pencarian dan mode pilih
/// untuk rekap kertas (Murojaah / Ziyadah / keduanya). Dipecah dari
/// `_DaftarSantriScreenState` murni supaya `build()` induk tidak
/// menggelembung; semua state yang dibagi (query, selection, mode rekap)
/// tetap dikelola di induk dan diturunkan lewat parameter, bukan
/// diduplikasi di sini.
class _SantriAktifTab extends StatefulWidget {
  const _SantriAktifTab({
    required this.halaqoh,
    required this.searchController,
    required this.query,
    required this.onQueryChanged,
    required this.rekapModeAktif,
    required this.selectedSantriIds,
    required this.onBatalkanRekap,
    required this.onToggleSelection,
    required this.onToggleSelectAll,
    required this.onPindahHalaqoh,
    required this.onArsipkanSantri,
    required this.onHapusPermanen,
  });

  final HalaqohData halaqoh;
  final TextEditingController searchController;
  final String query;
  final ValueChanged<String> onQueryChanged;
  final ModeRekapKertas? rekapModeAktif;
  final Set<String> selectedSantriIds;
  final VoidCallback onBatalkanRekap;
  final ValueChanged<String> onToggleSelection;
  final ValueChanged<List<String>> onToggleSelectAll;
  final ValueChanged<SantriData> onPindahHalaqoh;
  final ValueChanged<SantriData> onArsipkanSantri;
  final ValueChanged<SantriData> onHapusPermanen;

  @override
  State<_SantriAktifTab> createState() => _SantriAktifTabState();
}

// Fase D (Audit Motion & UX): AutomaticKeepAliveClientMixin mencegah
// TabBarView men-dispose subtree tab ini saat pindah ke tab lain. Tapi
// keep-alive TIDAK mencegah build() dipanggil ulang — dan akar
// masalah kedip yang sesungguhnya ada di situ: setiap build() lama
// (sebelum fix ini) memanggil `santriProvider.searchByNama(...)`
// langsung di parameter `stream:` StreamBuilder. `.watch()` di Drift
// (dipanggil oleh searchByNama) mengembalikan instance Stream BARU
// setiap kali dipanggil, bukan stream yang di-cache — jadi StreamBuilder
// mendeteksi `stream` "berubah" tiap build, unsubscribe dari stream
// lama, subscribe ke yang baru, dan sesaat sebelum Drift emit snapshot
// pertama dari stream baru itu, StreamBuilder balik ke
// ConnectionState.waiting. Itulah "kedip" yang terlihat di body saat
// pindah tab — independen dari soal dispose/keep-alive.
//
// Fix: stream di-cache di field State ini, hanya dibuat ulang saat
// `query` (dari search bar, lewat didUpdateWidget) benar-benar
// berubah — bukan setiap kali build() dipanggil untuk alasan lain
// (mis. rebuild dari parent, atau notifikasi keep-alive itu sendiri).
class _SantriAktifTabState extends State<_SantriAktifTab>
    with AutomaticKeepAliveClientMixin<_SantriAktifTab> {
  bool get _selectionMode => widget.rekapModeAktif != null;

  @override
  bool get wantKeepAlive => true;

  late Stream<List<SantriData>> _santriStream;

  @override
  void initState() {
    super.initState();
    _santriStream = context.read<SantriProvider>().searchByNama(
      widget.halaqoh.id,
      widget.query,
    );
  }

  @override
  void didUpdateWidget(_SantriAktifTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Cuma bikin stream baru kalau query atau halaqoh-nya benar-benar
    // beda — bukan setiap didUpdateWidget dipanggil (callback closure
    // seperti onToggleSelection dibuat ulang tiap build parent, tapi
    // itu bukan alasan valid untuk resubscribe stream).
    if (oldWidget.query != widget.query ||
        oldWidget.halaqoh.id != widget.halaqoh.id) {
      setState(() {
        _santriStream = context.read<SantriProvider>().searchByNama(
          widget.halaqoh.id,
          widget.query,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // wajib dipanggil saat pakai keep-alive mixin
    final halaqoh = widget.halaqoh;
    final searchController = widget.searchController;
    final onQueryChanged = widget.onQueryChanged;
    final selectedSantriIds = widget.selectedSantriIds;
    final onBatalkanRekap = widget.onBatalkanRekap;
    final onToggleSelection = widget.onToggleSelection;
    final onToggleSelectAll = widget.onToggleSelectAll;
    final onPindahHalaqoh = widget.onPindahHalaqoh;
    final onArsipkanSantri = widget.onArsipkanSantri;
    final onHapusPermanen = widget.onHapusPermanen;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: TextField(
            controller: searchController,
            decoration: InputDecoration(
              hintText: 'Cari nama santri',
              prefixIcon: _softSantriFieldIcon(Icons.search),
            ),
            onChanged: onQueryChanged,
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: StreamBuilder<List<SantriData>>(
            stream: _santriStream,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SantriListSkeleton();
              }
              final santriList = snapshot.data ?? const <SantriData>[];

              // Toolbar seleksi dipindah ke SINI (dalam StreamBuilder,
              // bukan sejajar di atasnya seperti sebelumnya) — supaya
              // tombol "Pilih Semua" tahu id santri mana saja yang
              // SEDANG TAMPIL (idTampil), termasuk saat pencarian aktif
              // mempersempit daftar. Di luar StreamBuilder, snapshot
              // data belum tersedia sama sekali di titik itu.
              final idTampil = santriList.map((s) => s.id).toList();
              final semuaTerpilih =
                  idTampil.isNotEmpty &&
                  idTampil.every(selectedSantriIds.contains);

              final toolbarSeleksi = _selectionMode
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${selectedSantriIds.length} santri dipilih',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: idTampil.isEmpty
                                ? null
                                : () => onToggleSelectAll(idTampil),
                            child: Text(
                              semuaTerpilih ? 'Batalkan Semua' : 'Pilih Semua',
                            ),
                          ),
                          TextButton(
                            onPressed: onBatalkanRekap,
                            child: const Text('Batal'),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink();

              if (santriList.isEmpty) {
                return Column(
                  children: [
                    toolbarSeleksi,
                    const Expanded(child: _EmptySantriState()),
                  ],
                );
              }
              return Column(
                children: [
                  toolbarSeleksi,
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      itemCount: santriList.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final santri = santriList[index];
                        final selected = selectedSantriIds.contains(santri.id);
                        return StaggeredListItem(
                          // Fase E — QA Motion: key berbasis santri.id
                          // supaya Flutter mengaitkan State (termasuk Hero
                          // di dalamnya) ke santri yang sama saat urutan
                          // list bergeser (mis. sort ulang, filter), bukan
                          // cocok berdasarkan posisi index.
                          key: ValueKey(santri.id),
                          index: index,
                          // Layar ini dibuka lewat Container Transform
                          // (OpenContainer, lihat home_screen.dart) yang
                          // sendiri berdurasi AppMotion.large. Tanpa
                          // startDelay, entrance stagger list ini mulai
                          // berbarengan dengan transform kartu→layar penuh
                          // yang masih berjalan — dua animasi besar berebut
                          // frame di waktu yang sama membuat transisi terasa
                          // ramai/patah. Menunggu transform selesai dulu
                          // membuat keduanya terasa sebagai satu alur gerakan
                          // yang menyatu, bukan dua animasi yang bertabrakan.
                          startDelay: AppMotion.large,
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: _selectionMode
                                ? Checkbox(
                                    value: selected,
                                    onChanged: (_) =>
                                        onToggleSelection(santri.id),
                                  )
                                // Fase D (Audit Motion & UX): tag sama persis
                                // dengan Hero di header ProfilSantriScreen,
                                // dikunci ke santri.id supaya avatar (foto atau
                                // inisial) "terbang" mulus ke profil saat
                                // di-tap, bukan berganti instan. Foto kini juga
                                // ditampilkan di sini (bukan cuma inisial
                                // seperti sebelumnya) — Hero antara dua bentuk
                                // berbeda (inisial di sini vs foto di tujuan)
                                // tetap valid, tapi terasa kurang mulus
                                // dibanding foto-ke-foto, jadi selaraskan dulu
                                // isinya sebelum animasinya.
                                : Hero(
                                    tag: 'santri-foto-${santri.id}',
                                    child: DecoratedBox(
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        boxShadow:
                                            AppSurfaces.compactRaisedShadows,
                                      ),
                                      child: CircleAvatar(
                                        backgroundColor: AppColors.primary
                                            .withAlpha(24),
                                        foregroundColor: AppColors.primary,
                                        backgroundImage:
                                            santri.fotoPath != null &&
                                                File(
                                                  santri.fotoPath!,
                                                ).existsSync()
                                            ? FileImage(File(santri.fotoPath!))
                                            : null,
                                        child:
                                            santri.fotoPath == null ||
                                                !File(
                                                  santri.fotoPath!,
                                                ).existsSync()
                                            ? Text(santri.nama.characters.first)
                                            : null,
                                      ),
                                    ),
                                  ),
                            title: Text(santri.nama),
                            subtitle: Text(
                              UiFormatters.subtitleSantri(
                                kelas: santri.kelas,
                                namaWali: santri.namaWali,
                              ),
                            ),
                            // Menu aksi cepat (Pindah Halaqoh, Arsip) sekarang
                            // lewat titik tiga — konsisten dengan pola di tab
                            // Terarsip dan halaman Halaqoh (HalaqohCard), bukan
                            // lagi long-press. Disembunyikan saat mode pilih
                            // rekap aktif, sama seperti opsi lain di mode itu.
                            trailing: _selectionMode
                                ? null
                                : PopupMenuButton<void>(
                                    tooltip: 'Opsi santri',
                                    padding: EdgeInsets.zero,
                                    icon: SizedBox(
                                      width: 32,
                                      height: 32,
                                      child: _softSantriIcon(
                                        Icons.more_vert,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    itemBuilder: (context) => [
                                      PopupMenuItem<void>(
                                        onTap: () => onPindahHalaqoh(santri),
                                        child: const Row(
                                          children: [
                                            Icon(
                                              Icons.move_down_outlined,
                                              size: 18,
                                              color: AppColors.primary,
                                            ),
                                            SizedBox(width: 10),
                                            Text('Pindah Halaqoh'),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem<void>(
                                        onTap: () => onArsipkanSantri(santri),
                                        child: const Row(
                                          children: [
                                            Icon(
                                              Icons.archive_outlined,
                                              size: 18,
                                              color: AppColors.textSecondary,
                                            ),
                                            SizedBox(width: 10),
                                            Text('Arsip'),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem<void>(
                                        onTap: () => onHapusPermanen(santri),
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
                                              style: TextStyle(color: Colors.red),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                            onTap: _selectionMode
                                ? () => onToggleSelection(santri.id)
                                : () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => ProfilSantriScreen(
                                          santri: santri,
                                          halaqohNama: halaqoh.nama,
                                          halaqohId: halaqoh.id,
                                        ),
                                      ),
                                    );
                                  },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Tab "Terarsip" — daftar santri terarsip di halaqoh ini, dengan opsi
/// "Aktifkan Kembali" dan "Hapus Permanen" per item.
class _SantriTerarsipTab extends StatefulWidget {
  const _SantriTerarsipTab({
    required this.halaqoh,
    required this.onAktifkanKembali,
    required this.onHapusPermanen,
  });

  final HalaqohData halaqoh;
  final ValueChanged<SantriData> onAktifkanKembali;
  final ValueChanged<SantriData> onHapusPermanen;

  @override
  State<_SantriTerarsipTab> createState() => _SantriTerarsipTabState();
}

// Fase D (Audit Motion & UX): sama seperti _SantriAktifTabState di
// atas. AutomaticKeepAliveClientMixin mencegah dispose subtree saat
// pindah tab, TAPI penyebab kedip sesungguhnya adalah stream Drift
// (.watch()) yang dibuat ulang setiap build() — lihat catatan lengkap
// di _SantriAktifTabState. Fix yang sama: cache stream di field State,
// hanya dibuat ulang kalau halaqoh.id benar-benar berubah.
class _SantriTerarsipTabState extends State<_SantriTerarsipTab>
    with AutomaticKeepAliveClientMixin<_SantriTerarsipTab> {
  @override
  bool get wantKeepAlive => true;

  late Stream<List<SantriData>> _santriStream;

  @override
  void initState() {
    super.initState();
    _santriStream = context.read<SantriProvider>().streamArchivedSantri(
      widget.halaqoh.id,
    );
  }

  @override
  void didUpdateWidget(_SantriTerarsipTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.halaqoh.id != widget.halaqoh.id) {
      setState(() {
        _santriStream = context.read<SantriProvider>().streamArchivedSantri(
          widget.halaqoh.id,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // wajib dipanggil saat pakai keep-alive mixin
    final halaqoh = widget.halaqoh;
    final onAktifkanKembali = widget.onAktifkanKembali;
    final onHapusPermanen = widget.onHapusPermanen;

    return StreamBuilder<List<SantriData>>(
      stream: _santriStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SantriListSkeleton();
        }
        final santriList = snapshot.data ?? const <SantriData>[];
        if (santriList.isEmpty) {
          return const _EmptySantriTerarsipState();
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          itemCount: santriList.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final santri = santriList[index];
            return StaggeredListItem(
              // Fase E — QA Motion: sama seperti tab aktif di atas —
              // key berbasis santri.id, bukan posisi index.
              key: ValueKey(santri.id),
              index: index,
              // Sama seperti tab Aktif — layar ini dibuka lewat
              // Container Transform, jadi entrance list ditunda sampai
              // transisi itu selesai supaya tidak bertabrakan.
              startDelay: AppMotion.large,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                // Fase D (Audit Motion & UX): sama seperti tab aktif —
                // lihat catatan Hero di _SantriAktifTab di atas.
                leading: Hero(
                  tag: 'santri-foto-${santri.id}',
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: AppSurfaces.compactRaisedShadows,
                    ),
                    child: CircleAvatar(
                      backgroundColor: AppColors.textSecondary.withAlpha(24),
                      foregroundColor: AppColors.textSecondary,
                      backgroundImage:
                          santri.fotoPath != null &&
                              File(santri.fotoPath!).existsSync()
                          ? FileImage(File(santri.fotoPath!))
                          : null,
                      child:
                          santri.fotoPath == null ||
                              !File(santri.fotoPath!).existsSync()
                          ? Text(santri.nama.characters.first)
                          : null,
                    ),
                  ),
                ),
                title: Text(santri.nama),
                subtitle: Text(
                  UiFormatters.subtitleSantri(
                    kelas: santri.kelas,
                    namaWali: santri.namaWali,
                  ),
                ),
                trailing: PopupMenuButton<void>(
                  tooltip: 'Opsi santri',
                  padding: EdgeInsets.zero,
                  icon: SizedBox(
                    width: 32,
                    height: 32,
                    child: _softSantriIcon(
                      Icons.more_vert,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  itemBuilder: (context) => [
                    PopupMenuItem<void>(
                      onTap: () => onAktifkanKembali(santri),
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
                    PopupMenuItem<void>(
                      onTap: () => onHapusPermanen(santri),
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
                            style: TextStyle(color: Colors.red),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ProfilSantriScreen(
                        santri: santri,
                        halaqohNama: halaqoh.nama,
                        halaqohId: halaqoh.id,
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}

class _TambahSantriSheet extends StatefulWidget {
  const _TambahSantriSheet({required this.halaqohId});

  final String halaqohId;

  @override
  State<_TambahSantriSheet> createState() => _TambahSantriSheetState();
}

class _TambahSantriSheetState extends State<_TambahSantriSheet> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _kelasController = TextEditingController();
  final _waController = TextEditingController();
  final _waliController = TextEditingController();
  String? _fotoPath;

  @override
  void dispose() {
    // Runs exactly once, when the sheet's own Element is actually removed
    // from the tree (after its closing animation completes) — not the
    // instant Navigator.pop() is called. This keeps controller lifetime
    // correctly tied to the widget's real lifetime.
    _namaController.dispose();
    _kelasController.dispose();
    _waController.dispose();
    _waliController.dispose();
    super.dispose();
  }

  String? _required(String? value) {
    if ((value ?? '').trim().isEmpty) return 'Wajib diisi.';
    return null;
  }

  Future<void> _pickFoto() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
    );
    if (!mounted || image == null) return;
    setState(() => _fotoPath = image.path);
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final santriProvider = context.read<SantriProvider>();
      final kelas = _kelasController.text.trim();
      final wa = _waController.text.trim();
      final wali = _waliController.text.trim();
      final santri = await santriProvider.tambahSantri(
        halaqohId: widget.halaqohId,
        nama: _namaController.text.trim(),
        kelas: kelas.isEmpty ? null : kelas,
        noWaWali: wa.isEmpty ? null : wa,
        namaWali: wali.isEmpty ? null : wali,
      );

      // Foto disalin ke folder aplikasi sendiri SETELAH santri
      // tersimpan, karena nama file permanen dikunci ke santriId (baru
      // diketahui setelah insert) — bukan path sementara dari
      // ImagePicker yang bisa hilang atau tidak valid lagi setelah
      // pindah device. Lihat PhotoStorageHelper untuk alasan lengkap.
      if (_fotoPath != null) {
        final fotoPermanen = await PhotoStorageHelper.simpanFotoSantri(
          santriId: santri.id,
          sourcePath: _fotoPath!,
        );
        await santriProvider.ubahDataSantri(
          id: santri.id,
          fotoPath: fotoPermanen,
        );
      }

      if (!mounted) return;
      navigator.pop();
      AppSnackBar.success(context, 'Santri tersimpan.', messenger: messenger);
    } on Exception catch (error) {
      if (!mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tambah Santri',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _namaController,
                decoration: InputDecoration(
                  labelText: 'Nama santri',
                  prefixIcon: _softSantriFieldIcon(Icons.person_outline),
                ),
                validator: _required,
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  'Data di bawah ini opsional — bisa dilengkapi belakangan.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _kelasController,
                decoration: InputDecoration(
                  labelText: 'Kelas (opsional)',
                  prefixIcon: _softSantriFieldIcon(Icons.school_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _waController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'No WA wali (opsional)',
                  prefixIcon: _softSantriFieldIcon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _waliController,
                decoration: InputDecoration(
                  labelText: 'Nama wali (opsional)',
                  prefixIcon: _softSantriFieldIcon(
                    Icons.family_restroom_outlined,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickFoto,
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(_fotoPath == null ? 'Pilih Foto' : 'Foto dipilih'),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _simpan,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Simpan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptySantriState extends StatelessWidget {
  const _EmptySantriState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.primary.withAlpha(18),
                shape: BoxShape.circle,
                boxShadow: AppSurfaces.raisedShadows,
              ),
              child: const Icon(
                Icons.person_add_alt_outlined,
                color: AppColors.primary,
                size: 34,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Belum ada santri',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            const EmptyStateActionHint(
              textSebelum: 'Ketuk tombol ',
              icon: Icons.add,
              textSesudah: ' agar setoran hafalan bisa dicatat.',
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptySantriTerarsipState extends StatelessWidget {
  const _EmptySantriTerarsipState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.textSecondary.withAlpha(18),
                shape: BoxShape.circle,
                boxShadow: AppSurfaces.raisedShadows,
              ),
              child: const Icon(
                Icons.archive_outlined,
                color: AppColors.textSecondary,
                size: 34,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Belum ada santri terarsip',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Santri yang diarsipkan akan muncul di sini.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
