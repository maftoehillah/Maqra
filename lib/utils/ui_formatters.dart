import 'timestamp.dart';

class UiFormatters {
  const UiFormatters._();

  static String shortDateFromSeconds(int unixSeconds) {
    final date = AppTimestamp.toDateTime(unixSeconds);
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  /// Format jumlah halaman sebagai bilangan bulat + label ("6 halaman"),
  /// singular untuk 1 ("1 halaman") — supaya tidak muncul angka desimal
  /// seperti "6.4 halaman".
  ///
  /// STATUS: TIDAK ADA PEMANGGIL AKTIF SAAT INI (sama seperti
  /// [rekapAyatHalaman] di bawah) — Tab Rekap & Rekap Grup sudah pindah
  /// ke [MushafConstants.formatHimpunanHalamanSebagaiJuz]/
  /// [MushafConstants.formatJumlahHalamanSebagaiJuz] untuk label "N
  /// Juz"/"N Juz M hal." presisi, bukan angka halaman polos lagi.
  /// Dibiarkan (bukan dihapus) untuk didiskusikan — hapus kalau memang
  /// tidak ada rencana pakai lagi, atau update dokumentasi ini kalau
  /// ada pemanggil baru.
  static String halamanCount(int totalHalaman) {
    return '$totalHalaman halaman';
  }

  /// STATUS: TIDAK ADA PEMANGGIL AKTIF SAAT INI. Method ini dulu
  /// dipakai `_formatJumlah` di profil_santri_screen.dart (kartu rekap
  /// bulanan) untuk format "N halaman (≈ M juz)" — sejak label Juz di
  /// kartu itu diganti ke [MushafConstants.formatHimpunanHalamanSebagaiJuz]
  /// (presisi, dari himpunan halaman sungguhan, format "N Juz"/"N Juz M
  /// hal." tanpa tanda "≈"), pemanggil itu sudah diganti dan tidak lagi
  /// memakai method ini. Dibiarkan (bukan dihapus) untuk didiskusikan —
  /// hapus kalau memang tidak ada rencana pakai lagi, atau update
  /// dokumentasi di bawah kalau ada pemanggil baru.
  ///
  /// Format baris total "Ayat/Halaman" untuk kartu rekap bulanan
  /// (Profil Santri), tabel Rekap Kertas in-app, dan PDF/share-nya —
  /// SATU tempat dipakai bersama supaya ketiganya selalu sinkron
  /// (sebelumnya logic if/else ini terduplikasi 3x, rawan diubah di
  /// satu tempat tapi lupa di tempat lain).
  ///
  /// - Keduanya kosong: [labelKosong] ("-" di Rekap Kertas, "Belum ada
  ///   setoran" di Profil Santri).
  /// - Cuma ayat: "N ayat".
  /// - Cuma halaman, BELUM genap 1 juz (< 20 halaman): "N halaman".
  /// - Cuma halaman, SUDAH genap 1 juz (>= 20 halaman): tambahkan
  ///   "(≈ M juz)" di belakang, mis. "23 halaman (≈ 1 juz)". Angka
  ///   halaman tetap ditulis apa adanya (itu SUM pasti dari data) —
  ///   keterangan juz hanya tambahan perkiraan, makanya pakai "≈" dan
  ///   ditaruh dalam kurung, bukan menggantikan angka halaman. Standar
  ///   20 halaman/juz — lihat [MushafConstants.juzPenuhDariJumlahHalaman]
  ///   untuk alasan pemilihan angka ini.
  /// - Keduanya ada (santri dicatat per-ayat DAN per-halaman dalam
  ///   rentang yang sama): kedua bagian digabung dengan [separator]
  ///   (", " di Rekap Kertas, " · " di Profil Santri) — keterangan juz
  ///   tetap nempel di belakang angka halaman, bukan di akhir string,
  ///   supaya jelas juz itu perkiraan dari halaman bukan dari ayat.
  static String rekapAyatHalaman({
    required int ayat,
    required int halaman,
    required int juzPenuh,
    String labelKosong = '-',
    String separator = ', ',
  }) {
    if (ayat == 0 && halaman == 0) return labelKosong;

    final bagianHalaman = juzPenuh >= 1
        ? '$halaman halaman (≈ $juzPenuh juz)'
        : '$halaman halaman';

    if (ayat > 0 && halaman > 0) {
      return '$bagianHalaman$separator$ayat ayat';
    }
    if (halaman > 0) return bagianHalaman;
    return '$ayat ayat';
  }

  /// Format tanggal + jam ringkas ("22 Jul, 09:41") — dipakai di Settings
  /// untuk label "Terakhir: ..." pada status backup.
  static String tanggalJamFromSeconds(int unixSeconds) {
    final date = AppTimestamp.toDateTime(unixSeconds);
    final jam = date.hour.toString().padLeft(2, '0');
    final menit = date.minute.toString().padLeft(2, '0');
    return '${date.day} ${_namaBulanSingkat[date.month - 1]}, $jam:$menit';
  }

  static const _namaBulanSingkat = [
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

  /// Nama bulan singkat 3-huruf ("Agu") dari [date] — dipakai kartu
  /// rekap Ziyadah/Murojaah (Rekap Kertas in-app) untuk label kolom
  /// "Bulan ini · Agu" / "Bulan lalu · Jul", supaya sinkron dengan
  /// singkatan yang sama dipakai [tanggalJamFromSeconds] dan
  /// `ShareHelpers.formatTanggalRingkas`.
  static String bulanSingkat(DateTime date) => _namaBulanSingkat[date.month - 1];

  /// Format durasi proses backup/restore dari milidetik ke label
  /// ringkas — Temuan 11 (audit), dipakai tile Riwayat Backup.
  /// - < 1 detik: "< 1 dtk" (bukan "0 dtk" yang menyiratkan instan
  ///   padahal ada proses jaringan yang sungguhan terjadi).
  /// - < 1 menit: detik bulat, mis. "3 dtk".
  /// - >= 1 menit: menit + detik, mis. "1 mnt 24 dtk"; detik disembunyikan
  ///   kalau genap menit ("2 mnt", bukan "2 mnt 0 dtk").
  static String durasiSingkat(int durasiMs) {
    if (durasiMs < 1000) return '< 1 dtk';
    final totalDetik = durasiMs ~/ 1000;
    if (totalDetik < 60) return '$totalDetik dtk';
    final menit = totalDetik ~/ 60;
    final detik = totalDetik % 60;
    return detik == 0 ? '$menit mnt' : '$menit mnt $detik dtk';
  }

  /// Format ukuran file dari bytes ke label ringkas ("214 KB", "1.3 MB")
  /// — Temuan 11 (audit), dipakai tile Riwayat Backup. Pembagi 1024
  /// (biner, KiB/MiB secara teknis) dipakai konsisten dengan cara
  /// Android/sebagian besar file manager menampilkan ukuran file,
  /// walau label ditulis "KB"/"MB" (bukan "KiB"/"MiB") karena itu istilah
  /// yang lebih dikenali pengguna awam — bukan klaim presisi SI.
  static String ukuranSingkat(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(kb < 10 ? 1 : 0)} KB';
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(mb < 10 ? 1 : 0)} MB';
  }

  /// Subtitle kartu santri (kelas + nama wali) — null-safe karena kedua
  /// field ini opsional sejak redesign "minimal user input" (data wali
  /// sering belum lengkap di lapangan). Menyembunyikan bagian yang
  /// kosong alih-alih menampilkan "null" atau " - " mentah:
  /// - Keduanya ada: "Kelas 5A · Wali: Budi"
  /// - Hanya salah satu: tampil field itu saja, tanpa pemisah "·"
  /// - Keduanya kosong: "Data belum dilengkapi"
  static String subtitleSantri({String? kelas, String? namaWali}) {
    final bagian = <String>[
      if ((kelas ?? '').trim().isNotEmpty) kelas!.trim(),
      if ((namaWali ?? '').trim().isNotEmpty) 'Wali: ${namaWali!.trim()}',
    ];
    if (bagian.isEmpty) return 'Data belum dilengkapi';
    return bagian.join(' · ');
  }
}
