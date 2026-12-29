import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_4/kontrast.dart';
import 'package:jezyki_i_motywy/m2_4/wybrany_akcent.dart';
import 'package:jezyki_i_motywy/m2_5/skorka.dart';
import 'package:material_ui/material_ui.dart';

import 'pomocnicze.dart';

/// Wersja z ćwiczenia 2: rzutowanie liczby z JSON na double.
double promienDuzy(String tekst) {
  final json = jsonDecode(tekst) as Map<String, Object?>;
  final promienie = json['promienie'] as Map<String, Object?>;
  return promienie['duzy'] as double;
}

void main() {
  wczytajSkorkiRaz();

  testWidgets('ćwiczenie 1: akcent wraca po powrocie do domyślnej', (
    tester,
  ) async {
    final preferencje = await preferencjeTestowe();
    await preferencje.setString(WybranyAkcent.kluczKoloru, '#D32F2F');
    await uruchom(tester, preferencje: preferencje);
    final czerwona = ColorScheme.fromSeed(seedColor: const Color(0xFFD32F2F));
    expect(motywEkranu(tester).colorScheme, czerwona);
    await tester.tap(find.text('Zielona Dolina (marka klienta)'));
    await tester.pumpAndSettle();
    expect(motywEkranu(tester).colorScheme.primary, const Color(0xFF1B5E20));
    // Wybór akcentu nie zniknął: skórka marki go tylko nie używa.
    expect(preferencje.getString(WybranyAkcent.kluczKoloru), '#D32F2F');
    await tester.tap(find.text('Domyślna'));
    await tester.pumpAndSettle();
    expect(motywEkranu(tester).colorScheme, czerwona);
  });

  test('ćwiczenie 2: as double na liczbie całkowitej z JSON', () {
    expect(promienDuzy('{"promienie": {"duzy": 4.5}}'), 4.5);
    expect(
      () => promienDuzy('{"promienie": {"duzy": 4}}'),
      throwsA(
        isA<TypeError>().having(
          (e) => e.toString(),
          'komunikat',
          "type 'int' is not a subtype of type 'double' in type cast",
        ),
      ),
    );
  });

  test('ćwiczenie 3: skórka wysokiego kontrastu, każda para ≥ 7:1', () {
    final tekst = File('assets/skorki/wysoki_kontrast.json').readAsStringSync();
    final skorka = (wczytajSkorke(tekst) as SkorkaPoprawna).skorka;
    expect(skorka.paleta!.kontrast, 1);
    for (final jasnosc in Brightness.values) {
      final schemat = schematSkorki(skorka, skorka.paleta!, jasnosc);
      for (final para in paryTekstu(schemat)) {
        expect(
          kontrast(para.tresc, para.tlo),
          greaterThanOrEqualTo(7),
          reason: '${jasnosc.name}: ${para.nazwa}',
        );
      }
    }
  });
}
