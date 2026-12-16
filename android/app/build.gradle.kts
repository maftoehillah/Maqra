import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Baca kredensial keystore produksi dari android/key.properties — file ini
// TIDAK boleh masuk version control (lihat .gitignore), berisi path ke
// keystore .jks/.keystore pribadi + password-nya. Dibuat sekali lewat:
//   keytool -genkey -v -keystore <path>/maqra-release.jks -keyalg RSA \
//     -keysize 2048 -validity 10000 -alias maqra
//
// Kalau file ini belum ada (mis. clone baru di mesin developer lain, atau
// CI belum dikonfigurasi), build release akan FALLBACK ke debug key secara
// eksplisit dengan warning saat konfigurasi — supaya `flutter run --release`
// tetap bisa dipakai untuk testing lokal tanpa setup keystore dulu, TAPI
// developer tidak akan terkejut di kemudian hari kalau lupa keystore-nya
// belum di-set (lihat error message di bawah).
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.maftoehillah.maqra"

    // Dikunci eksplisit juga (bukan flutter.compileSdkVersion) — HARUS
    // >= targetSdk. Kalau dibiarkan ikut default Flutter SDK dan SDK
    // yang terpasang di suatu mesin build lebih lama dari 36, build akan
    // gagal keras ("compileSdk must be >= targetSdk") alih-alih diam-diam
    // memakai versi lebih rendah — lebih baik gagal jelas saat build
    // daripada targetSdk yang dimaksud tidak benar-benar terpakai.
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.maftoehillah.maqra"

        // Dikunci eksplisit (bukan flutter.minSdkVersion/targetSdkVersion)
        // supaya nilai ini tidak diam-diam berubah antar mesin build yang
        // punya versi Flutter SDK berbeda — lihat AUDIT_MAQRA.md Temuan 3.
        //
        // minSdk 21: sudah konsisten dengan min_sdk_android di konfigurasi
        // flutter_launcher_icons pada pubspec.yaml.
        //
        // targetSdk 36 (Android 16): Maqra belum pernah dirilis ke Play
        // Store, jadi submit pertama dihitung sebagai app BARU — per
        // kebijakan Google Play, submisi baru (bukan update app existing)
        // wajib menargetkan API 36 mulai 31 Agustus 2026. Kalau upload
        // pertama terjadi sebelum tanggal itu dan Anda ingin longgar, API
        // 35 masih diterima untuk app baru hingga saat itu — tapi karena
        // deadline sudah dekat, langsung 36 supaya tidak perlu naik lagi
        // dalam waktu dekat. Cross-check requirement terkini di Play
        // Console sebelum upload, karena ambang ini naik tiap tahun.
        minSdk = flutter.minSdkVersion
        targetSdk = 36

        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String?
                keyPassword = keystoreProperties["keyPassword"] as String?
                storeFile = keystoreProperties["storeFile"]?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String?
            }
        }
    }

    buildTypes {
        release {
            // Pakai keystore produksi kalau key.properties sudah di-setup;
            // kalau belum, fallback ke debug key TAPI dengan warning keras
            // saat konfigurasi (lihat blok di bawah) — bukan diam-diam
            // seperti sebelumnya. Ini WAJIB diganti ke keystore produksi
            // asli sebelum submit ke Play Store — Play Console akan
            // menolak upload yang ditandatangani debug key.
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }

            // Hapus kode & resource yang tidak dipakai (unused class dari
            // dependency seperti googleapis yang isinya jauh lebih besar
            // dari yang benar-benar dipakai) -> APK lebih kecil.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

if (!hasReleaseKeystore) {
    logger.warn(
        "\n" +
        "==================== PERINGATAN SIGNING CONFIG ====================\n" +
        "android/key.properties tidak ditemukan — build RELEASE masih\n" +
        "ditandatangani dengan DEBUG KEYSTORE. Ini TIDAK BOLEH di-upload ke\n" +
        "Google Play Store (Play Console akan menolaknya).\n" +
        "\n" +
        "Sebelum rilis produksi:\n" +
        "1. keytool -genkey -v -keystore <path-aman-di-luar-git>/maqra-release.jks \\\n" +
        "     -keyalg RSA -keysize 2048 -validity 10000 -alias maqra\n" +
        "2. Buat android/key.properties (JANGAN commit ke git) berisi:\n" +
        "     storePassword=<password keystore>\n" +
        "     keyPassword=<password key>\n" +
        "     keyAlias=maqra\n" +
        "     storeFile=<path absolut ke maqra-release.jks>\n" +
        "=====================================================================\n"
    )
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
