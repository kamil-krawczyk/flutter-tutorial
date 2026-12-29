@Tags(['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_7/przeglad.dart';
import 'package:material_ui/material_ui.dart';

import 'fonty.dart';
import 'pomocnicze.dart';
import 'porownanie.dart';

/// Zdjęcie ekranu jako PNG, tak jak robi to matchesGoldenFile.
Future<List<int>> zdjecie(WidgetTester tester) async {
  final element = find.byType(EkranPrzegladu).evaluate().single;
  final png = await tester.runAsync(() async {
    final obraz = await captureImage(element);
    final dane = await obraz.toByteData(format: ui.ImageByteFormat.png);
    obraz.dispose();
    return dane!.buffer.asUint8List();
  });
  return png!;
}

/// Te testy tylko porównują z gotowym goldenem. Przy --update-goldens
/// pomijamy je: na nowym systemie wzorca może jeszcze nie być, bo pliki
/// testów działają równolegle.
final bezWzorca = brakGoldenow || autoUpdateGoldenFiles;

/// Ułamek pikseli różnych od goldenu domyślnej skórki, po polsku, jasno.
Future<double> roznicaOdWzorca(WidgetTester tester) async {
  final wzorzec = File('test/m2_7/$katalog/przeglad_domyslna_pl_light.png')
      .readAsBytesSync();
  final obraz = await zdjecie(tester);
  return (await tester.runAsync(() => roznica(obraz, wzorzec)))!;
}

void main() {
  wczytajSkorkiRaz();
  setUpAll(wczytajFonty);

  testWidgets('primary o jeden odcień: niewidoczne, wiele pikseli', (
    tester,
  ) async {
    await pokaz(
      tester,
      zmiana: (motyw) {
        final s = motyw.colorScheme;
        final niebieski = (s.primary.b * 255).round();
        return motyw.copyWith(
          colorScheme: s.copyWith(primary: s.primary.withBlue(niebieski + 1)),
        );
      },
    );
    final wynik = await roznicaOdWzorca(tester);
    // Ponad 1,5% pikseli, choć gołym okiem różnicy nie widać.
    expect(wynik, greaterThan(0.015));
  }, skip: bezWzorca);

  testWidgets('pogrubione etykiety statusu: widoczne, mało pikseli', (
    tester,
  ) async {
    await pokaz(
      tester,
      zmiana: (motyw) => motyw.copyWith(
        textTheme: motyw.textTheme.copyWith(
          labelMedium: motyw.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
    final wynik = await roznicaOdWzorca(tester);
    // Poniżej 0,5% pikseli, choć zmianę widać od razu.
    expect(wynik, lessThan(0.005));
    expect(wynik, greaterThan(0));

    // Porównanie z tolerancją 0,5% tę zmianę przepuści.
    final zwykle = goldenFileComparator as LocalFileComparator;
    goldenFileComparator = PorownanieZTolerancja(
      zwykle.basedir.resolve('tolerancja_test.dart'),
      tolerancja: 0.005,
    );
    addTearDown(() => goldenFileComparator = zwykle);
    await expectLater(
      find.byType(EkranPrzegladu),
      matchesGoldenFile('$katalog/przeglad_domyslna_pl_light.png'),
    );
  }, skip: bezWzorca);
}
