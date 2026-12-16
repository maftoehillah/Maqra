import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/local/database.dart';
import '../../data/repositories/rekap_kertas.dart';
import '../../providers/halaqoh_provider.dart';
import '../../providers/libur_provider.dart';
import '../../providers/santri_provider.dart';
import '../../providers/setoran_provider.dart';
import '../../utils/app_motion.dart';
import '../../utils/app_snackbar.dart';
import '../../utils/app_theme.dart';
import '../../widgets/common/empty_state_action_hint.dart';
import '../../widgets/common/halaqoh_card.dart';
import '../../widgets/common/halaqoh_card_skeleton.dart';
import '../../widgets/common/notched_bottom_bar.dart';
import '../../widgets/common/staggered_list_item.dart';
import '../../widgets/rekap/rekap_pilihan_sheet.dart';
import '../halaqoh/daftar_santri_screen.dart';
import '../halaqoh/pilih_halaqoh_libur_screen.dart';
import '../rekap/rekap_kertas_halaqoh_screen.dart';
import '../rekap/rekap_multi_halaqoh_screen.dart';
import '../settings/settings_screen.dart';

Widget _softIconContainer(IconData icon, {double iconSize = 20}) {
  return DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.primary.withAlpha(18),
      shape: BoxShape.circle,
      boxShadow: AppSurfaces.compactRaisedShadows,
    ),
    child: Center(
      child: Icon(icon, color: AppColors.primary, size: iconSize),
    ),
  );
}

Widget _softFieldIcon(IconData icon) {
  return SizedBox(
    width: 48,
    height: 48,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: _softIconContainer(icon),
    ),
  );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

/// Sengaja `TabController` manual (bukan `DefaultTabController`) — pola
/// sama seperti `_DaftarSantriScreenState` (lihat catatan di sana):
/// mode pilih rekap (`_rekapModeAktif`) & seleksi checkbox harus
/// direset saat pindah tab Aktif <-> Terarsip, karena rekap hanya
/// relevan untuk halaqoh aktif — listener perpindahan tab hanya bisa
/// didapat dari controller yang dipegang sendiri.
class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) return;
      // Reset mode pilih rekap saat pindah ke tab Terarsip — FAB
      // Rekap/Kirim hanya relevan untuk halaqoh aktif, bukan yang
      // sedang diarsipkan (arsip beda dari Sampah — lihat catatan di
      // HalaqohCard.isArchived).
      _batalkanRekap();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  final Set<String> _selectedHalaqohIds = {};

  /// Daftar halaqoh aktif terbaru dari [StreamBuilder] di
  /// [_HalaqohListView] — dilaporkan balik ke sini lewat
  /// `onHalaqohListChanged` supaya FAB "Kirim" (yang tinggal di level
  /// [Scaffold] induk, bukan di dalam body, supaya tetap mengambang
  /// benar) tahu objek `HalaqohData` lengkap dari id yang dicentang,
  /// tanpa perlu subscribe stream kedua di sini.
  List<HalaqohData> _halaqohListTerbaru = const [];

  /// Null berarti tidak sedang dalam mode pilih halaqoh untuk rekap.
  /// Non-null menandakan jenis rekap (Ziyadah / Murojaah / Semua) sudah
  /// dipilih lewat FAB Rekap + [showRekapPilihanSheet], dan menentukan
  /// jenis rekap yang akan dibuka saat "Kirim" ditekan — pola ini sama
  /// persis dengan `_rekapModeAktif` di `_DaftarSantriScreenState`,
  /// supaya alur pilih halaqoh di Home terasa konsisten dengan alur
  /// pilih santri di Daftar Santri (checkbox di tempat, tanpa bottom
  /// sheet pilih terpisah).
  ModeRekapKertas? _rekapModeAktif;

  void _toggleHalaqohSelection(String id) {
    setState(() {
      if (!_selectedHalaqohIds.add(id)) {
        _selectedHalaqohIds.remove(id);
      }
    });
  }

  /// "Pilih Semua" / "Batalkan Semua" untuk halaqoh — sama seperti
  /// [_toggleSelection]/[_toggleSelectAll] di
  /// `_DaftarSantriScreenState`: bertindak atas [idTampil] (halaqoh
  /// yang sedang tampil di list saat itu), toggle dua arah berdasarkan
  /// apakah semuanya sudah tercentang atau belum.
  void _toggleHalaqohSelectAll(List<String> idTampil) {
    setState(() {
      final semuaTerpilih =
          idTampil.isNotEmpty && idTampil.every(_selectedHalaqohIds.contains);
      if (semuaTerpilih) {
        _selectedHalaqohIds.removeAll(idTampil);
      } else {
        _selectedHalaqohIds.addAll(idTampil);
      }
    });
  }

  Future<void> _showTambahHalaqohSheet() {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _TambahHalaqohSheet(),
    );
  }

  void _openSettings() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
  }

  /// Alur FAB Rekap dari Home: pilih jenis rekap dulu lewat
  /// [showRekapPilihanSheet] (sheet ini tetap dipertahankan — beda
  /// dari sheet pilih HALAQOH yang sekarang dihapus), lalu masuk mode
  /// pilih halaqoh langsung di layar Home ini (checkbox per kartu +
  /// FAB "Kirim (N)"), sama seperti alur pilih santri di Daftar
  /// Santri — bukan lagi lewat bottom sheet [showRekapHalaqohPilihSheet]
  /// terpisah.
  Future<void> _mulaiRekap() async {
    final mode = await showRekapPilihanSheet(context);
    if (mode == null || !mounted) return;
    setState(() {
      _rekapModeAktif = mode;
      _selectedHalaqohIds.clear();
    });
  }

  void _batalkanRekap() {
    setState(() {
      _rekapModeAktif = null;
      _selectedHalaqohIds.clear();
    });
  }

  /// Dipanggil saat FAB "Kirim" ditekan — daftar halaqoh terpilih
  /// diambil dari [_halaqohListTerbaru] (state terbaru yang dilaporkan
  /// [_HalaqohListView], konsisten dengan apa yang sedang dilihat &
  /// dicentang user di layar).
  void _kirimRekap() {
    final mode = _rekapModeAktif;
    if (mode == null) return;
    final halaqohTerpilih = _halaqohListTerbaru
        .where((h) => _selectedHalaqohIds.contains(h.id))
        .toList();
    if (halaqohTerpilih.isEmpty) return;

    setState(() {
      _rekapModeAktif = null;
      _selectedHalaqohIds.clear();
    });

    if (halaqohTerpilih.length == 1) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RekapKertasHalaqohScreen(
            halaqoh: halaqohTerpilih.first,
            mode: mode,
          ),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            RekapMultiHalaqohScreen(halaqohList: halaqohTerpilih, mode: mode),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sedangPilihHalaqoh = _rekapModeAktif != null;

    // Pola sama persis dengan PopScope di DaftarSantriScreen — back
    // gesture/tombol hardware saat mode pilih halaqoh aktif
    // membatalkan mode pilih dulu, bukan langsung keluar dari Home.
    return PopScope(
      canPop: !sedangPilihHalaqoh,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _batalkanRekap();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Halaqoh Saya'),
          actions: [
            // Disembunyikan saat mode pilih rekap aktif (sedangPilihHalaqoh)
            // supaya tidak ada dua aksi mode-masuk yang tumpang tindih di
            // AppBar yang sama.
            if (!sedangPilihHalaqoh)
              IconButton(
                tooltip: 'Kelola libur',
                icon: SizedBox(
                  width: 36,
                  height: 36,
                  child: _softIconContainer(Icons.event_busy_outlined),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PilihHalaqohLiburScreen(),
                    ),
                  );
                },
              ),
          ],
          // Fase E4 audit motion (Temuan "AppBar.bottom TabBar
          // muncul/hilang instan"): Scaffold.appBar.bottom TIDAK
          // dianimasikan otomatis oleh Flutter — sebelumnya TabBar
          // hilang/muncul dalam satu frame saat toggle mode pilih. `bottom`
          // butuh `PreferredSizeWidget` (bukan sembarang Widget), jadi
          // dibungkus `PreferredSize` dengan tinggi TETAP
          // (kTextTabBarHeight, konstanta resmi Flutter untuk TabBar teks)
          // — collapse tinggi-ke-nol ditangani DI DALAM lewat
          // `AnimatedSize`, bukan lewat preferredSize itu sendiri (yang
          // harus statis, dihitung sebelum animasi berjalan).
          // `AnimatedOpacity` dalamnya membuat TabBar fade duluan sebelum
          // ruangnya collapse, supaya tidak terlihat "gepeng" mendadak.
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(kTextTabBarHeight),
            child: AnimatedSize(
              duration: AppMotion.normal,
              curve: AppMotion.easeInOut,
              alignment: Alignment.topCenter,
              child: AnimatedOpacity(
                duration: AppMotion.fast,
                curve: AppMotion.easeOut,
                opacity: sedangPilihHalaqoh ? 0 : 1,
                child: sedangPilihHalaqoh
                    ? const SizedBox(width: double.infinity, height: 0)
                    : TabBar(
                        controller: _tabController,
                        tabs: const [
                          Tab(text: 'Aktif'),
                          Tab(text: 'Terarsip'),
                        ],
                      ),
              ),
            ),
          ),
        ),
        // Fase E4 audit motion (Temuan "body swap TabBarView <-> list
        // instan"): Scaffold TIDAK menganimasikan perubahan `body` secara
        // default — swap antara TabBarView dan _HalaqohListView polos
        // sebelumnya terjadi dalam satu frame, terasa seperti "potongan"
        // alih-alih transisi.
        //
        // PageTransitionSwitcher (bukan AnimatedSwitcher biasa) — dipakai
        // khusus karena FadeThroughTransition butuh SECONDARY animation
        // (child lama fade-out sedikit lebih cepat sebelum child baru
        // fade-in-scale) untuk terlihat benar; AnimatedSwitcher.
        // transitionBuilder hanya menyediakan SATU Animation, tidak cukup
        // untuk API FadeThroughTransition. PageTransitionSwitcher dari
        // package `animations` (sudah dipakai OpenContainer di file yang
        // sama) menyediakan keduanya dengan benar — lihat dokumentasi
        // resmi Flutter "Animations in Flutter" codelab.
        //
        // CATATAN STATE: _HalaqohListView (yang menyimpan Stream santri
        // di initState) TETAP di-dispose & dibuat ulang saat toggle mode
        // — ini bukan regresi baru dari perubahan ini, itu SUDAH jadi
        // perilaku sebelumnya (tanpa animasi sama sekali, widget-nya juga
        // sudah diganti instan tiap toggle karena berpindah parent
        // struktural: berdiri sendiri di mode seleksi vs di dalam
        // TabBarView di mode normal). Perubahan ini murni menambah
        // transisi visual di atas perilaku lifecycle yang sudah ada,
        // tidak mengubahnya. _tabController sendiri AMAN tidak reset
        // karena hidup di _HomeScreenState (parent), bukan di dalam
        // TabBarView yang di-swap ini.
        body: PageTransitionSwitcher(
          duration: AppMotion.large,
          transitionBuilder: (child, animation, secondaryAnimation) {
            return FadeThroughTransition(
              animation: animation,
              secondaryAnimation: secondaryAnimation,
              child: child,
            );
          },
          child: sedangPilihHalaqoh
              ? _HalaqohListView(
                  key: const ValueKey('halaqoh-selection-mode'),
                  selectionMode: true,
                  selectedHalaqohIds: _selectedHalaqohIds,
                  onToggleSelection: _toggleHalaqohSelection,
                  onToggleSelectAll: _toggleHalaqohSelectAll,
                  onBatalkanRekap: _batalkanRekap,
                  onListChanged: (list) => _halaqohListTerbaru = list,
                )
              : TabBarView(
                  key: const ValueKey('halaqoh-tab-mode'),
                  controller: _tabController,
                  children: [
                    _HalaqohListView(
                      selectionMode: false,
                      selectedHalaqohIds: _selectedHalaqohIds,
                      onToggleSelection: _toggleHalaqohSelection,
                      onToggleSelectAll: _toggleHalaqohSelectAll,
                      onBatalkanRekap: _batalkanRekap,
                      onListChanged: (list) => _halaqohListTerbaru = list,
                    ),
                    const _HalaqohTerarsipTab(),
                  ],
                ),
        ),
        floatingActionButton: sedangPilihHalaqoh
            ? FloatingActionButton.extended(
                onPressed: _selectedHalaqohIds.isEmpty ? null : _kirimRekap,
                icon: const Icon(Icons.send_outlined),
                label: Text('Kirim (${_selectedHalaqohIds.length})'),
              )
            : FloatingActionButton(
                onPressed: _mulaiRekap,
                tooltip: 'Rekap',
                child: const Icon(Icons.summarize_outlined),
              ),
        // Fase E4 audit motion (Temuan "bottomNavigationBar hilang total
        // tanpa animasi"): sama seperti AppBar.bottom di atas —
        // `bottomNavigationBar` juga tidak dianimasikan Scaffold secara
        // default. Beda dari `bottom`, di sini tidak perlu
        // `PreferredSizeWidget` (cukup `Widget?` biasa), jadi
        // `AnimatedSize` + `AnimatedOpacity` bisa langsung dipasang tanpa
        // wrapper tambahan.
        bottomNavigationBar: AnimatedSize(
          duration: AppMotion.normal,
          curve: AppMotion.easeInOut,
          alignment: Alignment.bottomCenter,
          child: AnimatedOpacity(
            duration: AppMotion.fast,
            curve: AppMotion.easeOut,
            opacity: sedangPilihHalaqoh ? 0 : 1,
            child: sedangPilihHalaqoh
                ? const SizedBox(width: double.infinity, height: 0)
                : NotchedBottomBar(
                    centerIcon: Icons.add,
                    centerTooltip: 'Tambah halaqoh',
                    onCenterTap: _showTambahHalaqohSheet,
                    onBerandaTap: () {},
                    onPengaturanTap: _openSettings,
                    berandaSelected: true,
                  ),
          ),
        ),
      ),
    );
  }
}

/// Form "Tambah Halaqoh" di dalam modal bottom sheet — sengaja jadi
/// StatefulWidget tersendiri (bukan method yang membangun widget tree
/// inline di _HomeScreenState) supaya lifecycle TextEditingController
/// dikelola oleh Flutter sendiri lewat initState/dispose. Sebelumnya
/// controller dibuat & di-dispose manual di dalam method async pembuka
/// sheet, yang rentan balapan kalau FAB "+" tertekan lebih dari sekali
/// sebelum sheet pertama selesai animasi keluar — controller sheet lama
/// bisa ke-dispose duluan padahal TextFormField-nya masih hidup sebentar,
/// memicu "TextEditingController was used after being disposed" yang lalu
/// menjalar jadi assertion framework ('_dependents.isEmpty').
class _TambahHalaqohSheet extends StatefulWidget {
  const _TambahHalaqohSheet();

  @override
  State<_TambahHalaqohSheet> createState() => _TambahHalaqohSheetState();
}

class _TambahHalaqohSheetState extends State<_TambahHalaqohSheet> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _pondokController = TextEditingController();
  final _pencatatController = TextEditingController();
  bool _sedangMenyimpan = false;

  @override
  void dispose() {
    _namaController.dispose();
    _pondokController.dispose();
    _pencatatController.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sedangMenyimpan = true);
    try {
      await context.read<HalaqohProvider>().buatHalaqohBaru(
        namaHalaqoh: _namaController.text.trim(),
        pondok: _pondokController.text.trim(),
        namaPencatatUtama: _pencatatController.text.trim(),
      );
      if (!mounted) return;
      navigator.pop();
      AppSnackBar.success(context, 'Halaqoh tersimpan.', messenger: messenger);
    } on Exception catch (error) {
      if (mounted) {
        AppSnackBar.error(context, error.toString(), messenger: messenger);
      }
    } finally {
      if (mounted) setState(() => _sedangMenyimpan = false);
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
                'Tambah Halaqoh',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _namaController,
                decoration: InputDecoration(
                  labelText: 'Nama halaqoh',
                  prefixIcon: _softFieldIcon(Icons.groups_outlined),
                ),
                validator: (value) =>
                    (value ?? '').trim().isEmpty ? 'Nama wajib diisi.' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _pondokController,
                decoration: InputDecoration(
                  labelText: 'Nama pondok (opsional)',
                  prefixIcon: _softFieldIcon(Icons.mosque_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _pencatatController,
                decoration: InputDecoration(
                  labelText: 'Nama pencatat utama',
                  prefixIcon: _softFieldIcon(Icons.edit_note_outlined),
                ),
                validator: (value) =>
                    (value ?? '').trim().isEmpty ? 'Nama wajib diisi.' : null,
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _sedangMenyimpan ? null : _simpan,
                  icon: _sedangMenyimpan
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.save_outlined),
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

// Sama seperti KelolaPencatatScreen/_SantriAktifTabState: StatefulWidget
// (bukan Stateless) supaya stream bisa di-cache sekali di initState(),
// BUKAN dipanggil langsung sebagai parameter `stream:` StreamBuilder
// dari build(). Sebelumnya widget ini StatelessWidget dan memanggil
// `provider.streamActiveHalaqoh()` langsung di build() — setiap kali
// _HomeScreenState memanggil setState() (mis. _toggleHalaqohSelection
// tiap centang/uncentang kartu, atau _batalkanRekap saat "Batal"
// ditekan), _HalaqohListView rebuild, dan _repository mengembalikan
// instance Stream BARU tiap dipanggil (pola sama yang sudah
// didokumentasikan & diperbaiki di KelolaPencatatScreen/
// _SantriAktifTabState). StreamBuilder mendeteksi `stream` berubah,
// unsubscribe dari stream lama & subscribe ke yang baru, dan sesaat
// sebelum snapshot pertama dari stream baru itu datang, StreamBuilder
// balik ke ConnectionState.waiting — itulah glitch/kedip balik ke
// skeleton loading yang terlihat setiap kali toggle centang atau tekan
// Batal, independen dari AnimatedSwitcher transisi normal↔pilih di
// _HalaqohListItem (yang sudah benar, lihat catatan di sana).
class _HalaqohListView extends StatefulWidget {
  const _HalaqohListView({
    super.key,
    required this.selectionMode,
    required this.selectedHalaqohIds,
    required this.onToggleSelection,
    required this.onToggleSelectAll,
    required this.onBatalkanRekap,
    required this.onListChanged,
  });

  final bool selectionMode;
  final Set<String> selectedHalaqohIds;
  final ValueChanged<String> onToggleSelection;
  final ValueChanged<List<String>> onToggleSelectAll;
  final VoidCallback onBatalkanRekap;

  /// Dipanggil setiap kali [StreamBuilder] di bawah menerima data baru
  /// — melaporkan daftar halaqoh aktif terkini ke `_HomeScreenState`
  /// supaya FAB "Kirim" (di level Scaffold induk) tahu objek
  /// `HalaqohData` lengkap dari id yang dicentang user.
  final ValueChanged<List<HalaqohData>> onListChanged;

  @override
  State<_HalaqohListView> createState() => _HalaqohListViewState();
}

class _HalaqohListViewState extends State<_HalaqohListView> {
  late final Stream<List<HalaqohData>> _halaqohStream;

  @override
  void initState() {
    super.initState();
    _halaqohStream = context.read<HalaqohProvider>().streamActiveHalaqoh();
  }

  void _bukaEditHalaqohSheet(BuildContext context, HalaqohData halaqoh) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EditHalaqohSheet(halaqoh: halaqoh),
    );
  }

  Future<void> _konfirmasiArsipkan(
    BuildContext context,
    HalaqohData halaqoh,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Arsipkan Halaqoh?'),
        content: Text(
          '"${halaqoh.nama}" akan disembunyikan dari daftar aktif. '
          'Data santri dan riwayat setoran di dalamnya tetap tersimpan '
          'dan tidak hilang.',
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
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<HalaqohProvider>().arsipkanHalaqoh(halaqoh.id);
      if (!context.mounted) return;
      AppSnackBar.success(
        context,
        '"${halaqoh.nama}" diarsipkan.',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!context.mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  /// Sejak fitur Sampah: ini BUKAN hapus permanen instan lagi — halaqoh
  /// (beserta santri di dalamnya, satu paket) dipindah ke Sampah dan
  /// bisa dipulihkan dalam 30 hari sebelum auto-purge. Lihat
  /// [HalaqohProvider.pindahkanKeSampahHalaqoh].
  Future<void> _konfirmasiHapusPermanen(
    BuildContext context,
    HalaqohData halaqoh,
    int jumlahSantri,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Halaqoh?'),
        content: Text(
          '"${halaqoh.nama}" beserta $jumlahSantri santri di dalamnya akan '
          'dipindah ke Sampah dan dihapus permanen dalam 30 hari. Sebelum '
          'itu, kamu masih bisa memulihkannya lewat halaman Sampah di '
          'Pengaturan.',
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
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<HalaqohProvider>().pindahkanKeSampahHalaqoh(
        halaqoh.id,
      );
      if (!context.mounted) return;
      AppSnackBar.success(
        context,
        '"${halaqoh.nama}" dipindah ke Sampah.',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!context.mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<HalaqohData>>(
      stream: _halaqohStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const HalaqohListSkeleton();
        }
        final halaqohList = snapshot.data ?? const <HalaqohData>[];
        // Dipanggil di setiap build (bukan di dalam setState) — cuma
        // assignment field biasa di parent, dibaca nanti saat FAB
        // "Kirim" ditekan, jadi aman dipanggil selama proses build ini.
        widget.onListChanged(halaqohList);

        if (halaqohList.isEmpty) {
          return const _EmptyHalaqohState();
        }
        final idTampil = halaqohList.map((h) => h.id).toList();
        final semuaTerpilih =
            idTampil.isNotEmpty &&
            idTampil.every(widget.selectedHalaqohIds.contains);
        return Column(
          children: [
            if (widget.selectionMode)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${widget.selectedHalaqohIds.length} halaqoh dipilih',
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                    TextButton(
                      onPressed: () => widget.onToggleSelectAll(idTampil),
                      child: Text(
                        semuaTerpilih ? 'Batalkan Semua' : 'Pilih Semua',
                      ),
                    ),
                    TextButton(
                      onPressed: widget.onBatalkanRekap,
                      child: const Text('Batal'),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                itemCount: halaqohList.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final halaqoh = halaqohList[index];
                  return StaggeredListItem(
                    // Fase E — QA Motion: key di sini (level
                    // StaggeredListItem/itemBuilder) supaya Flutter
                    // mencocokkan ITEM LIST berdasarkan identitas
                    // halaqoh, bukan posisi index, saat list
                    // di-reorder/di-filter antar rebuild. Ini terpisah
                    // dari `key` yang required di konstruktor
                    // _HalaqohListItem (lihat dokumentasi class-nya)
                    // — itu untuk menjaga State/stream internal widget
                    // itu sendiri tetap stabil. Keduanya perlu diisi,
                    // di lapisan masing-masing.
                    key: ValueKey(halaqoh.id),
                    index: index,
                    child: _HalaqohListItem(
                      key: ValueKey(halaqoh.id),
                      halaqoh: halaqoh,
                      selectionMode: widget.selectionMode,
                      selected: widget.selectedHalaqohIds.contains(halaqoh.id),
                      onToggleSelection: () =>
                          widget.onToggleSelection(halaqoh.id),
                      onEdit: (context) =>
                          _bukaEditHalaqohSheet(context, halaqoh),
                      onArsipkan: (context) =>
                          _konfirmasiArsipkan(context, halaqoh),
                      onHapusPermanen: (context, jumlahSantri) =>
                          _konfirmasiHapusPermanen(
                            context,
                            halaqoh,
                            jumlahSantri,
                          ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Satu item kartu halaqoh di daftar Home, dengan stream jumlah santri
/// & terakhir setoran yang di-cache sendiri (StatefulWidget + key per
/// halaqoh.id) — sebelumnya kedua StreamBuilder ini dibuat inline di
/// itemBuilder milik `_HalaqohListView`, sehingga setiap kali
/// selectionMode/selectedHalaqohIds di-setState di `_HomeScreenState`
/// (mis. toggle centang satu kartu), SELURUH list rebuild dan tiap kartu
/// resubscribe ke stream baru → kedip balik ke "memuat" sesaat, persis
/// pola yang sama dengan bug StreamBuilder di DaftarSantriScreen (dan
/// bug serupa — stream daftar halaqoh itu sendiri, bukan stream
/// per-kartu — yang sudah diperbaiki di `_HalaqohListViewState` di
/// atas). Dengan widget + key tersendiri, identitas State (dan stream
/// di dalamnya) tetap stabil walau parent rebuild.
class _HalaqohListItem extends StatefulWidget {
  const _HalaqohListItem({
    required super.key,
    required this.halaqoh,
    required this.selectionMode,
    required this.selected,
    required this.onToggleSelection,
    required this.onEdit,
    required this.onArsipkan,
    required this.onHapusPermanen,
  });

  final HalaqohData halaqoh;
  final bool selectionMode;
  final bool selected;
  final VoidCallback onToggleSelection;
  final void Function(BuildContext context) onEdit;
  final void Function(BuildContext context) onArsipkan;
  final void Function(BuildContext context, int jumlahSantri) onHapusPermanen;

  @override
  State<_HalaqohListItem> createState() => _HalaqohListItemState();
}

class _HalaqohListItemState extends State<_HalaqohListItem> {
  late Stream<List<SantriData>> _santriStream;
  late Stream<int?> _setoranStream;
  late Stream<bool> _liburStream;

  @override
  void initState() {
    super.initState();
    _subscribeStreams();
  }

  @override
  void didUpdateWidget(covariant _HalaqohListItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.halaqoh.id != widget.halaqoh.id) {
      _subscribeStreams();
    }
  }

  void _subscribeStreams() {
    _santriStream = context.read<SantriProvider>().streamByHalaqoh(
      widget.halaqoh.id,
    );
    _setoranStream = context
        .read<SetoranProvider>()
        .streamLatestSetoranTimestamp(widget.halaqoh.id);
    // Badge status "Libur" di kartu — libur GLOBAL (bukan personal
    // santri) yang mencakup HARI INI. Tanggal diambil sekali saat
    // subscribe (bukan dihitung ulang tiap build), konsisten dengan
    // pola caching stream lain di sini — cukup, karena query-nya
    // sendiri sudah reaktif lewat Drift .watch() terhadap perubahan
    // data Libur, bukan terhadap pergantian jam/hari real-time (kasus
    // app dibiarkan terbuka lewat tengah malam dianggap tidak kritis
    // untuk badge ini, sama seperti kartu lain yang juga tidak
    // auto-refresh terhadap pergantian hari).
    _liburStream = context
        .read<LiburProvider>()
        .streamAdaLiburGlobalPadaTanggal(
          halaqohId: widget.halaqoh.id,
          tanggal: DateTime.now(),
        );
  }

  @override
  Widget build(BuildContext context) {
    final halaqoh = widget.halaqoh;
    return StreamBuilder<List<SantriData>>(
      stream: _santriStream,
      builder: (context, santriSnapshot) {
        return StreamBuilder<int?>(
          stream: _setoranStream,
          builder: (context, setoranSnapshot) {
            return StreamBuilder<bool>(
              stream: _liburStream,
              builder: (context, liburSnapshot) {
                final isLiburHariIni = liburSnapshot.data ?? false;
                return _buildCard(
                  context,
                  halaqoh: halaqoh,
                  santriSnapshot: santriSnapshot,
                  setoranSnapshot: setoranSnapshot,
                  isLiburHariIni: isLiburHariIni,
                );
              },
            );
          },
        );
      },
    );
  }

  /// Isi asli build() — di-extract jadi method terpisah supaya
  /// penambahan `StreamBuilder<bool>` untuk status libur di atas tidak
  /// menambah satu level nesting lagi ke badan widget yang sudah
  /// cukup dalam (AnimatedSwitcher > OpenContainer > HalaqohCard).
  Widget _buildCard(
    BuildContext context, {
    required HalaqohData halaqoh,
    required AsyncSnapshot<List<SantriData>> santriSnapshot,
    required AsyncSnapshot<int?> setoranSnapshot,
    required bool isLiburHariIni,
  }) {
    // Fase D (Audit Motion & UX, Temuan 1 & Roadmap Fase D):
    // Container Transform menggantikan MaterialPageRoute polos
    // untuk navigasi HalaqohCard → DaftarSantriScreen, memberi
    // "koneksi visual" antara kartu dan layar detail alih-alih
    // potongan instan.
    //
    // Hanya dipakai saat TIDAK selectionMode — saat selectionMode
    // aktif, tap di kartu adalah toggle centang (bukan navigasi),
    // jadi Container Transform tidak relevan dan kita jatuh balik
    // ke HalaqohCard polos. Kedua cabang sengaja dijaga tetap
    // structurally berbeda (bukan cuma beda parameter) supaya
    // OpenContainer tidak pernah ada di tree saat kartu berfungsi
    // sebagai checkbox.
    //
    // Karena kedua cabang structurally berbeda, Flutter meng-
    // unmount widget lama dan mount widget baru begitu
    // selectionMode berubah (bukan sekadar update parameter di
    // widget yang sama) — tanpa pembungkus animasi, ini terlihat
    // sebagai potongan instan tepat saat mode pilih rekap
    // dinyalakan/dimatikan, beda dengan transisi checkbox↔badge
    // DI DALAM HalaqohCard sendiri yang sudah dibungkus
    // AnimatedSwitcher (lihat halaqoh_card.dart). AnimatedSwitcher
    // di sini menutup celah itu: fade+scale singkat (AppMotion
    // .normal, setara kelas transisi expand/collapse card lain di
    // app — bukan AppMotion.large yang khusus untuk Container
    // Transform page-level di bawahnya) setiap kali cabang
    // berganti, supaya masuk/keluar mode pilih terasa selaras
    // dengan mulusnya transisi lain di kartu ini, bukan potongan
    // mendadak.
    return AnimatedSwitcher(
      duration: AppMotion.normal,
      switchInCurve: AppMotion.easeOut,
      switchOutCurve: AppMotion.easeOut,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.97, end: 1).animate(animation),
          child: child,
        ),
      ),
      child: widget.selectionMode
          ? HalaqohCard(
              key: const ValueKey('selection'),
              halaqoh: halaqoh,
              jumlahSantri: santriSnapshot.data?.length ?? 0,
              terakhirSetoranTimestamp: setoranSnapshot.data,
              isLiburHariIni: isLiburHariIni,
              selectionMode: true,
              selected: widget.selected,
              onTap: widget.onToggleSelection,
            )
          : OpenContainer<void>(
              key: const ValueKey('normal'),
              transitionType: ContainerTransitionType.fade,
              // AppMotion.large dinaikkan ke 400ms (dari 350ms)
              // khusus supaya transform kartu→layar penuh ini
              // terasa lebih mulus — transform sebesar ini butuh
              // sedikit lebih banyak waktu daripada
              // micro-interaction biasa supaya mata bisa
              // mengikuti gerakannya. Lihat catatan di
              // AppMotion.large untuk detail.
              transitionDuration: AppMotion.large,
              openColor: AppColors.background,
              closedColor: AppColors.surface,
              closedElevation: 0,
              closedShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
              ),
              // tappable: false — HalaqohCard sudah punya InkWell
              // + PopupMenuButton sendiri (Arsipkan/Hapus). Kalau
              // OpenContainer dibiarkan tappable, seluruh area
              // kartu (termasuk area popup menu) jadi tap target
              // ganda, dan tap di menu titik tiga berisiko ikut
              // memicu buka container. Trigger manual lewat onTap
              // HalaqohCard saja, yang sudah correctly di luar
              // area InkWell milik PopupMenuButton.
              tappable: false,
              openBuilder: (context, _) => DaftarSantriScreen(halaqoh: halaqoh),
              closedBuilder: (closedContext, openContainer) => HalaqohCard(
                halaqoh: halaqoh,
                jumlahSantri: santriSnapshot.data?.length ?? 0,
                terakhirSetoranTimestamp: setoranSnapshot.data,
                isLiburHariIni: isLiburHariIni,
                onTap: openContainer,
                onEdit: () => widget.onEdit(closedContext),
                onArsipkan: () => widget.onArsipkan(closedContext),
                onHapusPermanen: () => widget.onHapusPermanen(
                  closedContext,
                  santriSnapshot.data?.length ?? 0,
                ),
              ),
            ),
    );
  }
}

/// Tab "Terarsip" di Halaqoh Saya — daftar halaqoh yang diarsipkan, dengan
/// opsi "Aktifkan Kembali" dan "Hapus" (masuk Sampah) per item. Pola dan
/// isinya diadaptasi dari `HalaqohTerarsipScreen` lama (dulu diakses dari
/// Settings) — layar itu sendiri sudah dihapus, digantikan tab ini,
/// karena tempatnya yang lebih wajar berdampingan langsung dengan tab
/// Aktif, bukan terpisah di Settings.
///
/// StatefulWidget (bukan Stateless) supaya stream `streamArchivedHalaqoh`
/// di-cache sekali di initState() — pola sama dengan `_HalaqohListView` di
/// atas, untuk alasan yang sama (hindari StreamBuilder resubscribe dan
/// kedip balik ke skeleton saat parent rebuild, mis. karena
/// AutomaticKeepAliveClientMixin belum tentu selalu menyelamatkan dari
/// resubscribe kalau instance Stream-nya sendiri berubah tiap build).
class _HalaqohTerarsipTab extends StatefulWidget {
  const _HalaqohTerarsipTab();

  @override
  State<_HalaqohTerarsipTab> createState() => _HalaqohTerarsipTabState();
}

class _HalaqohTerarsipTabState extends State<_HalaqohTerarsipTab>
    with AutomaticKeepAliveClientMixin<_HalaqohTerarsipTab> {
  late final Stream<List<HalaqohData>> _halaqohStream;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _halaqohStream = context.read<HalaqohProvider>().streamArchivedHalaqoh();
  }

  Future<void> _konfirmasiAktifkanKembali(
    BuildContext context,
    HalaqohData halaqoh,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Aktifkan Kembali Halaqoh?'),
        content: Text(
          '"${halaqoh.nama}" akan muncul kembali di daftar Halaqoh Saya.',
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
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<HalaqohProvider>().aktifkanKembaliHalaqoh(halaqoh.id);
      if (!context.mounted) return;
      AppSnackBar.success(
        context,
        '"${halaqoh.nama}" diaktifkan kembali.',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!context.mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  /// Sejak fitur Sampah: BUKAN hapus permanen instan — halaqoh (beserta
  /// santri di dalamnya, satu paket) dipindah ke Sampah dan bisa
  /// dipulihkan dalam 30 hari sebelum auto-purge. Lihat
  /// [HalaqohProvider.pindahkanKeSampahHalaqoh].
  Future<void> _konfirmasiHapus(
    BuildContext context,
    HalaqohData halaqoh,
    int jumlahSantri,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Halaqoh?'),
        content: Text(
          '"${halaqoh.nama}" beserta $jumlahSantri santri di dalamnya akan '
          'dipindah ke Sampah dan dihapus permanen dalam 30 hari. Sebelum '
          'itu, kamu masih bisa memulihkannya lewat halaman Sampah di '
          'Pengaturan.',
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
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<HalaqohProvider>().pindahkanKeSampahHalaqoh(
        halaqoh.id,
      );
      if (!context.mounted) return;
      AppSnackBar.success(
        context,
        '"${halaqoh.nama}" dipindah ke Sampah.',
        messenger: messenger,
      );
    } on Exception catch (error) {
      if (!context.mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return StreamBuilder<List<HalaqohData>>(
      stream: _halaqohStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const HalaqohListSkeleton();
        }
        final halaqohList = snapshot.data ?? const <HalaqohData>[];
        if (halaqohList.isEmpty) {
          return const _EmptyHalaqohTerarsipState();
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          itemCount: halaqohList.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final halaqoh = halaqohList[index];
            return StaggeredListItem(
              key: ValueKey(halaqoh.id),
              index: index,
              child: _HalaqohTerarsipItem(
                key: ValueKey(halaqoh.id),
                halaqoh: halaqoh,
                onAktifkanKembali: (context) =>
                    _konfirmasiAktifkanKembali(context, halaqoh),
                onHapus: (context, jumlahSantri) =>
                    _konfirmasiHapus(context, halaqoh, jumlahSantri),
              ),
            );
          },
        );
      },
    );
  }
}

/// Satu item kartu halaqoh terarsip di tab Terarsip — pola sama dengan
/// `_HalaqohListItem` (tab Aktif): stream jumlah santri & terakhir
/// setoran di-cache sendiri per item (StatefulWidget + key per
/// halaqoh.id), supaya tidak resubscribe tiap outer StreamBuilder
/// rebuild seluruh list.
class _HalaqohTerarsipItem extends StatefulWidget {
  const _HalaqohTerarsipItem({
    required super.key,
    required this.halaqoh,
    required this.onAktifkanKembali,
    required this.onHapus,
  });

  final HalaqohData halaqoh;
  final void Function(BuildContext context) onAktifkanKembali;
  final void Function(BuildContext context, int jumlahSantri) onHapus;

  @override
  State<_HalaqohTerarsipItem> createState() => _HalaqohTerarsipItemState();
}

class _HalaqohTerarsipItemState extends State<_HalaqohTerarsipItem> {
  late Stream<List<SantriData>> _santriStream;
  late Stream<int?> _setoranStream;

  @override
  void initState() {
    super.initState();
    _subscribeStreams();
  }

  @override
  void didUpdateWidget(covariant _HalaqohTerarsipItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.halaqoh.id != widget.halaqoh.id) {
      _subscribeStreams();
    }
  }

  void _subscribeStreams() {
    _santriStream = context.read<SantriProvider>().streamByHalaqoh(
      widget.halaqoh.id,
    );
    _setoranStream = context
        .read<SetoranProvider>()
        .streamLatestSetoranTimestamp(widget.halaqoh.id);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<SantriData>>(
      stream: _santriStream,
      builder: (context, santriSnapshot) {
        final jumlahSantri = santriSnapshot.data?.length ?? 0;
        return StreamBuilder<int?>(
          stream: _setoranStream,
          builder: (context, setoranSnapshot) {
            return HalaqohCard(
              halaqoh: widget.halaqoh,
              jumlahSantri: jumlahSantri,
              terakhirSetoranTimestamp: setoranSnapshot.data,
              isArchived: true,
              onAktifkanKembali: () => widget.onAktifkanKembali(context),
              onHapusPermanen: () => widget.onHapus(context, jumlahSantri),
            );
          },
        );
      },
    );
  }
}

class _EmptyHalaqohTerarsipState extends StatelessWidget {
  const _EmptyHalaqohTerarsipState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.textSecondary.withAlpha(18),
                shape: BoxShape.circle,
                boxShadow: AppSurfaces.raisedShadows,
              ),
              child: const Icon(
                Icons.archive_outlined,
                color: AppColors.textSecondary,
                size: 32,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Belum ada halaqoh terarsip',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Halaqoh yang diarsipkan akan muncul di sini',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyHalaqohState extends StatelessWidget {
  const _EmptyHalaqohState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.primary.withAlpha(18),
                shape: BoxShape.circle,
                boxShadow: AppSurfaces.raisedShadows,
              ),
              child: const Icon(
                Icons.groups_outlined,
                color: AppColors.primary,
                size: 32,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Belum ada halaqoh',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            const EmptyStateActionHint(
              textSebelum: 'Ketuk tombol ',
              icon: Icons.add,
              textSesudah: ' untuk membuat halaqoh pertama.',
            ),
          ],
        ),
      ),
    );
  }
}

/// Sheet Edit Halaqoh — prefilled dari halaqoh yang sudah ada (beda
/// dari [_TambahHalaqohSheet] yang khusus buat baru sekaligus pencatat
/// utamanya). Dibuka lewat menu titik tiga di HalaqohCard. Simpan lewat
/// [HalaqohProvider.ubahDataHalaqoh], hanya field nama & pondok — sama
/// seperti pola _EditProfilSantriSheet di ProfilSantriScreen.
class _EditHalaqohSheet extends StatefulWidget {
  const _EditHalaqohSheet({required this.halaqoh});

  final HalaqohData halaqoh;

  @override
  State<_EditHalaqohSheet> createState() => _EditHalaqohSheetState();
}

class _EditHalaqohSheetState extends State<_EditHalaqohSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaController;
  late final TextEditingController _pondokController;
  bool _sedangMenyimpan = false;

  @override
  void initState() {
    super.initState();
    _namaController = TextEditingController(text: widget.halaqoh.nama);
    _pondokController = TextEditingController(
      text: widget.halaqoh.pondok ?? '',
    );
  }

  @override
  void dispose() {
    _namaController.dispose();
    _pondokController.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sedangMenyimpan = true);
    try {
      final pondok = _pondokController.text.trim();
      await context.read<HalaqohProvider>().ubahDataHalaqoh(
        id: widget.halaqoh.id,
        nama: _namaController.text.trim(),
        pondok: pondok.isEmpty ? null : pondok,
      );
      if (!mounted) return;
      navigator.pop();
      AppSnackBar.success(context, 'Halaqoh diperbarui.', messenger: messenger);
    } on Exception catch (error) {
      if (mounted) {
        AppSnackBar.error(context, error.toString(), messenger: messenger);
      }
    } finally {
      if (mounted) setState(() => _sedangMenyimpan = false);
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
                'Edit Halaqoh',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _namaController,
                decoration: InputDecoration(
                  labelText: 'Nama halaqoh',
                  prefixIcon: _softFieldIcon(Icons.groups_outlined),
                ),
                validator: (value) =>
                    (value ?? '').trim().isEmpty ? 'Nama wajib diisi.' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _pondokController,
                decoration: InputDecoration(
                  labelText: 'Nama pondok (opsional)',
                  prefixIcon: _softFieldIcon(Icons.mosque_outlined),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _sedangMenyimpan ? null : _simpan,
                  icon: _sedangMenyimpan
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.save_outlined),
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
