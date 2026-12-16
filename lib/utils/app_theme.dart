import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

class AppColors {
  const AppColors._();

  static const primary = Color(0xFF2D5F4C);
  static const accent = Color(0xFFD4AF37);
  static const background = Color(0xFFF2EFE6);
  static const surface = Color(0xFFF9F7F1);
  static const surfaceMuted = Color(0xFFEAE6DA);
  static const textPrimary = Color(0xFF1B2721);
  static const textSecondary = Color(0xFF6B6B6B);
  static const success = Color(0xFF4CAF7D);
  static const warning = Color(0xFFD97706);
  static const border = Color(0xFFE0DBCE);
  static const shadow = Color(0x2B817B6E);
  static const highlight = Color(0xCCFFFFFF);
}

/// Token permukaan untuk visual soft UI.
///
/// Shadow ganda ini sengaja lembut: bayangan gelap di kanan-bawah memberi
/// kedalaman, sementara highlight di kiri-atas menjaga permukaan tetap terang
/// dan mudah dibaca. Widget yang perlu `BoxDecoration` kustom menggunakan
/// token ini agar efeknya konsisten dengan tema Material global.
class AppSurfaces {
  const AppSurfaces._();

  static const cardRadius = 18.0;
  static const controlRadius = 16.0;

  static const raisedShadows = <BoxShadow>[
    BoxShadow(
      color: AppColors.shadow,
      offset: Offset(4, 5),
      blurRadius: 14,
      spreadRadius: -2,
    ),
    BoxShadow(
      color: AppColors.highlight,
      offset: Offset(-3, -3),
      blurRadius: 10,
      spreadRadius: -2,
    ),
  ];

  static const compactRaisedShadows = <BoxShadow>[
    BoxShadow(
      color: AppColors.shadow,
      offset: Offset(2, 3),
      blurRadius: 8,
      spreadRadius: -2,
    ),
    BoxShadow(
      color: AppColors.highlight,
      offset: Offset(-2, -2),
      blurRadius: 6,
      spreadRadius: -2,
    ),
  ];
}

class AppTheme {
  const AppTheme._();

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      secondary: AppColors.accent,
      surface: AppColors.surface,
      error: AppColors.warning,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      // Redesign keterbacaan (masukan: aplikasi terasa "sesak" bagi
      // pengguna awam) — ukuran default Material 3 dioptimalkan untuk
      // layar padat, bukan untuk pembaca yang tidak terbiasa dengan
      // aplikasi. Semua ukuran dinaikkan 2-4px dari default Material 3
      // dan line-height dilonggarkan, supaya teks nyaman dibaca tanpa
      // harus mendekatkan HP ke mata. Berlaku otomatis ke SEMUA Text
      // yang memakai Theme.of(context).textTheme di seluruh app.
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w800,
          height: 1.25,
        ),
        headlineMedium: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          height: 1.25,
        ),
        titleLarge: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          height: 1.3,
        ),
        titleMedium: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
        titleSmall: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
        bodyLarge: TextStyle(fontSize: 18, height: 1.5),
        bodyMedium: TextStyle(fontSize: 16, height: 1.5),
        bodySmall: TextStyle(fontSize: 14, height: 1.4),
        labelLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      // Kepadatan lebih lega (bukan compact) — memberi jarak sentuh
      // ekstra di semua ListTile/tombol bawaan Material, menurunkan
      // risiko salah tap bagi pengguna yang belum terbiasa dengan
      // aplikasi.
      visualDensity: VisualDensity.standard,
      // Fase A — Fondasi Motion (Temuan 1): tanpa ini, setiap
      // Navigator.push di seluruh app memakai transisi default platform
      // tanpa kustomisasi. FadeForwardsPageTransitionsBuilder adalah
      // motion default Material 3 (halus di semua platform Android);
      // iOS tetap memakai transisi horizontal native lewat
      // CupertinoPageTransitionsBuilder.
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: const CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        // Fix "kedip warna" saat pindah tab (Audit Motion & UX, Fase D
        // follow-up): Material 3 default memakai surfaceTint
        // (turunan dari colorScheme.primary — hijau tua) sebagai
        // overlay elevasi AppBar/TabBar saat konten di bawahnya
        // ter-scroll/berubah. Karena TabBarView mengganti seluruh body
        // (termasuk status scroll), overlay tint itu sempat
        // muncul/hilang berbeda antara transisi tab — terlihat seperti
        // AppBar "berkedip" warna. Dikunci transparent supaya AppBar
        // selalu warna solid AppColors.background, tidak ikut animasi
        // tint independen dari TabBarView.
        surfaceTintColor: Colors.transparent,
      ),
      // Fase D follow-up (Audit Motion & UX): sebelumnya tidak
      // didefinisikan sama sekali, sehingga TabBar (dipasang di
      // AppBar.bottom, mis. DaftarSantriScreen) jatuh ke warna default
      // Material 3 yang diturunkan dari colorScheme.surface —
      // hasil ColorScheme.fromSeed(seedColor: AppColors.primary), BUKAN
      // AppColors.background krem yang dipakai eksplisit di seluruh
      // app. Bedanya nyaris tak kasat mata dalam kondisi statis, tapi
      // begitu TabBarView melakukan slide/transisi antar tab, dua
      // warna latar yang sedikit berbeda itu ikut kelihatan sebagai
      // "kedip" sekilas. Dikunci eksplisit ke AppColors di sini supaya
      // TabBar selalu identik dengan Scaffold/AppBar di sekitarnya.
      tabBarTheme: const TabBarThemeData(
        dividerColor: AppColors.border,
        indicatorColor: AppColors.primary,
        labelColor: AppColors.primary,
        unselectedLabelColor: AppColors.textSecondary,
        overlayColor: WidgetStatePropertyAll(Colors.transparent),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 3,
        shadowColor: AppColors.shadow,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
        ),
      ),
      // minimumSize 52dp tinggi (naik dari default Material ~40dp) —
      // target sentuh "thumb-friendly" sesuai masukan redesign: tombol
      // aksi utama (Simpan, Mulai Mencatat, dll) harus mudah ditekan
      // tanpa presisi tinggi, penting untuk pengguna yang tidak
      // terbiasa dengan layar sentuh kecil.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 3,
          shadowColor: AppColors.shadow,
          surfaceTintColor: Colors.transparent,
          minimumSize: const Size(64, 52),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.primary,
          side: BorderSide.none,
          elevation: 2,
          shadowColor: AppColors.shadow,
          surfaceTintColor: Colors.transparent,
          minimumSize: const Size(64, 52),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(64, 48),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 4,
        highlightElevation: 6,
        shape: StadiumBorder(),
      ),
      listTileTheme: const ListTileThemeData(
        minVerticalPadding: 14,
        titleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
        subtitleTextStyle: TextStyle(
          fontSize: 14,
          color: AppColors.textSecondary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        // contentPadding dinaikkan seiring textTheme yang lebih besar —
        // tanpa ini, field jadi terasa "sempit" karena teks lebih besar
        // tapi ruang di sekitarnya tetap seperti sebelumnya.
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: const TextStyle(fontSize: 16),
        hintStyle: const TextStyle(fontSize: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.primary;
          return AppColors.surface;
        }),
        checkColor: const WidgetStatePropertyAll(Colors.white),
        side: const BorderSide(color: AppColors.border, width: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.textSecondary;
        }),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? Colors.white
              : AppColors.surface;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.surfaceMuted;
        }),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? AppColors.primary
                : AppColors.surfaceMuted;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? Colors.white
                : AppColors.textPrimary;
          }),
          side: const WidgetStatePropertyAll(BorderSide.none),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
            ),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: AppColors.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
        ),
        headerBackgroundColor: AppColors.primary,
        headerForegroundColor: Colors.white,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: AppColors.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSurfaces.cardRadius),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: AppColors.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSurfaces.cardRadius),
          ),
        ),
        showDragHandle: true,
        dragHandleColor: AppColors.border,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 5,
        shadowColor: AppColors.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSurfaces.controlRadius),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.primary.withAlpha(24),
        elevation: 2,
        shadowColor: AppColors.shadow,
      ),
    );
  }
}
