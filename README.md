# Maqra — Pencatat Hafalan Santri

Aplikasi Flutter *offline-first* untuk mencatat hafalan Al-Qur'an santri di pesantren.

## Fitur
- Data santri dan halaqoh
- Pencatatan setoran (cakupan Juz/Surah)
- Rekap bulanan dan ekspor PDF
- Backup dan restore ke Google Drive, termasuk foto

## Teknologi
Flutter, Dart, Provider, Drift (SQLite), Google Drive API

## Menjalankan
```bash
flutter pub get
dart run build_runner build
flutter run
```
Login Google memakai OAuth Client ID di `lib/services/google_auth_service.dart`; ganti dengan milikmu jika build memakai keystore sendiri.

Build rilis membutuhkan `android/key.properties` (tidak disertakan di repo).
