import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/local/database.dart';
import '../../data/repositories/kehadiran_repository.dart';
import '../../data/repositories/repository_exceptions.dart';
import '../../data/repositories/setoran_repository.dart';
import '../../providers/kehadiran_provider.dart';
import '../../providers/pencatat_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/setoran_provider.dart';
import '../../services/quran_mapping_service.dart';
import '../../utils/app_motion.dart';
import '../../utils/app_snackbar.dart';
import '../../utils/app_theme.dart';
import '../../utils/mushaf_constants.dart';

/// Mode input form — "Setor" mencatat SetoranEntry seperti biasa,
/// "Kehadiran" mencatat izin/sakit/alpa (tidak ada setoran pada
/// tanggal ini sama sekali). Lihat catatan desain di Kehadiran table.
enum _ModeInput { setor, kehadiran }

/// Mode pemilihan tanggal — khusus mode Absen (_ModeInput.kehadiran).
/// "Satu Hari" pakai date picker biasa (sama seperti mode Setor),
/// "Rentang" pakai dua field "Dari tanggal"/"Sampai tanggal"
/// berdampingan (pola sama dengan form Tambah/Edit Libur) — dipakai
/// kalau santri izin pulang/sakit beberapa hari berturut-turut, supaya
/// pencatat tidak perlu input satu-satu per tanggal.
enum _ModeTanggal { satuHari, rentang }

/// TextInputFormatter untuk field Ayat/Juz/Halaman: begitu user menekan
/// spasi tepat setelah mengetik angka (dan field belum punya tanda
/// rentang), spasi itu otomatis diganti jadi " - " supaya pencatat
/// tinggal lanjut ketik angka "sampai" tanpa perlu mencari tombol "-"
/// di keyboard. Lihat _parseRangeInput/_validateRangeInput — keduanya
/// tetap menerima "-", "s.d.", "sampai", "hingga", jadi hasil auto-
/// format ini tetap valid.
class _SpaceToDashRangeFormatter extends TextInputFormatter {
  static final _rangeMarker = RegExp(
    r'[-–—]|s\.?d\.?|sampai|hingga',
    caseSensitive: false,
  );

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final isSingleSpaceInsert =
        newValue.text.length == oldValue.text.length + 1 &&
        newValue.selection.baseOffset == newValue.selection.extentOffset &&
        newValue.selection.baseOffset > 0 &&
        newValue.text[newValue.selection.baseOffset - 1] == ' ';
    if (!isSingleSpaceInsert) return newValue;

    final beforeCursor = newValue.text.substring(
      0,
      newValue.selection.baseOffset - 1,
    );
    final endsWithDigit =
        beforeCursor.isNotEmpty && RegExp(r'\d$').hasMatch(beforeCursor);
    final alreadyHasRange = _rangeMarker.hasMatch(beforeCursor);
    if (!endsWithDigit || alreadyHasRange) return newValue;

    final afterCursor = newValue.text.substring(newValue.selection.baseOffset);
    final newText = '$beforeCursor - $afterCursor';
    final newCursor = beforeCursor.length + 3;
    return TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newCursor),
    );
  }
}

/// Form Tambah Setoran (Ziyadah/Murojaah, Per Ayat/Per Halaman).
///
/// Dipanggil dari FAB di ProfilSantriScreen. Setelah simpan sukses,
/// form langsung ditutup (kembali ke Profil Santri) dan menampilkan
/// SnackBar konfirmasi singkat — tanpa dialog/bottom sheet perantara.
class FormSetoranScreen extends StatefulWidget {
  const FormSetoranScreen({
    super.key,
    required this.santri,
    required this.halaqohNama,
  });

  final SantriData santri;
  final String halaqohNama;

  @override
  State<FormSetoranScreen> createState() => _FormSetoranScreenState();
}

class _FormSetoranScreenState extends State<FormSetoranScreen> {
  final _formKey = GlobalKey<FormState>();

  String? _dicatatOlehPencatatId;
  _ModeInput _mode = _ModeInput.setor;
  JenisSetoran _jenis = JenisSetoran.ziyadah;

  // Default diambil dari mode input terakhir yang dipakai user (lihat
  // SettingsProvider.tipeInputSetoranTerakhir) — bukan hardcode
  // perHalaman lagi. `late` (bukan langsung di field initializer)
  // karena butuh `context.read` yang cuma tersedia di initState().
  // Ustadz yang halaqohnya konsisten pakai Per Ayat tidak perlu ganti
  // toggle ini setiap buka form baru.
  late TipeInputSetoran _tipeInput;

  // Cakupan (Surah/Juz) — INDEPENDEN dari _tipeInput (Ayat/Halaman)
  // sejak SetoranEntry.cakupan ditambahkan (lihat catatan desain di
  // sana): pencatat memilih cakupan lewat toggle sendiri
  // (_buildCakupanToggle), lalu satuan lewat toggle sendiri
  // (_buildTipeInputToggle) — dua keputusan independen yang bebas
  // dikombinasikan, menghasilkan 4 kombinasi (Surah+Ayat,
  // Surah+Halaman, Juz+Ayat, Juz+Halaman) sepenuhnya, bukan cuma 2
  // seperti versi form sebelumnya (yang menggabungkan keduanya lewat
  // satu toggle "Mode Input" Cepat/Presisi). Default dari preferensi
  // terakhir (SettingsProvider.cakupanSetoranTerakhir), sama pola
  // dengan _tipeInput di atas tapi disimpan terpisah.
  late CakupanSetoran _cakupan;

  PenilaianSetoran _penilaian = PenilaianSetoran.lancar;
  StatusKehadiran? _statusKehadiran;
  DateTime _tanggal = DateTime.now();

  // Khusus satuan Halaman (Surah+Halaman MAUPUN Juz+Halaman — lihat
  // SetoranEntry.penuh dan SetoranRepository.catatSetoran untuk dua
  // jalur lengkap, digeneralisasi dari sebelumnya yang khusus
  // Juz+Halaman). Default false (Sebagian) — Penuh adalah pilihan
  // eksplisit pencatat, bukan default diam-diam yang mengambil alih
  // halaman yang mungkin sedang diketik. Tidak dipersist ke
  // SettingsProvider (beda dari _tipeInput/_cakupan) karena "Penuh"
  // secara alami jarang berturutan dipilih. Direset ke false setiap
  // kali pencatat pindah ke satuan Ayat (lihat _buildTipeInputToggle)
  // supaya tidak "nyangkut" true dan diam-diam memengaruhi kombinasi
  // lain kalau pencatat balik lagi ke satuan Halaman nanti.
  bool _penuh = false;

  // Khusus mode Absen — lihat _ModeTanggal. _tanggalSampai hanya
  // relevan kalau _modeTanggal == rentang; _tanggal dipakai sebagai
  // tanggal "Dari" dalam kondisi itu.
  _ModeTanggal _modeTanggal = _ModeTanggal.satuHari;
  DateTime? _tanggalSampai;

  final _surahController = TextEditingController();
  final _ayatDariController = TextEditingController();
  // Dipakai HANYA saat _surahController berisi rentang lintas-surah
  // (mis. "An-Naba - An-Nas") di mode Precise — lihat _buildFieldAyat.
  // Untuk satu surah tunggal, _ayatDariController tetap sendirian
  // menampung rentang ayat ("40 - 45") seperti semula; field ini tidak
  // dipakai sama sekali dan tetap kosong. Nilainya adalah AYAT PADA
  // SURAH TERAKHIR dari rentang — surah-surah di antaranya (kalau ada
  // lebih dari 2 surah) dianggap penuh secara implisit, sama seperti
  // makna ayatSampai untuk kombinasi Surah+Ayat lintas-surah yang
  // sudah didukung SetoranRepository.catatSetoran.
  final _ayatAkhirController = TextEditingController();
  final _juzController = TextEditingController();
  final _halamanDariController = TextEditingController();
  final _catatanController = TextEditingController();

  bool _isSubmitting = false;

  // Di-cache di initState (bukan dibuat inline di StreamBuilder) —
  // sebelumnya `stream:` memanggil streamByHalaqoh(...) langsung di
  // build(), sehingga TIAP setState di layar ini yang tidak berhubungan
  // sama sekali dengan daftar pencatat (mis. _mode, _jenis, _tipeInput,
  // _penilaian, _statusKehadiran, _tanggal, _isSubmitting) ikut membuat
  // instance Stream baru → dropdown "Dicatat oleh" balik ke
  // ConnectionState.waiting sesaat, dan logic "set default ke pencatat
  // utama" bisa terpicu ulang dan menimpa pilihan yang sudah dipilih
  // user secara manual.
  late final Stream<List<PencatatData>> _pencatatStream;

  @override
  void initState() {
    super.initState();
    _pencatatStream = context.read<PencatatProvider>().streamByHalaqoh(
      widget.santri.halaqohId,
    );
    _tipeInput = context.read<SettingsProvider>().tipeInputSetoranTerakhir;
    _cakupan = context.read<SettingsProvider>().cakupanSetoranTerakhir;
    // Semua 4 kombinasi cakupan+tipeInput valid sekarang — preferensi
    // terakhir dipakai apa adanya, tidak perlu normalisasi/pemetaan ke
    // mode gabungan tertentu lagi.

    // _buildQuranMappingPreview membaca teks _surahController/
    // _ayatDariController/_ayatAkhirController/_juzController/
    // _halamanDariController langsung dari build() (bukan lewat
    // ValueListenableBuilder) — tanpa listener di sini, mengetik di
    // salah satu field TIDAK memicu rebuild sama sekali, jadi preview
    // "Hal. X-Y (otomatis)" dkk tidak akan pernah muncul/update saat
    // pencatat mengetik. setState kosong di sini murni untuk memicu
    // rebuild; teks yang sudah berubah di controller-nya sendiri sudah
    // cukup, tidak perlu state tambahan.
    _surahController.addListener(_rebuildForPreview);
    _ayatDariController.addListener(_rebuildForPreview);
    _ayatAkhirController.addListener(_rebuildForPreview);
    _juzController.addListener(_rebuildForPreview);
    _halamanDariController.addListener(_rebuildForPreview);
  }

  void _rebuildForPreview() => setState(() {});

  /// Ganti [_cakupan] (Surah/Juz) — dipanggil dari [_buildCakupanToggle].
  /// TIDAK mereset/mengosongkan field satuan (Ayat/Halaman) sama sekali
  /// — cakupan dan satuan independen, jadi berpindah cakupan tidak
  /// boleh mengganggu apa yang sudah diketik pencatat di field satuan.
  /// Persist ke SettingsProvider supaya pilihan terakhir diingat untuk
  /// entry berikutnya (sama pola dengan _tipeInput).
  void _gantiCakupan(CakupanSetoran value) {
    setState(() => _cakupan = value);
    unawaited(
      context.read<SettingsProvider>().saveCakupanSetoranTerakhir(value),
    );
  }

  /// Ganti [_tipeInput] (Ayat/Halaman) — dipanggil dari
  /// [_buildTipeInputToggle]. Mereset [_penuh] ke false begitu pindah
  /// KE satuan Ayat (Penuh/Sebagian tidak relevan untuk Ayat, lihat
  /// dokumentasi [_penuh]) — tidak direset saat pindah KE Halaman,
  /// karena defaultnya memang sudah false dan pencatat belum sempat
  /// mengubahnya.
  void _gantiTipeInput(TipeInputSetoran value) {
    setState(() {
      _tipeInput = value;
      if (value == TipeInputSetoran.perAyat) _penuh = false;
    });
    unawaited(
      context.read<SettingsProvider>().saveTipeInputSetoranTerakhir(value),
    );
  }

  @override
  void dispose() {
    _surahController.removeListener(_rebuildForPreview);
    _ayatDariController.removeListener(_rebuildForPreview);
    _ayatAkhirController.removeListener(_rebuildForPreview);
    _juzController.removeListener(_rebuildForPreview);
    _halamanDariController.removeListener(_rebuildForPreview);
    _surahController.dispose();
    _ayatDariController.dispose();
    _ayatAkhirController.dispose();
    _juzController.dispose();
    _halamanDariController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  Future<void> _pilihTanggal() async {
    final result = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (result != null) {
      setState(() => _tanggal = result);
    }
  }

  /// Pasangan [_pilihTanggal] khusus mode Absen + _ModeTanggal.rentang,
  /// untuk field "Dari tanggal". Sengaja TETAP dikunci maksimal hari
  /// ini (beda dari "Sampai tanggal" — lihat _pilihTanggalSampai) —
  /// mulainya izin/sakit tidak masuk akal dicatat sebagai kejadian
  /// masa depan, cuma durasinya (ujung "Sampai") yang boleh menjorok
  /// ke depan. Kalau tanggal baru yang dipilih jadi lebih lambat dari
  /// _tanggalSampai yang sudah ada, _tanggalSampai ikut dimajukan —
  /// sama seperti pola di KelolaLiburScreen — supaya rentang tidak
  /// pernah terbalik (Dari > Sampai).
  Future<void> _pilihTanggalDari() async {
    final result = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (result == null) return;
    setState(() {
      _tanggal = result;
      final tanggalSampai = _tanggalSampai;
      if (tanggalSampai == null || tanggalSampai.isBefore(_tanggal)) {
        _tanggalSampai = _tanggal;
      }
    });
  }

  /// Pasangan [_pilihTanggalDari] untuk field "Sampai tanggal" —
  /// firstDate dikunci ke _tanggal (tidak bisa pilih tanggal sebelum
  /// "Dari"). lastDate: DateTime(2035) — SAMA PERSIS dengan
  /// KelolaLiburScreen._pilihTanggalSelesai dan
  /// _LiburPersonalSheet di ProfilSantriScreen, bukan jendela relatif
  /// ke hari ini — supaya batas "berapa tahun ke depan" konsisten satu
  /// angka di seluruh app, bukan re-hitung ulang tiap kali dari
  /// DateTime.now() (lihat diskusi konsistensi tanggal).
  Future<void> _pilihTanggalSampai() async {
    final awal = _tanggalSampai ?? _tanggal;
    final result = await showDatePicker(
      context: context,
      initialDate: awal.isBefore(_tanggal) ? _tanggal : awal,
      firstDate: _tanggal,
      lastDate: DateTime(2035),
    );
    if (result != null) setState(() => _tanggalSampai = result);
  }

  /// Tampilkan dialog peringatan bentrok tanggal — dipakai sebelum
  /// menyimpan Setoran (cek Kehadiran yang sudah ada) maupun sebelum
  /// menyimpan Kehadiran (cek Setoran yang sudah ada). Mengembalikan
  /// `true` kalau pencatat memilih tetap lanjut simpan, `false`/`null`
  /// kalau batal — bukan blocking keras, karena kadang pencatat memang
  /// perlu koreksi menyusul (mis. kehadiran salah dicatat duluan,
  /// ternyata santrinya sempat setor).
  Future<bool> _konfirmasiBentrokTanggal(String pesan) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tanggal Ini Sudah Ada Catatan Lain'),
        content: Text(pesan),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.warning),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Tetap Simpan'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  /// Parse input gabungan kolom rentang (Juz/Halaman), mendukung angka
  /// tunggal ("1") atau rentang ("1 - 4" / "1-4" / "1 s.d. 4"). Pemisah
  /// dicari dengan regex karena tanda hubung antar-angka dianggap sebagai
  /// separator rentang, bukan bagian dari salah satu angkanya.
  ///
  /// Mengembalikan (null, null) kalau tidak ada angka valid yang bisa
  /// diparse sama sekali (dianggap invalid oleh validator terpisah).
  (int? dari, int? sampai) _parseRangeInput(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return (null, null);

    final rangeMatch = RegExp(
      r'^(\d+)\s*(?:-|s\.?d\.?|sampai|hingga)\s*(\d+)$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (rangeMatch != null) {
      final dari = int.tryParse(rangeMatch.group(1)!);
      final sampai = int.tryParse(rangeMatch.group(2)!);
      return (dari, sampai ?? dari);
    }

    // Bukan format rentang — perlakukan seluruh teks sebagai satu angka
    // tunggal, "Sampai" otomatis sama dengan "Dari" (pola sama dengan
    // Ayat).
    final tunggal = int.tryParse(trimmed);
    return (tunggal, tunggal);
  }

  /// Validator kolom rentang gabungan (dipakai Ayat/Juz/Halaman): harus
  /// berupa satu angka ("1") atau rentang menaik ("1 - 4"). Rentang
  /// menurun ("4 - 1") ditolak di sini supaya pesan error muncul saat
  /// submit, bukan tersimpan diam-diam dengan Dari > Sampai.
  ///
  /// [maxValue] adalah batas atas domain mushaf untuk field terkait
  /// (mis. [MushafConstants.totalJuz] untuk field Juz) — mencegah
  /// angka di luar rentang mushaf (mis. "Halaman 9999") tersimpan
  /// tanpa penolakan, yang sebelumnya membuat fitur "Posisi Terakhir"
  /// (`juzDariHalaman`) diam-diam mengembalikan null untuk entry
  /// tersebut. Nilai minimum selalu 1 untuk semua field ini.
  ///
  /// [allowWrap] (default false) — field Juz dan Halaman mengirim
  /// `true` supaya rentang "menurun" TIDAK ditolak di sini, karena bisa
  /// berarti rentang wrap-around mushaf yang valid (mis. Juz "30 - 1"
  /// = santri mulai dari Juz 30/Juz Amma lalu mundur ke Juz 1, bukan
  /// typo). Dari sisi validator, satu-satunya beda: baris penolakan
  /// "sampai < dari" dilewati — [dari]/[sampai] masing-masing TETAP
  /// divalidasi ada di domain 1..[maxValue] seperti biasa (mis. Juz
  /// "35 - 1" tetap ditolak karena 35 > totalJuz). Field Ayat TIDAK
  /// mengirim ini (tetap default false, menurun selalu ditolak) —
  /// rentang ayat wrap dalam satu-surah tidak punya makna nyata di
  /// lapangan, beda dari Juz/Halaman yang wrap Juz-30-ke-Juz-1 memang
  /// pola hafalan umum di pesantren. Lihat
  /// [MushafConstants.splitJuzWrap]/[splitHalamanWrap] untuk transformasi
  /// rentang wrap ini jadi segmen-segmen menaik saat submit.
  String? _validateRangeInput(
    String? value, {
    required int maxValue,
    bool allowWrap = false,
  }) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'Wajib diisi';
    final (dari, sampai) = _parseRangeInput(trimmed);
    if (dari == null || sampai == null) return 'Format tidak dikenali';
    if (!allowWrap && sampai < dari) {
      return 'Nilai sampai harus \u2265 nilai dari';
    }
    if (dari < 1 || dari > maxValue || sampai < 1 || sampai > maxValue) {
      return 'Harus di antara 1 dan $maxValue';
    }
    return null;
  }

  Future<void> _simpan() async {
    if (_dicatatOlehPencatatId == null) {
      AppSnackBar.info(context, 'Pilih siapa yang mencatat setoran ini.');
      return;
    }

    if (_mode == _ModeInput.kehadiran) {
      await _simpanKehadiran();
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) return;

    // _isSubmitting di-set TRUE di sini, SEBELUM await pertama (bukan
    // menunggu sampai setelah pengecekan bentrok tanggal di bawah)
    // supaya tombol submit langsung ter-disable secara reaktif tanpa
    // celah waktu. Tanpa ini, ada window race sempit antara tap
    // pertama dan `setState` yang menonaktifkan tombol — di mana
    // `await adaKehadiranPadaTanggal` (query DB) sedang berjalan —
    // yang secara teoretis bisa dilewati oleh tap kedua yang sangat
    // cepat, memicu dua `catatSetoran` untuk input yang sama.
    setState(() => _isSubmitting = true);

    // Ambil referensi provider SEBELUM await pertama — dipakai lagi
    // nanti setelah beberapa gap async, jadi tidak boleh resolve lewat
    // `context` lagi di titik itu (guard `mounted` saja tidak cukup
    // untuk meyakinkan analyzer bahwa context masih valid).
    final setoranProvider = context.read<SetoranProvider>();
    // Sama alasannya dengan setoranProvider di atas — dipakai di jalur
    // Juz+Halaman (Penuh/Sebagian) setelah await adaKehadiran di bawah.
    final quranMapping = context.read<QuranMappingService>();

    final adaKehadiran = await context
        .read<KehadiranProvider>()
        .adaKehadiranPadaTanggal(widget.santri.id, _tanggal);
    if (!mounted) return;
    if (adaKehadiran) {
      final lanjut = await _konfirmasiBentrokTanggal(
        'Santri ini sudah tercatat izin/sakit/alpa pada tanggal yang '
        'sama. Setoran tetap bisa disimpan, tapi periksa lagi apakah '
        'tanggalnya sudah benar.',
      );
      if (!mounted) return;
      if (!lanjut) {
        // User batal di dialog konfirmasi — WAJIB kembalikan
        // _isSubmitting ke false di sini (sudah di-set true di atas),
        // supaya tombol tidak selamanya ter-disable padahal user
        // memilih tidak jadi menyimpan.
        setState(() => _isSubmitting = false);
        return;
      }
    }

    // Dua sumbu independen — lihat catatan desain di
    // SetoranEntry.cakupan: cakupan menentukan Surah vs Juz/JuzSampai,
    // tipeInput menentukan Ayat vs Halaman, terlepas satu sama lain.
    final isPerAyat = _tipeInput == TipeInputSetoran.perAyat;
    final isSurah = _cakupan == CakupanSetoran.surah;

    // Rentang lintas-surah (mis. "An-Naba - An-Nas") memakai 2 field
    // terpisah (_ayatDariController = ayat awal surah pertama,
    // _ayatAkhirController = ayat akhir surah terakhir — lihat
    // _buildFieldAyat) alih-alih 1 field gabungan "dari - sampai" yang
    // dipakai untuk kasus satu-surah — lihat _bacaAyatDariSampai.
    final (ayatDari, ayatSampai) = _bacaAyatDariSampai();

    final (halamanDari, halamanSampai) = _parseRangeInput(
      _halamanDariController.text,
    );

    final (juz, juzSampai) = _parseRangeInput(_juzController.text);

    // penuh/quranMapping relevan untuk satuan Halaman pada KEDUA
    // cakupan (lihat catatan desain di field _penuh dan
    // SetoranRepository.catatSetoran, digeneralisasi dari sebelumnya
    // yang khusus Juz+Halaman) — dipaksa null/tidak dikirim relevan di
    // luar itu supaya tidak membingungkan meski repository sendiri juga
    // sudah memaksa `penuh` jadi NULL di luar kombinasi ini terlepas
    // dari apa yang dikirim ke sana.
    final isPerHalaman = !isPerAyat;

    try {
      await setoranProvider.catatSetoran(
        santriId: widget.santri.id,
        halaqohId: widget.santri.halaqohId,
        dicatatOlehPencatatId: _dicatatOlehPencatatId!,
        jenis: _jenis,
        cakupan: _cakupan,
        tipeInput: _tipeInput,
        surah: isSurah ? _surahController.text.trim() : null,
        ayatDari: isPerAyat ? ayatDari : null,
        ayatSampai: isPerAyat ? ayatSampai : null,
        juz: isSurah ? null : juz,
        juzSampai: isSurah ? null : juzSampai,
        // Jalur Penuh: field halaman di form DINONAKTIFKAN (lihat
        // _buildFieldHalaman) sehingga controller-nya kosong/null di
        // sini. Repository MENSYARATKAN halamanDari/halamanSampai
        // non-null untuk satuan Halaman SEBELUM mengecek jalur Penuh
        // (validasi "wajib diisi" di catatSetoran), tapi begitu masuk
        // jalur Penuh nilai itu diabaikan sepenuhnya dan di-overwrite
        // dengan batas resmi juz/surah — jadi placeholder aman berapa
        // pun asal lolos validator required-non-null; 1/1 dipakai murni
        // supaya konsisten dan gampang dikenali kalau muncul di log.
        halamanDari: isPerAyat
            ? null
            : (isPerHalaman && _penuh ? 1 : halamanDari),
        halamanSampai: isPerAyat
            ? null
            : (isPerHalaman && _penuh ? 1 : halamanSampai),
        penuh: isPerHalaman ? _penuh : null,
        quranMapping: isPerHalaman ? quranMapping : null,
        penilaian: _penilaian,
        catatan: _catatanController.text.trim().isEmpty
            ? null
            : _catatanController.text.trim(),
        tanggal: _tanggal,
      );

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      // Snackbar ditunda ke frame berikutnya — supaya construction-nya
      // tidak "menumpuk" di frame yang sama dengan awal animasi pop.
      // Snackbar sekarang baru muncul setelah transisi kembali ke
      // Profil Santri benar-benar mulai berjalan mulus, bukan di
      // detik yang sama dengan Navigator.pop() dipanggil.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        AppSnackBar.success(context, 'Setoran tersimpan!', messenger: messenger);
      });
    } on DomainConstraintException catch (error) {
      if (!mounted) return;
      AppSnackBar.error(context, error.message);
    } catch (_) {
      if (!mounted) return;
      AppSnackBar.error(context, 'Gagal menyimpan setoran, coba lagi.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// Simpan kehadiran (izin/sakit/alpa) — tidak melalui `_formKey`
  /// karena field setoran (Surah/Ayat/Juz/dst) di-skip semua di mode
  /// ini; validasi cukup pastikan status kehadiran sudah dipilih.
  /// Catatan tetap opsional sesuai keputusan desain.
  ///
  /// Dispatch ke salah satu dari dua alur tergantung _modeTanggal —
  /// satu tanggal tetap pakai alur lama (konfirmasi bentrok via
  /// dialog), rentang tanggal pakai alur baru (skip otomatis tanggal
  /// bentrok, "setoran yang menang" — lihat _simpanKehadiranRentang).
  Future<void> _simpanKehadiran() async {
    if (_statusKehadiran == null) {
      AppSnackBar.info(context, 'Pilih status kehadiran terlebih dahulu.');
      return;
    }

    if (_modeTanggal == _ModeTanggal.rentang) {
      await _simpanKehadiranRentang();
      return;
    }

    // _isSubmitting di-set TRUE di sini, SEBELUM await pertama — sama
    // seperti perbaikan yang sama persis di [_simpan] (lihat catatan
    // lengkap di sana), supaya tidak ada window race antara tap
    // pertama dan tombol benar-benar ter-disable, selama query
    // `adaSetoranPadaTanggal` di bawah masih berjalan.
    setState(() => _isSubmitting = true);

    // Sama seperti di _simpan(): ambil referensi provider sebelum await
    // pertama supaya tidak perlu resolve lewat `context` lagi setelah
    // gap async (guard `mounted` saja tidak dianggap cukup oleh
    // analyzer kalau context dipakai di luar cabang yang dijaganya).
    final kehadiranProvider = context.read<KehadiranProvider>();

    final adaSetoran = await context
        .read<SetoranProvider>()
        .adaSetoranPadaTanggal(widget.santri.id, _tanggal);
    if (!mounted) return;
    if (adaSetoran) {
      final lanjut = await _konfirmasiBentrokTanggal(
        'Santri ini sudah tercatat setoran (ziyadah/murojaah) pada '
        'tanggal yang sama. Kehadiran tetap bisa disimpan, tapi periksa '
        'lagi apakah tanggalnya sudah benar.',
      );
      if (!mounted) return;
      if (!lanjut) {
        // User batal — kembalikan _isSubmitting ke false (lihat
        // catatan yang sama di [_simpan]).
        setState(() => _isSubmitting = false);
        return;
      }
    }

    try {
      await kehadiranProvider.catatKehadiran(
        santriId: widget.santri.id,
        halaqohId: widget.santri.halaqohId,
        tanggal: _tanggal,
        status: _statusKehadiran!,
        catatan: _catatanController.text.trim().isEmpty
            ? null
            : _catatanController.text.trim(),
      );

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        AppSnackBar.success(
          context,
          'Kehadiran tersimpan!',
          messenger: messenger,
        );
      });
    } catch (_) {
      if (!mounted) return;
      AppSnackBar.error(context, 'Gagal menyimpan kehadiran, coba lagi.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// Simpan kehadiran untuk rentang _tanggal..._tanggalSampai.
  ///
  /// Kebijakan bentrok berbeda dari alur satu-tanggal: DILEWATI otomatis
  /// (bukan dialog konfirmasi per tanggal, yang tidak praktis untuk
  /// rentang panjang) — "setoran yang menang", tanggal yang sudah punya
  /// SetoranEntry tidak diberi baris Kehadiran. Ringkasan (berapa
  /// tersimpan, tanggal mana saja yang dilewati) ditampilkan lewat
  /// dialog setelah proses selesai, supaya pencatat tahu persis apa
  /// yang terjadi sebelum form ditutup.
  Future<void> _simpanKehadiranRentang() async {
    final tanggalSampai = _tanggalSampai;
    if (tanggalSampai == null) {
      AppSnackBar.info(context, 'Pilih rentang tanggal terlebih dahulu.');
      return;
    }

    final kehadiranProvider = context.read<KehadiranProvider>();
    final setoranProvider = context.read<SetoranProvider>();
    final status = _statusKehadiran!;
    final catatan = _catatanController.text.trim().isEmpty
        ? null
        : _catatanController.text.trim();

    setState(() => _isSubmitting = true);
    try {
      final dilewati = <DateTime>[];
      var tersimpanCount = 0;

      var tanggal = DateTime(_tanggal.year, _tanggal.month, _tanggal.day);
      final akhir = DateTime(
        tanggalSampai.year,
        tanggalSampai.month,
        tanggalSampai.day,
      );
      while (!tanggal.isAfter(akhir)) {
        final adaSetoran = await setoranProvider.adaSetoranPadaTanggal(
          widget.santri.id,
          tanggal,
        );
        if (!mounted) return;
        if (adaSetoran) {
          dilewati.add(tanggal);
        } else {
          await kehadiranProvider.catatKehadiran(
            santriId: widget.santri.id,
            halaqohId: widget.santri.halaqohId,
            tanggal: tanggal,
            status: status,
            catatan: catatan,
          );
          if (!mounted) return;
          tersimpanCount++;
        }
        tanggal = tanggal.add(const Duration(days: 1));
      }

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);

      if (dilewati.isNotEmpty) {
        await _tampilkanRingkasanRentang(
          tersimpanCount: tersimpanCount,
          dilewati: dilewati,
        );
        if (!mounted) return;
      }

      Navigator.of(context).pop();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        AppSnackBar.success(
          context,
          dilewati.isEmpty
              ? 'Kehadiran tersimpan untuk $tersimpanCount hari!'
              : 'Kehadiran tersimpan untuk $tersimpanCount hari '
                    '(${dilewati.length} hari dilewati karena sudah '
                    'ada setoran).',
          messenger: messenger,
        );
      });
    } catch (_) {
      if (!mounted) return;
      AppSnackBar.error(context, 'Gagal menyimpan kehadiran, coba lagi.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// Dialog ringkasan setelah simpan rentang — ditampilkan HANYA kalau
  /// ada tanggal yang dilewati (lihat _simpanKehadiranRentang). Cuma
  /// tombol OK, tidak ada pilihan "batal" — proses simpan sudah selesai
  /// saat dialog ini muncul, ini murni informasi.
  Future<void> _tampilkanRingkasanRentang({
    required int tersimpanCount,
    required List<DateTime> dilewati,
  }) {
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
    String formatTanggal(DateTime t) => '${t.day} ${bulan[t.month - 1]}';

    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Beberapa Tanggal Dilewati'),
        content: Text(
          '$tersimpanCount hari berhasil disimpan.\n\n'
          '${dilewati.length} hari dilewati karena sudah ada catatan '
          'setoran pada tanggal tersebut:\n'
          '${dilewati.map(formatTanggal).join(', ')}\n\n'
          'Kalau perlu diubah, hapus dulu setorannya lalu catat ulang '
          'kehadiran pada tanggal itu secara terpisah.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isKehadiran = _mode == _ModeInput.kehadiran;

    return Scaffold(
      appBar: AppBar(title: const Text('Tambah Setoran')),
      // GestureDetector pembungkus body: form ini punya banyak
      // TextFormField (ayat, halaman, dst.) langsung di ListView, bukan
      // di dalam bottom sheet/dialog yang otomatis unfocus saat barrier
      // luar disentuh. Tanpa ini, tap di ruang kosong antar-field atau
      // di label section tidak menutup keyboard — sama seperti masalah
      // yang sebelumnya diperbaiki di search bar Daftar Santri.
      // HitTestBehavior.opaque supaya area kosong (bukan cuma
      // widget bergambar/teks) ikut menangkap tap ini. onTap polos
      // (bukan pan/drag) tidak mengganggu scroll ListView di
      // bawahnya karena keduanya gesture yang berbeda di arena Flutter.
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              _buildDicatatOlehDropdown(),
              const SizedBox(height: 16),
              _buildModeToggle(),
              const SizedBox(height: 12),
            // Tanggal dipindah ke bawah Mode (Setor/Absen) — bukan lagi
            // di atasnya seperti sebelumnya — karena field tanggal
            // sekarang perlu tahu mode apa yang aktif: mode Absen
            // menampilkan toggle tambahan "Satu Hari"/"Rentang" (lihat
            // _buildTanggalSection), yang tidak relevan sama sekali
            // untuk mode Setor.
            _buildTanggalSection(isKehadiran),
            const SizedBox(height: 16),
            // Fase D (Audit Motion & UX, Temuan 5 & Rencana Aksi
            // "Peningkatan Sedang"): ganti mode (Setor/Kehadiran)
            // sebelumnya mengganti seluruh section form dalam satu
            // frame — lompatan layout instan. AnimatedSwitcher di sini
            // membungkus section Setor vs Kehadiran secara utuh.
            //
            // Key dikunci ke _mode saja (bukan kombinasi dengan
            // _cakupan/_tipeInput) — beda dari 2 switcher field cakupan
            // & satuan di bawah, karena masing-masing sudah punya
            // AnimatedSwitcher SENDIRI yang lebih sempit, khusus
            // field-nya sendiri (lihat _buildCakupanToggle/
            // _buildTipeInputToggle dan switcher yang memakainya). Kalau
            // key di sini juga ikut _cakupan/_tipeInput, toggle
            // Cakupan/Satuan (yang secara UX seharusnya kontrol stabil
            // yang tidak ikut fade) akan ikut fade-out/in setiap kali
            // ditekan, terasa aneh karena tombol yang baru saja disentuh
            // pencatat sendiri yang "menghilang sesaat".
            AnimatedSwitcher(
              duration: AppMotion.normal,
              switchInCurve: AppMotion.easeOut,
              switchOutCurve: AppMotion.easeOut,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SizeTransition(sizeFactor: animation, child: child),
              ),
              child: KeyedSubtree(
                key: ValueKey(_mode),
                child: isKehadiran
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildStatusKehadiranDropdown(),
                          const SizedBox(height: 16),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _FormSectionTitle('Format Setoran'),
                          _buildJenisToggle(),
                          const SizedBox(height: 14),
                          // Dua toggle INDEPENDEN — Cakupan (Surah/Juz)
                          // lalu Satuan (Ayat/Halaman) — menggantikan
                          // satu toggle gabungan "Mode Input" (Cepat/
                          // Presisi) yang dulu ada di sini. Versi lama
                          // mengunci Surah selalu berpasangan dengan
                          // Ayat dan Juz selalu dengan Halaman, sehingga
                          // 2 dari 4 kombinasi valid (Juz+Ayat,
                          // Surah+Halaman) tidak bisa dipilih guru sama
                          // sekali walau skema/repository sudah
                          // mendukungnya sejak awal (lihat catatan
                          // desain di SetoranEntry.cakupan). Sekarang
                          // guru bebas memilih kombinasi apa pun.
                          //
                          // Dibungkus _CollapsibleFormatSection (lihat
                          // dokumentasi kelasnya) — HANYA 2 toggle ini
                          // yang collapsible; Jenis Setoran di atas dan
                          // Cakupan Halaman (Penuh/Sebagian, menyatu
                          // dengan field Halaman) SENGAJA tidak ikut,
                          // lihat diskusi desain form setoran.
                          _CollapsibleFormatSection(
                            cakupan: _cakupan,
                            tipeInput: _tipeInput,
                            cakupanToggle: _buildCakupanToggle(),
                            satuanToggle: _buildTipeInputToggle(),
                          ),
                          const SizedBox(height: 14),
                          // AnimatedSwitcher untuk field cakupan
                          // (Surah/Juz) — dikunci ke _cakupan saja,
                          // TERPISAH dari switcher field satuan di
                          // bawahnya supaya kedua toggle bisa
                          // bertransisi independen tanpa saling
                          // mengganggu. TextEditingController
                          // (_surahController, dst.) tidak dibuat ulang
                          // — cuma widget pembungkusnya yang keluar/
                          // masuk tree; aman untuk Form/TextFormField
                          // karena FormState.validate() membaca field
                          // yang live saat dipanggil.
                          AnimatedSwitcher(
                            duration: AppMotion.normal,
                            switchInCurve: AppMotion.easeOut,
                            switchOutCurve: AppMotion.easeOut,
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                                  opacity: animation,
                                  child: SizeTransition(
                                    sizeFactor: animation,
                                    child: child,
                                  ),
                                ),
                            child: KeyedSubtree(
                              key: ValueKey(_cakupan),
                              child: _cakupan == CakupanSetoran.surah
                                  ? _buildFieldSurah()
                                  : _buildFieldJuz(),
                            ),
                          ),
                          const SizedBox(height: 16),
                          // AnimatedSwitcher field satuan (Ayat/Halaman)
                          // — dikunci ke _tipeInput saja. _buildFieldAyat
                          // sendiri sudah bertransformasi internal
                          // (1 field vs 2 field) tergantung rentang
                          // lintas-surah, lihat dokumentasinya.
                          AnimatedSwitcher(
                            duration: AppMotion.normal,
                            switchInCurve: AppMotion.easeOut,
                            switchOutCurve: AppMotion.easeOut,
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                                  opacity: animation,
                                  child: SizeTransition(
                                    sizeFactor: animation,
                                    child: child,
                                  ),
                                ),
                            child: KeyedSubtree(
                              key: ValueKey(_tipeInput),
                              child: _tipeInput == TipeInputSetoran.perAyat
                                  ? _buildFieldAyat()
                                  : _buildFieldHalaman(),
                            ),
                          ),
                          _buildQuranMappingPreview(),
                          const SizedBox(height: 16),
                          const _FormSectionTitle('Hasil Penilaian'),
                          _buildPenilaianDropdown(),
                          const SizedBox(height: 16),
                        ],
                      ),
              ),
            ),
            _buildCatatanField(),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _isSubmitting ? null : _simpan,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          isKehadiran ? 'Simpan Kehadiran' : 'Simpan Setoran',
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Toggle Mode (Setor/Absen) — keputusan PERTAMA yang menentukan
  /// seluruh isi form di bawahnya (lihat [build] & AnimatedSwitcher
  /// yang dikunci ke [_mode]). Ditampilkan compact-inline dengan label
  /// "Mode" (bukan full-width seperti sebelumnya) — pola SAMA PERSIS
  /// dengan toggle "Satu Hari"/"Rentang" di [_buildTanggalSection]
  /// (label + SizedBox lebar tetap 160, _Spacer_ di tengah), supaya
  /// konsisten dan tidak makan satu baris penuh untuk toggle 2 opsi
  /// pendek (lihat feedback: "memakan ruang, ingin lebih lega").
  Widget _buildModeToggle() {
    return Row(
      children: [
        const Text(
          'Mode',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: AppColors.textPrimary,
          ),
        ),
        const Spacer(),
        // Dibungkus SizedBox lebar tetap — sama alasannya dengan toggle
        // Satu Hari/Rentang di _buildTanggalSection: _SegmentedToggle
        // butuh parent berukuran pasti (bounded width) karena tiap opsi
        // di dalamnya dibungkus Expanded.
        SizedBox(
          width: 160,
          child: _SegmentedToggle<_ModeInput>(
            value: _mode,
            options: const {
              _ModeInput.setor: 'Setor',
              _ModeInput.kehadiran: 'Absen',
            },
            onChanged: (value) => setState(() {
              _mode = value;
              // Rentang tanggal cuma relevan untuk mode Absen — reset
              // balik ke Satu Hari begitu pindah ke Setor, supaya tidak
              // ada state rentang yang "nyangkut" kalau pencatat nanti
              // balik lagi ke Absen dan mengira rentang sebelumnya
              // masih aktif.
              if (value == _ModeInput.setor) {
                _modeTanggal = _ModeTanggal.satuHari;
                _tanggalSampai = null;
              }
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusKehadiranDropdown() {
    return _FieldLabel(
      label: 'Status Kehadiran',
      child: DropdownButtonFormField<StatusKehadiran>(
        initialValue: _statusKehadiran,
        items: StatusKehadiran.values
            .map(
              (status) =>
                  DropdownMenuItem(value: status, child: Text(status.label)),
            )
            .toList(),
        onChanged: (value) => setState(() => _statusKehadiran = value),
        hint: const Text('Pilih status'),
      ),
    );
  }

  Widget _buildDicatatOlehDropdown() {
    return StreamBuilder<List<PencatatData>>(
      stream: _pencatatStream,
      builder: (context, snapshot) {
        final pencatatList = snapshot.data ?? [];

        // Set default ke pencatat utama begitu data pertama kali datang.
        if (_dicatatOlehPencatatId == null && pencatatList.isNotEmpty) {
          final utama = pencatatList.firstWhere(
            (p) => p.peran == 'utama',
            orElse: () => pencatatList.first,
          );
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _dicatatOlehPencatatId = utama.id);
          });
        }

        return _FieldLabel(
          label: 'Dicatat oleh',
          child: DropdownButtonFormField<String>(
            initialValue: _dicatatOlehPencatatId,
            items: pencatatList
                .map((p) => DropdownMenuItem(value: p.id, child: Text(p.nama)))
                .toList(),
            onChanged: (value) =>
                setState(() => _dicatatOlehPencatatId = value),
            hint: const Text('Pilih pencatat'),
          ),
        );
      },
    );
  }

  Widget _buildJenisToggle() {
    return _FieldLabel(
      label: 'Jenis Setoran',
      child: _SegmentedToggle<JenisSetoran>(
        value: _jenis,
        options: const {
          JenisSetoran.ziyadah: 'Ziyadah',
          JenisSetoran.murojaah: 'Murojaah',
        },
        onChanged: (value) => setState(() => _jenis = value),
      ),
    );
  }

  /// Toggle Cakupan (Surah/Juz) — keputusan INDEPENDEN dari satuan
  /// (lihat [_buildTipeInputToggle] dan catatan desain di
  /// SetoranEntry.cakupan). Ditampilkan sebaris (separuh lebar) dengan
  /// [_buildTipeInputToggle] di dalam [_CollapsibleFormatSection] —
  /// beda dari Jenis Setoran (_buildJenisToggle) yang tetap full-width
  /// di luar collapsible karena tidak punya toggle pasangan untuk
  /// disandingkan.
  Widget _buildCakupanToggle() {
    return _FieldLabel(
      label: 'Cakupan',
      child: _SegmentedToggle<CakupanSetoran>(
        value: _cakupan,
        options: const {
          CakupanSetoran.juz: 'Juz',
          CakupanSetoran.surah: 'Surah',
        },
        onChanged: _gantiCakupan,
      ),
    );
  }

  /// Toggle Satuan (Ayat/Halaman) — keputusan INDEPENDEN dari cakupan
  /// (lihat [_buildCakupanToggle]). Bebas dikombinasikan dengan cakupan
  /// mana pun, menghasilkan 4 kombinasi valid sepenuhnya (Surah+Ayat,
  /// Surah+Halaman, Juz+Ayat, Juz+Halaman).
  Widget _buildTipeInputToggle() {
    return _FieldLabel(
      label: 'Satuan',
      child: _SegmentedToggle<TipeInputSetoran>(
        value: _tipeInput,
        options: const {
          TipeInputSetoran.perHalaman: 'Halaman',
          TipeInputSetoran.perAyat: 'Ayat',
        },
        onChanged: _gantiTipeInput,
      ),
    );
  }

  /// Field "Surah" — Autocomplete bebas ketik, lihat dokumentasi di
  /// _SurahAutocompleteField.
  Widget _buildSurahAutocomplete() {
    return _SurahAutocompleteField(controller: _surahController);
  }

  /// Field cakupan "Surah" — dipanggil langsung dari AnimatedSwitcher
  /// cakupan di build() saat _cakupan == CakupanSetoran.surah.
  Widget _buildFieldSurah() {
    return _FieldLabel(label: 'Surah', child: _buildSurahAutocomplete());
  }

  /// Field cakupan "Juz" — padanan [_buildFieldSurah] untuk cakupan
  /// Juz, kini bisa dipasangkan dengan satuan Ayat MAUPUN Halaman.
  Widget _buildFieldJuz() {
    return _FieldLabel(
      label: 'Juz',
      child: TextFormField(
        controller: _juzController,
        inputFormatters: [_SpaceToDashRangeFormatter()],
        decoration: const InputDecoration(hintText: 'contoh: 1 atau 1 - 4'),
        validator: (value) => _validateRangeInput(
          value,
          maxValue: MushafConstants.totalJuz,
          allowWrap: true,
        ),
      ),
    );
  }

  /// True kalau field Surah SEDANG berisi rentang lintas-surah (surah
  /// "dari" dan "sampai" berbeda) — dipakai [_buildFieldAyat] untuk
  /// memilih tampilan 1 field ("Ayat", rentang digabung) vs 2 field
  /// ("Ayat Awal"/"Ayat Akhir", masing-masing milik surah pertama dan
  /// terakhir). Sengaja dicek lewat parsing teks langsung (bukan
  /// state tersimpan terpisah) — satu sumber kebenaran yang sama
  /// dengan [MushafConstants.surahNoDariTeks] yang juga dipakai submit
  /// & preview, supaya ketiganya tidak bisa diam-diam berbeda.
  ///
  /// Kalau surah "dari"/"sampai" TIDAK keduanya cocok ke nama surah
  /// yang dikenal (mis. pencatat masih mengetik, atau typo), dianggap
  /// BUKAN rentang lintas-surah — fallback ke tampilan 1 field lama
  /// (lebih aman: guru yang belum selesai mengetik/salah ketik tidak
  /// tiba-tiba melihat form berubah bentuk).
  bool get _surahRentangLintasSurah {
    final (surahNoDari, surahNoSampai) = MushafConstants.surahNoDariTeks(
      _surahController.text,
    );
    return surahNoDari != null &&
        surahNoSampai != null &&
        surahNoSampai != surahNoDari;
  }

  /// Baca (ayatDari, ayatSampai) dari controller yang tepat sesuai
  /// bentuk field Ayat yang SEDANG ditampilkan (lihat _buildFieldAyat):
  /// rentang lintas-surah -> 2 field terpisah (_ayatDariController =
  /// ayat awal, _ayatAkhirController = ayat akhir), satu surah -> 1
  /// field rentang gabungan di _ayatDariController ("40 - 45").
  ///
  /// Satu sumber kebenaran dipakai bersama oleh _simpan dan
  /// _buildQuranMappingPreview — kalau masing-masing menduplikasi
  /// percabangan ini sendiri-sendiri, gampang diam-diam berbeda kalau
  /// salah satu diedit sendirian.
  (int? ayatDari, int? ayatSampai) _bacaAyatDariSampai() {
    if (_surahRentangLintasSurah) {
      return (
        int.tryParse(_ayatDariController.text.trim()),
        int.tryParse(_ayatAkhirController.text.trim()),
      );
    }
    return _parseRangeInput(_ayatDariController.text);
  }

  /// Field satuan "Ayat" — berdiri sendiri (bukan lagi digabung dengan
  /// field Surah) supaya bisa dipasangkan dengan cakupan Surah MAUPUN
  /// Juz.
  ///
  /// Kombinasi Surah+Ayat aslinya cuma menyediakan SATU field rentang
  /// ("Ayat", mis. "40 - 45") dengan asumsi implisit "satu surah,
  /// rentang ayat di surah itu saja" — asumsi ini pecah untuk setoran
  /// yang mencakup BEBERAPA surah pendek sekaligus (mis. Juz Amma:
  /// "An-Naba - An-Nas"), karena "ayat 1 - 40" tidak bermakna sama
  /// untuk surah pertama (40 ayat) dan surah terakhir (6 ayat). Untuk
  /// kasus itu field diganti jadi 2 kolom terpisah: "Ayat Awal" (ayat
  /// di surah PERTAMA rentang) dan "Ayat Akhir" (ayat di surah
  /// TERAKHIR rentang) — surah-surah di antara keduanya dianggap penuh
  /// secara implisit, dibantu teks keterangan di bawah field.
  ///
  /// Satu surah tunggal (kasus dominan, lihat keputusan desain) TIDAK
  /// terpengaruh sama sekali — tetap 1 field seperti semula.
  Widget _buildFieldAyat() {
    if (!_surahRentangLintasSurah) {
      return _FieldLabel(
        label: 'Ayat',
        child: TextFormField(
          controller: _ayatDariController,
          inputFormatters: [_SpaceToDashRangeFormatter()],
          decoration: const InputDecoration(
            hintText: 'contoh: 40 atau 40 - 45',
          ),
          validator: (value) => _validateRangeInput(
            value,
            maxValue: MushafConstants.totalAyat,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _FieldLabel(
                label: 'Ayat Awal',
                child: TextFormField(
                  controller: _ayatDariController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(hintText: 'contoh: 20'),
                  validator: (value) => _validateSingleAyatInput(value),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _FieldLabel(
                label: 'Ayat Akhir',
                child: TextFormField(
                  controller: _ayatAkhirController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(hintText: 'contoh: 6'),
                  validator: (value) => _validateSingleAyatInput(value),
                ),
              ),
            ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Surah di antara "Dari" dan "Sampai" dianggap penuh.',
            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }

  /// Validator "Ayat Awal"/"Ayat Akhir" (rentang lintas-surah) — beda
  /// dari [_validateRangeInput]: field ini SELALU satu angka tunggal
  /// milik satu surah (bukan rentang gabungan "40 - 45" lagi, karena
  /// dua field ini SUDAH memisahkan awal/akhir), jadi cukup divalidasi
  /// sebagai angka 1..totalAyat. Perbandingan "ayat akhir >= ayat
  /// awal" TIDAK relevan di sini (beda surah, tidak bisa dibandingkan
  /// langsung sebagai satu rentang menaik).
  String? _validateSingleAyatInput(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'Wajib diisi';
    final n = int.tryParse(trimmed);
    if (n == null) return 'Harus berupa angka';
    if (n < 1 || n > MushafConstants.totalAyat) {
      return 'Harus di antara 1 dan ${MushafConstants.totalAyat}';
    }
    return null;
  }

  /// Field satuan "Halaman" — padanan [_buildFieldAyat] untuk satuan
  /// Halaman, bisa dipasangkan dengan cakupan Surah MAUPUN Juz.
  ///
  /// Toggle Penuh/Sebagian tampil untuk satuan Halaman pada KEDUA
  /// cakupan (lihat SetoranEntry.penuh & SetoranRepository.catatSetoran
  /// untuk dua jalur lengkap, digeneralisasi dari sebelumnya yang
  /// khusus Juz+Halaman) — "surah ini sudah tuntas" sama relevannya
  /// dengan "juz ini sudah tuntas". Saat "Penuh" dipilih, field halaman
  /// manual DINONAKTIFKAN (bukan disembunyikan) — repository akan
  /// meng-OVERWRITE nilainya dengan batas resmi surah/juz apa pun yang
  /// diketik di sini, jadi membiarkan field tetap terlihat (tapi
  /// non-interaktif) lebih jujur ke pencatat daripada menghilangkannya
  /// begitu saja, sekaligus preview di bawah field ini
  /// (_buildQuranMappingPreview) yang menunjukkan batas hasil overwrite
  /// tersebut.
  Widget _buildFieldHalaman() {
    final isSurah = _cakupan == CakupanSetoran.surah;
    final labelCakupan = isSurah ? 'Surah' : 'Juz';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Toggle Cakupan Halaman (Penuh/Sebagian) SENGAJA ditempel
        // sebaris dengan label "Halaman" (bukan baris sendiri di
        // atasnya seperti sebelumnya) — supaya hubungan sebab-akibatnya
        // tetap jelas (toggle ini memang mengontrol field Halaman tepat
        // di bawahnya) TANPA menambah satu baris penuh lebar layar,
        // yang terasa sesak begitu section "Format Setoran" di atasnya
        // sudah menampilkan 2 toggle lain (lihat screenshot feedback:
        // Juz -> Cakupan Halaman -> baru Halaman terasa menyela alur).
        // Width toggle DIKUNCI (bukan Expanded/lebar penuh seperti
        // toggle Jenis/Cakupan/Satuan) karena _SegmentedToggle
        // membungkus opsi dengan Expanded internal — tanpa batas lebar
        // eksplisit di sini dia akan mencoba mengambil seluruh lebar
        // Row yang unbounded.
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text(
              'Halaman',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
            ),
            const Spacer(),
            SizedBox(
              width: 152,
              child: _SegmentedToggle<bool>(
                value: _penuh,
                options: const {false: 'Sebagian', true: 'Penuh'},
                onChanged: (value) => setState(() => _penuh = value),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _halamanDariController,
          enabled: !_penuh,
          inputFormatters: [_SpaceToDashRangeFormatter()],
          decoration: InputDecoration(
            hintText: _penuh
                ? 'Otomatis dari batas $labelCakupan'
                : 'contoh: 1 atau 1 - 4',
          ),
          // Field dinonaktifkan (_penuh) tidak wajib diisi —
          // repository mengabaikan input mentahnya sepenuhnya untuk
          // jalur Penuh, jadi validator ikut dilewati supaya
          // form tidak menolak submit gara-gara field yang memang
          // sengaja dikosongkan.
          validator: (value) => _penuh
              ? null
              : _validateRangeInput(
                  value,
                  maxValue: MushafConstants.totalHalaman,
                  allowWrap: true,
                ),
        ),
      ],
    );
  }

  /// Preview READ-ONLY hasil lookup [QuranMappingService], ditampilkan
  /// di bawah field satuan (Ayat/Halaman) — sekadar tampilan turunan,
  /// TIDAK PERNAH ditulis balik sebagai field baru selain
  /// surahNoDari/surahNoSampai yang sudah dihitung ulang independen di
  /// [SetoranRepository.catatSetoran] saat submit (lihat catatan
  /// desain non-breaking enhancement: cakupan/tipeInput dan field
  /// ayat/juz/halaman yang diketik pencatat TETAP satu-satunya sumber
  /// kebenaran).
  ///
  /// Cuma tampil untuk kombinasi cakupan+tipeInput(+penuh) yang datanya
  /// cukup untuk lookup akurat:
  /// - Surah + Ayat -> tampilkan Halaman & Juz hasil lookup.
  /// - (Surah ATAU Juz) + Halaman, jalur Sebagian -> tampilkan
  ///   Surah+Ayat (dan Juz kalau cakupannya Surah, karena Juz+Halaman
  ///   sudah eksplisit diketik pencatat sendiri, tidak perlu diulang).
  /// - (Surah ATAU Juz) + Halaman, jalur PENUH -> tampilkan batas
  ///   halaman resmi surah ([QuranMappingService.surahRangeBoundary])
  ///   atau juz ([QuranMappingService.juzRangeBoundary]) yang akan
  ///   di-overwrite ke database, karena field halaman manual
  ///   dinonaktifkan untuk jalur ini (lihat _buildFieldHalaman)
  ///   sehingga tidak ada input lain yang bisa dipakai pencatat untuk
  ///   tahu apa yang tersimpan. (Digeneralisasi dari sebelumnya yang
  ///   khusus Juz+Halaman.)
  ///
  /// Kombinasi Juz + Ayat SENGAJA tidak dapat preview — juz + rentang
  /// ayat generik (mis. "Juz 8, ayat 1-10") tidak cukup menentukan
  /// surah mana (satu juz bisa berisi beberapa surah), jadi tidak ada
  /// lookup akurat yang bisa ditampilkan tanpa menambah field surah
  /// yang memang belum diisi pencatat untuk kombinasi ini.
  /// Bangun teks preview dari 1 atau 2 segmen Juz menaik (hasil
  /// [MushafConstants.splitJuzWrap]) — dipakai cabang Juz+Halaman jalur
  /// Penuh di [_buildQuranMappingPreview]. Tiap segmen dihitung batas
  /// halamannya lewat [QuranMappingService.juzRangeBoundary]/
  /// [juzBoundary] (fail-quiet: segmen yang sesaat tidak valid saat
  /// pencatat masih mengetik — juz di luar 1-30 dsb — dilewati saja,
  /// TIDAK membuat seluruh preview kosong kalau segmen lain masih
  /// valid). 2 segmen (kasus wrap) digabung dengan "lalu" supaya jelas
  /// ini dua rentang berurutan, bukan satu rentang tunggal.
  String? _previewDariSegmenJuz(
    QuranMappingService mapping,
    List<(int dari, int sampai)> segmen,
  ) {
    final bagian = <String>[];
    for (final (dari, sampai) in segmen) {
      try {
        final batas = mapping.juzRangeBoundary(dari, sampai);
        final label = dari == sampai ? 'Juz $dari' : 'Juz $dari-$sampai';
        final halaman = 'Hal. ${batas.firstPage}-${batas.lastPage}';
        // Sama seperti jalur Sebagian — dilengkapi nama surah lewat
        // surahAyatDariRentangHalaman + formatSurahAyat, supaya guru
        // juga bisa lihat surah apa yang tercakup. Lookup ini
        // fail-quiet (null kalau gagal) sama seperti jalur lain di
        // method ini — kalau gagal, bagian ini tetap tampil tanpa nama
        // surah daripada tidak tampil sama sekali.
        final range = mapping.surahAyatDariRentangHalaman(
          batas.firstPage,
          batas.lastPage,
        );
        bagian.add(
          range == null
              ? '$label · $halaman'
              : '$label · $halaman · ${QuranMappingService.formatSurahAyat(range)}',
        );
      } on ArgumentError {
        // RangeError adalah subtype ArgumentError di Dart — satu catch
        // ini menangkap juz di luar 1-30 (RangeError, juzBoundary)
        // maupun kombinasi lain yang sesaat tidak valid saat pencatat
        // masih mengetik. Lewati segmen ini, lanjut ke segmen
        // berikutnya (kalau ada) alih-alih membuat seluruh preview
        // gagal.
      }
    }
    if (bagian.isEmpty) return null;
    return bagian.length == 1
        ? '${bagian.first} (otomatis)'
        : '${bagian.join(' (otomatis); lalu ')} (otomatis)';
  }

  /// Padanan [_previewDariSegmenJuz] untuk cakupan Surah — dipakai
  /// cabang Surah+Halaman jalur Penuh. Sama logika fail-quiet per
  /// segmen; boundary dari [QuranMappingService.surahRangeBoundary].
  String? _previewDariSegmenSurah(
    QuranMappingService mapping,
    List<(int dari, int sampai)> segmen,
  ) {
    final bagian = <String>[];
    for (final (dari, sampai) in segmen) {
      try {
        final batas = mapping.surahRangeBoundary(dari, sampai);
        bagian.add('Hal. ${batas.firstPage}-${batas.lastPage}');
      } on ArgumentError {
        // Sama alasannya dengan _previewDariSegmenJuz — nilai surah
        // yang sesaat tidak valid saat pencatat masih mengetik,
        // lewati segmen ini.
      }
    }
    if (bagian.isEmpty) return null;
    return bagian.length == 1
        ? '${bagian.first} (otomatis)'
        : '${bagian.join(' (otomatis); lalu ')} (otomatis)';
  }

  Widget _buildQuranMappingPreview() {
    final mapping = context.watch<QuranMappingService>();
    if (!mapping.isReady) return const SizedBox.shrink();

    final isSurah = _cakupan == CakupanSetoran.surah;
    final isPerAyat = _tipeInput == TipeInputSetoran.perAyat;
    final isHalamanPenuh = !isPerAyat && _penuh;

    String? teks;

    if (isHalamanPenuh && !isSurah) {
      // Juz+Halaman jalur Penuh: field halaman DINONAKTIFKAN (lihat
      // _buildFieldHalaman) jadi controller-nya kosong — preview di
      // sini justru satu-satunya tempat pencatat bisa melihat batas
      // halaman yang akan benar-benar tersimpan (hasil overwrite
      // SetoranRepository.catatSetoran), dihitung langsung dari
      // [juz]/[juzSampai] yang diketik, BUKAN dari field halaman.
      //
      // WRAP-AROUND (mis. "30 - 1"): [juzRangeBoundary] menolak rentang
      // menurun (juzFrom > juzTo) via ArgumentError, tapi
      // [SetoranRepository.catatSetoran] MENERIMANYA dan memecahnya jadi
      // 2 baris menaik lewat [MushafConstants.splitJuzWrap] — lihat
      // catatan "SEGMENTASI WRAP-AROUND" di sana. Preview harus
      // menunjukkan hasil yang SAMA (2 segmen), bukan diam kosong,
      // supaya pencatat tahu APA yang akan benar-benar tersimpan
      // sebelum menekan Simpan.
      final (juz, juzSampai) = _parseRangeInput(_juzController.text);
      if (juz != null) {
        final segmen = (juz >= 1 && juz <= MushafConstants.totalJuz)
            ? MushafConstants.splitJuzWrap(juz, juzSampai ?? juz)
            : <(int, int)>[(juz, juzSampai ?? juz)];
        teks = _previewDariSegmenJuz(mapping, segmen);
      }
    } else if (isHalamanPenuh && isSurah) {
      // Cabang PARALEL untuk Surah+Halaman jalur Penuh — sama logika
      // persis dengan cabang Juz di atas (termasuk penanganan wrap),
      // cuma sumber boundary dari resolve teks Surah lewat
      // MushafConstants.surahNoDariTeks (SAMA PERSIS dipakai
      // SetoranRepository.catatSetoran saat submit, supaya preview
      // dijamin konsisten dengan yang akan tersimpan).
      final (surahNoDari, surahNoSampai) = MushafConstants.surahNoDariTeks(
        _surahController.text,
      );
      if (surahNoDari != null) {
        final segmen = MushafConstants.splitSurahWrap(
          surahNoDari,
          surahNoSampai ?? surahNoDari,
        );
        teks = _previewDariSegmenSurah(mapping, segmen);
      }
    } else if (isSurah && isPerAyat) {
      // MushafConstants.surahNoDariTeks menangani parsing "satu surah"
      // ATAU "surah dari - surah sampai" dalam satu teks — logika yang
      // SAMA PERSIS dipakai [SetoranRepository.catatSetoran] saat
      // submit, jadi preview di sini dijamin konsisten dengan apa yang
      // akan tersimpan.
      final (surahNoDari, surahNoSampai) = MushafConstants.surahNoDariTeks(
        _surahController.text,
      );
      // Lihat _bacaAyatDariSampai untuk kenapa sumbernya bisa 1 field
      // rentang atau 2 field terpisah tergantung bentuk rentang surah.
      final (ayatDari, ayatSampai) = _bacaAyatDariSampai();
      if (surahNoDari != null && ayatDari != null) {
        final hasil = mapping.halamanDariRentangSurahAyat(
          surahDari: surahNoDari,
          ayahDari: ayatDari,
          surahSampai: surahNoSampai ?? surahNoDari,
          ayahSampai: ayatSampai ?? ayatDari,
        );
        if (hasil != null) {
          final halaman = hasil.halamanAwal == hasil.halamanAkhir
              ? 'Hal. ${hasil.halamanAwal}'
              : 'Hal. ${hasil.halamanAwal}-${hasil.halamanAkhir}';
          final juz = hasil.juzAwal == hasil.juzAkhir
              ? 'Juz ${hasil.juzAwal}'
              : 'Juz ${hasil.juzAwal}-${hasil.juzAkhir}';
          teks = '$halaman · $juz';
        }
      }
    } else if (!isPerAyat) {
      // cakupan Surah ATAU Juz, satuan Halaman (Sebagian) —
      // surah/ayat/juz selalu bisa dilihat dari rentang halaman yang
      // diketik, terlepas dari cakupan yang dipilih (lihat catatan
      // lengkap di method ini).
      //
      // WRAP-AROUND (mis. Halaman "600 - 10"): sama alasan dengan dua
      // cabang Penuh di atas — [surahAyatDariRentangHalaman] null-safe
      // untuk halamanSampai < halamanDari (bukan throw), tapi hasilnya
      // selalu null untuk kasus itu, jadi preview akan diam kosong
      // padahal [SetoranRepository.catatSetoran] menerima dan memecah
      // rentang ini jadi 2 baris lewat [MushafConstants.splitHalamanWrap].
      // Pecah dulu di sini juga supaya preview konsisten.
      final (halamanDari, halamanSampai) = _parseRangeInput(
        _halamanDariController.text,
      );
      if (halamanDari != null) {
        final segmen = MushafConstants.splitHalamanWrap(
          halamanDari,
          halamanSampai ?? halamanDari,
        );
        final bagian = <String>[];
        for (final (dari, sampai) in segmen) {
          final range = mapping.surahAyatDariRentangHalaman(dari, sampai);
          if (range == null) continue;
          final surahAyat = QuranMappingService.formatSurahAyat(range);
          bagian.add(
            isSurah
                ? surahAyat
                : '$surahAyat · Juz ${range.juzAwal}'
                      '${range.satuJuz ? '' : '-${range.juzAkhir}'}',
          );
        }
        if (bagian.isNotEmpty) teks = bagian.join('; lalu ');
      }
    }

    if (teks == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          const Icon(
            Icons.auto_awesome_outlined,
            size: 15,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              teks,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPenilaianDropdown() {
    return _FieldLabel(
      label: 'Penilaian',
      child: DropdownButtonFormField<PenilaianSetoran>(
        initialValue: _penilaian,
        items: const [
          DropdownMenuItem(
            value: PenilaianSetoran.lancar,
            child: Text('Lancar'),
          ),
          DropdownMenuItem(
            value: PenilaianSetoran.adaDiulang,
            child: Text('Ada yang Diulang'),
          ),
          DropdownMenuItem(
            value: PenilaianSetoran.perluDiulang,
            child: Text('Perlu Diulang'),
          ),
        ],
        onChanged: (value) {
          if (value != null) setState(() => _penilaian = value);
        },
      ),
    );
  }

  Widget _buildCatatanField() {
    return _FieldLabel(
      label: 'Catatan Tambahan (opsional)',
      child: TextFormField(
        controller: _catatanController,
        maxLines: 3,
        decoration: const InputDecoration(hintText: 'Tambahkan catatan...'),
      ),
    );
  }

  static const _bulanPendek = [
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

  String _formatTanggalPendek(DateTime t) =>
      '${t.day} ${_bulanPendek[t.month - 1]} ${t.year}';

  /// Section tanggal lengkap — untuk mode Setor cuma field tanggal
  /// tunggal seperti sebelumnya; untuk mode Absen ditambah toggle
  /// "Satu Hari"/"Rentang" di atas field, karena izin/sakit kadang
  /// berlangsung beberapa hari berturut-turut (lihat _ModeTanggal).
  Widget _buildTanggalSection(bool isKehadiran) {
    if (!isKehadiran) {
      return _FieldLabel(label: 'Tanggal', child: _buildTanggalTunggalField());
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Tanggal',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
            ),
            const Spacer(),
            // Dibungkus SizedBox dengan lebar tetap (bukan langsung
            // ditaruh di Row) — _SegmentedToggle membungkus tiap opsi
            // dengan Expanded, yang butuh parent berukuran pasti
            // (bounded width). Row di sini tidak memberi batas lebar ke
            // child non-flex-nya, jadi tanpa SizedBox, Expanded di
            // dalam _SegmentedToggle melempar RenderFlex exception saat
            // build (unbounded width) dan seluruh section Tanggal gagal
            // render — persis gejala "Tanggal" kosong yang dilaporkan.
            SizedBox(
              width: 160,
              child: _SegmentedToggle<_ModeTanggal>(
                value: _modeTanggal,
                options: const {
                  _ModeTanggal.satuHari: 'Satu Hari',
                  _ModeTanggal.rentang: 'Rentang',
                },
                onChanged: (value) => setState(() {
                  _modeTanggal = value;
                  if (value == _ModeTanggal.satuHari) {
                    _tanggalSampai = null;
                  }
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        _modeTanggal == _ModeTanggal.satuHari
            ? _buildTanggalTunggalField()
            : _buildTanggalRentangField(),
      ],
    );
  }

  // InputDecorator (bukan OutlinedButton) supaya field tanggal ini
  // ikut inputDecorationTheme global secara otomatis — border
  // rounded, full-width, sama persis dengan gaya field "Dicatat
  // oleh" (DropdownButtonFormField) dan "Surah" (TextFormField) di
  // form yang sama, bukan tombol outline kecil yang menggantung
  // sendiri di kiri (lihat diskusi desain).
  Widget _buildTanggalTunggalField() {
    return InkWell(
      borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
      onTap: _pilihTanggal,
      child: InputDecorator(
        decoration: InputDecoration(
          suffixIcon: Padding(
            padding: const EdgeInsets.all(10),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.primary.withAlpha(18),
                shape: BoxShape.circle,
                boxShadow: AppSurfaces.compactRaisedShadows,
              ),
              child: const Icon(
                Icons.calendar_today_outlined,
                size: 16,
                color: AppColors.primary,
              ),
            ),
          ),
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        ),
        child: Text(
          _formatTanggalPendek(_tanggal),
          style: const TextStyle(fontSize: 14),
        ),
      ),
    );
  }

  /// Pasangan [_buildTanggalTunggalField] untuk _ModeTanggal.rentang —
  /// dua field "Dari tanggal" / "Sampai tanggal" berdampingan, masing-
  /// masing pakai showDatePicker sendiri. Pola ini SENGAJA disamakan
  /// dengan form Tambah/Edit Libur (lihat KelolaLiburScreen) —
  /// showDateRangePicker (kalender rentang satu layar) sempat dicoba
  /// tapi diganti supaya konsisten dengan pola tanggal-rentang yang
  /// sudah ada dan familiar di app ini.
  Widget _buildTanggalRentangField() {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
            onTap: _pilihTanggalDari,
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Dari tanggal',
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
              ),
              child: Text(
                _formatTanggalPendek(_tanggal),
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
            onTap: _pilihTanggalSampai,
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Sampai tanggal',
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
              ),
              child: Text(
                _formatTanggalPendek(_tanggalSampai ?? _tanggal),
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Field "Surah" dengan Autocomplete bebas ketik: pencatat tetap boleh
/// mengetik nama apa pun (validator tetap cuma "wajib diisi"), tapi
/// begitu mengetik 1+ huruf muncul saran dari MushafConstants.namaSurah
/// (114 surah, urut mushaf) supaya tidak perlu mengetik penuh/menghindari
/// typo ejaan (mis. "Al-Baqoroh").
///
/// Dibuat sebagai StatefulWidget terpisah (bukan method builder biasa)
/// supaya listener sinkronisasi dua-arah ke [controller] cuma dipasang
/// sekali di initState dan dilepas di dispose — kalau logic ini taruh
/// langsung di Autocomplete.fieldViewBuilder, listener akan terpasang
/// ulang setiap rebuild dan menumpuk (leak + callback terpanggil
/// berkali-kali).
class _SurahAutocompleteField extends StatefulWidget {
  const _SurahAutocompleteField({required this.controller});

  /// Controller "sumber kebenaran" milik form (_surahController) —
  /// dipakai langsung oleh _simpan(), jadi field ini harus selalu
  /// sinkron dengannya, bukan menggantikannya.
  final TextEditingController controller;

  @override
  State<_SurahAutocompleteField> createState() =>
      _SurahAutocompleteFieldState();
}

class _SurahAutocompleteFieldState extends State<_SurahAutocompleteField> {
  final _fieldController = TextEditingController();

  /// Penanda rentang, normalisasi nama, dan pemisahan
  /// sebelum/setelah-rentang SEKARANG tinggal di
  /// [MushafConstants.rangeMarkerSurah] /
  /// [MushafConstants.normalisasiNamaSurah] /
  /// [MushafConstants.pisahRentangSurah] — satu sumber kebenaran
  /// dipakai bersama widget ini, migrasi v10->v11 (database.dart), dan
  /// [SetoranRepository.catatSetoran] (lihat catatan desain lengkap di
  /// masing-masing). Sebelumnya field ini punya salinan sendiri yang
  /// bisa diam-diam berbeda dari pemakai lain kalau salah satu diedit
  /// sendirian.

  /// Snapshot bagian "sebelum tanda rentang" dari teks TERAKHIR KALI
  /// [optionsBuilder] dipanggil — SATU-SATUNYA tempat yang dijamin
  /// masih melihat teks asli sebelum framework `Autocomplete` menimpa
  /// controller internalnya dengan `selection` polos.
  ///
  /// BUG yang diperbaiki: `onSelected` sebelumnya membaca ulang
  /// `_fieldController.text` untuk menghitung `sebelum` — tapi
  /// `RawAutocomplete` (dasar `Autocomplete`) MENGISI controller
  /// field-nya sendiri dengan `selection` polos SEBELUM memanggil
  /// callback `onSelected`. Field ini pakai controller yang sama
  /// (`autocompleteController` di `fieldViewBuilder`), jadi penimpaan
  /// itu langsung memicu `onChanged` -> `_fieldController.text =
  /// selection` (menghapus rentang yang sudah diketik) -> `_syncToParent`
  /// ikut menimpa `widget.controller.text` juga. Begitu `onSelected`
  /// akhirnya jalan, `_fieldController.text` SUDAH jadi cuma nama surah
  /// yang baru dipilih — `pisahRentangSurah` tidak lagi menemukan tanda
  /// rentang, `sebelum` jadi kosong, dan hasil akhirnya SELURUH field
  /// tertimpa jadi satu surah saja (menghapus surah pertama yang sudah
  /// diketik). Dengan snapshot ini, `onSelected` pakai teks yang
  /// direkam SEBELUM penimpaan terjadi, bukan controller yang sudah
  /// dirusak duluan oleh framework.
  String _sebelumRentangTerakhir = '';

  /// True SEGERA setelah [onSelected] mengisi field dari daftar saran,
  /// sampai user benar-benar mengetik lagi lewat [onChanged] (keystroke
  /// asli). Dipakai [optionsBuilder] untuk menekan saran supaya TIDAK
  /// muncul lagi begitu satu surah baru saja dipilih.
  ///
  /// BUG yang diperbaiki: setelah pilih satu surah (mis. "Al-Fatihah"
  /// tanpa rentang), `_fieldController.text` jadi persis "Al-Fatihah".
  /// `optionsBuilder` lalu dipanggil ulang (assignment controller di
  /// `onSelected` sendiri memicu ini) dengan teks itu — dan "al-fatihah"
  /// tentu saja tetap cocok sebagai query ke dirinya sendiri, jadi
  /// daftar saran muncul LAGI padahal user tidak mengetik apa pun.
  /// Kalau di titik itu user menekan salah satu opsi (yang seharusnya
  /// tidak tampil sama sekali), `onSelected` jalan lagi dengan `sebelum`
  /// kosong (tidak ada tanda rentang) -> seluruh field ditimpa jadi 1
  /// surah baru saja, menghapus surah yang sudah lebih dulu dipilih.
  /// Flag ini memastikan pemanggilan `optionsBuilder` yang dipicu oleh
  /// `onSelected` sendiri tidak ikut menghasilkan saran baru — saran
  /// hanya boleh muncul lagi kalau user mengetik ulang (mis. inisial
  /// nama surah berikutnya setelah tanda rentang).
  bool _barusanDipilihDariSaran = false;

  @override
  void initState() {
    super.initState();
    _fieldController.text = widget.controller.text;
    _fieldController.addListener(_syncToParent);
  }

  void _syncToParent() {
    if (widget.controller.text != _fieldController.text) {
      widget.controller.text = _fieldController.text;
    }
  }

  @override
  void dispose() {
    _fieldController.removeListener(_syncToParent);
    _fieldController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Autocomplete<String>(
      optionsBuilder: (textEditingValue) {
        // Kalau field berisi rentang ("An-Naba - An-Nas"), saran hanya
        // dicocokkan ke bagian SETELAH tanda rentang terakhir (surah
        // "sampai" yang sedang diketik) — bukan seluruh teks, supaya
        // saran tetap muncul saat mengetik surah kedua. Sebelum ada
        // tanda rentang, `setelah` = seluruh teks, jadi perilaku untuk
        // surah pertama tidak berubah.
        final (sebelum, setelah) = MushafConstants.pisahRentangSurah(
          textEditingValue.text,
        );
        // Rekam snapshot di sini (lihat catatan di deklarasi field) —
        // ini pemanggilan TERAKHIR yang dijamin terjadi sebelum
        // framework menimpa controller saat opsi diketuk.
        _sebelumRentangTerakhir = sebelum;
        // Field baru saja diisi otomatis oleh onSelected, bukan lewat
        // ketikan user — jangan tampilkan saran (lihat catatan lengkap
        // di deklarasi _barusanDipilihDariSaran).
        if (_barusanDipilihDariSaran) return const Iterable<String>.empty();
        final query = MushafConstants.normalisasiNamaSurah(setelah);
        if (query.isEmpty) return const Iterable<String>.empty();
        return MushafConstants.namaSurah.where(
          (nama) => MushafConstants.normalisasiNamaSurah(nama).contains(query),
        );
      },
      onSelected: (selection) {
        // Pakai snapshot dari optionsBuilder, BUKAN
        // _fieldController.text — lihat catatan lengkap di deklarasi
        // _sebelumRentangTerakhir kenapa controller tidak bisa
        // dipercaya lagi di titik ini.
        var sebelum = _sebelumRentangTerakhir;
        // pisahRentangSurah memotong tepat SETELAH karakter tanda
        // rentang (mis. "-"), tanpa ikut menyertakan spasi yang
        // diketik user setelahnya ("Al-Fatihah - " -> sebelum berakhir
        // di "...Fatihah -", spasi terakhir masuk ke `setelah` dan
        // ikut terbuang saat `setelah` diganti `selection`). Sisipkan
        // kembali satu spasi supaya hasilnya "Al-Fatihah - Al-Baqarah"
        // (dengan spasi), bukan "Al-Fatihah -Al-Baqarah".
        if (sebelum.isNotEmpty && !sebelum.endsWith(' ')) {
          sebelum = '$sebelum ';
        }
        final newText = sebelum.isEmpty ? selection : '$sebelum$selection';
        _barusanDipilihDariSaran = true;
        _fieldController.text = newText;
        widget.controller.text = newText;
      },
      fieldViewBuilder:
          (context, autocompleteController, focusNode, onSubmitted) {
            // Autocomplete membuat controller internalnya sendiri (beda
            // dari _fieldController) — kalau nilainya belum sinkron
            // (mis. render pertama), samakan sekali di sini tanpa listener
            // tambahan; listener utama tetap di _fieldController lewat
            // initState di atas karena itu yang dipakai TextFormField
            // di bawah.
            if (autocompleteController.text != _fieldController.text) {
              autocompleteController.text = _fieldController.text;
            }
            return TextFormField(
              controller: autocompleteController,
              focusNode: focusNode,
              decoration: const InputDecoration(hintText: 'contoh: Al-Baqarah'),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Wajib diisi'
                  : null,
              onChanged: (value) {
                // Ketikan asli dari user — bukan assignment
                // programatik dari onSelected — jadi saran boleh
                // muncul lagi mulai sekarang (lihat catatan lengkap di
                // deklarasi _barusanDipilihDariSaran).
                _barusanDipilihDariSaran = false;
                _fieldController.text = value;
              },
              onFieldSubmitted: (_) => onSubmitted(),
            );
          },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: _AutocompleteOptionsFadeIn(
            child: Material(
              color: AppColors.surface,
              elevation: 5,
              shadowColor: AppColors.shadow,
              borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  itemCount: options.length,
                  itemBuilder: (context, index) {
                    final option = options.elementAt(index);
                    return ListTile(
                      dense: true,
                      title: Text(option),
                      onTap: () => onSelected(option),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Fade + scale-in halus untuk overlay saran autocomplete — Fase E1
/// audit motion (Temuan "autocomplete dropdown muncul/hilang instan").
///
/// `optionsViewBuilder` Flutter's `Autocomplete` dipanggil ulang setiap
/// kali daftar opsi berubah (tiap keystroke), BUKAN sekali saat overlay
/// pertama muncul — kalau animasi ditaruh langsung sebagai
/// `AnimatedOpacity` di situ, animasinya akan retrigger tiap ketikan
/// (terasa "berkedip", bukan "muncul mulus"). Widget stateful kecil ini
/// membungkus `child` dengan `AnimationController` miliknya sendiri yang
/// hanya jalan SEKALI di `initState` — jadi begitu overlay mount,
/// animasi masuk berjalan sekali, lalu opsi baru berikutnya (karena user
/// terus mengetik) hanya me-rebuild isi list di dalamnya tanpa mengulang
/// fade-nya.
class _AutocompleteOptionsFadeIn extends StatefulWidget {
  const _AutocompleteOptionsFadeIn({required this.child});

  final Widget child;

  @override
  State<_AutocompleteOptionsFadeIn> createState() =>
      _AutocompleteOptionsFadeInState();
}

class _AutocompleteOptionsFadeInState
    extends State<_AutocompleteOptionsFadeIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: AppMotion.fast)
      ..forward();
    _fade = CurvedAnimation(parent: _controller, curve: AppMotion.easeOut);
    _scale = Tween<double>(begin: 0.96, end: 1).animate(_fade);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: ScaleTransition(
        scale: _scale,
        alignment: Alignment.topLeft,
        child: widget.child,
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

/// Judul pengelompokan visual untuk beberapa field yang menjawab satu
/// pertanyaan yang sama (mis. "Format Setoran" menaungi Jenis, Cakupan,
/// Satuan, field Surah/Juz, field Ayat/Halaman, Penuh/Sebagian, dan
/// preview batas otomatis — semuanya jawaban dari "setoran ini dicatat
/// dalam format seperti apa?"). SENGAJA bukan Card — cuma divider tipis
/// di atas + teks kecil warna sekunder, gaya sama dengan
/// [_SettingsSectionTitle] di settings_screen.dart — supaya beberapa
/// section berurutan di layar HP tidak terasa terpecah-pecah seperti
/// dashboard kalau masing-masing dibungkus kotak sendiri.
///
/// TAHAP 1 dari rencana penyederhanaan form (lihat diskusi UX):
/// grouping visual dulu TANPA memindah posisi field apa pun, supaya
/// dampaknya bisa dievaluasi sendiri sebelum langkah berikutnya
/// (memindahkan field Penilaian/Catatan ke section "Hasil Penilaian",
/// lalu CompactSegmentedToggle) dieksekusi.
class _FormSectionTitle extends StatelessWidget {
  const _FormSectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 1, color: AppColors.border),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              letterSpacing: 0.3,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

/// Sub-section collapsible KHUSUS untuk toggle Cakupan (Surah/Juz) dan
/// Satuan (Ayat/Halaman) di dalam section "Format Setoran" — TIDAK
/// menaungi Jenis Setoran (tetap selalu terlihat) maupun Cakupan
/// Halaman (Penuh/Sebagian, tetap menyatu dengan field Halaman, lihat
/// [_buildFieldHalaman]). Scope collapse sengaja dipersempit ke 2
/// toggle ini saja (lihat diskusi desain form setoran, keputusan
/// terkait refactor _buildFieldHalaman).
///
/// Keputusan desain (SENGAJA, jangan "diperbaiki" tanpa diskusi ulang):
/// - Default SELALU collapsed setiap kali form dibuka — tidak ada
///   state tersimpan (SharedPreferences/SettingsProvider) untuk
///   status collapse, beda dari _tipeInput/_cakupan yang memang
///   diingat lintas-sesi. Ringkasan di header ("Juz • Halaman") tetap
///   menampilkan format aktif walau section tertutup, jadi pencatat
///   tidak kehilangan visibility of system status — cuma tidak perlu
///   melihat 2 toggle penuh kalau memang tidak sedang mengubahnya.
/// - TIDAK ada auto-collapse (mis. setelah toggle disentuh). Kompleksitas
///   auto-collapse + expand manual + ingat-state belum terbukti
///   manfaatnya dibanding cuma expand manual polos.
/// - Header menampilkan ringkasan aktif ("Juz • Halaman") bahkan saat
///   expanded — ringkasan berfungsi sebagai status tambahan, BUKAN
///   pengganti toggle (toggle tetap harus dibuka untuk diubah).
/// - Bukan ExpansionTile bawaan Flutter (padding/divider/ripple Material
///   default terlalu berat untuk toggle compact di form ini). Header-nya
///   dibungkus chip soft-3D (surfaceMuted + compactRaisedShadows) — pola
///   yang SAMA dengan [_SegmentedToggle] di bawahnya — supaya jelas
///   keliatan sebagai kontrol yang bisa ditekan, bukan teks statis biasa.
///   Konten yang di-collapse (2 toggle) TETAP tanpa Card, konsisten
///   dengan [_FormSectionTitle], supaya section tidak berkesan dashboard.
class _CollapsibleFormatSection extends StatefulWidget {
  const _CollapsibleFormatSection({
    required this.cakupan,
    required this.tipeInput,
    required this.cakupanToggle,
    required this.satuanToggle,
  });

  /// Nilai [_cakupan] & [_tipeInput] SAAT INI, dipakai untuk menyusun
  /// teks ringkasan header ("Juz • Halaman") — bukan untuk logika
  /// toggle itu sendiri (itu tugas [cakupanToggle]/[satuanToggle]).
  final CakupanSetoran cakupan;
  final TipeInputSetoran tipeInput;

  /// Widget toggle Cakupan & Satuan yang sudah jadi (dari
  /// [_FormSetoranScreenState._buildCakupanToggle] &
  /// [_FormSetoranScreenState._buildTipeInputToggle]) — diteruskan
  /// sebagai child, bukan dibuat ulang di sini, supaya state toggle
  /// (_cakupan/_tipeInput di parent) tidak perlu diduplikasi.
  final Widget cakupanToggle;
  final Widget satuanToggle;

  @override
  State<_CollapsibleFormatSection> createState() =>
      _CollapsibleFormatSectionState();
}

class _CollapsibleFormatSectionState extends State<_CollapsibleFormatSection> {
  // Selalu mulai collapsed setiap form dibuka — TIDAK dibaca dari
  // SettingsProvider/SharedPreferences (lihat dokumentasi kelas untuk
  // alasan kenapa status ini sengaja tidak disimpan lintas-sesi).
  bool _expanded = false;

  String get _ringkasan {
    final cakupanLabel = widget.cakupan == CakupanSetoran.juz
        ? 'Juz'
        : 'Surah';
    final satuanLabel = widget.tipeInput == TipeInputSetoran.perHalaman
        ? 'Halaman'
        : 'Ayat';
    return '$cakupanLabel • $satuanLabel';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _expanded = !_expanded),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
              boxShadow: AppSurfaces.compactRaisedShadows,
            ),
            child: Row(
              children: [
                // Badge lingkaran solid hijau (bukan transparan seperti
                // ikon kalender di _buildTanggalTunggalField) dengan
                // ikon putih di dalamnya — kontras lebih kuat supaya
                // ikon panah tidak "menyatu" jadi abu-abu pudar dengan
                // background chip (lihat feedback: "> nya putih tapi
                // lingkarannya hijau").
                AnimatedRotation(
                  turns: _expanded ? 0.25 : 0,
                  duration: AppMotion.fast,
                  curve: AppMotion.easeOut,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      boxShadow: AppSurfaces.compactRaisedShadows,
                    ),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(
                        Icons.chevron_right,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Format Setoran',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _ringkasan,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: AppMotion.normal,
          curve: AppMotion.easeInOut,
          alignment: Alignment.topCenter,
          child: !_expanded
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  // Cakupan & Satuan disusun SEBARIS (bukan ditumpuk
                  // seperti sebelumnya) — sama dengan alasan Cakupan
                  // Halaman ditempel ke label Halaman (lihat feedback
                  // "toggle sekarang membuat sesak"): keduanya toggle
                  // pendek yang selalu tampil berpasangan begitu section
                  // ini dibuka, jadi menumpuknya vertikal cuma buang
                  // ruang. Masing-masing dapat Expanded (separuh lebar)
                  // supaya proporsional di berbagai lebar layar, beda
                  // dari Cakupan Halaman yang lebarnya DIKUNCI (152px)
                  // karena di sana cuma satu toggle, bukan dua
                  // berdampingan.
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: widget.cakupanToggle),
                      const SizedBox(width: 12),
                      Expanded(child: widget.satuanToggle),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// Segmented control compact — satu pill menyatu dengan indikator
/// terpilih yang bergeser, bukan dua kotak terpisah dengan gap dan
/// padding besar seperti versi sebelumnya (terlalu tinggi/ramai untuk
/// toggle dua pilihan sederhana — lihat diskusi desain form setoran).
class _SegmentedToggle<T> extends StatelessWidget {
  const _SegmentedToggle({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
        boxShadow: AppSurfaces.compactRaisedShadows,
      ),
      child: Row(
        children: options.entries.map((entry) {
          final isSelected = entry.key == value;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(entry.key),
              child: AnimatedContainer(
                duration: AppMotion.fast,
                curve: AppMotion.easeOut,
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: isSelected
                      ? AppSurfaces.compactRaisedShadows
                      : const <BoxShadow>[],
                ),
                child: Text(
                  entry.value,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isSelected ? Colors.white : AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}