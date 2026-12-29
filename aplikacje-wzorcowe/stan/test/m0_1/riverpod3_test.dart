// Sprawdzenie twierdzeń z modułu 0.1 o Riverpodzie 3.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

var wywolaniaWyjatek = 0;
final rzucaWyjatek = Provider<int>((ref) {
  wywolaniaWyjatek++;
  throw Exception('awaria');
});

var wywolaniaBlad = 0;
final rzucaBlad = Provider<int>((ref) {
  wywolaniaBlad++;
  throw StateError('błąd programisty');
});

final zdarzenia = <String>[];
final obserwowany = Provider<int>((ref) {
  ref.onCancel(() => zdarzenia.add('onCancel'));
  ref.onResume(() => zdarzenia.add('onResume'));
  ref.onDispose(() => zdarzenia.add('onDispose'));
  zdarzenia.add('build');
  return 42;
}, isAutoDispose: true);

class Wartosc extends ConsumerWidget {
  const Wartosc({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      Text('${ref.watch(obserwowany)}', textDirection: TextDirection.ltr);
}

final zrodlo = NotifierProvider<Liczba, int>(Liczba.new);

class Liczba extends Notifier<int> {
  @override
  int build() => 1;

  void ustaw(int n) => state = n;
}

final parzystosc = Provider<String>(
  (ref) => ref.watch(zrodlo).isEven ? 'parzysta' : 'nieparzysta',
);

final licznik = StateProvider<int>((ref) => 0);

void main() {
  test('wyjątek: ponawianie z rosnącym opóźnieniem', () async {
    final container = ProviderContainer.test();
    container.listen(rzucaWyjatek, (_, _) {}, onError: (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(wywolaniaWyjatek, 1);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    // 0 ms, +200 ms, +400 ms; następna próba dopiero po kolejnych 800 ms
    expect(wywolaniaWyjatek, 3);
    expect(
      () => container.read(rzucaWyjatek),
      throwsA(isA<ProviderException>()),
    );
  });

  test('Error (błąd programisty) nie jest ponawiany', () async {
    final container = ProviderContainer.test();
    container.listen(rzucaBlad, (_, _) {}, onError: (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 1000));
    expect(wywolaniaBlad, 1);
  });

  test('retry zwracające null wyłącza ponawianie', () async {
    wywolaniaWyjatek = 0;
    final container = ProviderContainer.test(retry: (_, _) => null);
    container.listen(rzucaWyjatek, (_, _) {}, onError: (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 1000));
    expect(wywolaniaWyjatek, 1);
  });

  testWidgets('niewidoczny widget wstrzymuje nasłuch', (tester) async {
    Widget drzewo({required bool widoczny}) => ProviderScope(
      child: TickerMode(enabled: widoczny, child: const Wartosc()),
    );
    await tester.pumpWidget(drzewo(widoczny: true));
    expect(zdarzenia, ['build']);
    await tester.pumpWidget(drzewo(widoczny: false));
    await tester.pump(const Duration(seconds: 1));
    // wstrzymany, ale nie usunięty, choć to autoDispose
    expect(zdarzenia, ['build', 'onCancel']);
    await tester.pumpWidget(drzewo(widoczny: true));
    expect(zdarzenia, ['build', 'onCancel', 'onResume']);
  });

  test('równe wartości (==) nie powiadamiają', () {
    final container = ProviderContainer.test();
    final powiadomienia = <String>[];
    container.listen(parzystosc, (_, nowa) => powiadomienia.add(nowa));
    for (final n in [3, 5, 4, 6, 7]) {
      container.read(zrodlo.notifier).ustaw(n);
      container.read(parzystosc);
    }
    expect(powiadomienia, ['parzysta', 'nieparzysta']);
  });

  test('ręczny Provider domyślnie nie jest autoDispose', () {
    expect(parzystosc.isAutoDispose, isFalse);
    expect(obserwowany.isAutoDispose, isTrue);
  });

  test('StateProvider tylko z legacy.dart', () {
    final container = ProviderContainer.test();
    container.read(licznik.notifier).state++;
    expect(container.read(licznik), 1);
  });
}
