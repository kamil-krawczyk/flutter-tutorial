import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/l10n/app_localizations.dart';
import 'package:pulpit/m1_2/notatnik.dart';
import 'package:pulpit/m3_2/pasek_stanu.dart';
import 'package:pulpit/m3_2/statystyki.dart';

void main() {
  const teksty = [
    '',
    'jedno',
    'Zażółć gęślą jaźń.\nDruga linia\t z tabulatorem\r\n',
    '  spacje na początku i na końcu  ',
    'emoji 👍🏽 i\u00A0twarda\u3000spacja\u2028separator',
    '\n\n\n',
  ];

  test('C, pętla w Darcie i RegExp z modułu 1.4 liczą tak samo', () {
    for (final tekst in teksty) {
      final wzor = policzRegExp(tekst);
      expect(policzWC(tekst), wzor, reason: tekst);
      expect(policzWDarcie(tekst), wzor, reason: tekst);
    }
  });

  test('pusty tekst: zero słów, jedna linia', () {
    expect(policzWC(''), const Statystyki(slowa: 0, linie: 1));
  });

  test('policzWTle: C działa w osobnym isolate\'cie', () async {
    final tekst = 'ala ma kota\n' * 1000;
    expect(await policzWTle(tekst), policzWC(tekst));
  });

  test('provider liczy dopiero po przerwie w pisaniu', () async {
    final kontener = ProviderContainer();
    addTearDown(kontener.dispose);
    final wyniki = <Statystyki?>[];
    kontener.listen(
      statystykiNotatkiProvider,
      (_, stan) => stan.whenData(wyniki.add),
    );
    final notatnik = kontener.read(notatnikProvider.notifier);
    notatnik.zmienTekst('jedno');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    notatnik.zmienTekst('jedno dwa\ntrzy');
    await kontener.read(statystykiNotatkiProvider.future);
    expect(wyniki, [const Statystyki(slowa: 3, linie: 2)]);
    // Podczas ponownego liczenia value to poprzedni wynik.
    notatnik.zmienTekst('cztery');
    final stan = kontener.read(statystykiNotatkiProvider);
    expect(stan.isLoading, isTrue);
    expect(stan.value, const Statystyki(slowa: 3, linie: 2));
  });

  testWidgets('pasek stanu pokazuje słowa i linie', (tester) async {
    final kontener = ProviderContainer();
    addTearDown(kontener.dispose);
    kontener.read(notatnikProvider.notifier).zmienTekst('a b c\n' * 1500);
    // Provider liczy z opóźnieniem i w Isolate.run, czyli w prawdziwym
    // czasie: budujemy go w runAsync, zanim zegar testu przejmie sterowanie.
    await tester.runAsync(() {
      kontener.listen(statystykiNotatkiProvider, (_, _) {});
      return kontener.read(statystykiNotatkiProvider.future);
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: kontener,
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('pl'),
          home: Scaffold(body: ZPaskiemStanu(child: SizedBox())),
        ),
      ),
    );
    // decimalPattern w polskim: spacja nierozdzielająca między tysiącami.
    expect(find.text('Słowa: 4\u00A0500 · Linie: 1\u00A0501'), findsOneWidget);
  });
}
