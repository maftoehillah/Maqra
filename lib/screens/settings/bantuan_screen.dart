import 'package:flutter/material.dart';

import '../../utils/app_theme.dart';
import '../../widgets/common/help_icon_row.dart';

/// Halaman referensi "Bantuan" — daftar ikon/tombol aksi di seluruh
/// aplikasi dan penjelasan fungsinya, dikelompokkan per halaman.
///
/// Dibuka DARI Settings ("Bantuan / Tutorial" di section Aplikasi), BUKAN
/// coach-mark overlay yang menyorot ikon langsung di layar aslinya.
/// Alasan pemilihan pendekatan ini (bukan berarti coach-mark ditolak
/// selamanya, cuma bukan untuk versi ini):
///
/// 1. Overlay coach-mark butuh infrastruktur baru yang cukup besar:
///    GlobalKey di tiap widget yang mau disorot, hitung posisi RenderBox
///    tiap ikon real-time, overlay yang benar di atas semua layer, dan
///    gampang rusak kalau layout berubah dikit (padding, scroll offset,
///    rotasi layar). Untuk app single-purpose seperti Maqra, kompleksitas
///    ini belum sepadan.
/// 2. Halaman statis bisa dibuka ULANG kapan saja tanpa perlu logic
///    "flag pertama kali buka per-halaman" — cocok untuk ustadz yang lupa
///    fungsi tombol setelah beberapa minggu, bukan cuma pengguna baru.
/// 3. Konsisten dengan pola [EmptyStateActionHint] yang SUDAH ada di app
///    ini (empty-state di Beranda, Daftar Santri, dll) — keduanya sama-
///    sama "tunjukkan ikon asli di dalam teks penjelasan", bukan overlay
///    yang menempel ke widget hidup.
///
/// Isi tiap [HelpPageSection] harus disinkronkan manual kalau ada ikon
/// baru/berubah di layar terkait — tidak ada mekanisme otomatis yang
/// menjamin sinkron, sama seperti catatan di [EmptyStateActionHint].
class BantuanScreen extends StatelessWidget {
  const BantuanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bantuan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          const Text(
            'Ketuk salah satu halaman di bawah untuk melihat penjelasan '
            'tiap tombol/ikon di halaman tersebut. Untuk penjelasan '
            'istilah & format angka (mis. cakupan Surah/Juz, format '
            'rentang, atau label "N Juz" di kartu rekap), buka Panduan '
            'Istilah.',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),

          HelpPageSection(
            pageTitle: 'Beranda (Halaqoh Saya)',
            rows: const [
              HelpIconRow(
                icon: Icons.add,
                label: 'Tambah Halaqoh',
                description:
                    'Tombol bulat di tengah bilah bawah. Membuat halaqoh '
                    '(kelompok hafalan) baru.',
              ),
              HelpIconRow(
                icon: Icons.summarize_outlined,
                label: 'Rekap',
                description:
                    'Masuk ke mode pilih halaqoh untuk membuat rekap kertas '
                    'setoran/kehadiran dari satu atau beberapa halaqoh '
                    'sekaligus.',
              ),
              HelpIconRow(
                icon: Icons.event_busy_outlined,
                label: 'Kelola Libur',
                description:
                    'Ikon di pojok kanan atas. Membuka daftar halaqoh — '
                    'ketuk satu halaqoh untuk mengatur libur (rentang '
                    'tanggal atau hari tertentu yang berulang tiap '
                    'minggu) khusus halaqoh itu, supaya tidak dihitung '
                    'sebagai hari masuk.',
              ),
              HelpIconRow(
                icon: Icons.send_outlined,
                label: 'Kirim',
                description:
                    'Muncul saat mode pilih halaqoh (Rekap) aktif. Membuat '
                    'rekap dari halaqoh-halaqoh yang sudah dicentang.',
                iconColor: AppColors.accent,
              ),
              HelpIconRow(
                icon: Icons.home_outlined,
                label: 'Beranda',
                description: 'Bilah bawah kiri. Kembali ke halaman utama ini.',
                iconColor: AppColors.textSecondary,
              ),
              HelpIconRow(
                icon: Icons.settings_outlined,
                label: 'Pengaturan',
                description:
                    'Bilah bawah kanan. Membuka halaman Pengaturan aplikasi.',
                iconColor: AppColors.textSecondary,
              ),
              HelpIconRow(
                icon: Icons.more_vert,
                label: 'Opsi Halaqoh',
                description:
                    'Titik tiga di tiap kartu halaqoh. Di tab Aktif berisi '
                    'Edit Halaqoh, Arsipkan Halaqoh, dan Hapus; di tab '
                    'Terarsip berisi Aktifkan Kembali dan Hapus.',
                iconColor: AppColors.textSecondary,
              ),
              HelpIconRow(
                icon: Icons.edit_outlined,
                label: 'Edit Halaqoh',
                description:
                    'Di dalam menu Opsi Halaqoh (tab Aktif). Mengubah nama '
                    'halaqoh dan/atau nama pondok.',
              ),
              HelpIconRow(
                icon: Icons.archive_outlined,
                label: 'Arsipkan Halaqoh',
                description:
                    'Di dalam menu Opsi Halaqoh (tab Aktif). Menonaktifkan '
                    'halaqoh dari daftar Aktif tanpa menghapus datanya — '
                    'akan muncul di tab Terarsip.',
              ),
              HelpIconRow(
                icon: Icons.delete_outline,
                label: 'Hapus (tab Aktif)',
                description:
                    'Di dalam menu Opsi Halaqoh (tab Aktif). Memindahkan '
                    'halaqoh beserta seluruh santrinya ke Sampah — masih '
                    'bisa dipulihkan sebelum dihapus permanen dalam 30 hari.',
                iconColor: Colors.red,
              ),
              HelpIconRow(
                icon: Icons.unarchive_outlined,
                label: 'Aktifkan Kembali',
                description:
                    'Di dalam menu Opsi Halaqoh (tab Terarsip). '
                    'Mengembalikan halaqoh ke daftar Aktif.',
              ),
            ],
          ),

          const SizedBox(height: 12),
          HelpPageSection(
            pageTitle: 'Daftar Santri',
            rows: const [
              HelpIconRow(
                icon: Icons.add,
                label: 'Tambah Santri',
                description:
                    'Tombol bulat di tengah bilah bawah. Mendaftarkan '
                    'santri baru ke halaqoh ini.',
              ),
              HelpIconRow(
                icon: Icons.summarize_outlined,
                label: 'Rekap',
                description:
                    'Masuk ke mode pilih santri untuk membuat rekap kertas '
                    'setoran/kehadiran dari santri-santri terpilih.',
              ),
              HelpIconRow(
                icon: Icons.event_busy_outlined,
                label: 'Kelola Libur',
                description:
                    'Mengatur libur khusus untuk halaqoh ini — rentang '
                    'tanggal (mis. libur Lebaran) atau hari tertentu yang '
                    'berulang tiap minggu (mis. tiap Jumat).',
              ),
              HelpIconRow(
                icon: Icons.badge_outlined,
                label: 'Kelola Pencatat',
                description:
                    'Mengatur daftar nama pencatat (yang menerima setoran '
                    'santri) untuk halaqoh ini.',
              ),
              HelpIconRow(
                icon: Icons.send_outlined,
                label: 'Kirim',
                description:
                    'Muncul saat mode pilih santri (Rekap) aktif. Membuat '
                    'rekap dari santri-santri yang sudah dicentang.',
                iconColor: AppColors.accent,
              ),
              HelpIconRow(
                icon: Icons.more_vert,
                label: 'Opsi Santri',
                description:
                    'Titik tiga di sebelah kanan tiap nama santri. Di tab '
                    'aktif berisi Pindah Halaqoh, Arsip, dan Hapus; di tab '
                    'Terarsip berisi Aktifkan Kembali dan Hapus.',
                iconColor: AppColors.textSecondary,
              ),
              HelpIconRow(
                icon: Icons.move_down_outlined,
                label: 'Pindah Halaqoh',
                description:
                    'Di dalam menu Opsi Santri. Memindahkan santri ke '
                    'halaqoh lain tanpa menghapus riwayat setorannya.',
              ),
              HelpIconRow(
                icon: Icons.unarchive_outlined,
                label: 'Aktifkan Kembali',
                description:
                    'Di dalam menu Opsi Santri (tab Terarsip). '
                    'Mengembalikan santri ke daftar aktif halaqoh ini.',
              ),
              HelpIconRow(
                icon: Icons.photo_camera_outlined,
                label: 'Pilih Foto',
                description:
                    'Di form tambah/edit santri. Menambahkan atau '
                    'mengganti foto profil santri dari galeri.',
              ),
            ],
          ),

          const SizedBox(height: 12),
          HelpPageSection(
            pageTitle: 'Profil Santri',
            rows: const [
              HelpIconRow(
                icon: Icons.arrow_back,
                label: 'Kembali',
                description: 'Pojok kiri atas. Kembali ke Daftar Santri.',
                iconColor: AppColors.textSecondary,
              ),
              HelpIconRow(
                icon: Icons.description_outlined,
                label: 'Rekap Kertas',
                description:
                    'Membuka rekap PDF khusus santri ini (di sebelah nama).',
              ),
              HelpIconRow(
                icon: Icons.more_vert,
                label: 'Opsi Santri',
                description:
                    'Titik tiga di sebelah nama santri. Berisi Edit Profil, '
                    'Libur Santri, Pindah Halaqoh, Arsip, dan Hapus.',
                iconColor: AppColors.textSecondary,
              ),
              HelpIconRow(
                icon: Icons.edit_outlined,
                label: 'Edit Profil',
                description:
                    'Di dalam menu Opsi Santri. Mengubah nama santri, '
                    'kelas, nomor WA wali, dan nama wali.',
              ),
              HelpIconRow(
                icon: Icons.event_busy_outlined,
                label: 'Libur Santri',
                description:
                    'Di dalam menu Opsi Santri. Mengatur libur khusus '
                    'untuk santri ini saja (rentang tanggal atau hari '
                    'tertentu berulang, berbeda dari libur halaqoh).',
              ),
              HelpIconRow(
                icon: Icons.edit_outlined,
                label: 'Edit Libur Santri',
                description:
                    'Di dalam sheet Libur Santri, daftar libur personal '
                    'yang sudah dibuat. Mengubah tanggal/keterangan libur '
                    'tersebut.',
              ),
              HelpIconRow(
                icon: Icons.delete_outline,
                label: 'Hapus Libur Santri',
                description:
                    'Di dalam sheet Libur Santri, daftar libur personal '
                    'yang sudah dibuat. Menghapus tanggal libur dari '
                    'daftar.',
                iconColor: AppColors.warning,
              ),
              HelpIconRow(
                icon: Icons.add,
                label: 'Tambah Setoran',
                description:
                    'Tombol bulat di kanan bawah, muncul di tab Riwayat. '
                    'Mencatat setoran hafalan baru.',
              ),
              HelpIconRow(
                icon: Icons.add_task_outlined,
                label: 'Catat Ujian',
                description:
                    'Tombol bulat di kanan bawah, muncul di tab '
                    'Pencapaian. Mencatat hasil ujian kenaikan santri.',
              ),
              HelpIconRow(
                icon: Icons.more_vert,
                label: 'Opsi Setoran/Kehadiran/Ujian',
                description:
                    'Titik tiga di tiap baris riwayat. Berisi pilihan Edit '
                    'atau Hapus untuk entri tersebut (setoran hanya bisa '
                    'dihapus, tidak diedit).',
                iconColor: AppColors.textSecondary,
              ),
            ],
          ),

          const SizedBox(height: 12),
          HelpPageSection(
            pageTitle: 'Rekap Kertas (PDF)',
            rows: const [
              HelpIconRow(
                icon: Icons.calendar_today_outlined,
                label: 'Pilih Bulan & Tahun',
                description:
                    'Pill di atas daftar, pada semua halaman Rekap Kertas '
                    '(per santri, per halaqoh, maupun beberapa halaqoh '
                    'sekaligus). Bawaannya bulan berjalan — ketuk untuk '
                    'membuka pemilih dan melihat rekap bulan/tahun lain '
                    'tanpa perlu menunggu bulan itu tiba.',
              ),
              HelpIconRow(
                icon: Icons.picture_as_pdf_outlined,
                label: 'Buat PDF',
                description:
                    'Tombol di kanan bawah pada semua halaman Rekap Kertas '
                    '(per santri, per halaqoh, maupun beberapa halaqoh '
                    'sekaligus). Menyusun data terpilih menjadi file PDF '
                    'siap cetak atau dibagikan.',
              ),
              HelpIconRow(
                icon: Icons.check_box_outlined,
                label: 'Pisah per Santri',
                description:
                    'Checkbox kecil di atas tombol Buat PDF, muncul kalau '
                    'rekap dibuat dari lebih dari satu santri terpilih '
                    'lewat mode pilih di Daftar Santri. Kalau dicentang, '
                    'setiap santri mendapat file PDF-nya sendiri-sendiri, '
                    'bukan satu PDF gabungan. Rekap dari beberapa halaqoh '
                    'sekaligus (mode pilih di Beranda) tidak punya checkbox '
                    'ini — PDF-nya selalu otomatis terpisah satu file per '
                    'halaqoh.',
              ),
            ],
          ),

          const SizedBox(height: 12),
          HelpPageSection(
            pageTitle: 'Form Tambah Setoran',
            rows: const [
              HelpIconRow(
                icon: Icons.calendar_today_outlined,
                label: 'Tanggal Setoran',
                description: 'Memilih tanggal kapan setoran ini dilakukan.',
              ),
              HelpIconRow(
                icon: Icons.chevron_right,
                label: 'Buka/Tutup Format Setoran',
                description:
                    'Ketuk baris "Format Setoran" untuk membuka/menutup '
                    'toggle Cakupan dan Satuan. Ringkasan format yang '
                    'sedang aktif (mis. "Juz • Halaman") tetap terlihat '
                    'meski sedang tertutup.',
              ),
            ],
          ),

          const SizedBox(height: 12),
          HelpPageSection(
            pageTitle: 'Kelola Libur',
            rows: const [
              HelpIconRow(
                icon: Icons.add,
                label: 'Tambah Libur',
                description:
                    'Tombol bulat di kanan bawah. Membuka form libur '
                    'baru — pilih "Rentang tanggal" untuk libur satu kali '
                    '(mis. libur Lebaran) atau "Hari tertentu" untuk '
                    'libur berulang tiap minggu (mis. tiap Jumat). Lihat '
                    'Panduan Istilah untuk penjelasan lengkap tiap jenis.',
              ),
              HelpIconRow(
                icon: Icons.edit_outlined,
                label: 'Edit Libur',
                description: 'Mengubah keterangan/tanggal/hari libur yang '
                    'ada, termasuk berpindah jenis (Rentang tanggal <-> '
                    'Hari tertentu).',
              ),
              HelpIconRow(
                icon: Icons.delete_outline,
                label: 'Hapus Libur',
                description: 'Menghapus tanggal libur dari daftar.',
                iconColor: Colors.red,
              ),
            ],
          ),

          const SizedBox(height: 12),
          HelpPageSection(
            pageTitle: 'Kelola Pencatat',
            rows: const [
              HelpIconRow(
                icon: Icons.add,
                label: 'Tambah Pencatat',
                description:
                    'Tombol bulat di kanan bawah. Menambahkan nama pencatat '
                    'baru untuk halaqoh ini.',
              ),
              HelpIconRow(
                icon: Icons.delete_outline,
                label: 'Hapus Pencatat',
                description: 'Menghapus nama pencatat dari daftar.',
                iconColor: Colors.red,
              ),
            ],
          ),

          const SizedBox(height: 12),
          HelpPageSection(
            pageTitle: 'Sampah',
            rows: const [
              HelpIconRow(
                icon: Icons.more_vert,
                label: 'Opsi Sampah',
                description:
                    'Titik tiga di tiap baris halaqoh/santri yang ada di '
                    'Sampah. Berisi pilihan Pulihkan dan Hapus Permanen.',
                iconColor: AppColors.textSecondary,
              ),
              HelpIconRow(
                icon: Icons.restore_outlined,
                label: 'Pulihkan',
                description:
                    'Mengembalikan halaqoh/santri dari Sampah ke daftar '
                    'aktif seperti semula.',
              ),
              HelpIconRow(
                icon: Icons.delete_forever_outlined,
                label: 'Hapus Permanen',
                description:
                    'Menghapus halaqoh/santri selamanya beserta seluruh '
                    'riwayat setoran, kehadiran, dan ujiannya — tidak bisa '
                    'dikembalikan lagi. Item di Sampah juga akan terhapus '
                    'otomatis dengan cara ini setelah 30 hari.',
                iconColor: Colors.red,
              ),
            ],
          ),

          const SizedBox(height: 12),
          HelpPageSection(
            pageTitle: 'Pengaturan',
            rows: const [
              HelpIconRow(
                icon: Icons.camera_alt,
                label: 'Foto Profil',
                description:
                    'Ketuk foto/inisial di bagian atas untuk mengganti '
                    'atau menghapus foto profil ustadz/ustadzah.',
              ),
              HelpIconRow(
                icon: Icons.edit_outlined,
                label: 'Edit Nama Profil',
                description: 'Mengubah nama ustadz/ustadzah yang ditampilkan.',
                iconColor: AppColors.warning,
              ),
              HelpIconRow(
                icon: Icons.cloud_outlined,
                label: 'Akun Backup (Google Drive)',
                description:
                    'Menghubungkan atau memutuskan akun Google Drive yang '
                    'dipakai untuk menyimpan cadangan data.',
              ),
              HelpIconRow(
                icon: Icons.sync_outlined,
                label: 'Backup Sekarang',
                description:
                    'Mengunggah salinan data saat ini ke Google Drive, '
                    'termasuk foto santri dan foto profil.',
              ),
              HelpIconRow(
                icon: Icons.cloud_download_outlined,
                label: 'Pulihkan dari Backup',
                description:
                    'Mengambil kembali data (termasuk foto) dari cadangan '
                    'terakhir di Google Drive — akan menimpa data di '
                    'perangkat ini.',
                iconColor: AppColors.accent,
              ),
              HelpIconRow(
                icon: Icons.history_outlined,
                label: 'Riwayat Backup',
                description:
                    'Melihat daftar waktu backup pernah dijalankan, sukses '
                    'atau gagal.',
                iconColor: AppColors.accent,
              ),
              HelpIconRow(
                icon: Icons.delete_outline,
                label: 'Sampah',
                description:
                    'Halaqoh dan santri yang sudah dihapus tersimpan di '
                    'sini selama 30 hari sebelum dihapus permanen — bisa '
                    'dipulihkan sebelum masa itu habis.',
                iconColor: AppColors.textSecondary,
              ),
              HelpIconRow(
                icon: Icons.help_outline,
                label: 'Bantuan',
                description: 'Membuka halaman ini.',
              ),
              HelpIconRow(
                icon: Icons.menu_book_outlined,
                label: 'Panduan Istilah',
                description:
                    'Penjelasan istilah & format angka yang dipakai di '
                    'form setoran serta kartu/PDF rekap (mis. cakupan '
                    'Surah/Juz, format rentang, atau label "N Juz" di '
                    'kartu rekap) — beda dari halaman Bantuan ini yang '
                    'khusus tombol/ikon.',
              ),
              HelpIconRow(
                icon: Icons.info_outline,
                label: 'Tentang Aplikasi',
                description:
                    'Info versi aplikasi, kontak bantuan, dan Kebijakan '
                    'Privasi.',
                iconColor: AppColors.textSecondary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
