import 'dart:io';

import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../providers/settings_provider.dart';
import '../../utils/app_motion.dart';
import '../../utils/app_theme.dart';
import '../../utils/photo_storage_helper.dart';
import '../home/home_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  bool _isSaving = false;

  // Path sementara hasil ImagePicker (lokasi cache OS/galeri) — belum
  // disalin ke folder aplikasi sendiri sampai user menekan "Mulai
  // Mencatat", sama seperti pola _fotoPathBaru di profil_santri_screen.
  String? _fotoPathBaru;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pilihFoto() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
    );
    if (!mounted || image == null) return;
    setState(() => _fotoPathBaru = image.path);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    await context.read<SettingsProvider>().saveUstadzName(_nameController.text);

    // Foto disalin ke folder aplikasi sendiri baru setelah validasi lolos,
    // sama seperti pola simpanFotoSantri di _TambahSantriSheet — supaya
    // tidak menyalin file kalau user batal (validasi nama gagal).
    if (_fotoPathBaru != null) {
      final fotoPermanen = await PhotoStorageHelper.simpanFotoUstadz(
        sourcePath: _fotoPathBaru!,
      );
      if (!mounted) return;
      await context.read<SettingsProvider>().saveUstadzPhoto(fotoPermanen);
    }

    if (!mounted) return;
    // Fase E3 audit motion (Temuan "onboarding → home terasa terpotong"):
    // pageTransitionsTheme global (lihat AppTheme.light) sudah menangani
    // SEMUA Navigator.push/pushReplacement biasa dengan
    // FadeForwardsPageTransitionsBuilder — tapi transisi ini bukan
    // "pindah layar biasa" secara semantik. Onboarding → Home adalah
    // pergantian ANTAR SECTION aplikasi (selesai satu alur, masuk alur
    // lain yang tidak berkaitan secara hierarki), bukan "masuk lebih
    // dalam" seperti push biasa dari satu list ke detailnya. Material
    // Motion merekomendasikan FadeThroughTransition khusus untuk
    // transisi semacam ini — konten lama fade-out lalu konten baru
    // fade-in (dengan scale halus), bukan slide, supaya kesan "mulai
    // dari nol" lebih terasa dibanding transisi push biasa.
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: AppMotion.large,
        reverseTransitionDuration: AppMotion.large,
        pageBuilder: (_, _, _) => const HomeScreen(),
        transitionsBuilder: (_, animation, secondaryAnimation, child) {
          return FadeThroughTransition(
            animation: animation,
            secondaryAnimation: secondaryAnimation,
            child: child,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 56),
            Image.asset(
              'assets/icon/maqra_wordmark.png',
              width: double.infinity,
              fit: BoxFit.fitWidth,
            ),
            const SizedBox(height: 28),
            Center(child: _fotoProfilPicker()),
            const SizedBox(height: 28),
            Form(
              key: _formKey,
              child: TextFormField(
                controller: _nameController,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: 'Nama ustadz/ustadzah',
                  prefixIcon: _softFieldIcon(Icons.person_outline),
                ),
                validator: (value) {
                  if ((value ?? '').trim().isEmpty) {
                    return 'Nama wajib diisi.';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => _save(),
              ),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: _isSaving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.arrow_forward),
              label: const Text('Mulai Mencatat'),
            ),
          ],
        ),
      ),
    );
  }

  /// Avatar bulat yang bisa dipencet untuk memilih foto profil ustadz
  /// dari galeri. Menampilkan preview foto yang baru dipilih (belum
  /// disimpan permanen — hanya path cache dari ImagePicker), atau ikon
  /// kamera kalau belum ada foto dipilih. Badge kamera kecil di sudut
  /// kanan-bawah menegaskan avatar ini bisa disentuh.
  Widget _fotoProfilPicker() {
    // Stack di paling luar (bukan di dalam Material/InkWell yang di-clip
    // CircleBorder) supaya badge kamera yang diposisikan agak keluar dari
    // tepi avatar tidak ikut terpotong oleh clip lingkaran avatar itu
    // sendiri. Sebelumnya badge ada di dalam Material(clipBehavior:
    // Clip.antiAlias, shape: CircleBorder()) sehingga sudut badge yang
    // jatuh di luar radius avatar terpotong membentuk "pie slice".
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _pilihFoto,
            customBorder: const CircleBorder(),
            child: Padding(
              // Padding kecil supaya ripple tidak terpotong tajam di tepi
              // avatar.
              padding: const EdgeInsets.all(2),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: AppSurfaces.compactRaisedShadows,
                ),
                child: CircleAvatar(
                  radius: 44,
                  backgroundColor: AppColors.primary.withAlpha(18),
                  backgroundImage: _fotoPathBaru != null
                      ? FileImage(File(_fotoPathBaru!))
                      : null,
                  child: _fotoPathBaru == null
                      ? Icon(
                          Icons.person_outline,
                          color: AppColors.primary,
                          size: 40,
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(
                  Icons.camera_alt,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _softFieldIcon(IconData icon) {
    return SizedBox(
      width: 48,
      height: 48,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.primary.withAlpha(18),
            shape: BoxShape.circle,
            boxShadow: AppSurfaces.compactRaisedShadows,
          ),
          child: Icon(icon, color: AppColors.primary, size: 20),
        ),
      ),
    );
  }
}
