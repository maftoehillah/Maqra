import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/local/database.dart';
import '../../data/repositories/pencatat_repository.dart';
import '../../data/repositories/repository_exceptions.dart';
import '../../providers/pencatat_provider.dart';
import '../../utils/app_snackbar.dart';
import '../../utils/app_theme.dart';
import '../../widgets/common/pencatat_tile_skeleton.dart';
import '../../widgets/common/segmented_toggle.dart';
import '../../widgets/common/staggered_list_item.dart';

Widget _softPencatatIcon(IconData icon, {Color color = AppColors.primary}) {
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

class KelolaPencatatScreen extends StatefulWidget {
  const KelolaPencatatScreen({required this.halaqoh, super.key});

  final HalaqohData halaqoh;

  @override
  State<KelolaPencatatScreen> createState() => _KelolaPencatatScreenState();
}

// Sama seperti _SantriAktifTabState di daftar_santri_screen.dart: stream
// di-cache di sini, dibuat sekali di initState(), BUKAN dipanggil
// langsung sebagai parameter `stream:` StreamBuilder dari build().
// Sebelumnya widget ini StatelessWidget dan memanggil
// `provider.streamByHalaqoh(halaqoh.id)` langsung di build() — setiap
// kali provider ini (atau provider lain di atas pohon widget) memanggil
// notifyListeners() (mis. tambahPencatat() men-toggle isSaving lalu
// notifyListeners() dua kali), build() jalan lagi, dan _repository
// mengembalikan instance Stream BARU tiap dipanggil. StreamBuilder
// mendeteksi `stream` berubah, unsubscribe dari stream lama & subscribe
// ke yang baru di tengah proses Navigator.pop() dialog — race itulah
// yang memicu "Looking up a deactivated widget's ancestor is unsafe"
// dan "_dependents.isEmpty" saat tombol Simpan ditekan.
class _KelolaPencatatScreenState extends State<KelolaPencatatScreen> {
  late final Stream<List<PencatatData>> _pencatatStream;

  @override
  void initState() {
    super.initState();
    _pencatatStream = context.read<PencatatProvider>().streamByHalaqoh(
      widget.halaqoh.id,
    );
  }

  Future<void> _showTambahDialog(BuildContext context) async {
    final pencatatProvider = context.read<PencatatProvider>();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _TambahPencatatDialog(
        halaqohId: widget.halaqoh.id,
        pencatatProvider: pencatatProvider,
      ),
    );
  }

  Future<void> _hapusPencatat(
    BuildContext context,
    PencatatData pencatat,
  ) async {
    try {
      await context.read<PencatatProvider>().hapusPencatat(pencatat.id);
    } on DomainConstraintException catch (error) {
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Pencatat belum bisa dihapus'),
          content: Text(error.message),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Mengerti'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Pencatat')),
      body: StreamBuilder<List<PencatatData>>(
        stream: _pencatatStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const PencatatListSkeleton();
          }
          final pencatatList = snapshot.data ?? const <PencatatData>[];
          if (pencatatList.isEmpty) {
            return const Center(child: Text('Belum ada pencatat.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            itemCount: pencatatList.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final pencatat = pencatatList[index];
              final isUtama = pencatat.peran == PeranPencatat.utama.value;
              return StaggeredListItem(
                // Fase E — QA Motion: key berbasis pencatat.id, bukan
                // posisi index, supaya urutan list yang berubah (mis.
                // setelah tambah/hapus pencatat) tidak menukar
                // State/animasi entrance antar pencatat yang berbeda.
                key: ValueKey(pencatat.id),
                index: index,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
                    boxShadow: AppSurfaces.raisedShadows,
                  ),
                  child: Card(
                    elevation: 0,
                    child: ListTile(
                      title: Text(pencatat.nama),
                      subtitle: Align(
                        alignment: Alignment.centerLeft,
                        child: _PeranBadge(isUtama: isUtama),
                      ),
                      trailing: IconButton(
                        tooltip: 'Hapus pencatat',
                        icon: _softPencatatIcon(
                          Icons.delete_outline,
                          color: AppColors.warning,
                        ),
                        onPressed: () => _hapusPencatat(context, pencatat),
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
        onPressed: () => _showTambahDialog(context),
        tooltip: 'Tambah pencatat',
        child: const Icon(Icons.add),
      ),
    );
  }
}

// Dialog isi "Tambah Pencatat" sebagai StatefulWidget tersendiri — sama
// seperti _TambahSantriSheetState di daftar_santri_screen.dart.
// `_namaController` dibuat di initState() dan di-dispose di dispose()
// milik Element widget ini sendiri, jadi otomatis sinkron dengan
// lifecycle dialog yang SEBENARNYA (termasuk animasi keluar
// AlertDialog, yang dikendalikan Flutter lewat _AnimatedState
// internal). Sebelumnya controller dibuat di method
// `_showTambahDialog` dan di-dispose manual tepat setelah
// `await showDialog` — padahal Future itu resolve begitu
// Navigator.pop() dipanggil, sementara AlertDialog masih memutar
// animasi fade/scale-out selama beberapa frame lagi dan
// TextFormField-nya masih ter-attach ke controller itu. Dispose di
// titik itu menyebabkan "TextEditingController was used after being
// disposed" tepat di tengah animasi penutupan, dan merusak build
// scope untuk frame-frame berikutnya.
class _TambahPencatatDialog extends StatefulWidget {
  const _TambahPencatatDialog({
    required this.halaqohId,
    required this.pencatatProvider,
  });

  final String halaqohId;
  final PencatatProvider pencatatProvider;

  @override
  State<_TambahPencatatDialog> createState() => _TambahPencatatDialogState();
}

class _TambahPencatatDialogState extends State<_TambahPencatatDialog> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  var _peran = PeranPencatat.badal;
  var _isSubmitting = false;

  @override
  void dispose() {
    _namaController.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);
    try {
      await widget.pencatatProvider.tambahPencatat(
        halaqohId: widget.halaqohId,
        nama: _namaController.text.trim(),
        peran: _peran,
      );
      if (mounted) Navigator.of(context).pop();
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      AppSnackBar.error(context, 'Gagal menambah pencatat: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tambah Pencatat'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _namaController,
              decoration: InputDecoration(
                labelText: 'Nama',
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(8),
                  child: _softPencatatIcon(Icons.person_outline),
                ),
              ),
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Nama wajib diisi.' : null,
            ),
            const SizedBox(height: 12),
            IgnorePointer(
              ignoring: _isSubmitting,
              child: Opacity(
                opacity: _isSubmitting ? 0.5 : 1,
                child: SegmentedToggle<PeranPencatat>(
                  value: _peran,
                  options: const {
                    PeranPencatat.utama: 'Utama',
                    PeranPencatat.badal: 'Badal',
                  },
                  onChanged: (value) => setState(() => _peran = value),
                ),
              ),
            ),
            if (_isSubmitting) ...[
              const SizedBox(height: 16),
              const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          // Cegah double-tap memicu dua kali tambahPencatat() sekaligus.
          onPressed: _isSubmitting ? null : _simpan,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _PeranBadge extends StatelessWidget {
  const _PeranBadge({required this.isUtama});

  final bool isUtama;

  @override
  Widget build(BuildContext context) {
    final color = isUtama ? AppColors.accent : AppColors.textSecondary;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(99),
        boxShadow: AppSurfaces.compactRaisedShadows,
      ),
      child: Text(
        isUtama ? 'utama' : 'badal',
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
