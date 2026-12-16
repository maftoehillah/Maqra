package com.maftoehillah.maqra

import android.os.Bundle
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity

// Android 15 (API 35) ke atas: aplikasi yang menargetkan SDK 35+ otomatis
// ditampilkan edge-to-edge (konten menggambar di belakang status bar &
// navigation bar). WindowCompat.setDecorFitsSystemWindows(window, false)
// di sini SENGAJA dipanggil eksplisit (bukan cuma mengandalkan default
// sistem) supaya perilakunya konsisten dan kompatibel mundur ke versi
// Android lebih lama juga — sesuai rekomendasi Play Console "Tindakan
// direkomendasikan" untuk targetSdk 35+.
//
// DIPAKAI WindowCompat (androidx.core), BUKAN enableEdgeToEdge()
// (androidx.activity) — enableEdgeToEdge() adalah extension function
// untuk ComponentActivity, sedangkan FlutterActivity tidak mewarisi
// ComponentActivity secara langsung, jadi tidak resolve tanpa menambah
// dependency androidx.activity yang belum ada di project ini.
// WindowCompat sudah pasti tersedia karena Flutter engine sendiri
// bergantung pada androidx.core.
//
// PENTING: ini HANYA mengurus sisi native Android (menggambar di balik
// system bar). Sisi Flutter (lib/) tetap WAJIB pakai SafeArea/MediaQuery
// padding di layar-layar yang kontennya bisa ketiban status bar/nav bar
// (app bar custom, bottom sheet, FAB mepet bawah, dsb) — perubahan ini
// saja TIDAK otomatis menambahkan inset padding itu untuk widget Flutter.
class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
    }
}
