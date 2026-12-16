import 'package:flutter/material.dart';

import '../../utils/app_theme.dart';

/// Satu baris penjelasan "[ikon bulat] = penjelasan" di halaman Bantuan.
///
/// Sengaja dipisah dari [EmptyStateActionHint] (widgets/common/
/// empty_state_action_hint.dart) meskipun bentuk bulatan ikonnya mirip:
/// [EmptyStateActionHint] menyisipkan SATU ikon di tengah kalimat yang
/// mengalir (dipakai di empty-state), sedangkan [HelpIconRow] ini
/// pasangan ikon+deskripsi yang BERDIRI SENDIRI, disusun berbaris ke
/// bawah sebagai daftar referensi (dipakai di BantuanScreen). Memaksakan
/// satu widget untuk dua bentuk tata letak berbeda ini akan membuat API
/// keduanya jadi rancu.
///
/// [icon] HARUS sama persis dengan `IconData` tombol/ikon aslinya di
/// layar terkait — lihat catatan desain yang sama di
/// [EmptyStateActionHint] soal kenapa ini penting.
class HelpIconRow extends StatelessWidget {
  const HelpIconRow({
    required this.icon,
    required this.label,
    required this.description,
    this.iconColor = AppColors.primary,
    super.key,
  });

  /// Ikon tombol/aksi sungguhan yang dijelaskan.
  final IconData icon;

  /// Nama singkat tombol/aksinya, mis. "Tambah Halaqoh".
  final String label;

  /// Penjelasan fungsinya, mis. "Membuat halaqoh baru untuk santri
  /// yang belum tergabung di kelompok mana pun.".
  final String description;

  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Grup [HelpIconRow] untuk satu halaman aplikasi, ditampilkan sebagai
/// kartu collapsible (ExpansionTile) di BantuanScreen.
///
/// Collapsible (bukan semua expanded sekaligus) SENGAJA dipilih karena
/// jumlah total baris ikon di seluruh halaman aplikasi cukup banyak —
/// kalau semua expanded dari awal, halaman Bantuan jadi scroll panjang
/// yang justru menyulitkan mencari section yang relevan. `initiallyExpanded`
/// hanya true untuk section pertama (lihat pemanggilan di BantuanScreen)
/// supaya halaman tidak terasa kosong saat pertama dibuka.
class HelpPageSection extends StatelessWidget {
  const HelpPageSection({
    required this.pageTitle,
    required this.rows,
    this.initiallyExpanded = false,
    super.key,
  });

  /// Nama halaman/layar yang dijelaskan, mis. "Beranda (Halaqoh Saya)".
  final String pageTitle;

  final List<HelpIconRow> rows;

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
          // shadow, jadi divider tambahan cuma bikin dobel garis.
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: initiallyExpanded,
            title: Text(
              pageTitle,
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
