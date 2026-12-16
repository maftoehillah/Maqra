import 'package:flutter/material.dart';

import '../../utils/app_theme.dart';

/// Baris keterangan "... tombol [ikon] ..." di empty-state — menampilkan
/// ikon tombol aksi sungguhan (FAB atau tombol tengah [NotchedBottomBar])
/// secara visual, bukan menyebutnya lewat teks seperti "tombol +" atau
/// "tombol bulat di kanan bawah" yang mudah tidak sinkron kalau
/// ikon/posisi tombolnya berubah di kemudian hari.
///
/// [textSebelum]/[textSesudah] DIPECAH per kata (bukan dirender sebagai
/// dua blok `Text` utuh) sebelum dimasukkan ke satu [Wrap] datar —
/// supaya kalimat panjang mengalir alami kata demi kata seperti
/// paragraf biasa, dengan ikon menyatu di posisi yang tepat di
/// tengahnya. Dua blok `Text` utuh (pendekatan awal) terlihat rapi
/// untuk kalimat pendek, tapi untuk kalimat panjang tiap blok jadi
/// mem-word-wrap sendiri secara terpisah dan ikonnya nyempil aneh di
/// ujung baris — versi kata-per-kata ini menghindari itu.
///
/// Dipakai di semua empty-state yang punya aksi tambah langsung di
/// layar yang sama (mis. `_EmptyRiwayat`, `_EmptyHalaqohState`,
/// `_EmptySantriState` di berbagai screen) — TIDAK dipakai untuk
/// empty-state tanpa aksi tambah (mis. Sampah, Riwayat Backup, Halaqoh
/// Terarsip), karena tidak ada tombol untuk ditunjuk.
///
/// [iconColor] default ke [AppColors.primary] karena mayoritas FAB
/// utama app pakai warna itu — override kalau FAB-nya warna lain.
class EmptyStateActionHint extends StatelessWidget {
  const EmptyStateActionHint({
    required this.textSebelum,
    required this.icon,
    required this.textSesudah,
    this.iconColor = AppColors.primary,
    super.key,
  });

  /// Bagian kalimat sebelum ikon, mis. "Ketuk tombol".
  final String textSebelum;

  /// Ikon tombol aksi sungguhan yang dimaksud (HARUS sama persis
  /// dengan `IconData` yang dipakai FAB/tombol aslinya di layar ini,
  /// supaya tidak menyesatkan — lihat catatan desain di atas).
  final IconData icon;

  /// Bagian kalimat setelah ikon, mis. "untuk menambahkan data
  /// pertama."
  final String textSesudah;

  final Color iconColor;

  static const _style = TextStyle(fontSize: 13, color: AppColors.textSecondary);

  @override
  Widget build(BuildContext context) {
    // split() dengan RegExp whitespace + where(isNotEmpty) — aman kalau
    // pemanggil kelebihan/kekurangan spasi di ujung textSebelum/textSesudah
    // (mis. sebelumnya ditulis dengan spasi trailing "tombol ", sekarang
    // tanpa itu), tidak menghasilkan kata kosong yang bikin celah aneh
    // di Wrap.
    final kataSebelum = textSebelum
        .split(RegExp(r'\s+'))
        .where((k) => k.isNotEmpty);
    final kataSesudah = textSesudah
        .split(RegExp(r'\s+'))
        .where((k) => k.isNotEmpty);

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final kata in kataSebelum) Text(kata, style: _style),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: iconColor, shape: BoxShape.circle),
          child: Icon(icon, size: 13, color: Colors.white),
        ),
        for (final kata in kataSesudah) Text(kata, style: _style),
      ],
    );
  }
}
