import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tablica/ui/ustawienia/ustawienia.dart';
import 'package:tablica/ui/ustawienia/wyglad.dart';
import 'package:tablica/wspolne/motyw.dart';
import 'package:tablica/wspolne/skorki.dart';
import 'package:tablica/wspolne/tokeny.dart';

import '../golden/pomocnicze.dart';
import '../pomocnicze.dart';

/// Współczynnik kontrastu WCAG dwóch kolorów (moduł 2.4).
double kontrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
}

/// Motyw, który widzi widget znaleziony przez [szukany].
ThemeData motywEkranu(WidgetTester tester, Finder szukany) =>
    Theme.of(tester.element(szukany));

/// Jasny i ciemny motyw, zwykły i wysoki kontrast.
final wariantyKontrastu = ValueVariant({
  for (final tryb in [ThemeMode.light, ThemeMode.dark])
    for (final wysoki in [false, true]) (tryb, wysoki),
});

void main() {
  group('zapis', () {
    test('wygląd wraca z JSON bez zmian', () {
      const wyglad = Wyglad(
        akcent: 'zielony',
        skorka: 'ostra',
        skalaTekstu: 1.5,
        wysokiKontrast: true,
        wiekszeKontrolki: true,
      );
      expect(Wyglad.zJson(wyglad.doJson()), wyglad);
    });

    test('nieznane wartości: domyślne, reszta zostaje', () {
      final wyglad = Wyglad.zJson(
        '{"akcent": "rozowy", "skorka": "ostra", "skalaTekstu": 1.25, '
        '"wysokiKontrast": "tak"}',
      );
      expect(wyglad, const Wyglad(skorka: 'ostra'));
    });

    test('skala zapisana jako liczba całkowita', () {
      expect(Wyglad.zJson('{"skalaTekstu": 2}').skalaTekstu, 2.0);
    });

    test('zepsuty zapis: wygląd domyślny', () {
      expect(Wyglad.zJson('{"akcent": '), const Wyglad());
      expect(Wyglad.zJson('[]'), const Wyglad());
    });

    test('wybór przetrwa ponowne uruchomienie', () async {
      final pierwszy = ProviderContainer.test();
      await pierwszy
          .read(ustawieniaWygladuProvider.notifier)
          .zmien((w) => w.copyWith(akcent: 'czerwony', skalaTekstu: 2.0));
      await pierwszy
          .read(ustawieniaWygladuProvider.notifier)
          .zmien((w) => w.copyWith(skalaTekstu: null));
      pierwszy.dispose();

      final drugi = ProviderContainer.test();
      expect(
        await drugi.read(ustawieniaWygladuProvider.future),
        const Wyglad(akcent: 'czerwony'),
      );
    });
  });

  group('motywy', () {
    test('statusy czytelne na tle w każdym akcencie i skórce', () {
      final zrodla = [...akcenty.values, for (final s in skorki) ?s.marka];
      for (final zrodlo in zrodla) {
        for (final jasnosc in Brightness.values) {
          for (final poziom in [0.0, 1.0]) {
            final m = motyw(jasnosc, zrodlo: zrodlo, kontrast: poziom);
            final statusy = m.extension<KoloryStatusow>()!;
            for (final status in [statusy.sukces, statusy.ostrzezenie]) {
              // Tekst „Czeka na wysłanie” na tle listy i wybranego wiersza.
              for (final tlo in [
                m.colorScheme.surface,
                m.colorScheme.surfaceContainerHighest,
              ]) {
                expect(
                  kontrast(status.kolor, tlo),
                  greaterThanOrEqualTo(4.5),
                  reason: '$zrodlo $jasnosc $poziom',
                );
              }
            }
          }
        }
      }
    });

    testWidgets('wybrany wiersz czytelny także w wysokim kontraście', (
      tester,
    ) async {
      final (tryb, wysoki) = wariantyKontrastu.currentValue!;
      final semantyka = tester.ensureSemantics();
      await pokaz(
        tester,
        adres: '/projekty/1?zadanie=1',
        rozmiar: const Size(1280, 800),
        tryb: tryb,
        wyglad: Wyglad(wysokiKontrast: wysoki),
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantyka.dispose();
      await rozbierz(tester);
    }, variant: wariantyKontrastu);

    testWidgets('wysoki kontrast z ustawień i z systemu', (tester) async {
      await pokaz(
        tester,
        adres: '/projekty',
        rozmiar: const Size(800, 600),
        wyglad: const Wyglad(wysokiKontrast: true),
      );
      final ekran = find.text('Dom');
      final kontener = ProviderScope.containerOf(tester.element(ekran));
      final motywy = kontener.read(motywyProvider);
      // Theme.of daje kopię z typografią języka: porównujemy palety.
      expect(
        motywEkranu(tester, ekran).colorScheme,
        motywy.kontrastowyJasny.colorScheme,
      );

      await kontener
          .read(ustawieniaWygladuProvider.notifier)
          .zmien((w) => w.copyWith(wysokiKontrast: false));
      await tester.pumpAndSettle();
      expect(motywEkranu(tester, ekran).colorScheme, motywy.jasny.colorScheme);

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(highContrast: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpAndSettle();
      expect(
        motywEkranu(tester, ekran).colorScheme,
        motywy.kontrastowyJasny.colorScheme,
      );
      await rozbierz(tester);
    });

    testWidgets('skala z ustawień zastępuje systemową', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pokaz(tester, adres: '/projekty', rozmiar: const Size(800, 600));
      final ekran = find.text('Dom');
      double skala() =>
          MediaQuery.textScalerOf(tester.element(ekran)).scale(10) / 10;
      expect(skala(), 1.5);

      final kontener = ProviderScope.containerOf(tester.element(ekran));
      await kontener
          .read(ustawieniaWygladuProvider.notifier)
          .zmien((w) => w.copyWith(skalaTekstu: 2.0));
      await tester.pumpAndSettle();
      expect(skala(), 2.0);
      await rozbierz(tester);
    });

    testWidgets('większe kontrolki: cele 48 px na desktopie', (tester) async {
      Size przycisk() => tester.getSize(
        find.widgetWithIcon(IconButton, Icons.settings_outlined),
      );
      await pokaz(tester, adres: '/projekty', rozmiar: const Size(800, 600));
      expect(przycisk(), const Size(40, 40));
      await rozbierz(tester);

      await pokaz(
        tester,
        adres: '/projekty',
        rozmiar: const Size(800, 600),
        wyglad: const Wyglad(wiekszeKontrolki: true),
      );
      expect(przycisk(), const Size(48, 48));
      await rozbierz(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  });

  group('ekran ustawień', () {
    testWidgets('akcent: zapis i nowa paleta', (tester) async {
      await pokaz(tester, adres: '/ustawienia', rozmiar: const Size(800, 1600));
      final tytul = find.text('Ustawienia');
      await tester.tap(find.byTooltip('zielony'));
      await tester.pumpAndSettle();
      expect(
        motywEkranu(tester, tytul).colorScheme.primary,
        motyw(
          Brightness.light,
          zrodlo: akcenty['zielony']!,
        ).colorScheme.primary,
      );
      final zapis = await SharedPreferencesAsync().getString(
        UstawieniaWygladu.klucz,
      );
      expect(Wyglad.zJson(zapis!).akcent, 'zielony');
      await rozbierz(tester);
    });

    testWidgets('skórka marki: własne kolory, akcent wyłączony', (
      tester,
    ) async {
      await pokaz(tester, adres: '/ustawienia', rozmiar: const Size(800, 1600));
      await tester.tap(find.text('Zielona Dolina (marka klienta)'));
      await tester.pumpAndSettle();
      expect(find.text('Ta skórka ma własne kolory.'), findsOneWidget);
      final czerwony = tester.widget<IconButton>(
        find.ancestor(
          of: find.byTooltip('czerwony'),
          matching: find.byType(IconButton),
        ),
      );
      expect(czerwony.onPressed, isNull);
      expect(
        motywEkranu(tester, find.text('Ustawienia')).colorScheme.primary,
        motyw(
          Brightness.light,
          zrodlo: skorka('marka').marka!,
          wariant: DynamicSchemeVariant.fidelity,
        ).colorScheme.primary,
      );
      await rozbierz(tester);
    });
  });
}
