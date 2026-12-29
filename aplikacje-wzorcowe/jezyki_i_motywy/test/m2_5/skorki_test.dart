import 'dart:io';
import 'dart:ui' show lerpDouble;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jezyki_i_motywy/m2_3/aplikacja_motywu.dart';
import 'package:jezyki_i_motywy/m2_4/wybrany_akcent.dart';
import 'package:jezyki_i_motywy/m2_5/wybrana_skorka.dart';
import 'package:jezyki_i_motywy/wspolne/motyw.dart';
import 'package:jezyki_i_motywy/wspolne/tokeny.dart';
import 'package:material_ui/material_ui.dart';

import 'pomocnicze.dart';

void main() {
  wczytajSkorkiRaz();
  Wymiary wymiary(WidgetTester tester) =>
      motywEkranu(tester).extension<Wymiary>()!;

  testWidgets('start: domyślna skórka, motyw jak motyw()', (tester) async {
    await uruchom(tester);
    expect(find.text('Skórki'), findsOneWidget);
    expect(find.text('Domyślna'), findsOneWidget);
    expect(find.text('Stały kolor marki #2E7D32'), findsOneWidget);
    expect(
      motywEkranu(tester).colorScheme,
      motyw(Brightness.light).colorScheme,
    );
    expect(wymiary(tester), Wymiary.standardowe);
  });

  testWidgets('kompaktowa: gęstość, wymiary, kształt przycisków, zapis', (
    tester,
  ) async {
    final preferencje = await uruchom(tester);
    await tester.tap(find.text('Kompaktowa'));
    await tester.pumpAndSettle();
    final m = motywEkranu(tester);
    expect(m.visualDensity, VisualDensity.compact);
    expect(wymiary(tester).odstepDuzy, 8);
    final ksztalt =
        m.filledButtonTheme.style!.shape!.resolve({})!
            as RoundedRectangleBorder;
    expect(ksztalt.borderRadius, BorderRadius.circular(4));
    expect(preferencje.getString(WybranaSkorka.klucz), 'kompaktowa');
  });

  testWidgets('zmiana skórki: promienie przenikają się dzięki lerp', (
    tester,
  ) async {
    await uruchom(tester);
    await tester.tap(find.text('Zielona Dolina (marka klienta)'));
    await tester.pump();
    await tester.pump(czasPrzejscia ~/ 2); // easeInOut w połowie: t = 0,5
    expect(wymiary(tester).promienDuzy, lerpDouble(16, 4, 0.5));
    await tester.pumpAndSettle();
    expect(wymiary(tester).promienDuzy, 4);
  });

  testWidgets('marka: stała paleta mimo zapisanego akcentu', (tester) async {
    final preferencje = await preferencjeTestowe();
    await preferencje.setString(WybranyAkcent.kluczKoloru, '#D32F2F');
    await uruchom(tester, preferencje: preferencje);
    expect(
      motywEkranu(tester).colorScheme,
      ColorScheme.fromSeed(seedColor: const Color(0xFFD32F2F)),
    );
    await tester.tap(find.text('Zielona Dolina (marka klienta)'));
    await tester.pumpAndSettle();
    expect(motywEkranu(tester).colorScheme.primary, const Color(0xFF1B5E20));
    expect(
      motywEkranu(tester).textTheme.titleLarge!.fontWeight,
      FontWeight.w700,
    );
  });

  testWidgets('nieznany zapisany identyfikator: pierwsza skórka', (
    tester,
  ) async {
    final preferencje = await preferencjeTestowe();
    await preferencje.setString(WybranaSkorka.klucz, 'usunieta');
    await uruchom(tester, preferencje: preferencje);
    expect(
      motywEkranu(tester).colorScheme,
      motyw(Brightness.light).colorScheme,
    );
  });

  testWidgets('z adresu: wczytana, wybrana, zapamiętana', (tester) async {
    final json = File('assets/skorki/wysoki_kontrast.json').readAsBytesSync();
    final klient = MockClient((_) async => http.Response.bytes(json, 200));
    final preferencje = await uruchom(tester, klient: klient);
    await tester.enterText(
      find.byType(TextField).first,
      'https://przyklad.test/wysoki_kontrast.json',
    );
    await tester.tap(find.text('Wczytaj'));
    await tester.pumpAndSettle();
    expect(find.text('Wysoki kontrast'), findsOneWidget);
    expect(preferencje.getString(WybranaSkorka.klucz), 'wysoki-kontrast');
    expect(
      motywEkranu(tester).colorScheme,
      ColorScheme.fromSeed(seedColor: kolorZrodlowy, contrastLevel: 1),
    );

    // Ponowne uruchomienie: skórka z zapisu, bez sieci.
    await tester.pumpWidget(const SizedBox());
    await uruchom(tester, preferencje: preferencje);
    expect(find.text('Wysoki kontrast'), findsOneWidget);
    expect(
      motywEkranu(tester).colorScheme,
      ColorScheme.fromSeed(seedColor: kolorZrodlowy, contrastLevel: 1),
    );
  });

  testWidgets('z adresu: błędy pod polem', (tester) async {
    final klient = MockClient((_) async => http.Response('', 404));
    await uruchom(tester, klient: klient);
    await tester.enterText(
      find.byType(TextField).first,
      'http://przyklad.test/skorka.json',
    );
    await tester.tap(find.text('Wczytaj'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Niedozwolony adres: http://przyklad.test/skorka.json. Użyj https.',
      ),
      findsOneWidget,
    );
    await tester.enterText(
      find.byType(TextField).first,
      'https://przyklad.test/skorka.json',
    );
    await tester.tap(find.text('Wczytaj'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Nie udało się pobrać pliku https://przyklad.test/skorka.json.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('z adresu: identyfikator wbudowanej skórki odrzucony', (
    tester,
  ) async {
    final json = File('assets/skorki/domyslna.json').readAsBytesSync();
    final klient = MockClient((_) async => http.Response.bytes(json, 200));
    await uruchom(tester, klient: klient);
    await tester.enterText(
      find.byType(TextField).first,
      'https://przyklad.test/domyslna.json',
    );
    await tester.tap(find.text('Wczytaj'));
    await tester.pumpAndSettle();
    expect(
      find.text('Skórka o tym identyfikatorze już istnieje.'),
      findsOneWidget,
    );
  });
}
