/// Semua kolom timestamp di skema (created_at, updated_at, tanggal,
/// backup_log.timestamp) memakai Unix epoch integer (detik), bukan
/// DateTime langsung — supaya perbandingan `updated_at` saat merge
/// multi-device (last-write-wins, Fase 2) tidak bergantung timezone.
class AppTimestamp {
  AppTimestamp._();

  /// Unix timestamp (detik) untuk saat ini.
  static int now() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  /// Konversi Unix timestamp (detik) ke DateTime lokal, untuk ditampilkan
  /// di UI.
  static DateTime toDateTime(int unixSeconds) =>
      DateTime.fromMillisecondsSinceEpoch(unixSeconds * 1000);

  /// Konversi DateTime ke Unix timestamp (detik), mis. saat user memilih
  /// tanggal setoran manual (bisa beda dari created_at kalau input telat).
  static int fromDateTime(DateTime dateTime) =>
      dateTime.millisecondsSinceEpoch ~/ 1000;

  /// Unix timestamp (detik) awal hari kalender (00:00:00 lokal) dari
  /// [dateTime] — dipakai bersama [akhirHari] untuk query rentang satu
  /// tanggal kalender (mis. cek bentrok Setoran/Kehadiran), supaya tidak
  /// bergantung jam berapa [dateTime] itu sendiri diberikan.
  static int awalHari(DateTime dateTime) => fromDateTime(
    DateTime(dateTime.year, dateTime.month, dateTime.day),
  );

  /// Unix timestamp (detik) akhir hari kalender (23:59:59 lokal) dari
  /// [dateTime] — pasangan [awalHari].
  static int akhirHari(DateTime dateTime) => fromDateTime(
    DateTime(dateTime.year, dateTime.month, dateTime.day, 23, 59, 59),
  );
}
