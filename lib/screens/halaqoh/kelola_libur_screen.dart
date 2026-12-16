import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/local/database.dart';
import '../../data/repositories/repository_exceptions.dart';
import '../../providers/libur_provider.dart';
import '../../utils/app_motion.dart';
import '../../utils/app_snackbar.dart';
import '../../utils/app_theme.dart';
import '../../utils/timestamp.dart';
import '../../widgets/common/libur_tile_skeleton.dart';
import '../../widgets/common/segmented_toggle.dart';
import '../../widgets/common/staggered_list_item.dart';

/// Kelola riwayat libur GLOBAL (seluruh halaqoh) untuk satu halaqoh —
/// tambah/edit/hapus satu per satu. Dibuka dari AppBar
/// `DaftarSantriScreen` (tombol "Kelola libur", sejajar "Kelola
/// pencatat"), pola navigasi identik `KelolaPencatatScreen`. Juga
/// dibuka dari `PilihHalaqohLiburScreen` (tombol "Kelola libur" di
/// AppBar Home) setelah memilih satu halaqoh dari daftar — kedua alur
/// masuk ke layar riwayat yang sama, hanya beda titik masuknya.
///
/// Libur PERSONAL (santriId diisi) tidak ditampilkan di sini — itu
/// dikelola lewat `_LiburPersonalSheet` di `ProfilSantriScreen` per
/// santri. Layar ini memfilter hanya `santriId == null`, kebalikan
/// dari filter di `_LiburPersonalSheet`.
Widget _softLiburIcon(IconData icon, {Color color = AppColors.primary}) {
  return Container(
    width: 32,
    height: 32,
    decoration: BoxDecoration(
      color: color.withAlpha(18),
      shape: BoxShape.circle,
      boxShadow: AppSurfaces.compactRaisedShadows,
    ),
    child: Icon(icon, color: color, size: 18),
  );
}

class KelolaLiburScreen extends StatefulWidget {
  const KelolaLiburScreen({required this.halaqoh, super.key});

  final HalaqohData halaqoh;

  @override
  State<KelolaLiburScreen> createState() => _KelolaLiburScreenState();
}

// Sama seperti _KelolaPencatatScreenState/_SantriAktifTabState: stream
// di-cache sekali di initState(), BUKAN dipanggil inline sebagai
// parameter `stream:` StreamBuilder dari build() — supaya
// notifyListeners() dari provider lain di atas pohon widget (atau dari
// LiburProvider sendiri saat isSaving toggle) tidak membuat instance
// Stream baru tiap rebuild dan memicu resubscribe di waktu tak terduga.
class _KelolaLiburScreenState extends State<KelolaLiburScreen> {
  // Jendela sama seperti _LiburPersonalSheet — cukup lebar untuk libur
  // yang baru lewat (masih bisa dikoreksi) dan yang dijadwalkan jauh
  // ke depan, tanpa memuat seluruh riwayat sejak awal.
  static const _jendelaMundur = Duration(days: 60);
  static const _jendelaMaju = Duration(days: 240);

  late final Stream<List<LiburData>> _liburStream;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _liburStream = context.read<LiburProvider>().streamByHalaqohDalamRentang(
      halaqohId: widget.halaqoh.id,
      dari: now.subtract(_jendelaMundur),
      sampai: now.add(_jendelaMaju),
    );
  }

  Future<void> _bukaFormTambah() async {
    final liburProvider = context.read<LiburProvider>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FormLiburSheet(
        halaqohId: widget.halaqoh.id,
        liburProvider: liburProvider,
      ),
    );
  }

  Future<void> _bukaFormEdit(LiburData libur) async {
    final liburProvider = context.read<LiburProvider>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FormLiburSheet(
        halaqohId: widget.halaqoh.id,
        liburProvider: liburProvider,
        liburDiedit: libur,
      ),
    );
  }

  Future<void> _konfirmasiHapus(LiburData libur) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Libur?'),
        content: Text(
          '"${libur.label}" akan dihapus permanen dan tidak bisa '
          'dikembalikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.warning),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<LiburProvider>().hapusLibur(libur.id);
      if (!mounted) return;
      AppSnackBar.success(context, 'Libur dihapus.', messenger: messenger);
    } on Exception catch (error) {
      if (!mounted) return;
      AppSnackBar.error(context, error.toString(), messenger: messenger);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Libur')),
      body: StreamBuilder<List<LiburData>>(
        stream: _liburStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LiburListSkeleton();
          }
          // Libur PERSONAL (santriId != null) juga ikut ter-emit oleh
          // streamByHalaqohDalamRentang (lihat LiburDao) — filter di
          // layer UI supaya layar ini murni riwayat GLOBAL, kebalikan
          // dari filter personal di _LiburPersonalSheet.
          final liburGlobal =
              (snapshot.data ?? const <LiburData>[])
                  .where((l) => l.santriId == null)
                  .toList()
                ..sort((a, b) => a.tanggalMulai.compareTo(b.tanggalMulai));

          if (liburGlobal.isEmpty) {
            return const Center(
              child: Text('Belum ada libur untuk halaqoh ini.'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            itemCount: liburGlobal.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final libur = liburGlobal[index];
              return StaggeredListItem(
                key: ValueKey(libur.id),
                index: index,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
                    boxShadow: AppSurfaces.raisedShadows,
                  ),
                  child: Card(
                    elevation: 0,
                    child: ListTile(
                      leading: _softLiburIcon(Icons.event_busy_outlined),
                      title: Text(
                        libur.label,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(_formatLibur(libur)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Edit libur',
                            icon: _softLiburIcon(Icons.edit_outlined),
                            onPressed: () => _bukaFormEdit(libur),
                          ),
                          IconButton(
                            tooltip: 'Hapus libur',
                            icon: _softLiburIcon(
                              Icons.delete_outline,
                              color: AppColors.warning,
                            ),
                            onPressed: () => _konfirmasiHapus(libur),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _bukaFormTambah,
        tooltip: 'Tambah libur',
        child: const Icon(Icons.add),
      ),
    );
  }
}

String _formatTanggalLibur(DateTime date) {
  const bulan = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  return '${date.day} ${bulan[date.month - 1]} ${date.year}';
}

String _formatRentangLibur(DateTime mulai, DateTime selesai) {
  final satuHari =
      mulai.year == selesai.year &&
      mulai.month == selesai.month &&
      mulai.day == selesai.day;
  return satuHari
      ? _formatTanggalLibur(mulai)
      : '${_formatTanggalLibur(mulai)} — ${_formatTanggalLibur(selesai)}';
}

/// 1=Senin .. 7=Minggu, sama konvensi `DateTime.weekday` — dipakai
/// [_formatLibur] (label list) dan `_FormLiburSheet` (nama lengkap
/// untuk semantic label grid hari — lihat `_HariDalamMingguGrid`).
const _namaHariDalamMinggu = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

String _namaHari(int hariDalamMinggu) =>
    _namaHariDalamMinggu[hariDalamMinggu - 1];

/// Label baris libur untuk ditampilkan di daftar — cabang tipe=0
/// (rentang, perilaku lama lewat [_formatRentangLibur]) vs tipe=1
/// (mingguan, format baru "Tiap `<hari>`" dengan opsional keterangan
/// batas akhir).
String _formatLibur(LiburData libur) {
  if (libur.tipe == 1) {
    final namaHari = _namaHari(libur.hariDalamMinggu!);
    final tanggalSelesai = libur.tanggalSelesai;
    return tanggalSelesai == null
        ? 'Tiap $namaHari'
        : 'Tiap $namaHari — sampai '
              '${_formatTanggalLibur(AppTimestamp.toDateTime(tanggalSelesai))}';
  }
  return _formatRentangLibur(
    AppTimestamp.toDateTime(libur.tanggalMulai),
    // tipe=0 selalu punya tanggalSelesai (dijaga LiburRepository) —
    // `!` aman di sini.
    AppTimestamp.toDateTime(libur.tanggalSelesai!),
  );
}

/// Form tambah/edit libur global satu halaqoh — sheet mandiri (bukan
/// inline seperti _FormLiburPersonalInline) karena di layar ini bisa
/// dibuka dari dua tempat (FAB tambah & tombol edit per-item), jadi
/// lebih sederhana satu widget yang menerima [liburDiedit] opsional
/// daripada dua widget terpisah dengan form yang identik.
///
/// Mode ditentukan oleh [liburDiedit]: null berarti TAMBAH (panggil
/// `LiburProvider.catatLibur` dengan `santriId: null` — global), diisi
/// berarti EDIT (panggil `LiburProvider.ubahLibur` yang sudah ada di
/// provider sejak awal, tinggal belum dipakai UI manapun sebelum
/// layar ini).
class _FormLiburSheet extends StatefulWidget {
  const _FormLiburSheet({
    required this.halaqohId,
    required this.liburProvider,
    this.liburDiedit,
  });

  final String halaqohId;
  final LiburProvider liburProvider;
  final LiburData? liburDiedit;

  @override
  State<_FormLiburSheet> createState() => _FormLiburSheetState();
}

class _FormLiburSheetState extends State<_FormLiburSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _labelController;
  late DateTime _tanggalMulai;
  late DateTime _tanggalSelesai;
  bool _sedangMenyimpan = false;

  // --- State khusus tipe libur (Tahap 7 — libur berulang mingguan) ---
  // _tipe: 0 = rentang tanggal (form lama, dua date picker Dari/
  // Sampai). 1 = mingguan (grid pilihan hari + toggle tanpa batas).
  int _tipe = 0;
  int? _hariDipilih;
  bool _tanpaBatas = true;
  // Dipakai HANYA saat _tipe == 1 dan _tanpaBatas == false — tanggal
  // "sampai kapan" untuk aturan mingguan yang punya batas akhir.
  // Terpisah dari _tanggalSelesai (dipakai tipe=0) supaya beralih
  // antar tipe di form yang sama tidak saling menimpa nilai satu sama
  // lain secara tidak sengaja.
  DateTime? _tanggalSelesaiMingguan;
  // Tampil hanya setelah user coba simpan tanpa pilih hari — validasi
  // field "Hari" (dropdown + sheet, bukan FormField/validator biasa
  // seperti TextFormField) tidak bisa lewat validator biasa, jadi
  // errornya ditampilkan lewat errorText field itu sendiri (lihat
  // _HariDropdownField.hasError).
  bool _tampilkanErrorHari = false;

  bool get _modeEdit => widget.liburDiedit != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.liburDiedit;
    _labelController = TextEditingController(text: existing?.label ?? '');
    _tanggalMulai = existing != null
        ? AppTimestamp.toDateTime(existing.tanggalMulai)
        : DateTime.now();

    if (existing != null && existing.tipe == 1) {
      _tipe = 1;
      _hariDipilih = existing.hariDalamMinggu;
      final existingSelesai = existing.tanggalSelesai;
      _tanpaBatas = existingSelesai == null;
      _tanggalSelesaiMingguan = existingSelesai == null
          ? null
          : AppTimestamp.toDateTime(existingSelesai);
      // _tanggalSelesai (form tipe=0) tetap perlu nilai awal yang
      // valid kalau user beralih ke tab "Rentang tanggal" — default
      // ke tanggalMulai supaya tidak error null saat itu terjadi.
      _tanggalSelesai = _tanggalMulai;
    } else {
      _tipe = 0;
      _tanggalSelesai = existing != null
          ? AppTimestamp.toDateTime(existing.tanggalSelesai!)
          : DateTime.now();
    }
  }

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  Future<void> _pilihTanggalMulai() async {
    final dipilih = await showDatePicker(
      context: context,
      initialDate: _tanggalMulai,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (dipilih == null) return;
    setState(() {
      _tanggalMulai = dipilih;
      if (_tanggalSelesai.isBefore(_tanggalMulai)) {
        _tanggalSelesai = _tanggalMulai;
      }
      final selesaiMingguan = _tanggalSelesaiMingguan;
      if (selesaiMingguan != null && selesaiMingguan.isBefore(_tanggalMulai)) {
        _tanggalSelesaiMingguan = _tanggalMulai;
      }
    });
  }

  Future<void> _pilihTanggalSelesai() async {
    final dipilih = await showDatePicker(
      context: context,
      initialDate: _tanggalSelesai.isBefore(_tanggalMulai)
          ? _tanggalMulai
          : _tanggalSelesai,
      firstDate: _tanggalMulai,
      lastDate: DateTime(2035),
    );
    if (dipilih != null) setState(() => _tanggalSelesai = dipilih);
  }

  /// Date picker "Sampai kapan" untuk libur mingguan yang punya batas
  /// akhir (dipakai hanya saat _tipe == 1 && !_tanpaBatas).
  Future<void> _pilihTanggalSelesaiMingguan() async {
    final awal = _tanggalSelesaiMingguan;
    final dipilih = await showDatePicker(
      context: context,
      initialDate: (awal == null || awal.isBefore(_tanggalMulai))
          ? _tanggalMulai
          : awal,
      firstDate: _tanggalMulai,
      lastDate: DateTime(2035),
    );
    if (dipilih != null) setState(() => _tanggalSelesaiMingguan = dipilih);
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;

    // Validasi field "Hari" (dropdown + sheet, bukan lewat FormField/
    // validator biasa seperti TextFormField) — kalau tipe mingguan
    // tapi belum pilih hari, tampilkan error di field (errorText) dan
    // batalkan simpan.
    if (_tipe == 1 && _hariDipilih == null) {
      setState(() => _tampilkanErrorHari = true);
      return;
    }

    setState(() => _sedangMenyimpan = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final tanggalSelesaiDikirim = _tipe == 1
          ? (_tanpaBatas ? null : _tanggalSelesaiMingguan)
          : _tanggalSelesai;
      final hariDalamMingguDikirim = _tipe == 1 ? _hariDipilih : null;

      if (_modeEdit) {
        await widget.liburProvider.ubahLibur(
          id: widget.liburDiedit!.id,
          tanggalMulai: _tanggalMulai,
          tanggalSelesai: tanggalSelesaiDikirim,
          label: _labelController.text.trim(),
          tipe: _tipe,
          hariDalamMinggu: hariDalamMingguDikirim,
        );
      } else {
        await widget.liburProvider.catatLibur(
          halaqohId: widget.halaqohId,
          tanggalMulai: _tanggalMulai,
          tanggalSelesai: tanggalSelesaiDikirim,
          label: _labelController.text.trim(),
          tipe: _tipe,
          hariDalamMinggu: hariDalamMingguDikirim,
        );
      }
      if (!mounted) return;
      navigator.pop();
      AppSnackBar.success(
        context,
        _modeEdit ? 'Libur diperbarui.' : 'Libur dicatat.',
        messenger: messenger,
      );
    } on DomainConstraintException catch (error) {
      if (mounted) {
        setState(() => _sedangMenyimpan = false);
        AppSnackBar.error(context, error.message, messenger: messenger);
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _sedangMenyimpan = false);
        AppSnackBar.error(context, error.toString(), messenger: messenger);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 4,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _softLiburIcon(
                    _modeEdit ? Icons.edit_calendar_outlined : Icons.event_busy_outlined,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _modeEdit ? 'Edit Libur' : 'Tambah Libur',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Berlaku untuk seluruh halaqoh ini.',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _FormSectionLabel('Jenis libur'),
              const SizedBox(height: 8),
              IgnorePointer(
                ignoring: _sedangMenyimpan,
                child: Opacity(
                  opacity: _sedangMenyimpan ? 0.5 : 1,
                  child: SegmentedToggle<int>(
                    value: _tipe,
                    options: const {
                      0: 'Rentang tanggal',
                      1: 'Hari tertentu',
                    },
                    onChanged: (value) => setState(() {
                      _tipe = value;
                      _tampilkanErrorHari = false;
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              _FormSectionLabel('Label'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _labelController,
                decoration: const InputDecoration(
                  hintText: 'mis. Libur Jumat, Libur Idul Fitri',
                ),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Label tidak boleh kosong'
                    : null,
              ),
              const SizedBox(height: 20),
              // Sama pola dengan AnimatedSwitcher toggle Setor/Kehadiran
              // di form_setoran_screen.dart (Fase D, Audit Motion & UX,
              // Temuan 5) — ganti Rentang tanggal <-> Hari tertentu
              // sebelumnya langsung menukar section dalam satu frame
              // (lompatan layout instan mengikuti tinggi konten baru).
              // Dibungkus AnimatedSwitcher dengan transisi fade+size
              // yang sama persis (durasi/curve dari AppMotion, bukan
              // angka baru) supaya terasa satu bahasa motion dengan
              // form lain di app, bukan tambalan lokal di sini saja.
              AnimatedSwitcher(
                duration: AppMotion.normal,
                switchInCurve: AppMotion.easeOut,
                switchOutCurve: AppMotion.easeOut,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SizeTransition(sizeFactor: animation, child: child),
                ),
                child: KeyedSubtree(
                  key: ValueKey(_tipe),
                  child: _tipe == 0
                      ? _buildRentangTanggalSection()
                      : _buildHariTertentuSection(),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _sedangMenyimpan ? null : _simpan,
                  child: _sedangMenyimpan
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(_modeEdit ? 'Simpan Perubahan' : 'Simpan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Section "Rentang tanggal" (tipe=0) — diekstrak dari `build()`
  /// supaya bisa jadi `child` `AnimatedSwitcher` di atas, dikunci key
  /// `ValueKey(_tipe)`. Isinya sama persis dengan sebelumnya, cuma
  /// dipindah jadi method sendiri.
  Widget _buildRentangTanggalSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _FormSectionLabel('Rentang tanggal'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(
                  AppSurfaces.controlRadius,
                ),
                onTap: _pilihTanggalMulai,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Dari tanggal',
                  ),
                  child: Text(_formatTanggalLibur(_tanggalMulai)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(
                  AppSurfaces.controlRadius,
                ),
                onTap: _pilihTanggalSelesai,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Sampai tanggal',
                  ),
                  child: Text(_formatTanggalLibur(_tanggalSelesai)),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Section "Hari tertentu" (tipe=1) — diekstrak dari `build()` sama
  /// alasan dengan [_buildRentangTanggalSection] di atas.
  Widget _buildHariTertentuSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _FormSectionLabel('Berlaku sejak'),
        const SizedBox(height: 8),
        InkWell(
          borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
          onTap: _pilihTanggalMulai,
          child: InputDecorator(
            decoration: const InputDecoration(labelText: 'Tanggal mulai'),
            child: Text(_formatTanggalLibur(_tanggalMulai)),
          ),
        ),
        const SizedBox(height: 20),
        _FormSectionLabel('Ulangi tiap hari'),
        const SizedBox(height: 8),
        _HariDropdownField(
          hariDipilih: _hariDipilih,
          enabled: !_sedangMenyimpan,
          hasError: _tampilkanErrorHari,
          onDipilih: (hari) => setState(() {
            _hariDipilih = hari;
            _tampilkanErrorHari = false;
          }),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
          ),
          child: CheckboxListTile(
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text(
              'Tanpa batas akhir',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            value: _tanpaBatas,
            onChanged: _sedangMenyimpan
                ? null
                : (value) => setState(() => _tanpaBatas = value ?? true),
          ),
        ),
        if (!_tanpaBatas) ...[
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
            onTap: _pilihTanggalSelesaiMingguan,
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Sampai kapan'),
              child: Text(
                _tanggalSelesaiMingguan == null
                    ? 'Pilih tanggal'
                    : _formatTanggalLibur(_tanggalSelesaiMingguan!),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Label kecil di atas tiap kelompok field dalam form libur — memberi
/// hierarki visual antar section (Jenis libur / Label / Rentang
/// tanggal / dst) yang sebelumnya rata tanpa pembeda, sehingga form
/// terasa seperti satu blok panjang. Dipakai HANYA di dalam
/// `_FormLiburSheet` — bukan style umum InputDecoration karena field
/// tanggal masih pakai labelText bawaan (label melekat pada border,
/// beda kebutuhan dengan section header di sini).
class _FormSectionLabel extends StatelessWidget {
  const _FormSectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
        color: AppColors.textSecondary,
      ),
    );
  }
}

/// Field "Ulangi tiap hari" — tap membuka [_showHariSheet] untuk
/// memilih satu hari (Senin..Minggu). Menggantikan grid 7 kotak
/// (`_HariDalamMingguGrid`, dihapus) yang di lebar layar sempit
/// terlihat padat dan teksnya mepet ke tepi kotak.
///
/// Dipilih bentuk field + sheet (bukan grid inline) karena field ini
/// SATU pilihan dari 7 opsi (`_hariDipilih` adalah `int?` tunggal,
/// bukan Set) — kasus yang sama persis dengan field "Tanggal mulai"
/// tepat di atasnya (satu nilai terpilih, tap untuk ganti). Dibuat
/// visual selaras dengan field itu: `InkWell` + `InputDecorator` yang
/// sama, bukan kontrol baru yang beda gaya. Sheet pilihannya sendiri
/// mengikuti pola `showBulanTahunSheet` (`bulan_tahun_picker.dart`) —
/// list Material `RadioListTile` di atas `AppColors.surface`, bukan
/// grid tombol.
class _HariDropdownField extends StatelessWidget {
  const _HariDropdownField({
    required this.hariDipilih,
    required this.enabled,
    required this.hasError,
    required this.onDipilih,
  });

  final int? hariDipilih;
  final bool enabled;
  final bool hasError;
  final ValueChanged<int> onDipilih;

  Future<void> _bukaSheet(BuildContext context) async {
    final dipilih = await showModalBottomSheet<int>(
      context: context,
      builder: (_) => _HariSheetContent(hariTerpilih: hariDipilih),
    );
    if (dipilih != null) onDipilih(dipilih);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
      onTap: enabled ? () => _bukaSheet(context) : null,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Hari',
          errorText: hasError ? 'Pilih salah satu hari.' : null,
          suffixIcon: const Icon(Icons.keyboard_arrow_down),
        ),
        child: Text(
          hariDipilih == null ? 'Pilih hari' : _namaHari(hariDipilih!),
          style: hariDipilih == null
              ? const TextStyle(color: AppColors.textSecondary)
              : null,
        ),
      ),
    );
  }
}

class _HariSheetContent extends StatelessWidget {
  const _HariSheetContent({required this.hariTerpilih});

  final int? hariTerpilih;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RadioGroup<int>(
        groupValue: hariTerpilih,
        onChanged: (value) => Navigator.of(context).pop(value),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var hari = 1; hari <= 7; hari++)
              RadioListTile<int>(title: Text(_namaHari(hari)), value: hari),
          ],
        ),
      ),
    );
  }
}
