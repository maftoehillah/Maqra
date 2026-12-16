import 'package:flutter_test/flutter_test.dart';
import 'package:maqra/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_database.dart';

void main() {
  testWidgets('Maqra menampilkan onboarding saat nama ustadz belum tersimpan', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final db = createTestDatabase();
    addTearDown(db.close);

    await tester.pumpWidget(MyApp(database: db, preferences: preferences));

    // Wordmark "Maqra" di layar onboarding adalah Image.asset (logo),
    // bukan widget Text — find.text('Maqra') tidak akan pernah
    // menemukannya di sini (satu-satunya Text('Maqra') yang benar-benar
    // dirender ada di layar "Tentang Aplikasi" pada Settings). Assert
    // pada field nama sebagai penanda layar onboarding benar-benar
    // tampil.
    expect(find.text('Nama ustadz/ustadzah'), findsOneWidget);
    expect(find.text('Mulai Mencatat'), findsOneWidget);
  });
}
