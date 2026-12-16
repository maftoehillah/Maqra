# Flutter engine & embedding — jangan di-obfuscate/strip, dipakai lewat
# reflection oleh Flutter engine sendiri.
#
# Dipersempit dari sebelumnya (yang keep io.flutter.app/**, plugin/**,
# util/**, view/**, DAN io.flutter.** sekaligus — empat baris pertama
# itu sepenuhnya redundan, sudah tercakup io.flutter.** di bawahnya).
# io.flutter.** sendiri masih SENGAJA dipertahankan lebar apa adanya
# (bukan dipersempit ke sub-package tertentu) karena embedding Flutter
# resolve banyak class lewat reflection dan API-nya bisa berubah antar
# versi Flutter SDK — mempersempit ini berisiko crash silent di release
# yang sulit dilacak (lihat catatan AppLogger yang di-strip di release).
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.**  { *; }
-dontwarn io.flutter.embedding.**

# sqlite3_flutter_libs / Drift — native bindings (FFI) resolve class by
# nama string di runtime, gampang rusak kalau di-rename oleh R8.
-keep class io.flutter.plugins.sqflite.** { *; }
-keep class com.simolus2.** { *; }
-keepclasseswithmembers class * {
    native <methods>;
}

# Google Sign-In / Google Play Services — pakai reflection & Parcelable,
# wajib di-keep utuh kalau tidak login/auth bisa gagal diam-diam di
# release build meski di debug build normal.
#
# Dipersempit dari `com.google.android.gms.** { *; }` (seluruh GMS,
# termasuk Maps/Ads/Analytics yang TIDAK dipakai project ini) ke
# sub-package yang benar-benar jadi fondasi google_sign_in: auth
# (identitas & OAuth), common (model/Parcelable dasar seperti
# GoogleSignInAccount, ConnectionResult), signin (implementasi
# Credential Manager-based sign-in package ini sendiri), dan tasks
# (Task<T>/callback API yang dipakai hampir semua operasi async GMS).
#
# CATATAN RISIKO: ini rules yang paling sensitif di file ini — kasus
# sign-in gagal total di release (lihat riwayat debugging serverClientId)
# menunjukkan betapa halus & sulit dilacak bug reflection-related di
# area ini. Kalau setelah build release dengan rules ini sign-in Google
# tiba-tiba gagal LAGI (terutama dengan gejala ClassNotFoundException
# atau NoSuchMethodError di log, bukan error konfigurasi seperti
# serverClientId), kembalikan ke `com.google.android.gms.** { *; }`
# yang lebar sebagai fallback aman, lalu laporkan supaya sub-package
# mana yang kurang bisa ditambahkan secara spesifik.
-keep class com.google.android.gms.auth.** { *; }
-keep class com.google.android.gms.common.** { *; }
-keep class com.google.android.gms.signin.** { *; }
-keep class com.google.android.gms.tasks.** { *; }
-dontwarn com.google.android.gms.**

# google_sign_in 7.x — plugin ini pindah ke Credential Manager API
# (androidx.credentials) sebagai backend utama di Android, TERPISAH
# dari com.google.android.gms.* di atas. Kalau tidak di-keep, resolve
# provider Credential Manager (GetCredentialRequest/Response, dan
# implementasi provider Play Services-nya di
# com.google.android.gms.auth.api.identity / .credentials) bisa gagal
# secara silent lewat reflection persis SETELAH user memilih akun —
# gejalanya GoogleSignInExceptionCode.canceled meski akun sudah dipilih,
# BUKAN error konfigurasi credential/SHA-1. Lihat riwayat debugging
# "Sign-in dibatalkan." pasca-publish Play Store.
-keep class androidx.credentials.** { *; }
-dontwarn androidx.credentials.**
-keep class com.google.android.gms.auth.api.identity.** { *; }
-keep class com.google.android.gms.auth.api.credentials.** { *; }

# google_sign_in plugin package sendiri (method channel + platform
# implementation) — nama class dipanggil dari sisi native Android lewat
# reflection saat registrasi plugin, rawan salah nama kalau di-obfuscate.
-keep class io.flutter.plugins.googlesignin.** { *; }

# googleapis (Drive API client) — pakai reflection untuk (de)serialize
# JSON model, wajib di-keep field & constructor-nya.
-keep class com.google.api.client.** { *; }
-keep class com.google.api.services.** { *; }
-keepclassmembers class * {
    @com.google.api.client.util.Key <fields>;
}
-dontwarn com.google.api.client.**

# Gson (dipakai transitif oleh googleapis untuk parsing) — sama alasan,
# reflection-based serialization.
-keepattributes Signature
-keepattributes *Annotation*
-keep class sun.misc.Unsafe { *; }
-keep class com.google.gson.** { *; }
-dontwarn com.google.gson.**

# printing / pdf plugin — komunikasi lewat platform channel, aman
# di-keep supaya tidak ada method channel yang salah nama.
-keep class net.nfet.flutter.printing.** { *; }

# Umum: pertahankan nama file & baris untuk stack trace yang masih bisa
# dibaca lewat mapping file (bukan berarti nama class asli bocor —
# mapping.txt tetap rahasia, tidak ikut ke dalam APK).
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile
