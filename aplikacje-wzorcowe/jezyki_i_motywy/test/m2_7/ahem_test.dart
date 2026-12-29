@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_7/przeglad.dart';

import 'pomocnicze.dart';

/// Ten sam ekran bez wczytanych krojów: tak wygląda każdy test, który
/// nie woła wczytajFonty. Osobny plik, bo załadowanych krojów nie da się
/// usunąć, a każdy plik testów ma własny izolat.
void main() {
  wczytajSkorkiRaz();

  testWidgets('przeglad_ahem', (tester) async {
    await pokaz(tester);
    await expectLater(
      find.byType(EkranPrzegladu),
      matchesGoldenFile('$katalog/przeglad_ahem.png'),
    );
  }, skip: brakGoldenow);
}
