import 'package:flutter/material.dart';

import '../../utils/app_theme.dart';
import '../../widgets/common/panduan_istilah_row.dart';

/// Halaman referensi "Panduan Istilah" — penjelasan istilah dan format
/// angka yang dipakai di form setoran serta kartu/PDF rekap (BUKAN
/// tombol/ikon — itu bagian [BantuanScreen]).
///
/// Dipisah dari BantuanScreen sengaja, bukan digabung jadi satu section
/// tambahan di sana:
///
/// 1. Beda jenis konten. BantuanScreen berpola seragam "[ikon] = fungsi
///    tombol ini" ([HelpIconRow] mewajibkan `icon` yang harus sama
///    persis dengan ikon aslinya di layar — lihat catatan desain di
///    sana). Istilah seperti "Cakupan Surah/Juz" atau label "N Juz" di
///    kartu rekap bukan tombol yang diketuk, jadi memaksakan ke
///    [HelpIconRow] akan menghasilkan ikon asal-asalan yang tidak
///    mewakili apa pun.
/// 2. Subtitle tile "Bantuan" di SettingsScreen sendiri sudah menjanjikan
///    cakupannya secara eksplisit: "Penjelasan tombol & ikon di tiap
///    halaman" — menambah konten non-ikon ke sana melenceng dari janji
///    itu.
/// 3. Sama seperti alasan BantuanScreen dipisah dari coach-mark overlay
///    (lihat catatan desain di sana): halaman statis referensi bisa
///    dibuka ULANG kapan saja tanpa perlu diingat-ingat ada di form
///    mana istilah itu muncul — cocok untuk ustadz yang lupa kenapa
///    kartu rekap menulis "4 Juz" setelah beberapa minggu, bukan cuma
///    sekali dijelaskan lalu hilang. Menaruh info kecil (ikon info)
///    tersebar di tiap field/kartu justru bertentangan dengan itu —
///    ustadz harus ingat field mana yang ada info-nya, alih-alih satu
///    tempat rujukan.
///
/// Tetap DITARUH SEJAJAR "Bantuan" di section "Aplikasi" (bukan
/// disembunyikan di tempat lain) supaya satu prinsip yang sama —
/// "kalau bingung, buka Settings" — tetap berlaku untuk dua jenis
/// kebingungan berbeda (ikon vs istilah/angka).
///
/// Isi tiap [PanduanIstilahSection] harus disinkronkan manual kalau ada
/// istilah/format baru atau berubah — sama seperti catatan sinkronisasi
/// manual di [BantuanScreen].
class PanduanIstilahScreen extends StatelessWidget {
  const PanduanIstilahScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Panduan Istilah')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          const Text(
            'Penjelasan istilah dan format angka yang dipakai di form '
            'setoran serta kartu/PDF rekap. Untuk penjelasan tombol & '
            'ikon, buka halaman Bantuan.',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),

          PanduanIstilahSection(
            judul: 'Mode: Setor vs Absen',
            rows: const [
              PanduanIstilahRow(
                istilah: 'Mode: Setor vs Absen',
                penjelasan:
                    'Toggle PERTAMA di bagian atas form, menentukan seluruh '
                    'isi form di bawahnya. "Setor" mencatat hafalan yang '
                    'disetorkan santri hari itu (field Jenis, Cakupan, '
                    'Satuan, Penilaian, dst). "Absen" mencatat bahwa santri '
                    'TIDAK menyetor sama sekali pada tanggal tersebut '
                    '(izin/sakit/alpa) — kedua mode saling lepas untuk '
                    'tanggal yang sama.',
              ),
              PanduanIstilahRow(
                istilah: 'Status Kehadiran: Izin / Sakit / Alpa',
                penjelasan:
                    'Muncul di mode Absen. "Izin" berarti santri berhalangan '
                    'dengan pemberitahuan (mis. ada keperluan keluarga). '
                    '"Sakit" berarti berhalangan karena sakit. "Alpa" '
                    'berarti tidak hadir tanpa keterangan.',
              ),
              PanduanIstilahRow(
                istilah: 'Tanggal: Satu Hari vs Rentang',
                penjelasan:
                    'Toggle kecil di sebelah label "Tanggal", HANYA muncul '
                    'di mode Absen. "Satu Hari" mencatat 1 tanggal saja. '
                    '"Rentang" mencatat beberapa hari sekaligus dengan '
                    'status kehadiran yang sama untuk semuanya (mis. izin '
                    '3 hari berturut-turut) — praktis untuk sakit/izin '
                    'yang berlangsung beberapa hari, tanpa perlu '
                    'mengulang input satu-satu. Mode Setor tidak punya '
                    'toggle ini karena setoran selalu dicatat per hari.',
              ),
            ],
          ),

          const SizedBox(height: 12),
          PanduanIstilahSection(
            judul: 'Jenis & Penilaian Setoran',
            rows: const [
              PanduanIstilahRow(
                istilah: 'Ziyadah vs Murojaah',
                penjelasan:
                    'Ziyadah adalah hafalan BARU (ayat/halaman yang belum '
                    'pernah disetor sebelumnya). Murojaah adalah hafalan '
                    'LAMA yang diulang kembali supaya tidak lupa. Dipilih '
                    'di bagian atas form, menentukan jenis catatan yang '
                    'dibuat.',
              ),
              PanduanIstilahRow(
                istilah: 'Penilaian: Lancar / Ada yang Diulang / Perlu Diulang',
                penjelasan:
                    'Tiga tingkat penilaian pada dropdown Penilaian. '
                    '"Lancar" berarti setoran mengalir tanpa hambatan '
                    'berarti. "Ada yang Diulang" berarti secara umum sudah '
                    'lancar, hanya sesekali dibetulkan saat membaca. '
                    '"Perlu Diulang" berarti bacaan belum cukup lancar dan '
                    'santri perlu mengulang hafalan bagian ini sebelum '
                    'lanjut ke bagian berikutnya.',
              ),
              PanduanIstilahRow(
                istilah: '"Dicatat oleh"',
                penjelasan:
                    'Dropdown yang menandai ustadz/ustadzah mana yang '
                    'menerima setoran ini. Bawaannya otomatis terisi '
                    'pencatat utama halaqoh, tapi bisa diganti ke pencatat '
                    'lain yang sudah didaftarkan lewat menu Kelola '
                    'Pencatat.',
              ),
            ],
          ),

          const SizedBox(height: 12),
          PanduanIstilahSection(
            judul: 'Ujian Kenaikan',
            rows: const [
              PanduanIstilahRow(
                istilah: 'Cakupan yang diuji',
                penjelasan:
                    'Isian teks bebas di form "Catat Ujian" (tombol bulat '
                    'di tab Pencapaian) — apa yang sedang diuji dari '
                    'santri, boleh berupa nama Juz, nama surah, atau '
                    'rentang ayat, tergantung materi ujian kenaikan yang '
                    'berlaku di halaqoh masing-masing.',
                contoh: 'Juz 5\nAl-Mulk\nAyat 1-100 Al-Baqarah',
              ),
              PanduanIstilahRow(
                istilah: 'Jenis tes',
                penjelasan:
                    'Isian teks bebas lain di form yang sama — metode ujian '
                    'yang dipakai, mis. disimak tanpa mushaf (Tasmi\') atau '
                    'ditanya sambung ayat acak (Tanya Jawab). Sama seperti '
                    'Cakupan, tidak ada daftar tetap — pencatat menulis '
                    'apa pun istilah yang biasa dipakai di halaqoh/pondok '
                    'masing-masing.',
                contoh: "Tasmi'\nTanya Jawab",
              ),
              PanduanIstilahRow(
                istilah: 'Hasil: Lulus / Tidak Lulus',
                penjelasan:
                    'Dua pilihan hasil ujian (radio button), tidak ada '
                    'nilai tengah/angka. Menentukan warna kartu ujian di '
                    'tab Pencapaian (hijau untuk Lulus, oranye untuk Tidak '
                    'Lulus) dan di kartu/PDF rekap kertas (kuning untuk '
                    'Lulus, merah muda untuk Tidak Lulus) — supaya hasil '
                    'langsung terlihat sekilas tanpa perlu membaca detail.',
              ),
              PanduanIstilahRow(
                istilah: 'Kenapa ujian kenaikan tampil menggantikan baris '
                    'setoran/kehadiran pada tanggal yang sama',
                penjelasan:
                    'Kalau ada percobaan ujian kenaikan pada satu tanggal, '
                    'baris tanggal itu di kartu rekap maupun PDF akan '
                    'menampilkan ujian tersebut, bukan setoran/kehadiran/'
                    'libur pada tanggal yang sama — kasus ganda ini '
                    'seharusnya jarang terjadi karena pencatat umumnya '
                    'tidak mencatat setoran biasa dan ujian kenaikan di '
                    'hari yang sama untuk satu santri.',
              ),
            ],
          ),

          const SizedBox(height: 12),
          PanduanIstilahSection(
            judul: 'Cara Hitung Total Ziyadah-Halaman & Murajaah-Halaman',
            rows: const [
              PanduanIstilahRow(
                istilah: 'Kenapa halaman yang diulang tidak dihitung dobel',
                penjelasan:
                    'Kadang satu halaman Ziyadah disetor di lebih dari '
                    'satu hari — mis. Senin setor halaman 50 tapi belum '
                    'lancar, Selasa mengulang halaman 50 yang sama sebelum '
                    'lanjut ke halaman 51. Total Ziyadah-Halaman TIDAK '
                    'menjumlahkan setiap baris riwayat apa adanya (yang '
                    'akan menghitung halaman 50 dua kali), melainkan '
                    'dihitung dari HIMPUNAN HALAMAN UNIK yang pernah '
                    'disetor: total = jumlah halaman baru pada himpunan '
                    'sampai akhir periode ini dikurangi jumlah halaman '
                    'pada himpunan sebelum periode ini dimulai (halaman '
                    'yang sudah pernah masuk himpunan sebelumnya tidak '
                    'dihitung lagi walau disetor ulang). Dengan contoh di '
                    'atas, totalnya tetap 2 halaman (50 dan 51), bukan 3.',
              ),
              PanduanIstilahRow(
                istilah: 'Kenapa Ziyadah dan Murajaah dihitung dengan cara '
                    'yang sama',
                penjelasan:
                    'Murajaah-Halaman dihitung dengan RUMUS YANG SAMA PERSIS '
                    'dengan Ziyadah-Halaman di atas (himpunan halaman unik), '
                    'bukan dijumlahkan apa adanya — halaman yang sama tidak '
                    'dihitung dobel walau diulang berkali-kali di hari '
                    'berbeda, TIDAK harus berurutan naik. Ini penting karena '
                    'Murajaah bersifat SIKLUS (santri sengaja mengulang '
                    'dari halaman awal hafalannya lagi setelah mencapai '
                    'batas hafalan yang sudah mantap dijaga) — kalau '
                    'dihitung lewat "posisi tertinggi", begitu siklus '
                    'muroja\'ah kembali ke halaman awal, totalnya akan '
                    'selalu 0 walau santri benar-benar mengerjakan '
                    'muroja\'ah, jelas salah. Ziyadah pun BUKAN selalu maju '
                    'lurus (ada santri yang mulai dari Juz 30 lalu '
                    'meneruskan ke Juz 1, lihat "Rentang mundur" di bawah), '
                    'sehingga himpunan unik juga lebih tepat dipakai '
                    'untuk Ziyadah, bukan cuma Murajaah. Contoh: Senin '
                    'muroja\'ah halaman 50, Selasa muroja\'ah halaman 50-51 '
                    '— totalnya 2 halaman (50 dan 51), bukan 3, karena '
                    'halaman 50 sudah terhitung di hari Senin.',
              ),
              PanduanIstilahRow(
                istilah: 'Kenapa Ziyadah-Ayat juga tidak berubah',
                penjelasan:
                    'Satuan Ayat (baik untuk Ziyadah maupun Murajaah) '
                    'tetap dijumlahkan apa adanya seperti sebelumnya — '
                    'cara hitung himpunan halaman unik di atas khusus '
                    'satuan Halaman, karena '
                    'halaman mushaf punya nomor urut yang jelas (1-604) '
                    'untuk dijadikan patokan posisi/keanggotaan. Ayat '
                    'tidak punya patokan serupa yang berkelanjutan lintas '
                    'surah/juz.',
              ),
              PanduanIstilahRow(
                istilah: 'Apakah total bulan-bulan lama ikut berubah',
                penjelasan:
                    'Ya — cara hitung ini berlaku untuk seluruh riwayat, '
                    'termasuk bulan-bulan yang sudah lewat, setiap kali '
                    'kartu rekap atau PDF dibuka/dicetak ulang. Kalau ada '
                    'PDF lama yang sudah dicetak/dikirim ke wali santri '
                    'sebelum pembaruan ini, angka totalnya bisa jadi '
                    'sedikit berbeda dari yang tampil di aplikasi '
                    'sekarang untuk santri yang memang pernah menyetor '
                    'halaman yang sama di lebih dari satu hari.',
              ),
            ],
          ),

          const SizedBox(height: 12),
          PanduanIstilahSection(
            judul: 'Cakupan & Satuan Setoran',
            rows: const [
              PanduanIstilahRow(
                istilah: 'Cakupan: Surah vs Juz',
                penjelasan:
                    'Toggle di dalam section "Format Setoran" (bisa '
                    'ditutup/dibuka dengan ketuk panah di headernya) yang '
                    'menentukan APA yang disetorkan santri: per Surah '
                    '(mis. "Al-Baqarah") atau per Juz (mis. "Juz 5"). '
                    'Independen dari toggle Satuan di sebelahnya — kedua '
                    'cakupan bisa dipasangkan dengan satuan Ayat maupun '
                    'Halaman, jadi ada 4 kombinasi valid (Surah+Ayat, '
                    'Surah+Halaman, Juz+Ayat, Juz+Halaman).',
              ),
              PanduanIstilahRow(
                istilah: 'Satuan: Ayat vs Halaman',
                penjelasan:
                    'Toggle di sebelah Cakupan (dalam section "Format '
                    'Setoran" yang sama) yang menentukan satuan hitung '
                    'setoran. "Ayat" mencatat berapa ayat yang disetor. '
                    '"Halaman" mencatat berapa halaman mushaf yang '
                    'disetor (bawaan) dan memunculkan toggle tambahan '
                    'Penuh/Sebagian di dekat field Halaman. Berpindah '
                    'cakupan (Surah/Juz) TIDAK mengubah pilihan Satuan '
                    'ini, begitu pula sebaliknya.',
              ),
              PanduanIstilahRow(
                istilah: 'Cakupan Halaman: Penuh vs Sebagian',
                penjelasan:
                    'Muncul saat Satuan = Halaman, pada KEDUA cakupan '
                    '(Surah maupun Juz) — sebaris dengan label "Halaman", '
                    'BUKAN bagian dari toggle Cakupan/Satuan yang bisa '
                    'ditutup di atasnya. "Sebagian" (pilihan awal) berarti '
                    'halaman diisi manual dan divalidasi harus berada di '
                    'dalam batas surah/juz yang dipilih. "Penuh" berarti '
                    'surah/juz itu dihafal/disetor SELURUHNYA — field '
                    'Halaman otomatis dinonaktifkan dan diisi sistem dari '
                    'batas resmi surah/juz tersebut, jadi pencatat tidak '
                    'perlu tahu atau mengetik nomor halamannya sama sekali.',
              ),
              PanduanIstilahRow(
                istilah: 'Kenapa Ayat & Halaman tidak digabung jadi satu',
                penjelasan:
                    'Jumlah ayat dalam satu halaman mushaf sangat '
                    'bervariasi (ada yang cuma 3 ayat panjang, ada yang '
                    '15+ ayat pendek dalam satu halaman), sehingga tidak '
                    'ada satu angka konversi yang akurat. Kartu rekap dan '
                    'PDF karena itu selalu menampilkan total ayat dan '
                    'total halaman apa adanya sebagai dua angka terpisah, '
                    'bukan digabung/dikonversi jadi satu skala.',
              ),
              PanduanIstilahRow(
                istilah: 'Teks bergaris miring di bawah field (ikon ✨)',
                penjelasan:
                    'Pratinjau OTOMATIS dan HANYA BACA (tidak bisa diedit '
                    'langsung) yang menampilkan hasil terjemahan dari data '
                    'yang sudah diketik — mis. mengetik rentang Surah+Ayat '
                    'akan menampilkan perkiraan Halaman & Juz-nya, atau '
                    'sebaliknya. Ini semata bantuan visual; yang tersimpan '
                    'ke database tetap PERSIS apa yang diketik pencatat di '
                    'field aslinya (Surah/Juz/Ayat/Halaman), bukan angka '
                    'hasil pratinjau ini. Tidak muncul untuk kombinasi '
                    'Juz + Ayat karena satu juz bisa berisi beberapa surah, '
                    'sehingga tidak ada satu jawaban pasti yang bisa '
                    'ditampilkan.',
              ),
            ],
          ),

          const SizedBox(height: 12),
          PanduanIstilahSection(
            judul: 'Format Rentang (Dari - Sampai)',
            rows: const [
              PanduanIstilahRow(
                istilah: 'Menulis rentang di field Ayat/Halaman/Juz',
                penjelasan:
                    'Isi angka awal, lalu angka akhir dipisah tanda "-". '
                    'Kalau cuma menghafal 1 ayat/halaman/juz, angka akhir '
                    'boleh dikosongkan.',
                contoh: '22 - 25   (artinya: ayat/halaman 22 sampai 25)',
              ),
              PanduanIstilahRow(
                istilah: 'Kata lain selain tanda "-"',
                penjelasan:
                    'Selain tanda "-", pemisah rentang juga boleh ditulis '
                    '"s.d.", "sd", "sampai", atau "hingga" — hasilnya '
                    'sama persis, tinggal pilih yang paling nyaman diketik.',
                contoh:
                    '22 s.d. 25\n'
                    '22 sampai 25\n'
                    '22 hingga 25',
              ),
              PanduanIstilahRow(
                istilah: 'Bantuan otomatis ketik tanda "-"',
                penjelasan:
                    'Setelah mengetik angka lalu menekan spasi, aplikasi '
                    'otomatis mengubahnya jadi " - " supaya tinggal '
                    'lanjut ketik angka akhir tanpa perlu mencari tombol '
                    '"-" di keyboard.',
              ),
              PanduanIstilahRow(
                istilah: 'Menulis rentang dua surah di field Surah',
                penjelasan:
                    'Sama seperti Ayat/Halaman/Juz — pisahkan surah awal '
                    'dan surah akhir dengan tanda "-". Cocok untuk setoran '
                    'yang mencakup beberapa surah sekaligus, mis. hafalan '
                    'Juz Amma.',
                contoh: 'An-Naba - An-Nas',
              ),
              PanduanIstilahRow(
                istilah: 'Rentang "mundur" (angka akhir lebih kecil)',
                penjelasan:
                    'Field Juz dan Halaman MENERIMA angka akhir yang lebih '
                    'kecil dari angka awal — ini bukan kesalahan ketik, '
                    'melainkan cara menulis rentang yang "membungkus" dari '
                    'ujung mushaf kembali ke awal, mis. santri yang mulai '
                    'hafalan dari Juz 30 (Juz Amma) lalu meneruskan ke Juz '
                    '1. Aplikasi otomatis membaginya jadi dua baris riwayat '
                    'berurutan pada tanggal yang sama (mis. "Juz 30" lalu '
                    '"Juz 1") supaya tetap tercatat rapi di rekap maupun '
                    'PDF. Field Surah juga mendukung pola yang sama lewat '
                    'nama surah (lihat contoh). Field Ayat TIDAK mendukung '
                    'ini — angka akhir Ayat harus tetap ≥ angka awal.',
                contoh:
                    'Juz: 30 - 1   (artinya: Juz 30, lalu lanjut Juz 1)\n'
                    'Surah: An-Naba - Al-Baqarah   (artinya: An-Naba '
                    'sampai An-Nas, lalu Al-Fatihah sampai Al-Baqarah)',
              ),
            ],
          ),

          const SizedBox(height: 12),
          PanduanIstilahSection(
            judul: 'Label "N Juz" di Kartu Rekap',
            rows: const [
              PanduanIstilahRow(
                istilah: 'Kenapa kartu rekap bulanan menulis "4 Juz", '
                    'bukan "84 halaman"',
                penjelasan:
                    'Label Juz di kartu rekap bulanan (dan Rekap Kertas/'
                    'PDF) adalah angka PASTI, bukan perkiraan — dihitung '
                    'langsung dari keanggotaan Juz sungguhan (Juz 1 = '
                    'halaman 1-21, Juz 2-29 masing-masing 20 halaman, Juz '
                    '30 = halaman 582-604) pada himpunan halaman yang '
                    'BENAR-BENAR pernah disetor/dimuroja\'ahkan bulan itu — '
                    'bukan menganggap total halaman sebagai satu rentang '
                    'berurutan dari halaman 1. Santri yang menyetor Juz 30 '
                    '(23 hal.) lalu Juz 1 (21 hal.) akan tertulis tepat '
                    '"2 Juz", bukan "44 halaman" yang dikira-kira jatuh di '
                    'tengah Juz 2 — karena aplikasi mengecek Juz mana yang '
                    'benar-benar lengkap dihafal, bukan sekadar menghitung '
                    'jumlah halamannya.',
              ),
              PanduanIstilahRow(
                istilah: 'Cara hitungnya',
                penjelasan:
                    'Halaman yang pernah disetor/dimuroja\'ahkan '
                    'dikelompokkan per Juz aslinya, lalu tiap Juz ditandai '
                    'PENUH (seluruh halaman Juz itu sudah tersentuh) atau '
                    'BELUM PENUH. Label yang muncul: "N Juz" kalau semua '
                    'bagiannya genap Juz, "N Juz M hal." kalau ada sisa '
                    'halaman yang belum genap 1 Juz, atau "M hal." saja '
                    'kalau belum ada satu Juz pun yang penuh. Juz yang '
                    'sudah PENUH pada bulan-bulan SEBELUMNYA tidak '
                    'dihitung ulang sebagai "Juz baru" hanya karena '
                    'diulang (mis. muroja\'ah) bulan ini — supaya total '
                    'Juz antar bulan tidak bertumpuk dobel.',
                contoh:
                    'Setor Juz 30 penuh + Juz 1 penuh → "2 Juz"\n'
                    'Setor Juz 5 penuh + 10 halaman Juz 6 → "1 Juz 10 hal."\n'
                    'Setor 10 halaman awal Juz 6 saja → "10 hal."',
              ),
              PanduanIstilahRow(
                istilah: 'Kenapa Ziyadah dan Murajaah dihitung dengan cara '
                    'yang sama',
                penjelasan:
                    'Baik Ziyadah maupun Murajaah dihitung dari HIMPUNAN '
                    'halaman unik (union) yang pernah disetor/'
                    'dimuroja\'ahkan, bukan jumlah baris riwayat apa '
                    'adanya — supaya halaman yang sama yang disetor/'
                    'diulang di lebih dari satu hari (mis. Senin setor '
                    'halaman 50 belum lancar, Selasa mengulang halaman 50 '
                    'yang sama) tidak dihitung dobel. Pendekatan ini juga '
                    'tetap akurat untuk arah hafalan yang tidak selalu '
                    'maju, mis. santri yang mulai dari Juz 30 (Juz Amma) '
                    'lalu meneruskan ke Juz 1.',
              ),
            ],
          ),

          const SizedBox(height: 12),
          PanduanIstilahSection(
            judul: 'Kartu "Posisi Terakhir" di Tab Rekap',
            rows: const [
              PanduanIstilahRow(
                istilah: 'Kenapa baris Ziyadah dan Murajaah sama-sama '
                    'pakai entry paling baru',
                penjelasan:
                    'Kartu ini muncul sekali di paling atas tab Rekap '
                    '(bukan per bulan), khusus untuk santri yang sudah '
                    'punya setoran per_halaman. Baris Ziyadah MAUPUN '
                    'Murajaah sama-sama menunjukkan entry dengan TANGGAL '
                    'PALING BARU (bukan halaman tertinggi yang pernah '
                    'dicapai) — supaya tetap akurat untuk santri yang '
                    'arah hafalannya tidak selalu maju (mis. mulai dari '
                    'Juz 30 lalu meneruskan ke Juz 1), dan untuk Murajaah '
                    'yang memang bersifat SIKLUS (santri mengulang balik '
                    'ke halaman awal hafalannya secara berputar). Kalau '
                    'dipakai "halaman tertinggi", kartu bisa salah '
                    'menampilkan posisi lama padahal santri baru saja '
                    'setor di bagian lain yang justru lebih relevan hari '
                    'ini.',
              ),
              PanduanIstilahRow(
                istilah: 'Tabel "Periode ini / Periode lalu / Total" di '
                    'bawah posisi',
                penjelasan:
                    'Muncul di bawah posisi sekarang untuk baris Ziyadah '
                    'maupun Murajaah, selalu tampil (tidak pernah '
                    'disembunyikan), dengan nama bulan aslinya ditulis di '
                    'header kolom (mis. "Periode ini · Agu", "Periode '
                    'lalu · Jul") supaya tidak ambigu bulan mana yang '
                    'dimaksud — relatif ke tanggal hari ini dibuka (BUKAN '
                    'relatif ke tanggal entry terakhir santri). "Periode '
                    'ini"/"Periode lalu" BUKAN jumlah halaman: untuk '
                    'Ziyadah, isinya POSISI (Juz+halaman) dari entry '
                    'dengan tanggal paling baru sampai akhir bulan itu '
                    '(mis. "Juz 2"); untuk Murajaah, isinya RENTANG Juz '
                    'yang tersentuh sampai akhir bulan itu. Kalau santri '
                    'tidak punya setoran sama sekali sampai titik itu, '
                    'kolomnya tetap tampil "Belum ada" (bukan baris '
                    'hilang), supaya kedua kolom selalu bisa dibandingkan '
                    'apa adanya.\n\n'
                    'Baris "Total" di bawahnya BEDA cara hitung dari dua '
                    'kolom di atas — bukan selisih pengurangan, melainkan '
                    'label Juz presisi (sama mekanismenya dengan "Label '
                    '\'N Juz\' di Kartu Rekap" di atas): Juz-Juz yang BARU '
                    'genap dihafal/dimuroja\'ahkan sejak akhir "Periode '
                    'lalu" sampai akhir "Periode ini", tidak menghitung '
                    'ulang Juz yang memang sudah penuh sebelum bulan ini '
                    'walau diulang lagi bulan ini.',
              ),
              PanduanIstilahRow(
                istilah: 'Kenapa label Surah/Ayat kadang beda dari kartu '
                    'setoran di tab Riwayat',
                penjelasan:
                    'Label Surah/Ayat kecil di bawah "Halaman X · Juz Y" '
                    'mengikuti RENTANG PENUH entry yang dicatat (sama '
                    'seperti label di tab Riwayat), bukan cuma surah/ayat '
                    'di satu halaman terakhirnya saja — mis. kalau yang '
                    'dicatat "Juz 30 penuh" (halaman 582-604), labelnya '
                    'akan tetap "An-Naba - An-Nas" (cakupan penuhnya), '
                    'bukan cuma "Al-Ikhlas - An-Nas" (isi halaman 604 '
                    'saja). Kalau labelnya kosong/tidak muncul, berarti '
                    'data pemetaan Surah/Ayat sedang belum siap dimuat — '
                    'angka "Halaman X · Juz Y" tetap akurat walau tanpa '
                    'label ini.',
              ),
              PanduanIstilahRow(
                istilah: 'Kapan baris Murajaah tidak ditampilkan sama '
                    'sekali',
                penjelasan:
                    'Kalau santri belum pernah punya setoran Murajaah '
                    'per_halaman sama sekali (mis. baru mulai dicatat, '
                    'atau halaqoh memakai satuan Ayat), baris Murajaah '
                    'sengaja TIDAK ditampilkan — bukan ditulis "-" atau 0, '
                    'supaya tidak disalahartikan sebagai "santri belum '
                    'pernah muroja\'ah apa pun".',
              ),
            ],
          ),

          const SizedBox(height: 12),
          PanduanIstilahSection(
            judul: 'Jenis Libur: Rentang Tanggal vs Hari Tertentu',
            rows: const [
              PanduanIstilahRow(
                istilah: 'Rentang Tanggal',
                penjelasan:
                    'Libur untuk periode tertentu yang jelas awal dan '
                    'akhirnya, mis. libur Lebaran atau libur semester — '
                    'diisi lewat dua field "Dari tanggal" dan "Sampai '
                    'tanggal". Berlaku hanya untuk hari-hari di antara '
                    'kedua tanggal itu (termasuk tanggal awal & akhirnya '
                    'sendiri), satu kali saja, tidak berulang.',
              ),
              PanduanIstilahRow(
                istilah: 'Hari Tertentu',
                penjelasan:
                    'Libur yang berulang tiap minggu pada satu hari yang '
                    'sama, mis. libur tiap Jumat — diisi dengan memilih '
                    'SATU hari (Senin s.d. Minggu) lewat field "Hari", '
                    'bukan tanggal tetap. "Tanggal mulai" di sini berarti '
                    '"berlaku MULAI kapan" (boleh tanggal apa saja, tidak '
                    'harus jatuh pada hari yang dipilih) — sejak tanggal '
                    'itu, hari yang dipilih akan otomatis dianggap libur '
                    'setiap minggunya, tanpa perlu dicatat ulang tiap '
                    'pekan.',
              ),
              PanduanIstilahRow(
                istilah: 'Tanpa batas akhir',
                penjelasan:
                    'Khusus untuk Hari Tertentu. Kalau dicentang '
                    '(bawaan/default), libur mingguan ini berlaku '
                    'seterusnya tanpa tanggal habis — cocok untuk libur '
                    'rutin seperti "tiap Jumat". Kalau dilepas centangnya, '
                    'muncul field "Sampai kapan" untuk membatasi libur '
                    'mingguan ini hanya sampai tanggal tertentu, mis. '
                    'kalau jadwal libur mingguan akan berubah mulai bulan '
                    'depan.',
              ),
              PanduanIstilahRow(
                istilah: 'Libur Halaqoh vs Libur Santri',
                penjelasan:
                    'Kelola Libur (dibuka dari AppBar Beranda/Daftar '
                    'Santri) mencatat libur GLOBAL — berlaku untuk semua '
                    'santri di halaqoh itu sekaligus, mis. libur Jumat '
                    'atau libur nasional. Libur Santri (dibuka dari menu '
                    'Opsi Santri di Profil Santri) mencatat libur '
                    'PERSONAL — hanya berlaku untuk satu santri itu saja, '
                    'mis. izin pulang kampung. Kedua jenis punya pilihan '
                    'Rentang Tanggal/Hari Tertentu yang sama persis, '
                    'cuma beda cakupannya (satu halaqoh vs satu santri).',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
