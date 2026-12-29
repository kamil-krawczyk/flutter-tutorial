import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_4/kontrast.dart';
import 'package:jezyki_i_motywy/m2_6/ustawienia_dostepnosci.dart';
import 'package:material_ui/material_ui.dart';

import 'pomocnicze.dart';

const skorki = ['domyslna', 'kompaktowa', 'marka'];
const jezyki = ['pl', 'en', 'ar'];
const tryby = [ThemeMode.light, ThemeMode.dark];

void main() {
  wczytajSkorkiRaz();

  group('ustawienia', () {
    testWidgets('bez zapisu skala tekstu jest systemowa', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await uruchom(tester);
      expect(MediaQuery.textScalerOf(ekran(tester)).scale(10), 15);
      expect(find.text('System: 150% · aplikacja: 150%'), findsOneWidget);
    });

    testWidgets('wybrana skala zastępuje systemową i się zapisuje', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final zapis = await uruchom(tester);
      await tester.tap(find.text('200%'));
      await tester.pumpAndSettle();
      expect(MediaQuery.textScalerOf(ekran(tester)).scale(10), 20);
      expect(find.text('System: 150% · aplikacja: 200%'), findsOneWidget);
      expect(zapis.getDouble(UstawieniaDostepnosci.kluczSkali), 2.0);

      await tester.tap(find.text('Jak w systemie'));
      await tester.pumpAndSettle();
      expect(MediaQuery.textScalerOf(ekran(tester)).scale(10), 15);
      expect(zapis.getDouble(UstawieniaDostepnosci.kluczSkali), isNull);
    });

    testWidgets('przełącznik kontrastu wybiera highContrastTheme', (
      tester,
    ) async {
      await uruchom(tester);
      expect(schemat(tester), motywy(tester).zwykle.jasny.colorScheme);
      await tester.tap(find.byType(SwitchListTile).at(0));
      await tester.pumpAndSettle();
      expect(MediaQuery.highContrastOf(ekran(tester)), isTrue);
      expect(schemat(tester), motywy(tester).kontrastowe.jasny.colorScheme);
    });

    for (final tryb in tryby) {
      testWidgets('wysoki kontrast z systemu, ${tryb.name}', (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(highContrast: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await uruchom(tester, tryb: tryb);
        final oczekiwany = tryb == ThemeMode.dark
            ? motywy(tester).kontrastowe.ciemny
            : motywy(tester).kontrastowe.jasny;
        expect(schemat(tester), oczekiwany.colorScheme);
        // Przełącznik jest wyłączony, ale system i tak wygrywa.
        expect(find.text('System: włączony · aplikacja: włączony'), findsOne);
      });
    }

    testWidgets('kontrastowe motywy mają mocniejsze pary tekstu', (
      tester,
    ) async {
      await uruchom(tester);
      final m = motywy(tester);
      for (final (zwykly, wysoki) in [
        (m.zwykle.jasny, m.kontrastowe.jasny),
        (m.zwykle.ciemny, m.kontrastowe.ciemny),
      ]) {
        for (final (i, para) in paryTekstu(wysoki.colorScheme).indexed) {
          final przed = paryTekstu(zwykly.colorScheme)[i];
          expect(
            kontrast(para.tresc, para.tlo),
            greaterThan(kontrast(przed.tresc, przed.tlo)),
            reason: para.nazwa,
          );
        }
      }
    });

    testWidgets('pogrubienie dociera do każdego Text', (tester) async {
      await uruchom(tester);
      await tester.tap(find.byType(SwitchListTile).at(1));
      await tester.pumpAndSettle();
      final akapity = tester.renderObjectList<RenderParagraph>(
        find.descendant(
          of: find.byType(ListView),
          matching: find.byType(RichText),
        ),
      );
      expect(akapity, isNotEmpty);
      for (final akapit in akapity) {
        expect(akapit.text.style?.fontWeight, FontWeight.bold);
      }
    });

    testWidgets('start z zapisanymi ustawieniami', (tester) async {
      final zapis = await preferencjeDostepnosci();
      await zapis.setDouble(UstawieniaDostepnosci.kluczSkali, 1.5);
      await zapis.setBool(UstawieniaDostepnosci.kluczKontrastu, true);
      await uruchom(tester, preferencje: zapis);
      expect(MediaQuery.textScalerOf(ekran(tester)).scale(10), 15);
      expect(schemat(tester), motywy(tester).kontrastowe.jasny.colorScheme);
    });

    testWidgets('skala spoza listy: jak w systemie', (tester) async {
      final zapis = await preferencjeDostepnosci();
      await zapis.setDouble(UstawieniaDostepnosci.kluczSkali, 3.0);
      await uruchom(tester, preferencje: zapis);
      expect(MediaQuery.textScalerOf(ekran(tester)).scale(10), 10);
    });
  });

  group('tekst 200%', () {
    for (final skorka in skorki) {
      for (final jezyk in jezyki) {
        for (final rozmiar in [const Size(800, 600), const Size(400, 800)]) {
          testWidgets('$skorka, $jezyk, ${rozmiar.width.toInt()} px', (
            tester,
          ) async {
            tester.platformDispatcher.textScaleFactorTestValue = 2;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
            await uruchom(
              tester,
              jezyk: jezyk,
              skorka: skorka,
              rozmiar: rozmiar,
            );
            final wynik = await przejrzyjEkran(tester);
            expect(wynik.wyjatki, isEmpty);
            expect(wynik.uciete, isEmpty);
          });
        }
      }
    }
  });

  group('wytyczne', () {
    for (final skorka in skorki) {
      for (final tryb in tryby) {
        for (final wysoki in [false, true]) {
          for (final jezyk in jezyki) {
            final opis =
                '$skorka, ${tryb.name}, $jezyk'
                '${wysoki ? ', wysoki kontrast' : ''}';
            testWidgets('kontrast tekstu i etykiety: $opis', (tester) async {
              final semantyka = tester.ensureSemantics();
              final zapis = await preferencjeDostepnosci();
              await zapis.setBool(UstawieniaDostepnosci.kluczKontrastu, wysoki);
              await uruchom(
                tester,
                jezyk: jezyk,
                skorka: skorka,
                tryb: tryb,
                preferencje: zapis,
              );
              await expectLater(tester, meetsGuideline(textContrastGuideline));
              await expectLater(
                tester,
                meetsGuideline(labeledTapTargetGuideline),
              );
              semantyka.dispose();
            });
          }
        }
      }
    }

    for (final skorka in skorki) {
      testWidgets('cele kliknięcia co najmniej 24×24: $skorka', (tester) async {
        final semantyka = tester.ensureSemantics();
        await uruchom(tester, skorka: skorka);
        await expectLater(tester, meetsGuideline(celKlikniecia24));
        semantyka.dispose();
      }, variant: TargetPlatformVariant.desktop());
    }

    for (final skorka in ['domyslna', 'marka']) {
      testWidgets('cele kliknięcia 48×48 na Androidzie: $skorka', (
        tester,
      ) async {
        final semantyka = tester.ensureSemantics();
        await uruchom(tester, skorka: skorka);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        semantyka.dispose();
      });
    }
  });

  group('fokus', () {
    for (final skorka in skorki) {
      for (final tryb in tryby) {
        testWidgets('obrys fokusu widoczny: $skorka, ${tryb.name}', (
          tester,
        ) async {
          await uruchom(tester, skorka: skorka, tryb: tryb);
          final zapisz = find.widgetWithText(FilledButton, 'Zapisz');
          // Tab aż fokus trafi na przycisk „Zapisz”.
          for (var i = 0; i < 20; i++) {
            if (Focus.of(tester.element(find.text('Zapisz'))).hasFocus) break;
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pump();
          }
          await tester.pumpAndSettle();
          final material = tester.widget<Material>(
            find.descendant(of: zapisz, matching: find.byType(Material)),
          );
          final obrys = (material.shape! as OutlinedBorder).side;
          expect(obrys.width, 2);
          // WCAG 1.4.11: elementy niebędące tekstem co najmniej 3:1.
          expect(
            kontrast(obrys.color, schemat(tester).surface),
            greaterThan(3),
          );
        });
      }
    }
  });
}

/// Minimalny rozmiar celu z WCAG 2.2, kryterium 2.5.8 (poziom AA).
final celKlikniecia24 = MinimumTapTargetGuideline(
  size: const Size(24, 24),
  link: 'https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum',
);
