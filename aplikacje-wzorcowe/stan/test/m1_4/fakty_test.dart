// Sprawdzenie twierdzeń z modułu 1.4 o rodzinach i cyklu życia.
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stan/m1_4/pamiec_podreczna.dart';

final zdarzenia = <String>[];

/// Klasa bez własnego ==: dwa obiekty z tym samym tekstem są różne.
class Filtr {
  Filtr(this.tekst);
  final String tekst;
}

var wywolaniaFiltra = 0;
final wynikProvider = FutureProvider.family<String, Filtr>((ref, f) async {
  wywolaniaFiltra++;
  await Future<void>.delayed(const Duration(milliseconds: 100));
  return f.tekst;
});

var wywolaniaRekordu = 0;
final rekordProvider = Provider.family<String, ({int od, int ile})>((ref, a) {
  wywolaniaRekordu++;
  return '${a.od}+${a.ile}';
});

var awaria = true;
var proby = 0;
Duration? dwaRazy(int n, Object _) => n < 2 ? const Duration(seconds: 1) : null;

final zawodnyProvider = FutureProvider.autoDispose<int>((ref) async {
  proby++;
  if (awaria) throw Exception('awaria');
  return proby;
}, retry: dwaRazy);

final zawodnyTrwalyProvider = FutureProvider<int>((ref) async {
  proby++;
  if (awaria) throw Exception('awaria');
  return proby;
}, retry: dwaRazy);

class Licznik extends Notifier<int> {
  @override
  int build() {
    ref.onDispose(() => zdarzenia.add('onDispose'));
    return 0;
  }

  void dodaj() => state++;
}

final licznikAutoProvider = NotifierProvider.autoDispose<Licznik, int>(
  Licznik.new,
);

final kwadratProvider = Provider.family<int, int>((ref, n) {
  zdarzenia.add('kwadrat $n');
  ref.onDispose(() => zdarzenia.add('onDispose $n'));
  return n * n;
});

final zapamietanyProvider = Provider.autoDispose<int>((ref) {
  ref.zachowajPrzez(const Duration(seconds: 30));
  ref.onDispose(() => zdarzenia.add('zapamiętany onDispose'));
  return 1;
});

void main() {
  setUp(zdarzenia.clear);

  testWidgets('argument bez ==: każda przebudowa to nowy provider', (
    tester,
  ) async {
    wywolaniaFiltra = 0;
    await tester.pumpWidget(
      ProviderScope(
        child: Consumer(
          builder: (context, ref, _) {
            // Celowy błąd z modułu 1.4; riverpod_lint go wykrywa.
            // ignore: riverpod_lint/provider_parameters
            final wynik = ref.watch(wynikProvider(Filtr('a')));
            return Text(
              wynik.value ?? 'ładowanie',
              textDirection: TextDirection.ltr,
            );
          },
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('ładowanie'), findsOneWidget);
    expect(wywolaniaFiltra, greaterThanOrEqualTo(5));
    expect(Filtr('a') == Filtr('a'), isFalse);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('rekord jako argument: == po polach', () {
    wywolaniaRekordu = 0;
    final c = ProviderContainer.test();
    c.read(rekordProvider((od: 0, ile: 10)));
    c.read(rekordProvider((od: 0, ile: 10)));
    expect(wywolaniaRekordu, 1);
    expect(rekordProvider((od: 0, ile: 10)), rekordProvider((od: 0, ile: 10)));
  });

  test('read notifiera autoDispose bez słuchacza: stan ginie', () async {
    final c = ProviderContainer.test();
    c.read(licznikAutoProvider.notifier).dodaj();
    expect(c.read(licznikAutoProvider), 1); // jeszcze w tym samym zdarzeniu
    await c.pump();
    expect(zdarzenia, ['onDispose']);
    expect(c.read(licznikAutoProvider), 0);
  });

  test('onDispose także przy każdym przeliczeniu; invalidate rodziny', () {
    final c = ProviderContainer.test();
    c.listen(kwadratProvider(2), (_, _) {});
    c.listen(kwadratProvider(3), (_, _) {});
    c.invalidate(kwadratProvider);
    c.read(kwadratProvider(2));
    c.read(kwadratProvider(3));
    expect(zdarzenia.take(2), ['kwadrat 2', 'kwadrat 3']);
    expect(
      zdarzenia.sublist(2, 4),
      unorderedEquals(['onDispose 2', 'onDispose 3']),
    );
    expect(zdarzenia.skip(4), ['kwadrat 2', 'kwadrat 3']);
  });

  testWidgets('zachowajPrzez: 30 s bez słuchaczy, odliczanie od nowa', (
    tester,
  ) async {
    final c = ProviderContainer.test();
    var sub = c.listen(zapamietanyProvider, (_, _) {});
    sub.close();
    await tester.pump(const Duration(seconds: 20));
    expect(c.allProviders(), hasLength(1));
    // powrót przed upływem czasu zatrzymuje odliczanie
    sub = c.listen(zapamietanyProvider, (_, _) {});
    await tester.pump(const Duration(seconds: 20));
    sub.close();
    await tester.pump(const Duration(seconds: 29));
    expect(c.allProviders(), hasLength(1));
    await tester.pump(const Duration(seconds: 2));
    expect(c.allProviders(), isEmpty);
    expect(zdarzenia, ['zapamiętany onDispose']);
  });

  testWidgets('zachowajPrzez: wstrzymany słuchacz nie pozwala usunąć', (
    tester,
  ) async {
    final c = ProviderContainer.test();
    final sub = c.listen(zapamietanyProvider, (_, _) {});
    sub.pause();
    await tester.pump(const Duration(seconds: 40));
    expect(c.allProviders(), hasLength(1));
    sub.resume();
    sub.close();
    await tester.pump(const Duration(seconds: 1));
    // link zamknięty po 30 s wstrzymania: teraz bez słuchaczy znika od razu
    expect(c.allProviders(), isEmpty);
  });

  testWidgets('licznik ponowień: invalidate nie zeruje, asReload zeruje', (
    tester,
  ) async {
    awaria = true;
    proby = 0;
    final c = ProviderContainer.test();
    c.listen(zawodnyTrwalyProvider, (_, _) {});
    await tester.pump(const Duration(seconds: 5));
    expect(proby, 3); // próba i 2 ponowienia
    c.invalidate(zawodnyTrwalyProvider);
    await tester.pump(const Duration(seconds: 5));
    expect(proby, 4); // jedna próba, bez ponowień
    c.invalidate(zawodnyTrwalyProvider, asReload: true);
    await tester.pump(const Duration(seconds: 5));
    expect(proby, 7); // znowu próba i 2 ponowienia
  });

  testWidgets('licznik ponowień: usunięty provider autoDispose zaczyna od 0', (
    tester,
  ) async {
    awaria = true;
    proby = 0;
    final c = ProviderContainer.test();
    var sub = c.listen(zawodnyProvider, (_, _) {});
    await tester.pump(const Duration(seconds: 5));
    expect(proby, 3);
    sub.close();
    await tester.pump(const Duration(seconds: 1));
    expect(c.allProviders(), isEmpty);
    sub = c.listen(zawodnyProvider, (_, _) {});
    await tester.pump(const Duration(seconds: 5));
    expect(proby, 6);
    sub.close();
    await tester.pump(const Duration(seconds: 1));
  });
}
