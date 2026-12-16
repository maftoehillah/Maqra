import 'package:flutter/material.dart';

import '../../utils/app_theme.dart';

/// Satu baris "istilah = penjelasan" di halaman Panduan Istilah.
///
/// Sengaja dipisah dari [HelpIconRow] (widgets/common/help_icon_row.dart)
/// meskipun tata letaknya mirip (judul di atas, deskripsi di bawah,
/// berbaris ke bawah sebagai daftar referensi): [HelpIconRow] WAJIB
/// punya `icon` karena menjelaskan tombol/ikon sungguhan yang ada di
/// layar (ikonnya harus sama persis, lihat catatan desain di sana).
/// Istilah seperti "Cakupan Surah/Juz" atau label "N Juz" di kartu rekap
/// bukan tombol yang diketuk — tidak semua istilah punya satu ikon
/// representatif, jadi memaksakan [HelpIconRow] di sini akan membuat
/// sebagian baris punya ikon asal-asalan yang tidak menjelaskan apa-apa.
/// [contoh] dipakai sebagai gantinya untuk baris yang penjelasannya
/// lebih jelas dengan satu contoh konkret (mis. format rentang),
/// opsional karena tidak semua istilah butuh contoh.
class PanduanIstilahRow extends StatelessWidget {
  const PanduanIstilahRow({
    required this.istilah,
    required this.penjelasan,
    this.contoh,
    super.key,
  });

  /// Nama istilah/formatnya, mis. "Format Rentang (Dari - Sampai)".
  final String istilah;

  /// Penjelasan arti/cara bacanya dalam kalimat biasa.
  final String penjelasan;

  /// Contoh konkret opsional, ditampilkan di baris terpisah dengan gaya
  /// monospace-ish (background abu) supaya jelas beda dari kalimat
  /// penjelasan, mis. "22 - 25" atau "1 Juz 10 hal.".
  final String? contoh;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            istilah,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            penjelasan,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondary,
              height: 1.35,
            ),
          ),
          if (contoh != null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                contoh!,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Grup [PanduanIstilahRow] untuk satu kategori (mis. "Cakupan & Satuan
/// Setoran"), ditampilkan sebagai kartu collapsible (ExpansionTile) di
/// PanduanIstilahScreen — pola sama persis dengan [HelpPageSection] di
/// BantuanScreen (collapsible karena daftar istilah cukup panjang kalau
/// semua expanded sekaligus). SEMUA section default TERTUTUP saat
/// halaman pertama dibuka (tidak ada section yang di-set
/// `initiallyExpanded: true`) — parameter ini disediakan (default
/// `false`) untuk fleksibilitas pemanggil di masa depan kalau memang
/// diperlukan, tapi PanduanIstilahScreen sengaja tidak memakainya sama
/// sekali saat ini.
class PanduanIstilahSection extends StatelessWidget {
  const PanduanIstilahSection({
    required this.judul,
    required this.rows,
    this.initiallyExpanded = false,
    super.key,
  });

  /// Nama kategori istilah, mis. "Cakupan & Satuan Setoran".
  final String judul;

  final List<PanduanIstilahRow> rows;

  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
        boxShadow: AppSurfaces.raisedShadows,
      ),
      child: Card(
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        child: Theme(
          // Menghilangkan garis divider bawaan ExpansionTile saat
          // expanded — kartu ini sudah punya batas sendiri lewat
          // shadow, jadi divider tambahan cuma bikin dobel garis (sama
          // alasan dengan HelpPageSection).
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: initiallyExpanded,
            title: Text(
              judul,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: AppColors.border),
                rows[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
