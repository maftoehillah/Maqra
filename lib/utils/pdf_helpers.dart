import 'dart:io';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/local/database.dart';
import '../data/repositories/kehadiran_repository.dart';
import '../data/repositories/rekap_kertas.dart';
import '../services/quran_mapping_service.dart';
import 'mushaf_constants.dart';
import 'share_helpers.dart';

/// Helper pembuatan PDF — rekap kertas (Murajaah/Ziyadah + kehadiran +
/// ujian kenaikan, per santri/halaqoh/terpilih). Sebelumnya juga memuat
/// pembuatan kartu individual per santri (`buildKartuSantriPdf`) dan
/// rekap gabungan per halaqoh (`buildRekapGrupPdf`, layar "Rekap Grup
/// Wali"), tapi keduanya sudah dihapus — kartu individual digantikan tab
/// Pencapaian (ujian kenaikan) di profil_santri_screen.dart, dan Rekap
/// Grup Wali dihapus karena tidak pernah punya jalur navigasi terpasang
/// (dead code).
///
/// Warna di sini didefinisikan ulang sebagai [PdfColor] (bukan reuse
/// AppColors dari app_theme.dart) karena widget `pdf` package memakai tipe
/// warna sendiri yang tidak kompatibel langsung dengan Flutter Color.
class PdfHelpers {
  const PdfHelpers._();

  static const _primary = PdfColor.fromInt(0xFF2D5F4C);
  static const _textPrimary = PdfColor.fromInt(0xFF1A1A1A);
  static const _textSecondary = PdfColor.fromInt(0xFF6B6B6B);
  static const _border = PdfColor.fromInt(0xFFE5E2DA);
  static const _surface = PdfColor.fromInt(0xFFFAF8F2);

  /// Batas jumlah baris per potongan `pw.Table` pada rekap kertas — lihat
  /// catatan lengkap di [_rekapKertasTable]/`flushSegment`. Angka ini
  /// dipilih supaya satu potongan tabel jelas lebih pendek dari satu
  /// halaman A4 (termasuk saat baris kosong tanggal tanpa setoran
  /// mendominasi, seperti sisa bulan yang belum diisi), bukan angka
  /// eksak yang dihitung dari tinggi halaman — cukup jauh di bawah
  /// ambang yang memicu bug pw.Table/MultiPage.
  static const _maxBarisPerTabelPdf = 10;

  static const _murajaahHeader = PdfColor.fromInt(0xFFE8A5C4);
  static const _ziyadahHeader = PdfColor.fromInt(0xFF8FCB9B);
  static const _kehadiranColors = {
    'Izin': PdfColor.fromInt(0xFFFFF3CD),
    'Sakit': PdfColor.fromInt(0xFFF8D7DA),
    'Alpa': PdfColor.fromInt(0xFFE2E3E5),
  };
  // Padanan persis _ujianLulusColor/_ujianTidakLulusColor di
  // tabel_rekap_kertas.dart (sisi Flutter) — lihat _rekapKertasUjianRow.
  static const _ujianLulusColor = PdfColor.fromInt(0xFFFFE9A8);
  static const _ujianTidakLulusColor = PdfColor.fromInt(0xFFF8D7DA);
  // Biru muda pastel — sengaja beda rumpun warna dari _kehadiranColors
  // (kuning/merah muda/abu) supaya baris "LIBUR" langsung terlihat
  // beda kategori dari izin/sakit/alpa saat sekilas dipindai di
  // kertas cetak, bukan cuma beda label teks.
  static const _liburColor = PdfColor.fromInt(0xFFDDEBF7);

  /// Bangun dokumen PDF rekap kertas satu santri — dipanggil dari
  /// tombol "Buat PDF" di RekapKertasSantriScreen (Tab Rekap Profil
  /// Santri → "Lihat Rekap Kertas").
  ///
  /// Sekadar delegasi ke [buildRekapKertasTerpilihPdf] dengan satu
  /// blok berisi santri ini — sama pola reuse dengan
  /// [buildRekapKertasHalaqohPdf], supaya PDF satu-santri, per-halaqoh,
  /// dan terpilih selalu berbagi layout yang sama persis (header
  /// identitas + label periode di atas tabel, kartu Ziyadah/Murajaah
  /// mengikuti [mode] yang sama).
  ///
  /// [mode] default [ModeRekapKertas.keduanya] supaya pemanggilan lama
  /// yang belum mengirim parameter ini tetap menghasilkan tabel dua
  /// kolom seperti sebelumnya.
  static Future<pw.Document> buildRekapKertasSantriPdf({
    required SantriData santri,
    required String halaqohNama,
    required List<RekapKertasRow> rows,
    required DateTime periodeDari,
    required DateTime periodeSampai,
    ModeRekapKertas mode = ModeRekapKertas.keduanya,
    Set<int> himpunanHalamanZiyadahSebelumPeriode = const {},
    Set<int> himpunanHalamanMurojaahSebelumPeriode = const {},
    int? juzSebelumPeriode,
    // Posisi Ziyadah SEBELUM periode ini, record LENGKAP (Juz +
    // halaman) — padanan [posisiMurojaahSebelumPeriode] untuk Ziyadah.
    // Kalau diisi, dipakai [hitungTotalRekapKertas] mengisi
    // [RekapKertasTotal.halamanSebelumPeriode] supaya kartu "Periode
    // Lalu" bisa menampilkan halaman, bukan cuma "Juz X" — lihat
    // catatan desain di [RekapKertasTotal.halamanSebelumPeriode].
    PosisiRekapKertas? posisiZiyadahSebelumPeriode,
    PosisiRekapKertas? posisiMurojaahSebelumPeriode,
    // 4 angka "halaman bulan ini"/"bulan lalu" (Ziyadah + Murojaah),
    // sudah dihitung pemanggil lewat [hitungHalamanBulanIniLalu] (lihat
    // [SetoranRepository.rekapKertasSantri]) — diteruskan apa adanya ke
    // [hitungTotalRekapKertas] di bawah supaya kartu "Bulan ini/Bulan
    // lalu" pada PDF terisi, bukan diam-diam 0 karena default parameter.
    HalamanBulanIniLalu? halamanBulanIniLalu,
    // Opsional — dipakai [_rekapKertasKartuZiyadahMurojaah] untuk baris
    // surah/ayat italic (mis. "Al-Baqarah 146-153") di bawah headline
    // "Halaman N · Juz M", padanan PDF dari kartu in-app yang sama
    // (lihat TabelRekapKertas._buildKartuZiyadahMurojaah). Null (atau
    // belum `isReady`) tetap menghasilkan PDF valid, hanya tanpa baris
    // itu — TIDAK PERNAH throw, sama kontrak dengan [QuranMappingService]
    // di layar lain.
    QuranMappingService? quranMapping,
  }) {
    return buildRekapKertasTerpilihPdf(
      judul: 'Rekap Hafalan Santri',
      halaqohNama: halaqohNama,
      mode: mode,
      periodeDari: periodeDari,
      periodeSampai: periodeSampai,
      quranMapping: quranMapping,
      blocks: [
        RekapKertasSantri(
          santriId: santri.id,
          nama: santri.nama,
          namaWali: santri.namaWali,
          fotoPath: santri.fotoPath,
          rows: rows,
          himpunanHalamanZiyadahSebelumPeriode:
              himpunanHalamanZiyadahSebelumPeriode,
          himpunanHalamanMurojaahSebelumPeriode:
              himpunanHalamanMurojaahSebelumPeriode,
          juzSebelumPeriode: juzSebelumPeriode,
          posisiZiyadahSebelumPeriode: posisiZiyadahSebelumPeriode,
          posisiMurojaahSebelumPeriode: posisiMurojaahSebelumPeriode,
          halamanBulanIniLalu: halamanBulanIniLalu,
        ),
      ],
    );
  }

  /// Bangun dokumen PDF rekap kertas satu halaqoh — blok tabel per
  /// santri berturutan, masing-masing didahului header identitas
  /// (foto+nama+wali). Dipanggil dari tombol "Buat PDF" di
  /// RekapKertasHalaqohScreen / tiap tab RekapMultiHalaqohScreen.
  ///
  /// Sekadar delegasi ke [buildRekapKertasTerpilihPdf] dengan judul
  /// dokumen yang eksplisit dan [halaqohNama] sebagai subjudul —
  /// keduanya sekarang berbagi layout yang sama persis (header
  /// identitas + label periode di atas tabel) supaya PDF dari Home
  /// (rekap per-halaqoh) dan dari Daftar Santri (rekap terpilih)
  /// konsisten. Reuse dipilih ketimbang duplikasi kode karena kedua
  /// fungsi sudah nyaris identik sejak penyamaan format ini.
  ///
  /// [mode] default [ModeRekapKertas.keduanya] supaya pemanggilan lama
  /// yang belum mengirim parameter ini tetap menghasilkan tabel dua
  /// kolom seperti sebelumnya — lihat catatan yang sama di
  /// [_rekapKertasTable].
  ///
  /// [quranMapping] opsional — sekadar diteruskan apa adanya ke
  /// [buildRekapKertasTerpilihPdf] (lihat catatan kontrak null-safe di
  /// [buildRekapKertasSantriPdf]: null/belum `isReady` tetap
  /// menghasilkan PDF valid, hanya tanpa baris surah/ayat italic pada
  /// kartu Ziyadah/Murajaah).
  static Future<pw.Document> buildRekapKertasHalaqohPdf({
    required String halaqohNama,
    required List<RekapKertasSantri> blocks,
    required DateTime periodeDari,
    required DateTime periodeSampai,
    ModeRekapKertas mode = ModeRekapKertas.keduanya,
    QuranMappingService? quranMapping,
  }) {
    return buildRekapKertasTerpilihPdf(
      judul: 'Rekap Hafalan Halaqoh',
      halaqohNama: halaqohNama,
      blocks: blocks,
      mode: mode,
      periodeDari: periodeDari,
      periodeSampai: periodeSampai,
      quranMapping: quranMapping,
    );
  }

  /// Kotak identitas dokumen (judul+subjudul+periode) berwarna hijau di
  /// atas tabel — DIPANGGIL SEBAGAI ELEMEN BIASA di dalam `build:` milik
  /// `pw.MultiPage`, BUKAN lewat parameter `header:` MultiPage.
  ///
  /// `header:` MultiPage otomatis diulang di SETIAP halaman baru — kalau
  /// dipakai di sana, kotak ini akan muncul lagi tiap kali tabel satu
  /// santri terpotong ke halaman berikutnya, padahal maksudnya jadi
  /// penanda "santri baru", bukan header halaman berulang. Makanya di
  /// [buildRekapKertasSantriPdf] dipanggil sekali di depan (satu
  /// santri = satu kali), dan di [buildRekapKertasTerpilihPdf] dipanggil
  /// di dalam loop tepat sebelum tiap [_headerIdentitasSantriPdf] blok
  /// santri — supaya cuma tampil sekali per santri, tidak berulang saat
  /// page-break di tengah tabel satu santri yang sama.
  static pw.Widget _rekapKertasPageHeader({
    required String judul,
    required String? subjudul,
    required DateTime periodeDari,
    required DateTime periodeSampai,
  }) {
    final judulBersih = _sanitizeForPdf(judul);
    final subjudulBersih = subjudul == null ? null : _sanitizeForPdf(subjudul);
    // Kalau subjudul sama persis dengan judul (kasus rekap per-halaqoh
    // dari Home, lihat buildRekapKertasHalaqohPdf), tidak perlu
    // ditampilkan dua kali.
    final subjudulTampil =
        (subjudulBersih != null && subjudulBersih != judulBersih)
        ? subjudulBersih
        : null;
    return pw.Container(
      width: double.infinity,
      decoration: pw.BoxDecoration(
        color: _primary,
        borderRadius: pw.BorderRadius.circular(10),
      ),
      padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      margin: const pw.EdgeInsets.only(bottom: 14),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            judulBersih,
            style: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 18,
            ),
          ),
          if (subjudulTampil != null) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              'Halaqoh: $subjudulTampil',
              style: pw.TextStyle(color: PdfColors.white, fontSize: 10),
            ),
          ],
          pw.SizedBox(height: 2),
          pw.Text(
            'Periode: ${ShareHelpers.formatTanggalRingkas(periodeDari)} - '
            '${ShareHelpers.formatTanggalRingkas(periodeSampai)}',
            style: pw.TextStyle(color: PdfColors.white, fontSize: 10),
          ),
        ],
      ),
    );
  }

  /// Muat foto lokal santri sebagai [pw.MemoryImage], atau null kalau
  /// [fotoPath] kosong atau file tidak ada/gagal dibaca. Dibungkus
  /// try-catch supaya file yang rusak/hilang tidak menggagalkan seluruh
  /// pembuatan PDF — header identitas jatuh ke inisial (lihat
  /// [_headerIdentitasSantriPdf]), sama seperti fallback di versi UI.
  static pw.MemoryImage? _fotoMemoryImage(String? fotoPath) {
    if (fotoPath == null || fotoPath.isEmpty) return null;
    try {
      final file = File(fotoPath);
      if (!file.existsSync()) return null;
      return pw.MemoryImage(file.readAsBytesSync());
    } catch (_) {
      return null;
    }
  }

  /// Header identitas santri (foto+nama+wali) versi PDF — padanan
  /// [HeaderIdentitasSantri] di sisi Flutter, ditaruh di atas tabel
  /// tiap blok santri supaya wali bisa mengenali anaknya di rekap
  /// yang dicetak. Foto null/gagal dibaca jatuh ke lingkaran inisial,
  /// bukan ruang kosong atau error.
  static pw.Widget _headerIdentitasSantriPdf({
    required String nama,
    String? namaWali,
    String? fotoPath,
    String? labelNama,
  }) {
    final namaBersih = _sanitizeForPdf(nama);
    final namaWaliBersih = namaWali == null ? null : _sanitizeForPdf(namaWali);
    final foto = _fotoMemoryImage(fotoPath);
    final initial = namaBersih.isNotEmpty ? namaBersih[0].toUpperCase() : '?';
    final adaNamaWali =
        namaWaliBersih != null && namaWaliBersih.trim().isNotEmpty;

    return pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(bottom: 12),
      padding: const pw.EdgeInsets.all(9),
      decoration: pw.BoxDecoration(
        color: _surface,
        border: pw.Border.all(color: _border, width: 0.6),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Container(
            width: 38,
            height: 38,
            alignment: pw.Alignment.center,
            decoration: pw.BoxDecoration(
              color: PdfColor.fromInt(0x1A2D5F4C),
              shape: pw.BoxShape.circle,
              image: foto != null
                  ? pw.DecorationImage(image: foto, fit: pw.BoxFit.cover)
                  : null,
            ),
            child: foto != null
                ? null
                : pw.Text(
                    initial,
                    style: pw.TextStyle(
                      color: _primary,
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
          ),
          pw.SizedBox(width: 10),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                labelNama == null ? namaBersih : '$labelNama: $namaBersih',
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: _textPrimary,
                ),
              ),
              if (adaNamaWali)
                pw.Text(
                  'Wali: $namaWaliBersih',
                  style: pw.TextStyle(fontSize: 9.5, color: _textSecondary),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Bangun dokumen PDF rekap kertas untuk santri terpilih — padanan
  /// [RekapKertasTerpilihScreen], dipanggil dari tombol "Buat PDF" di
  /// layar itu setelah user memilih santri dan menekan "Kirim". Setiap
  /// blok santri didahului header identitas (foto+nama+wali), dan
  /// tabelnya mengikuti [mode] yang sama dipilih user (Murajaah saja /
  /// Ziyadah saja / keduanya) — lihat [_rekapKertasTable].
  ///
  /// SATU [pw.MultiPage] TERPISAH per blok santri (bukan satu MultiPage
  /// tunggal untuk seluruh dokumen seperti sebelumnya) — supaya running
  /// header (lihat [_rekapKertasRunningHeader]) yang diulang di halaman
  /// lanjutan bisa menyertakan identitas santri PEMILIK blok itu sendiri
  /// ("Rekap Murojaah & Ziyadah | Halaqoh: Umar | ... | F Fulan"),
  /// bukan cuma info dokumen tanpa nama santri sama sekali. Sebelumnya,
  /// begitu tabel satu santri terpotong ke halaman baru (mis. santri
  /// dengan setoran banyak dalam sebulan), halaman lanjutan itu sama
  /// sekali tidak menyebutkan santri siapa yang sedang ditampilkan —
  /// wali/ustadz yang membaca cetakan lepas (bukan berurutan) tidak
  /// bisa tahu tabel lanjutan itu kepunyaan siapa.
  ///
  /// `context.pageNumber`/`pagesCount` (dipakai [_rekapKertasFooter] dan
  /// [_rekapKertasRunningHeader]) TETAP benar walau dipecah jadi banyak
  /// MultiPage — `package:pdf` me-resolve kedua angka itu SECARA GLOBAL
  /// lintas seluruh halaman dalam satu [pw.Document] saat `doc.save()`
  /// dipanggil, bukan per-instance MultiPage — inilah yang memungkinkan
  /// nomor halaman tetap berlanjut mulus antar blok santri ("Halaman 2
  /// dari 3" tetap benar walau blok santri kedua adalah MultiPage baru).
  ///
  /// `halamanAwalBlokIni` (di-latch di dalam callback `header:`, lihat
  /// di bawah) menggantikan pengecekan lama `context.pageNumber == 1` di
  /// [_rekapKertasRunningHeader] — dulu itu valid karena hanya ada 1
  /// MultiPage untuk seluruh dokumen (jadi "halaman pertama dokumen" =
  /// "halaman pertama blok pertama"), tapi sekarang tiap blok santri
  /// adalah MultiPage tersendiri dengan callback `header:`-nya sendiri;
  /// yang perlu disembunyikan bukan "halaman 1 dokumen", melainkan
  /// "halaman PERTAMA milik blok santri INI" (karena kartu identitas
  /// besar di [_headerIdentitasSantriPdf] sudah cukup di halaman itu).
  static Future<pw.Document> buildRekapKertasTerpilihPdf({
    required String judul,
    required String halaqohNama,
    required List<RekapKertasSantri> blocks,
    required ModeRekapKertas mode,
    required DateTime periodeDari,
    required DateTime periodeSampai,
    // Opsional — sama kontrak null-safe dengan
    // [buildRekapKertasSantriPdf]: null (atau belum `isReady`) tetap
    // menghasilkan PDF valid, hanya tanpa baris surah/ayat italic pada
    // kartu Ziyadah/Murajaah baru (lihat [_rekapKertasKartuZiyadahMurojaah]).
    QuranMappingService? quranMapping,
  }) async {
    final doc = pw.Document();

    for (final block in blocks) {
      // Halaman pertama BLOK INI (bukan dokumen) — di-"latch" dari
      // `context.pageNumber` yang genuinely diberikan `package:pdf` ke
      // callback `header:`, BUKAN dari API internal `pw.Document` yang
      // tidak terdokumentasi/berisiko berubah antar versi. `header:`
      // dipanggil sekali untuk SETIAP halaman blok ini (termasuk halaman
      // pertamanya) sebelum konten halaman itu selesai dirender — nilai
      // `context.pageNumber` pada panggilan PERTAMA header untuk blok
      // ini adalah nomor halaman pertama blok ini secara definisi,
      // terlepas dari berapa pun halaman yang sudah dipakai blok-blok
      // sebelumnya. `halamanAwalBlokIni` null sampai panggilan pertama
      // itu terjadi, lalu terkunci (latch) ke situ.
      int? halamanAwalBlokIni;

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(30),
          header: (context) {
            halamanAwalBlokIni ??= context.pageNumber;
            return _rekapKertasRunningHeader(
              context: context,
              judul: judul,
              subjudul: halaqohNama,
              periodeDari: periodeDari,
              periodeSampai: periodeSampai,
              mode: mode,
              halamanAwalBlok: halamanAwalBlokIni!,
              namaSantri: block.nama,
            );
          },
          build: (context) => [
            _rekapKertasPageHeader(
              judul: judul,
              subjudul: halaqohNama,
              periodeDari: periodeDari,
              periodeSampai: periodeSampai,
            ),
            _headerIdentitasSantriPdf(
              nama: block.nama,
              namaWali: block.namaWali,
              fotoPath: block.fotoPath,
            ),
            ..._rekapKertasTable(block.rows, mode: mode),
            () {
              final total = hitungTotalRekapKertas(
                block.rows,
                himpunanHalamanZiyadahSebelumPeriode:
                    block.himpunanHalamanZiyadahSebelumPeriode,
                himpunanHalamanMurojaahSebelumPeriode:
                    block.himpunanHalamanMurojaahSebelumPeriode,
                juzSebelumPeriode: block.juzSebelumPeriode,
                posisiZiyadahSebelumPeriode:
                    block.posisiZiyadahSebelumPeriode,
                posisiMurojaahSebelumPeriode:
                    block.posisiMurojaahSebelumPeriode,
                ziyadahHalamanBulanIni:
                    block.halamanBulanIniLalu?.ziyadahBulanIni ?? 0,
                ziyadahHalamanBulanLalu:
                    block.halamanBulanIniLalu?.ziyadahBulanLalu ?? 0,
                murojaahHalamanBulanIni:
                    block.halamanBulanIniLalu?.murojaahBulanIni ?? 0,
                murojaahHalamanBulanLalu:
                    block.halamanBulanIniLalu?.murojaahBulanLalu ?? 0,
              );
              return pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _rekapKertasKartuZiyadahMurojaah(
                    total,
                    anchorBulan: periodeSampai,
                    mode: mode,
                    mapping: quranMapping,
                    halamanBulanIniLalu: block.halamanBulanIniLalu,
                  ),
                ],
              );
            }(),
            pw.SizedBox(height: 18),
          ],
          footer: _rekapKertasFooter,
        ),
      );
    }

    return doc;
  }

  /// Header ringkas yang diulang mulai halaman KEDUA dari blok santri
  /// yang sedang berjalan ([halamanAwalBlok] + 1 dst, BUKAN halaman
  /// kedua dokumen) — lihat catatan lengkap soal kenapa perbandingan ini
  /// dipakai (bukan `context.pageNumber == 1`) di dokumentasi
  /// [buildRekapKertasTerpilihPdf]. Ia memberi konteks dokumen + nama
  /// kolom + IDENTITAS SANTRI saat tabel berlanjut ke halaman baru,
  /// tanpa mengulang kartu identitas besar (foto+nama+wali) di setiap
  /// halaman.
  ///
  /// [namaSantri] null untuk [buildRekapKertasSantriPdf] (satu santri
  /// saja per dokumen, nama sudah jelas dari konteks — tidak perlu
  /// diulang di running header) — hanya diisi untuk blok multi-santri
  /// ([buildRekapKertasTerpilihPdf]/[buildRekapKertasHalaqohPdf]) supaya
  /// halaman lanjutan tabel tetap menyebutkan blok itu kepunyaan siapa.
  static pw.Widget _rekapKertasRunningHeader({
    required pw.Context context,
    required String judul,
    required String? subjudul,
    required DateTime periodeDari,
    required DateTime periodeSampai,
    required ModeRekapKertas mode,
    int halamanAwalBlok = 1,
    String? namaSantri,
  }) {
    if (context.pageNumber <= halamanAwalBlok) return pw.SizedBox();

    final judulBersih = _sanitizeForPdf(judul);
    final subjudulBersih = subjudul == null ? null : _sanitizeForPdf(subjudul);
    final tampilkanSubjudul =
        subjudulBersih != null && subjudulBersih != judulBersih;
    final namaSantriBersih = (namaSantri == null || namaSantri.trim().isEmpty)
        ? null
        : _sanitizeForPdf(namaSantri);

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: pw.BoxDecoration(
            color: _surface,
            border: pw.Border(
              bottom: pw.BorderSide(color: _border, width: 0.6),
            ),
          ),
          child: pw.Text(
            '$judulBersih${tampilkanSubjudul ? ' | Halaqoh: $subjudulBersih' : ''} '
            '| ${ShareHelpers.formatTanggalRingkas(periodeDari)} - '
            '${ShareHelpers.formatTanggalRingkas(periodeSampai)}'
            '${namaSantriBersih != null ? ' | $namaSantriBersih' : ''}',
            style: pw.TextStyle(
              fontSize: 8.5,
              color: _textSecondary,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
        pw.SizedBox(height: 6),
        _rekapKertasKolomLanjutan(mode),
        pw.SizedBox(height: 4),
      ],
    );
  }

  static pw.Widget _rekapKertasKolomLanjutan(ModeRekapKertas mode) {
    final tampilkanMurojaah = mode != ModeRekapKertas.hanyaZiyadah;
    final tampilkanZiyadah = mode != ModeRekapKertas.hanyaMurojaah;

    pw.Widget label(String text, PdfColor color) => pw.Expanded(
      child: pw.Container(
        color: color,
        padding: const pw.EdgeInsets.symmetric(vertical: 5),
        child: pw.Text(
          text,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
        ),
      ),
    );

    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _border, width: 0.5),
      ),
      child: pw.Row(
        children: [
          pw.Container(
            width: 32,
            alignment: pw.Alignment.center,
            padding: const pw.EdgeInsets.symmetric(vertical: 5),
            child: pw.Text(
              'TGL',
              style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
            ),
          ),
          if (tampilkanZiyadah) label('ZIYADAH', _ziyadahHeader),
          if (tampilkanMurojaah) label('MURAJAAH', _murajaahHeader),
        ],
      ),
    );
  }

  static pw.Widget _rekapKertasFooter(pw.Context context) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 7),
      decoration: pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _border, width: 0.6)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            "Maqra' | Rekap Hafalan",
            style: pw.TextStyle(fontSize: 8.5, color: _textSecondary),
          ),
          pw.Text(
            'Halaman ${context.pageNumber} dari ${context.pagesCount}',
            style: pw.TextStyle(fontSize: 8.5, color: _textSecondary),
          ),
        ],
      ),
    );
  }

  /// Tabel rekap kertas — kolom tanggal terpisah di kiri (angka hari
  /// saja) diikuti satu atau dua kolom isi (Murajaah dan/atau Ziyadah
  /// sesuai [mode]), plus baris kehadiran full-width. Padanan PDF dari
  /// [TabelRekapKertas] di sisi Flutter — lihat catatan desain di sana
  /// untuk alasan kolom tanggal "digabung" secara visual pada baris
  /// dengan tanggal kalender yang sama.
  ///
  /// `pw.Table` (package `pdf`) tidak mendukung merge sel lintas kolom
  /// (colspan) — tiap `pw.TableRow` wajib berisi widget sebanyak
  /// jumlah kolom, dan tiap widget terkunci di kolomnya. Percobaan
  /// sebelumnya menaruh teks keterangan kehadiran hanya di kolom isi
  /// pertama (Murajaah) dan mengisi kolom Ziyadah dengan Container
  /// kosong bercat sama — hasilnya teks nempel ke kolom Murajaah saja,
  /// tidak center menembus kedua kolom seperti tampilan di app
  /// Flutter.
  ///
  /// Perbaikan: baris kehadiran TIDAK lagi jadi `pw.TableRow` di dalam
  /// `pw.Table`. Rows dipecah jadi segmen berselang-seling — data
  /// normal jadi `pw.Table` per segmen (header hanya di segmen
  /// pertama), baris kehadiran jadi `pw.Container` full-width
  /// tersendiri di antara segmen — meniru pendekatan
  /// [TabelRekapKertas._buildRow] di sisi Flutter.
  ///
  /// [mode] default [ModeRekapKertas.keduanya] supaya pemanggilan lama
  /// ([buildRekapKertasSantriPdf], [buildRekapKertasHalaqohPdf]) yang
  /// belum mengirim parameter ini tetap menghasilkan tabel dua kolom
  /// seperti sebelumnya.
  ///
  /// Mengembalikan `List<pw.Widget>` (bukan satu [pw.Widget] pembungkus
  /// `pw.Column`) supaya tiap segmen tetap jadi unit page-break
  /// tersendiri di mata [pw.MultiPage]. `pw.Column` BUKAN spanning
  /// widget — kalau semua segmen dibungkus jadi satu Column lalu
  /// Column itu yang dikembalikan, MultiPage hanya melihat satu widget
  /// utuh, dan begitu tinggi totalnya melebihi satu halaman A4, sisanya
  /// terpotong diam-diam alih-alih pindah ke halaman baru (persis bug
  /// yang sama seperti yang dijelaskan di [flushSegment] soal pw.Table
  /// tunggal yang kepanjangan — Column besar berisi banyak Table kecil
  /// tetap kena masalah yang sama selama dia sendiri satu widget utuh).
  /// Dengan mengembalikan List dan men-spread-nya langsung ke `build:`
  /// milik MultiPage (lihat pemanggil), tiap pw.Table/Container kecil
  /// jadi elemen List tersendiri yang benar-benar dievaluasi satu per
  /// satu oleh algoritma page-break MultiPage.
  static List<pw.Widget> _rekapKertasTable(
    List<RekapKertasRow> rows, {
    ModeRekapKertas mode = ModeRekapKertas.keduanya,
  }) {
    if (rows.isEmpty) {
      return [
        pw.Padding(
          padding: const pw.EdgeInsets.all(16),
          child: pw.Text(
            'Belum ada data pada periode ini.',
            style: pw.TextStyle(color: _textSecondary, fontSize: 10),
          ),
        ),
      ];
    }

    final tampilkanMurojaah = mode != ModeRekapKertas.hanyaZiyadah;
    final tampilkanZiyadah = mode != ModeRekapKertas.hanyaMurojaah;
    final jumlahKolomIsi =
        (tampilkanMurojaah ? 1 : 0) + (tampilkanZiyadah ? 1 : 0);

    // Kolom 0 = tanggal (lebar tetap, kecil), kolom sisanya = isi
    // (lebar rata sama besar).
    final columnWidths = <int, pw.TableColumnWidth>{
      0: const pw.FixedColumnWidth(32),
      for (var i = 1; i <= jumlahKolomIsi; i++) i: const pw.FlexColumnWidth(1),
    };

    final headerRow = pw.TableRow(
      children: [
        _tanggalHeaderIconCell(),
        if (tampilkanZiyadah)
          pw.Container(
            color: _ziyadahHeader,
            padding: const pw.EdgeInsets.symmetric(vertical: 7),
            child: pw.Text(
              'ZIYADAH',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
            ),
          ),
        if (tampilkanMurojaah)
          pw.Container(
            color: _murajaahHeader,
            padding: const pw.EdgeInsets.symmetric(vertical: 7),
            child: pw.Text(
              'MURAJAAH',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
            ),
          ),
      ],
    );

    // Pecah rows jadi segmen: data normal jadi satu-atau-lebih pw.Table
    // (dipecah lagi per [_maxBarisPerTabelPdf] baris, lihat catatan di
    // konstanta itu), baris ujian/kehadiran/libur jadi Container
    // full-width tersendiri.
    final segments = <pw.Widget>[];
    var currentSegment = <pw.TableRow>[];
    // Menandai apakah headerRow SUDAH ditempatkan di suatu tabel. Beda
    // dari sekadar "segmen pertama": kalau beberapa baris
    // ujian/kehadiran/libur beruntun ada di awal data (mis. sakit di
    // tanggal 1-10 sebelum setoran normal pertama), setiap barisnya
    // memanggil flushSegment() dengan currentSegment KOSONG — flush itu
    // langsung return di baris pertamanya (`if (currentSegment.isEmpty)
    // return;`) dan TIDAK PERNAH merender tabel apa pun, sehingga header
    // ikut tertunda sampai segmen berisi-data pertama yang sebenarnya
    // baru muncul jauh di bawah. Akibatnya header MURAJAAH/ZIYADAH
    // terlihat "turun" ke bawah blok ujian/kehadiran/libur di awal
    // bulan, alih-alih tetap di paling atas tabel. Flag terpisah ini
    // memastikan header disisipkan sebagai tabel tersendiri SEBELUM
    // baris ujian/kehadiran/libur pertama apa pun kalau baris itu
    // muncul sebelum ada data normal.
    var headerSudahDitempatkan = false;

    void sisipkanHeaderJikaBelum() {
      if (headerSudahDitempatkan) return;
      segments.add(
        pw.Table(
          border: pw.TableBorder.all(color: _border, width: 0.45),
          columnWidths: columnWidths,
          children: [headerRow],
        ),
      );
      headerSudahDitempatkan = true;
    }

    void flushSegment() {
      if (currentSegment.isEmpty) return;
      // pw.Table itu sendiri adalah "spanning widget" yang seharusnya bisa
      // dipecah pw.MultiPage antar halaman, tapi library `pdf` punya bug
      // yang cukup dikenal: pw.Table dengan banyak baris (mis. banyak
      // baris kosong tanggal tanpa setoran di akhir bulan) bisa gagal
      // di-render/dipotong diam-diam alih-alih rapi pindah ke halaman
      // berikutnya — baris-baris di ujung segmen hilang tanpa error.
      // Memecah satu segmen panjang jadi beberapa pw.Table kecil
      // (masing-masing jelas muat kurang dari satu halaman) membuat
      // page-break otomatis MultiPage bekerja di antara tabel-tabel kecil
      // itu, bukan di tengah satu tabel raksasa.
      for (
        var awal = 0;
        awal < currentSegment.length;
        awal += _maxBarisPerTabelPdf
      ) {
        final akhir = (awal + _maxBarisPerTabelPdf < currentSegment.length)
            ? awal + _maxBarisPerTabelPdf
            : currentSegment.length;
        final potongan = currentSegment.sublist(awal, akhir);
        segments.add(
          pw.Table(
            border: pw.TableBorder.all(color: _border, width: 0.45),
            columnWidths: columnWidths,
            children: [
              // Header hanya di tabel pertama SECARA KESELURUHAN (bukan
              // cuma pertama per segmen) — tetap konsisten dengan
              // perilaku lama: satu header di paling atas dokumen.
              if (!headerSudahDitempatkan && awal == 0) headerRow,
              ...potongan,
            ],
          ),
        );
      }
      headerSudahDitempatkan = true;
      currentSegment = [];
    }

    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      final isAwalGrup =
          i == 0 || !_tanggalSamaPdf(rows[i - 1].tanggal, row.tanggal);

      if (row.isUjianKenaikan) {
        flushSegment();
        // Sama alasan dengan cabang isKehadiran di bawah — baris ujian
        // dirender full-width di luar pw.Table (lihat
        // _rekapKertasUjianRow), jadi header perlu disisipkan tersendiri
        // kalau ini baris pertama yang benar-benar dirender.
        sisipkanHeaderJikaBelum();
        segments.add(_rekapKertasUjianRow(row, tampilkanTanggal: isAwalGrup));
      } else if (row.isKehadiran) {
        flushSegment();
        // Baris kehadiran dirender sebagai Container full-width di luar
        // pw.Table (lihat _rekapKertasKehadiranRow), jadi kalau ini
        // baris pertama yang benar-benar dirender, headerRow belum
        // pernah "menumpang" di tabel manapun — sisipkan tabel header
        // tersendiri dulu supaya tetap tampil paling atas.
        sisipkanHeaderJikaBelum();
        segments.add(
          _rekapKertasKehadiranRow(row, tampilkanTanggal: isAwalGrup),
        );
      } else if (row.isLibur) {
        flushSegment();
        sisipkanHeaderJikaBelum();
        segments.add(_rekapKertasLiburRow(row, tampilkanTanggal: isAwalGrup));
      } else {
        currentSegment.add(
          _rekapKertasTableRow(
            row,
            tampilkanTanggal: isAwalGrup,
            tampilkanMurojaah: tampilkanMurojaah,
            tampilkanZiyadah: tampilkanZiyadah,
          ),
        );
        // Flush juga setiap kali segmen mencapai _maxBarisPerTabelPdf,
        // bukan hanya saat ketemu baris kehadiran/libur — kalau tidak,
        // rentang panjang tanpa keduanya (mis. tanggal 6-31 tanpa
        // izin/sakit/libur di antaranya) menumpuk jadi satu pw.Table
        // raksasa yang kena bug pemotongan diam-diam di MultiPage
        // (lihat catatan di flushSegment).
        if (currentSegment.length >= _maxBarisPerTabelPdf) {
          flushSegment();
        }
      }
    }
    flushSegment();

    // Jaring pengaman: kalau seluruh rows habis diproses dan headerRow
    // masih belum pernah ditempatkan (mis. rows.isEmpty sudah ditangani
    // di early-return atas, jadi ini praktis tidak akan kena, tapi tetap
    // dijaga eksplisit daripada diam-diam menghasilkan PDF tanpa header).
    sisipkanHeaderJikaBelum();

    return segments;
  }

  /// Baris ujian kenaikan full-width — padanan persis
  /// [TabelRekapKertas._buildRow] cabang [RekapKertasRow.isUjianKenaikan]
  /// di sisi Flutter (lihat catatan desain lengkap di
  /// tabel_rekap_kertas.dart, termasuk urutan prioritas per-tanggal
  /// "ujian kenaikan > kehadiran > setoran > libur > kosong" di
  /// [RekapKertasRow]). Warna beda antara lulus/tidak lulus supaya
  /// hasil ujian langsung terlihat sekilas di kertas cetak, sama
  /// seperti tampilan in-app — sebelumnya cabang ini TIDAK ADA sama
  /// sekali di versi PDF, sehingga baris ujian kenaikan jatuh ke jalur
  /// baris data normal (kolom Ziyadah/Murajaah kosong karena
  /// [RekapKertasRow.ziyadah]/[murojaah] selalu null untuk baris
  /// ujian) dan tercetak sebagai baris tanggal kosong — informasi
  /// ujian kenaikan hilang sepenuhnya dari PDF walau tetap benar di
  /// layar aplikasi.
  static pw.Widget _rekapKertasUjianRow(
    RekapKertasRow row, {
    required bool tampilkanTanggal,
  }) {
    final ujian = row.ujianKenaikan!;
    final lulus = ujian.hasilLabel.toLowerCase() == 'lulus';
    final keterangan = _sanitizeForPdf(
      'UJIAN - ${ujian.cakupan} (${ujian.jenisTes}) - '
      '${ujian.hasilLabel.toUpperCase()}',
    );
    final warna = lulus ? _ujianLulusColor : _ujianTidakLulusColor;
    final tanggalLabel = tampilkanTanggal ? '${row.tanggal.day}' : '';

    return pw.Container(
      width: double.infinity,
      color: warna,
      padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      child: pw.Row(
        children: [
          pw.SizedBox(
            width: 32,
            child: pw.Text(
              tanggalLabel,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              keterangan,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  /// Baris kehadiran (izin/sakit/alpa) full-width — di luar struktur
  /// `pw.Table` supaya teks benar-benar center menembus seluruh lebar
  /// kolom isi, bukan terkunci di satu kolom saja. Lihat catatan
  /// desain di [_rekapKertasTable].
  static pw.Widget _rekapKertasKehadiranRow(
    RekapKertasRow row, {
    required bool tampilkanTanggal,
  }) {
    final label = row.statusKehadiran!.label;
    final keterangan = _sanitizeForPdf(
      row.catatanKehadiran == null || row.catatanKehadiran!.isEmpty
          ? label.toUpperCase()
          : '${label.toUpperCase()} — ${row.catatanKehadiran}',
    );
    final warna = _kehadiranColors[label] ?? PdfColor.fromInt(0xFFFAFAF8);
    final tanggalLabel = tampilkanTanggal ? '${row.tanggal.day}' : '';

    return pw.Container(
      width: double.infinity,
      color: warna,
      padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      child: pw.Row(
        children: [
          pw.SizedBox(
            width: 32,
            child: pw.Text(
              tanggalLabel,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              keterangan,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  static bool _tanggalSamaPdf(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Baris libur full-width — sama pola dengan
  /// [_rekapKertasKehadiranRow] (di luar struktur `pw.Table` supaya
  /// teks center menembus seluruh lebar kolom isi), tapi kategori
  /// berbeda: bukan ketidakhadiran, melainkan "memang tidak ada
  /// kegiatan" — makanya warna dan label dibedakan (lihat [_liburColor]
  /// dan catatan desain di [RekapKertasRow.isLibur]).
  static pw.Widget _rekapKertasLiburRow(
    RekapKertasRow row, {
    required bool tampilkanTanggal,
  }) {
    final keterangan = _sanitizeForPdf('LIBUR — ${row.labelLibur}');
    final tanggalLabel = tampilkanTanggal ? '${row.tanggal.day}' : '';

    return pw.Container(
      width: double.infinity,
      color: _liburColor,
      padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      child: pw.Row(
        children: [
          pw.SizedBox(
            width: 32,
            child: pw.Text(
              tanggalLabel,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              keterangan,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  /// Ikon kalender kecil untuk header kolom tanggal — padanan
  /// `Icons.calendar_today_outlined` yang dipakai di
  /// [TabelRekapKertas] sisi Flutter (lihat tabel_rekap_kertas.dart).
  /// Sebelumnya kolom ini kosong (pw.SizedBox()) di versi PDF karena
  /// Material Icons Flutter adalah glyph font yang tidak otomatis
  /// ter-embed/tersedia di package `pdf` — beda dari [_sanitizeForPdf]
  /// yang menangani karakter Unicode di base14 font, ini butuh font
  /// icon terpisah yang sengaja tidak di-load di sini. Digambar manual
  /// dari primitif pw.Container/Border supaya tidak menambah dependency
  /// font baru hanya untuk satu ikon kecil.
  static pw.Widget _tanggalHeaderIconCell() {
    return pw.Container(
      alignment: pw.Alignment.center,
      padding: const pw.EdgeInsets.symmetric(vertical: 7),
      child: pw.Container(
        width: 11,
        height: 10,
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: _textSecondary, width: 0.7),
          borderRadius: pw.BorderRadius.circular(1.5),
        ),
        child: pw.Column(
          children: [
            // "Header" kalender (strip atas, meniru bagian gantungan
            // ikon calendar_today) lebih gelap sedikit dari badan.
            pw.Container(height: 2.5, color: _textSecondary),
          ],
        ),
      ),
    );
  }

  /// Ganti karakter tipografis Unicode (em dash, en dash, smart quotes,
  /// ellipsis) dengan padanan ASCII-nya, DAN ganti karakter di luar
  /// Latin-1 (termasuk aksara Arab) dengan placeholder yang terlihat,
  /// sebelum dirender ke PDF.
  ///
  /// Font default `package:pdf` (Helvetica/base14 core font — tidak ada
  /// `pw.Font` kustom yang di-load di file ini) TIDAK punya dukungan
  /// Unicode penuh, hanya benar-benar aman untuk karakter Latin-1
  /// dasar. Karakter seperti em dash ("—", dipakai di
  /// [_rekapKertasTableRow] untuk pemisah `"IZIN — <catatan>"`) —
  /// maupun aksara Arab kalau nama santri/wali ditulis dengan huruf
  /// Arab asli — dirender sebagai kotak kosong (tofu glyph) di PDF,
  /// walau tampil normal di UI Flutter karena Flutter memakai font
  /// sistem device yang jauh lebih lengkap Unicode-nya. Bug ini HANYA
  /// muncul di file PDF yang diekspor, bukan di dalam app, makanya
  /// sebelumnya tidak terlihat saat pengujian di layar.
  ///
  /// Karakter tipografis umum (em/en dash, smart quotes, ellipsis,
  /// approximately-equal "≈") dipetakan satu-satu ke padanan ASCII-nya
  /// supaya makna teks tetap utuh. Karakter LAIN di luar Latin-1
  /// (termasuk Arab, karena app ini tidak membawa font berdukungan
  /// Arab) diganti dengan "?" per code point — bukan dihapus — supaya
  /// pembaca PDF tahu ada bagian nama yang tidak bisa dicetak dengan
  /// font ini, ketimbang halaman kosong yang terlihat seperti data
  /// hilang.
  ///
  /// Diterapkan pada semua teks yang bisa memuat input bebas dari user
  /// (nama santri, nama wali, catatan kehadiran, dsb) karena sumber
  /// paling mungkin memuat karakter di luar cakupan font PDF ini,
  /// bukan pada label tetap yang sudah dikontrol penuh oleh kode
  /// (aman by construction) — KECUALI hasil [_labelSurahAyatPdf] yang
  /// juga disanitasi walau bukan input bebas user secara langsung,
  /// karena [QuranMappingService.formatSurahAyat] bisa menyisipkan
  /// karakter tipografis non-Latin-1 (mis. em/en dash pada rentang
  /// lintas surah) yang perlu dipetakan dulu ke ASCII sebelum dicetak
  /// — sama alasan defensif dengan sanitasi "≈" yang sebelumnya
  /// diterapkan di baris "Total Ziyadah/Murajaah" versi lama.
  static String _sanitizeForPdf(String text) {
    final diganti = text
        .replaceAll('\u2014', '-') // em dash —
        .replaceAll('\u2013', '-') // en dash –
        .replaceAll('\u2018', "'") // left single quote '
        .replaceAll('\u2019', "'") // right single quote '
        .replaceAll('\u201C', '"') // left double quote "
        .replaceAll('\u201D', '"') // right double quote "
        .replaceAll('\u2026', '...') // ellipsis …
        .replaceAll('\u2248', '~'); // approximately-equal ≈

    // Latin-1 (0x00-0xFF) adalah cakupan aman Helvetica base14. Semua
    // code point di luar itu (termasuk Arab, Kanji, emoji, dll) diganti
    // "?" satu-satu supaya panjang string tidak berubah drastis dan
    // masih terlihat jelas ada bagian yang tidak bisa dicetak.
    final buffer = StringBuffer();
    for (final rune in diganti.runes) {
      buffer.writeCharCode(rune <= 0xFF ? rune : 0x3F); // 0x3F = '?'
    }
    return buffer.toString();
  }

  static pw.TableRow _rekapKertasTableRow(
    RekapKertasRow row, {
    required bool tampilkanTanggal,
    required bool tampilkanMurojaah,
    required bool tampilkanZiyadah,
  }) {
    final tanggalLabel = tampilkanTanggal ? '${row.tanggal.day}' : '';
    final tanggalCell = pw.Container(
      alignment: pw.Alignment.center,
      padding: const pw.EdgeInsets.symmetric(vertical: 6),
      child: pw.Text(
        tanggalLabel,
        style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
      ),
    );

    return pw.TableRow(
      children: [
        tanggalCell,
        if (tampilkanZiyadah) _rekapKertasSelCell(row.ziyadah),
        if (tampilkanMurojaah) _rekapKertasSelCell(row.murojaah),
      ],
    );
  }

  /// Sel isi satu jenis setoran (Murajaah atau Ziyadah) — hanya
  /// Juz/Surat dan Halaman/Ayat, TANPA label penilaian (Lancar/Ada
  /// Diulang/Perlu Diulang tidak dirender, sesuai keputusan produk
  /// yang sama dengan [TabelRekapKertas] di sisi Flutter) supaya
  /// Juz/Surat dan Halaman/Ayat lebih menonjol.
  ///
  /// Kedua baris (Juz/Surat dan Halaman/Ayat) sengaja disamakan ukuran
  /// & bobot font-nya (9px, bold) — sebelumnya baris Halaman/Ayat
  /// memakai 8px reguler warna abu-abu (_textSecondary), jauh lebih
  /// kecil/pudar dibanding baris Juz/Surat, sehingga di hasil cetak
  /// (PDF/Word) Halaman/Ayat terlihat seperti keterangan tidak penting
  /// alih-alih data utama yang sama pentingnya. Selaras dengan
  /// [TabelRekapKertas] di sisi Flutter yang sudah menyamakan keduanya.
  static pw.Widget _rekapKertasSelCell(RekapKertasSel? sel) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      child: sel == null
          ? pw.SizedBox()
          : pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  _sanitizeForPdf(sel.namaSurahAtauJuz),
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    fontStyle: pw.FontStyle.italic,
                    color: _textPrimary,
                  ),
                ),
                pw.Text(
                  sel.keteranganAyatAtauHalaman,
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: _textPrimary,
                  ),
                ),
                // Baris ketiga OPSIONAL — info turunan QuranMappingService
                // (mis. "Hal. 145-147 · Juz 8"). Sengaja lebih kecil &
                // warna sekunder (bukan bold/primary seperti dua baris di
                // atas) supaya tidak bersaing dengan data utama yang
                // diketik pencatat sendiri; hanya dirender kalau tersedia
                // (null-check), tidak mengubah tinggi baris untuk sel yang
                // tidak punya info tambahan ini.
                if (sel.keteranganTambahan != null)
                  pw.Text(
                    _sanitizeForPdf(sel.keteranganTambahan!),
                    style: pw.TextStyle(
                      fontSize: 7.5,
                      fontStyle: pw.FontStyle.italic,
                      color: _textSecondary,
                    ),
                  ),
              ],
            ),
    );
  }

  // Warna ikon per jenis — padanan PDF dari AppColors.primary (Ziyadah)
  // dan AppColors.accent (Murojaah) dipakai [_buildBarisJenis] sisi
  // Flutter. Didefinisikan terpisah dari [_primary] (bukan reuse
  // langsung) karena _primary di file ini dipakai untuk elemen lain
  // (header dokumen) yang kebetulan senada tapi secara konsep beda
  // peran — sama alasan warna-warna lain di file ini didefinisikan
  // ulang sebagai PdfColor, lihat catatan di kelas.
  static const _ziyadahIconColor = PdfColor.fromInt(0xFF2D5F4C);
  static const _murojaahIconColor = PdfColor.fromInt(0xFFC97B3D);

  /// Sentinel — lihat catatan pemakaiannya di parameter
  /// `juzSebelumPeriode` pada [_rekapKertasBarisJenis]. Sama pola
  /// dengan [TabelRekapKertas._tidakDipakai].
  static const _tidakDipakai = Object();

  /// Kartu Ziyadah/Murojaah versi PDF — padanan persis
  /// [TabelRekapKertas._buildKartuZiyadahMurojaah] di sisi Flutter
  /// (lihat catatan desain lengkap di sana untuk arti tiap bagian: 2
  /// baris jenis dipisah garis, tiap baris punya headline "Halaman N
  /// · Juz M" + baris italic surah/ayat opsional dari
  /// [QuranMappingService] + tabel mini 3 kolom "Periode Ini/Periode
  /// Lalu/Total" — Ziyadah pakai posisi Juz (lihat
  /// [_rekapKertasBarisPosisiJuzMiniPdf]), Murojaah pakai daftar Juz
  /// yang sudah dikuasai lewat [formatRangeJuzMurojaah]. Menggantikan
  /// kartu "Total ringkas" lama (label+angka "Total Ziyadah"/"Total
  /// Murajaah"/"Hari Setoran", sebelumnya bernama
  /// `_rekapKertasTotalFooter`+`_rekapKertasTotalBlok`) di
  /// kedua titik panggil PDF, supaya PDF yang dicetak konsisten dengan
  /// preview in-app terbaru — kedua metode lama itu sudah dihapus
  /// sepenuhnya dari file ini karena tidak lagi punya pemanggil sama
  /// sekali setelah penggantian ini (lihat riwayat git kalau perlu
  /// merujuk implementasi lamanya).
  ///
  /// [anchorBulan] TIDAK LAGI dipakai di dalam fungsi ini — dulu jadi
  /// sumber label "Bulan ini · `<bulan>`"/"Bulan lalu · `<bulan>`" pada
  /// baris Murojaah, tapi label itu sudah diseragamkan jadi "Periode
  /// Ini"/"Periode Lalu" polos (sama seperti Ziyadah) tanpa nama bulan.
  /// Parameter ini TETAP wajib diisi (belum dihapus dari signature)
  /// supaya kedua pemanggil yang masih mengirimnya tidak perlu diubah
  /// sekaligus — lihat riwayat git kalau nanti ingin dibersihkan.
  ///
  /// [mapping] opsional (null-safe, sama kontrak dengan
  /// [QuranMappingService]) — baris italic surah/ayat disembunyikan
  /// kalau null atau belum `isReady`, TIDAK PERNAH throw.
  ///
  /// [halamanBulanIniLalu] — SUMBER [HalamanBulanIniLalu.
  /// rangeJuzMurojaahBulanIni]/[rangeJuzMurojaahBulanLalu] yang
  /// diteruskan ke baris Murojaah ([_rekapKertasBarisJenis]) sebagai
  /// pengganti angka "N hal." biasa — lihat catatan lengkap di
  /// [formatRangeJuzMurojaah] (rekap_kertas.dart) dan padanan Flutter
  /// di [TabelRekapKertas._buildBarisJenis]. Null (pemanggil lama yang
  /// belum diupdate) → baris Murojaah jatuh balik ke tampilan "N hal."
  /// seperti semula, TIDAK PERNAH throw.
  static pw.Widget _rekapKertasKartuZiyadahMurojaah(
    RekapKertasTotal total, {
    required DateTime anchorBulan,
    required ModeRekapKertas mode,
    QuranMappingService? mapping,
    HalamanBulanIniLalu? halamanBulanIniLalu,
  }) {
    final tampilkanMurojaah = mode != ModeRekapKertas.hanyaZiyadah;
    final tampilkanZiyadah = mode != ModeRekapKertas.hanyaMurojaah;
    final tampilkanBarisZiyadah = tampilkanZiyadah && total.adaZiyadah;
    final tampilkanBarisMurojaah = tampilkanMurojaah && total.adaMurojaah;

    if (!tampilkanBarisZiyadah &&
        !tampilkanBarisMurojaah &&
        total.hariSetoran == 0) {
      return pw.SizedBox();
    }

    return pw.Container(
      width: double.infinity,
      // Margin atas 12 — SAMA dengan margin bawah kartu identitas
      // santri ([_headerIdentitasSantriPdf], baris ~300), supaya jarak
      // "kartu ke elemen tetangga" konsisten di seluruh dokumen ini.
      // BARU: sebelumnya kartu ini TIDAK punya margin sama sekali,
      // sehingga menempel langsung ke baris terakhir tabel di atasnya
      // (terlihat jelas kalau baris terakhir tabel berupa baris tanggal
      // kosong seperti "31" tanpa setoran — baris itu dan kartu ini
      // jadi terkesan satu blok visual yang sama, padahal secara makna
      // keduanya terpisah: satu tabel harian, satu ringkasan periode).
      margin: const pw.EdgeInsets.only(top: 12),
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: pw.BoxDecoration(
        color: _surface,
        border: pw.Border.all(color: _border, width: 0.6),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          if (tampilkanBarisZiyadah)
            _rekapKertasBarisJenis(
              color: _ziyadahIconColor,
              label: 'Ziyadah',
              halamanAkhir: total.halamanAkhirPeriode,
              halamanDariAkhir: total.halamanDariAkhirPeriode,
              juzAkhir: total.juzAkhirPeriode,
              halamanBulanIni: total.ziyadahHalamanBulanIni,
              halamanBulanLalu: total.ziyadahHalamanBulanLalu,
              halamanTotal: total.ziyadahHalaman,
              mapping: mapping,
              // KHUSUS Ziyadah — sama pola dengan
              // [TabelRekapKertas._buildBarisJenis] (padanan Flutter):
              // tabel mini menampilkan "Periode Ini/Periode Lalu/Total"
              // (posisi Juz), menggantikan
              // `_rekapKertasPosisiJuzFooter` yang sudah dihapus.
              juzSebelumPeriode: total.juzSebelumPeriode,
              halamanSebelumPeriode: total.halamanSebelumPeriode,
              labelTotalJuzPosisi: total.labelTotalJuzZiyadah,
            ),
          if (tampilkanBarisZiyadah && tampilkanBarisMurojaah)
            pw.Container(
              margin: const pw.EdgeInsets.symmetric(vertical: 9),
              height: 0.6,
              color: _border,
            ),
          if (tampilkanBarisMurojaah)
            _rekapKertasBarisJenis(
              color: _murojaahIconColor,
              label: 'Murojaah',
              halamanAkhir: total.halamanMurojaahAkhirPeriode,
              halamanDariAkhir: total.halamanDariMurojaahAkhirPeriode,
              juzAkhir: total.juzMurojaahAkhirPeriode,
              halamanBulanIni: total.murojaahHalamanBulanIni,
              halamanBulanLalu: total.murojaahHalamanBulanLalu,
              halamanTotal: total.murojaahHalaman,
              mapping: mapping,
              rangeJuzBulanIni: halamanBulanIniLalu?.rangeJuzMurojaahBulanIni,
              rangeJuzBulanLalu:
                  halamanBulanIniLalu?.rangeJuzMurojaahBulanLalu,
              labelTotalJuzBulanIni:
                  halamanBulanIniLalu?.labelTotalJuzMurojaahBulanIni,
            ),
          if (total.hariSetoran > 0) ...[
            pw.SizedBox(height: 8),
            pw.Text(
              '${total.hariSetoran} hari setoran pada periode ini',
              style: pw.TextStyle(fontSize: 8.5, color: _textSecondary),
            ),
          ],
        ],
      ),
    );
  }

  /// Satu baris jenis (Ziyadah atau Murojaah) di dalam
  /// [_rekapKertasKartuZiyadahMurojaah] — padanan
  /// [TabelRekapKertas._buildBarisJenis]. [halamanAkhir]/
  /// [halamanDariAkhir]/[juzAkhir] null kalau jenis ini belum pernah
  /// punya entry Halaman sampai akhir periode (headline+italic
  /// disembunyikan, tabel mini 3 kolom tetap tampil).
  ///
  /// [rangeJuzBulanIni]/[rangeJuzBulanLalu] — lihat catatan lengkap di
  /// [TabelRekapKertas._buildBarisJenis] (padanan Flutter persis):
  /// KHUSUS Murojaah, non-null berarti kolom "Bulan ini"/"Bulan lalu"
  /// menampilkan label [formatRangeJuzMurojaah] alih-alih angka "N
  /// hal.". Selalu null untuk Ziyadah — tapi Ziyadah TIDAK jatuh ke
  /// layout "N hal." ini; lihat parameter [juzSebelumPeriode] di bawah
  /// untuk layout khusus Ziyadah ("Periode Ini/Periode Lalu/Total").
  static pw.Widget _rekapKertasBarisJenis({
    required PdfColor color,
    required String label,
    required int? halamanAkhir,
    required int? halamanDariAkhir,
    required int? juzAkhir,
    required int halamanBulanIni,
    required int halamanBulanLalu,
    required int halamanTotal,
    QuranMappingService? mapping,
    String? rangeJuzBulanIni,
    String? rangeJuzBulanLalu,
    // KHUSUS Murojaah, padanan persis [rangeJuzBulanIni] tapi untuk
    // kolom "Total" — label "N Juz"/"N Juz M hal." yang SUDAH dihitung
    // dari himpunan Juz kumulatif (lihat
    // [HalamanBulanIniLalu.labelTotalJuzMurojaahBulanIni] untuk kenapa
    // ini TIDAK BOLEH dihitung ulang dari [halamanTotal] polos lewat
    // [MushafConstants.formatJumlahHalamanSebagaiJuz] — asumsi
    // "berurutan dari halaman 1" salah untuk Murojaah). Null →
    // fallback ke [halamanTotal] mentah ("N hal.", pemanggil lama yang
    // belum diupdate).
    String? labelTotalJuzBulanIni,
    // KHUSUS Ziyadah — lihat catatan sentinel yang sama di
    // [TabelRekapKertas._buildBarisJenis]. Murojaah tidak pernah
    // mengisi ini.
    Object? juzSebelumPeriode = _tidakDipakai,
    // Halaman posisi Ziyadah SEBELUM periode ini — padanan
    // [juzSebelumPeriode], HANYA dipakai kalau [tampilkanPosisiJuz]
    // true (Ziyadah). Lihat [RekapKertasTotal.halamanSebelumPeriode].
    int? halamanSebelumPeriode,
    // KHUSUS Ziyadah (jalur [tampilkanPosisiJuz] true) — padanan
    // [labelTotalJuzBulanIni] TAPI untuk
    // [_rekapKertasBarisPosisiJuzMiniPdf], bukan jalur rangeJuz
    // Murojaah. Lihat [RekapKertasTotal.labelTotalJuzZiyadah] untuk
    // alasan lengkap kenapa label "Total" Ziyadah TIDAK BOLEH lagi
    // dihitung ulang dari [halamanTotal] polos. Murojaah tidak pernah
    // mengisi ini (pakai [labelTotalJuzBulanIni] sendiri).
    String? labelTotalJuzPosisi,
  }) {
    final tampilkanPosisiJuz = !identical(juzSebelumPeriode, _tidakDipakai);
    final punyaPosisi = halamanAkhir != null && juzAkhir != null;
    final labelSurahAyat = punyaPosisi
        ? _labelSurahAyatPdf(
            mapping,
            halamanDariAkhir ?? halamanAkhir,
            halamanAkhir,
          )
        : null;

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(
              width: 8,
              height: 8,
              margin: const pw.EdgeInsets.only(top: 2),
              decoration: pw.BoxDecoration(
                color: color,
                shape: pw.BoxShape.circle,
              ),
            ),
            pw.SizedBox(width: 8),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    label,
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: _textSecondary,
                    ),
                  ),
                  if (punyaPosisi) ...[
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Halaman $halamanAkhir - Juz $juzAkhir',
                      style: pw.TextStyle(
                        fontSize: 11.5,
                        fontWeight: pw.FontWeight.bold,
                        color: _textPrimary,
                      ),
                    ),
                  ],
                  if (labelSurahAyat != null) ...[
                    pw.SizedBox(height: 1),
                    pw.Text(
                      labelSurahAyat,
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontStyle: pw.FontStyle.italic,
                        color: _textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 7),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          decoration: pw.BoxDecoration(
            color: PdfColors.white,
            borderRadius: pw.BorderRadius.circular(4),
          ),
          // Dua mode tabel mini, sama pola dengan
          // [TabelRekapKertas._buildBarisJenis] — lihat catatan lengkap
          // di sana (Ziyadah posisi Juz / Murojaah+fallback SAMA-SAMA
          // Row 3 kolom sejajar, disamakan gaya, Murojaah kini
          // menyertakan jumlah halaman lewat
          // [_formatRangeJuzDenganHalamanPdf]).
          child: tampilkanPosisiJuz
              ? _rekapKertasBarisPosisiJuzMiniPdf(
                  juzAkhir: juzAkhir,
                  halamanAkhir: halamanAkhir,
                  juzSebelumPeriode: juzSebelumPeriode as int?,
                  halamanSebelumPeriode: halamanSebelumPeriode,
                  halamanTotal: halamanTotal,
                  labelTotalJuz: labelTotalJuzPosisi,
                )
              : rangeJuzBulanIni != null && rangeJuzBulanLalu != null
              ? pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: _rekapKertasKolomMiniPdf(
                        label: 'Periode Ini',
                        nilai: rangeJuzBulanIni.isEmpty
                            ? 'Belum ada'
                            : rangeJuzBulanIni,
                      ),
                    ),
                    pw.Expanded(
                      child: _rekapKertasKolomMiniPdf(
                        label: 'Periode Lalu',
                        nilai: rangeJuzBulanLalu.isEmpty
                            ? 'Belum ada'
                            : rangeJuzBulanLalu,
                        alignCenter: true,
                      ),
                    ),
                    pw.Expanded(
                      child: _rekapKertasKolomMiniPdf(
                        label: 'Total',
                        nilai:
                            labelTotalJuzBulanIni ??
                            MushafConstants.formatJumlahHalamanSebagaiJuz(
                              halamanTotal,
                            ),
                        alignEnd: true,
                      ),
                    ),
                  ],
                )
              : pw.Row(
                  children: [
                    pw.Expanded(
                      child: _rekapKertasKolomMiniPdf(
                        label: 'Periode Ini',
                        nilai: '$halamanBulanIni hal.',
                      ),
                    ),
                    pw.Expanded(
                      child: _rekapKertasKolomMiniPdf(
                        label: 'Periode Lalu',
                        nilai: '$halamanBulanLalu hal.',
                        alignCenter: true,
                      ),
                    ),
                    pw.Expanded(
                      child: _rekapKertasKolomMiniPdf(
                        label: 'Total',
                        nilai:
                            labelTotalJuzBulanIni ??
                            '$halamanTotal hal.',
                        alignEnd: true,
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  /// Isi tabel mini 3 kolom KHUSUS Ziyadah versi PDF — "Periode Ini" /
  /// "Periode Lalu" / "Total". Padanan persis
  /// [TabelRekapKertas._buildBarisPosisiJuzMini] (lihat catatan desain
  /// lengkap di sana), menggantikan `_rekapKertasPosisiJuzFooter` yang
  /// sudah dihapus dari file ini.
  static pw.Widget _rekapKertasBarisPosisiJuzMiniPdf({
    required int? juzAkhir,
    required int? halamanAkhir,
    required int? juzSebelumPeriode,
    required int? halamanSebelumPeriode,
    required int halamanTotal,
    // Label "Total" yang SUDAH dihitung dari keanggotaan Juz sungguhan
    // (lewat [MushafConstants.formatHimpunanHalamanSebagaiJuz] atas
    // himpunan halaman, BUKAN count polos) — lihat catatan lengkap di
    // [RekapKertasTotal.labelTotalJuzZiyadah] untuk kenapa ini WAJIB
    // dipakai kalau tersedia, bukan [halamanTotal]+
    // [MushafConstants.formatJumlahHalamanSebagaiJuz] (asumsi
    // "berurutan dari halaman 1" salah untuk Ziyadah yang tidak selalu
    // monoton, mis. 23 halaman Juz 30 PENUH keliru dilaporkan "1 Juz 2
    // hal." alih-alih "1 Juz"). Null → fallback ke [halamanTotal] untuk
    // pemanggil lama yang belum menyediakan himpunan halamannya.
    String? labelTotalJuz,
  }) {
    final labelPeriodeIni = juzAkhir == null || halamanAkhir == null
        ? 'Belum ada'
        : MushafConstants.formatPosisiJuz(juzAkhir, halamanAkhir);
    final labelPeriodeLalu = juzSebelumPeriode == null
        ? 'Belum ada'
        : halamanSebelumPeriode == null
        ? 'Juz $juzSebelumPeriode'
        : MushafConstants.formatPosisiJuz(
            juzSebelumPeriode,
            halamanSebelumPeriode,
          );
    final labelTotal =
        labelTotalJuz ??
        MushafConstants.formatJumlahHalamanSebagaiJuz(halamanTotal);

    return pw.Row(
      children: [
        pw.Expanded(
          child: _rekapKertasKolomMiniPdf(
            label: 'Periode Ini',
            nilai: labelPeriodeIni,
          ),
        ),
        pw.Expanded(
          child: _rekapKertasKolomMiniPdf(
            label: 'Periode Lalu',
            nilai: labelPeriodeLalu,
            alignCenter: true,
          ),
        ),
        pw.Expanded(
          child: _rekapKertasKolomMiniPdf(
            label: 'Total',
            nilai: labelTotal,
            alignEnd: true,
          ),
        ),
      ],
    );
  }

  /// Satu kolom generik pada tabel mini 3 kolom — dipakai untuk ketiga
  /// varian ("Bulan ini/Bulan lalu/Total" Murojaah, "Periode Ini/
  /// Periode Lalu/Total" Ziyadah, dan layout rentang Juz Murojaah).
  /// Padanan [TabelRekapKertas._buildKolomMini]. [alignEnd] rata kanan,
  /// dipakai khusus kolom "Total".
  static pw.Widget _rekapKertasKolomMiniPdf({
    required String label,
    required String nilai,
    bool alignEnd = false,
    // BARU — kolom TENGAH ("Periode Lalu"/"Bulan lalu") sebelumnya
    // selalu jatuh ke default [alignEnd] false = rata KIRI di dalam
    // area [pw.Expanded]-nya sendiri, BUKAN rata TENGAH — padahal
    // kolom kiri ("Periode Ini") rata kiri relatif ke TEPI KIRI kartu
    // dan kolom kanan ("Total") rata kanan relatif ke TEPI KANAN kartu,
    // jadi mata secara alami mengharapkan kolom tengah juga simetris
    // (rata tengah), bukan ikut nempel ke kiri seperti kolom pertama.
    // Hasilnya kolom tengah terlihat "condong ke kiri" dibanding kedua
    // kolom tetangganya walau lebar [Expanded]-nya sama rata bertiga.
    bool alignCenter = false,
  }) {
    final align = alignEnd
        ? pw.CrossAxisAlignment.end
        : alignCenter
        ? pw.CrossAxisAlignment.center
        : pw.CrossAxisAlignment.start;
    final textAlign = alignEnd
        ? pw.TextAlign.right
        : alignCenter
        ? pw.TextAlign.center
        : pw.TextAlign.left;
    return pw.Column(
      crossAxisAlignment: align,
      children: [
        pw.Text(
          label,
          textAlign: textAlign,
          style: pw.TextStyle(fontSize: 7.5, color: _textSecondary),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          nilai,
          textAlign: textAlign,
          style: pw.TextStyle(
            fontSize: 9.5,
            fontWeight: pw.FontWeight.bold,
            color: _textPrimary,
          ),
        ),
      ],
    );
  }

  /// "Al-Baqarah 146-153" dari rentang halaman [dari]-[sampai] — null
  /// kalau [mapping] null, belum `isReady`, atau lookup-nya tidak
  /// ketemu (TIDAK PERNAH throw). Padanan
  /// [TabelRekapKertas._labelSurahAyat], hanya beda nama supaya tidak
  /// bentrok dengan versi Flutter-nya dan disanitasi lewat
  /// [_sanitizeForPdf] karena hasilnya dirender ke PDF (lihat catatan
  /// di [_sanitizeForPdf] soal font base14 yang tidak Unicode-lengkap).
  static String? _labelSurahAyatPdf(
    QuranMappingService? mapping,
    int? dari,
    int? sampai,
  ) {
    if (mapping == null || dari == null || sampai == null || !mapping.isReady) {
      return null;
    }
    final range = mapping.surahAyatDariRentangHalaman(dari, sampai);
    if (range == null) return null;
    return _sanitizeForPdf(QuranMappingService.formatSurahAyat(range));
  }
}
