/// Dilempar ketika operasi database melanggar constraint domain
/// (mis. FK restrict), sehingga UI bisa menangkap ini secara spesifik
/// dan menampilkan dialog penjelasan — bukan membiarkan
/// SqliteException teknis tampil ke ustadz.
///
/// Contoh: mencoba hapus `pencatat` yang masih punya riwayat
/// `setoran_entry` (FK `dicatat_oleh_pencatat_id` di-set `restrict`
/// secara sengaja — riwayat hafalan santri tidak boleh ikut hilang
/// hanya karena pencatatnya dihapus dari daftar).
class DomainConstraintException implements Exception {
  const DomainConstraintException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Dilempar ketika record yang dicari tidak ditemukan di database,
/// mis. saat update/delete dengan id yang sudah tidak ada.
class RecordNotFoundException implements Exception {
  const RecordNotFoundException(this.message);

  final String message;

  @override
  String toString() => message;
}
