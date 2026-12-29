import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_1/motyw_ze_schematu.dart';
import 'package:jezyki_i_motywy/m2_2/cwiczenie_podglad.dart';
import 'package:jezyki_i_motywy/m2_2/statusy.dart';
import 'package:jezyki_i_motywy/wspolne/motyw.dart';
import 'package:jezyki_i_motywy/wspolne/tokeny.dart';
import 'package:material_ui/material_ui.dart';

import '../m2_1/fakty_test.dart' show kontrast;
import '../m2_1/pomocnicze.dart';

void main() {
  final ciemny = ColorScheme.fromSeed(
    seedColor: kolorZrodlowy,
    brightness: Brightness.dark,
  );
  final karta = KartaProjektu(projektyPrzykladowe.first);

  testWidgets('ćwiczenie 1: copyWith tak, nowy ThemeData nie', (tester) async {
    await zbuduj(
      tester,
      motyw(Brightness.light),
      Builder(
        builder: (context) => Theme(
          data: Theme.of(context).copyWith(colorScheme: ciemny),
          child: karta,
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    // copyWith niczego nie przelicza: tokeny zostają jasne.
    expect(
      tloZnacznika(tester),
      motyw(Brightness.light).extension<KoloryStatusow>()!.sukces.kontener,
    );

    await zbuduj(
      tester,
      motyw(Brightness.light),
      Theme(
        data: ThemeData(colorScheme: ciemny),
        child: karta,
      ),
    );
    expect(tester.takeException(), isA<TypeError>());
  });

  test('ćwiczenie 2: Colors.green.shade100 w ciemnym motywie', () {
    final ciemne = motyw(Brightness.dark).extension<KoloryStatusow>()!;
    // Jasne tło znacznika i jasny napis z ciemnych tokenów.
    expect(
      kontrast(Colors.green.shade100, ciemne.sukces.naKontenerze),
      lessThan(1.2),
    );
    expect(
      kontrast(ciemne.sukces.kontener, ciemne.sukces.naKontenerze),
      greaterThan(7),
    );
  });

  testWidgets('ćwiczenie 3: podgląd z tokenami', (tester) async {
    expect(motywZeSchematu(ciemny).extensions, isEmpty);
    await zbuduj(
      tester,
      motyw(Brightness.light),
      Theme(data: motywZTokenami(ciemny, kolorZrodlowy), child: karta),
    );
    expect(tester.takeException(), isNull);
    expect(
      tloZnacznika(tester),
      KoloryStatusow.zharmonizowane(
        zrodlo: kolorZrodlowy,
        jasnosc: Brightness.dark,
      ).sukces.kontener,
    );
  });
}

/// Tło znacznika „Gotowe” w karcie projektu.
Color? tloZnacznika(WidgetTester tester) {
  final znacznik = tester.widget<Container>(
    find.ancestor(of: find.text('Gotowe'), matching: find.byType(Container)),
  );
  return (znacznik.decoration! as BoxDecoration).color;
}
