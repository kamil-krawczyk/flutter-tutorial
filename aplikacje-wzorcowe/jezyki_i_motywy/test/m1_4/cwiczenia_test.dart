import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:jezyki_i_motywy/m1_4/cwiczenie_propozycja.dart';
import 'package:jezyki_i_motywy/m1_4/jezyk.dart';
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

import 'pomocnicze.dart';

/// Ćwiczenie 2: klucz z językiem „dla pewności odświeżenia”.
class _EkranZKluczem extends ConsumerWidget {
  const _EkranZKluczem();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return KeyedSubtree(
      // ❌ Nowy klucz po zmianie języka: nowe elementy i nowy stan.
      key: ValueKey(ref.watch(wybranyJezykProvider)),
      child: Scaffold(
        body: TextField(
          decoration: InputDecoration(labelText: context.l10n.przelaczNotatka),
        ),
      ),
    );
  }
}

void main() {
  tearDown(() => Intl.defaultLocale = null);

  testWidgets('ćwiczenie 1: region z systemu, potem bez niego', (tester) async {
    await uruchom(tester, [const Locale('pl', 'PL'), const Locale('en', 'GB')]);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(wartosc(tester, 'App language (Localizations.localeOf)'), 'en-GB');
    final kontekst = tester.element(find.text('App language'));
    expect(
      MaterialLocalizations.of(kontekst)
          .formatCompactDate(DateTime(2026, 12, 24)),
      '24/12/2026',
    );

    tester.platformDispatcher.localesTestValue = [const Locale('pl', 'PL')];
    await tester.pump();
    expect(wartosc(tester, 'App language (Localizations.localeOf)'), 'en');
    final poZmianie = tester.element(find.text('App language'));
    expect(
      MaterialLocalizations.of(poZmianie)
          .formatCompactDate(DateTime(2026, 12, 24)),
      '12/24/2026',
    );
  });

  testWidgets('ćwiczenie 2: klucz z językiem kasuje stan ekranu', (
    tester,
  ) async {
    await uruchom(tester, [const Locale('pl')], ekran: const _EkranZKluczem());
    await tester.enterText(find.byType(TextField), 'Spotkanie o 10');
    final kontener = ProviderScope.containerOf(
      tester.element(find.byType(TextField)),
    );
    await kontener.read(wybranyJezykProvider.notifier).ustaw('en');
    await tester.pumpAndSettle();
    expect(find.text('Log note'), findsOneWidget);
    expect(find.text('Spotkanie o 10'), findsNothing);
  });

  group('ćwiczenie 3: propozycjaJezyka', () {
    const obslugiwane = [Locale('en'), Locale('pl')];

    test('wybrany polski, system po angielsku: propozycja en_GB', () {
      expect(
        propozycjaJezyka('pl', const [Locale('en', 'GB')], obslugiwane),
        const Locale('en', 'GB'),
      );
    });
    test('wybrany ten sam język co w systemie: brak propozycji', () {
      expect(
        propozycjaJezyka('pl', const [Locale('pl', 'PL')], obslugiwane),
        isNull,
      );
    });
    test('nieznane języki systemu pomija', () {
      expect(
        propozycjaJezyka('en', const [
          Locale('de'),
          Locale('pl', 'PL'),
        ], obslugiwane),
        const Locale('pl', 'PL'),
      );
    });
    test('jak w systemie: brak propozycji', () {
      expect(propozycjaJezyka(null, const [Locale('en')], obslugiwane), isNull);
    });
    test('system bez znanego języka: brak propozycji', () {
      expect(propozycjaJezyka('pl', const [Locale('de')], obslugiwane), isNull);
    });
  });
}
