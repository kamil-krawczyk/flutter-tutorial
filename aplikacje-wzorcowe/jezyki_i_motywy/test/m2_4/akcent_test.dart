import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_4/akcent.dart';
import 'package:jezyki_i_motywy/m2_4/paleta.dart';
import 'package:jezyki_i_motywy/m2_4/wybrany_akcent.dart';
import 'package:jezyki_i_motywy/wspolne/motyw.dart';
import 'package:jezyki_i_motywy/wspolne/tokeny.dart';
import 'package:material_ui/material_ui.dart';

import 'pomocnicze.dart';

void main() {
  final zielony = paletaAkcentow['zielony']!;
  const ostrzezenie = Icons.warning_amber;

  testWidgets('start: kolor projektu, bez koloru systemu i bez ostrzeżeń', (
    tester,
  ) async {
    await uruchom(tester);
    expect(find.text('Kolor akcentu'), findsOneWidget);
    expect(
      motywEkranu(tester).colorScheme,
      motyw(Brightness.light).colorScheme,
    );
    expect(
      find.text(
        'Ta platforma nie udostępnia aplikacji koloru akcentu systemu.',
      ),
      findsOneWidget,
    );
    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.byIcon(ostrzezenie), findsNothing);
    final niebieski = tester.widget<Probka>(
      find.ancestor(
        of: find.byTooltip('Niebieski'),
        matching: find.byType(Probka),
      ),
    );
    expect(niebieski.wybrana, isTrue);
  });

  testWidgets('zielony: nowa paleta, statusy i zapis', (tester) async {
    final preferencje = await uruchom(tester);
    await tester.tap(find.byTooltip('Zielony'));
    await tester.pump();
    // Zmiana akcentu to zwykła zmiana motywu: przejście z modułu 2.3.
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    final m = motywEkranu(tester);
    expect(m.colorScheme, ColorScheme.fromSeed(seedColor: zielony));
    expect(
      m.extension<KoloryStatusow>(),
      KoloryStatusow.zharmonizowane(zrodlo: zielony, jasnosc: Brightness.light),
    );
    expect(preferencje.getString(WybranyAkcent.kluczKoloru), '#43A047');
  });

  testWidgets('wariant i kontrast: motyw i zapis', (tester) async {
    final preferencje = await uruchom(tester);
    await tester.tap(find.text('Wierny'));
    await tester.tap(find.text('Wysoki'));
    await tester.pumpAndSettle();
    expect(
      motywEkranu(tester).colorScheme,
      ColorScheme.fromSeed(
        seedColor: kolorZrodlowy,
        dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
        contrastLevel: 1,
      ),
    );
    expect(
      motywEkranu(tester).extension<KoloryStatusow>(),
      KoloryStatusow.zharmonizowane(
        zrodlo: kolorZrodlowy,
        jasnosc: Brightness.light,
        kontrast: 1,
      ),
    );
    expect(preferencje.getString(WybranyAkcent.kluczWariantu), 'fidelity');
    expect(preferencje.getDouble(WybranyAkcent.kluczKontrastu), 1.0);
  });

  testWidgets('zapisane ustawienia: od pierwszej klatki', (tester) async {
    final preferencje = await preferencjeTestowe();
    await preferencje.setString(WybranyAkcent.kluczKoloru, '#43A047');
    await preferencje.setString(WybranyAkcent.kluczWariantu, 'vibrant');
    await preferencje.setDouble(WybranyAkcent.kluczKontrastu, 0.5);
    await uruchom(tester, preferencje: preferencje);
    expect(tester.hasRunningAnimations, isFalse);
    expect(
      motywEkranu(tester).colorScheme,
      ColorScheme.fromSeed(
        seedColor: zielony,
        dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
        contrastLevel: 0.5,
      ),
    );
  });

  testWidgets('nieznane zapisy: wartości początkowe', (tester) async {
    final preferencje = await preferencjeTestowe();
    await preferencje.setString(WybranyAkcent.kluczKoloru, 'zielony');
    await preferencje.setString(WybranyAkcent.kluczWariantu, 'expressive');
    await preferencje.setDouble(WybranyAkcent.kluczKontrastu, 0.3);
    await uruchom(tester, preferencje: preferencje);
    expect(
      motywEkranu(tester).colorScheme,
      motyw(Brightness.light).colorScheme,
    );
  });

  testWidgets('szary: ostrzeżenie o kolorze bez barwy, Wierny je usuwa', (
    tester,
  ) async {
    await uruchom(tester);
    await tester.tap(find.byTooltip('Szary'));
    await tester.pumpAndSettle();
    expect(find.byIcon(ostrzezenie), findsOneWidget);
    expect(find.textContaining('Ten kolor jest prawie szary.'), findsOneWidget);
    await tester.tap(find.text('Wierny'));
    await tester.pumpAndSettle();
    expect(find.byIcon(ostrzezenie), findsNothing);
  });

  testWidgets('#33FFDD w wariancie Wierny: słaby kontrast w ciemnym', (
    tester,
  ) async {
    final preferencje = await preferencjeTestowe();
    await preferencje.setString(WybranyAkcent.kluczKoloru, '#33FFDD');
    await preferencje.setString(WybranyAkcent.kluczWariantu, 'fidelity');
    await uruchom(tester, preferencje: preferencje);
    expect(find.byTooltip('Własny kolor #33FFDD'), findsOneWidget);
    expect(
      find.text(
        'Słaby kontrast w ciemnym motywie: onPrimaryContainer / '
        'primaryContainer ma 4,47:1, zalecane co najmniej 4,5:1.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Średni'));
    await tester.pumpAndSettle();
    expect(find.byIcon(ostrzezenie), findsNothing);
  });

  testWidgets('ostrzeżenie po angielsku: liczby z kropką', (tester) async {
    final preferencje = await preferencjeTestowe();
    await preferencje.setString(WybranyAkcent.kluczKoloru, '#33FFDD');
    await preferencje.setString(WybranyAkcent.kluczWariantu, 'fidelity');
    await uruchom(tester, preferencje: preferencje, jezyk: const Locale('en'));
    expect(
      find.text(
        'Low contrast in the dark theme: onPrimaryContainer / '
        'primaryContainer is 4.47:1, at least 4.5:1 is recommended.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('kolor systemu: przełącznik, zapis „system”', (tester) async {
    const systemowy = Color(0xFF0075FF);
    final preferencje = await uruchom(tester, systemowy: systemowy);
    expect(find.text('Kolor akcentu systemu'), findsOneWidget);
    expect(find.text('#0075FF'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(preferencje.getString(WybranyAkcent.kluczKoloru), 'system');
    expect(
      motywEkranu(tester).colorScheme,
      ColorScheme.fromSeed(seedColor: systemowy),
    );
    // Wyłączenie: ten sam kolor, już jako wybrany przez użytkownika.
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(preferencje.getString(WybranyAkcent.kluczKoloru), '#0075FF');
    expect(find.byTooltip('Własny kolor #0075FF'), findsOneWidget);
  });

  testWidgets('okno własnego koloru: OK zapisuje, anulowanie nie', (
    tester,
  ) async {
    final preferencje = await uruchom(tester);
    await tester.tap(find.text('Własny…'));
    await tester.pumpAndSettle();
    expect(find.text('Własny kolor'), findsOneWidget);
    // Pierwszy suwak to odcień: przesuwamy go na 120° (zieleń).
    tester.widget<Slider>(find.byType(Slider).first).onChanged!(120);
    await tester.pump();
    final oczekiwany = HSVColor.fromColor(kolorZrodlowy).withHue(120).toColor();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    final zapis = preferencje.getString(WybranyAkcent.kluczKoloru)!;
    expect(kolorZTekstu(zapis)!.toARGB32(), oczekiwany.toARGB32());

    await tester.tap(find.text('Własny…'));
    await tester.pumpAndSettle();
    tester.widget<Slider>(find.byType(Slider).first).onChanged!(300);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Anuluj'),
      ),
    );
    await tester.pumpAndSettle();
    expect(preferencje.getString(WybranyAkcent.kluczKoloru), zapis);
  });
}
