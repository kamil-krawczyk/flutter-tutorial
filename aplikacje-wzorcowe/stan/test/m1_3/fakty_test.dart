// Sprawdzenie twierdzeń z modułu 1.3 o AsyncValue, ponawianiu i ref.mounted.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:flutter_test/flutter_test.dart';

var awaria = false;
var wywolania = 0;

final liczbaProvider = FutureProvider<int>((ref) async {
  wywolania++;
  await Future<void>.delayed(const Duration(seconds: 1));
  if (awaria) throw Exception('awaria');
  return wywolania;
});

class Mnoznik extends Notifier<int> {
  @override
  int build() => 1;
  void ustaw(int n) => state = n;
}

final mnoznikProvider = NotifierProvider<Mnoznik, int>(Mnoznik.new);

final iloczynProvider = FutureProvider<int>((ref) async {
  final m = ref.watch(mnoznikProvider);
  await Future<void>.delayed(const Duration(seconds: 1));
  return 10 * m;
});

final egzemplarze = <Object>[];
final zdarzenia = <String>[];

class Licznik extends AsyncNotifier<int> {
  @override
  Future<int> build() async {
    egzemplarze.add(this);
    await Future<void>.delayed(const Duration(seconds: 1));
    return 0;
  }

  Future<void> dodaj() async {
    await Future<void>.delayed(const Duration(seconds: 1));
    zdarzenia.add('mounted: ${ref.mounted}');
    if (!ref.mounted) return;
    state = AsyncData(state.requireValue + 1);
  }

  Future<void> dodajBezSprawdzenia() async {
    await Future<void>.delayed(const Duration(seconds: 1));
    state = AsyncData(state.requireValue + 1);
  }
}

final licznikProvider = AsyncNotifierProvider<Licznik, int>(Licznik.new);

final mountedPoCzekaniu = <bool>[];
final czekajacyProvider = FutureProvider<int>((ref) async {
  await Future<void>.delayed(const Duration(seconds: 1));
  mountedPoCzekaniu.add(ref.mounted);
  return 1;
});

void main() {
  setUp(() {
    awaria = false;
    wywolania = 0;
  });

  testWidgets('pierwsze ładowanie, potem odświeżanie ze starymi danymi', (
    tester,
  ) async {
    final c = ProviderContainer.test();
    c.listen(liczbaProvider, (_, _) {});
    expect(c.read(liczbaProvider), isA<AsyncLoading<int>>());
    expect(c.read(liczbaProvider).value, isNull);
    await tester.pump(const Duration(seconds: 1));
    expect(c.read(liczbaProvider), const AsyncData(1));

    c.invalidate(liczbaProvider);
    final w = c.read(liczbaProvider);
    expect(w, isA<AsyncData<int>>());
    expect(w.isLoading, isTrue);
    expect(w.isRefreshing, isTrue);
    expect(w.value, 1);
    expect(
      w.when(
        data: (d) => 'dane $d',
        error: (_, _) => 'błąd',
        loading: () => 'ładowanie',
      ),
      'dane 1',
    );
    await tester.pump(const Duration(seconds: 1));
    expect(c.read(liczbaProvider).value, 2);
    expect(c.read(liczbaProvider).isLoading, isFalse);
  });

  testWidgets('zmiana zależności: AsyncLoading z poprzednią wartością', (
    tester,
  ) async {
    final c = ProviderContainer.test();
    c.listen(iloczynProvider, (_, _) {});
    await tester.pump(const Duration(seconds: 1));
    c.read(mnoznikProvider.notifier).ustaw(2);
    final w = c.read(iloczynProvider);
    expect(w, isA<AsyncLoading<int>>());
    expect(w.isReloading, isTrue);
    expect(w.value, 10);
    expect(
      w.when(
        data: (d) => 'dane $d',
        error: (_, _) => 'błąd',
        loading: () => 'ładowanie',
      ),
      'ładowanie',
    );
    await tester.pump(const Duration(seconds: 1));
    expect(c.read(iloczynProvider), const AsyncData(20));
  });

  testWidgets('domyślne ponawianie: ładowanie przez ok. 38 s, potem błąd', (
    tester,
  ) async {
    awaria = true;
    final c = ProviderContainer.test();
    c.listen(liczbaProvider, (_, _) {});
    await tester.pump(const Duration(seconds: 1));
    final w = c.read(liczbaProvider);
    expect(w, isA<AsyncLoading<int>>());
    expect(w.retrying, isTrue);
    expect(w.hasError, isTrue);
    expect(w.isLoading, isTrue);
    expect(wywolania, 1);
    // 10 ponowień: 0,2+0,4+0,8+1,6+3,2+5×6,4 = 38,2 s opóźnień + 11 × 1 s pracy
    await tester.pump(const Duration(seconds: 46)); // 47 s
    expect(wywolania, 10);
    await tester.pump(const Duration(seconds: 2)); // 49 s: 11. próba trwa
    expect(wywolania, 11);
    expect(c.read(liczbaProvider), isA<AsyncLoading<int>>());
    await tester.pump(const Duration(seconds: 1)); // 50 s
    final koniec = c.read(liczbaProvider);
    expect(koniec, isA<AsyncError<int>>());
    expect(koniec.retrying, isFalse);
    expect(koniec.value, isNull);
    expect(() => koniec.requireValue, throwsA(isA<ProviderException>()));
  });

  testWidgets('retry: null w kontenerze wyłącza ponawianie', (tester) async {
    awaria = true;
    final c = ProviderContainer.test(retry: (_, _) => null);
    c.listen(liczbaProvider, (_, _) {});
    await tester.pump(const Duration(seconds: 1));
    expect(c.read(liczbaProvider), isA<AsyncError<int>>());
    await tester.pump(const Duration(seconds: 10));
    expect(wywolania, 1);
  });

  testWidgets('błąd odświeżania: AsyncError z poprzednią wartością', (
    tester,
  ) async {
    final c = ProviderContainer.test(retry: (_, _) => null);
    c.listen(liczbaProvider, (_, _) {});
    await tester.pump(const Duration(seconds: 1));
    awaria = true;
    c.invalidate(liczbaProvider);
    await tester.pump(const Duration(seconds: 1));
    final w = c.read(liczbaProvider);
    expect(w, isA<AsyncError<int>>());
    expect(w.value, 1);
    expect(w.hasValue, isTrue);
    expect(w.requireValue, 1);
  });

  testWidgets('notifier żyje dłużej niż jedno build; mounted po dispose', (
    tester,
  ) async {
    egzemplarze.clear();
    zdarzenia.clear();
    final c = ProviderContainer.test();
    c.listen(licznikProvider, (_, _) {});
    await tester.pump(const Duration(seconds: 1));
    c.invalidate(licznikProvider);
    c.read(licznikProvider);
    await tester.pump(const Duration(seconds: 1));
    expect(egzemplarze, hasLength(2));
    expect(identical(egzemplarze[0], egzemplarze[1]), isTrue);

    // przebudowa w trakcie metody: ref w notifierze to już nowy, aktywny ref
    final dodawanie = c.read(licznikProvider.notifier).dodaj();
    c.invalidate(licznikProvider);
    await tester.pump(const Duration(seconds: 1));
    await dodawanie;
    expect(zdarzenia, ['mounted: true']);

    // usunięcie providera w trakcie metody
    final notifier = c.read(licznikProvider.notifier);
    final drugie = notifier.dodaj();
    c.dispose();
    await tester.pump(const Duration(seconds: 1));
    await drugie;
    expect(zdarzenia, ['mounted: true', 'mounted: false']);
  });

  testWidgets('state po dispose rzuca wyjątek', (tester) async {
    final c = ProviderContainer.test();
    c.listen(licznikProvider, (_, _) {});
    await tester.pump(const Duration(seconds: 1));
    Object? blad;
    final operacja = c
        .read(licznikProvider.notifier)
        .dodajBezSprawdzenia()
        .catchError((Object e) => blad = e);
    c.dispose();
    await tester.pump(const Duration(seconds: 1));
    await operacja;
    expect(blad.toString(), contains('Cannot use the Ref of'));
  });

  testWidgets('FutureProvider: ref po przebudowie nie jest mounted', (
    tester,
  ) async {
    mountedPoCzekaniu.clear();
    final c = ProviderContainer.test();
    c.listen(czekajacyProvider, (_, _) {});
    c.invalidate(czekajacyProvider);
    c.read(czekajacyProvider);
    await tester.pump(const Duration(seconds: 1));
    expect(mountedPoCzekaniu, [false, true]);
  });
  testWidgets('błąd odświeżania przy domyślnym ponawianiu', (tester) async {
    final c = ProviderContainer.test();
    c.listen(liczbaProvider, (_, _) {});
    await tester.pump(const Duration(seconds: 1));
    awaria = true;
    c.invalidate(liczbaProvider);
    await tester.pump(const Duration(seconds: 1));
    final w = c.read(liczbaProvider);
    expect(w, isA<AsyncLoading<int>>());
    expect(w.retrying, isTrue);
    expect(w.value, 1);
    expect(w.isReloading, isTrue);
    await tester.pump(const Duration(seconds: 60));
    final k = c.read(liczbaProvider);
    expect(k, isA<AsyncError<int>>());
    expect(k.value, 1);
    expect(wywolania, 12);
    c.invalidate(liczbaProvider);
    await tester.pump(const Duration(seconds: 1));
    // licznik prób nie zeruje się po ręcznym odświeżeniu: brak ponowień
    final p = c.read(liczbaProvider);
    expect(p, isA<AsyncError<int>>());
    expect(p.retrying, isFalse);
    await tester.pump(const Duration(seconds: 60));
    expect(wywolania, 13);
  });
  testWidgets('licznik prób nie zeruje się po udanym ładowaniu', (
    tester,
  ) async {
    awaria = true;
    final c = ProviderContainer.test(
      retry: (proba, _) => proba < 2 ? const Duration(seconds: 1) : null,
    );
    c.listen(liczbaProvider, (_, _) {});
    await tester.pump(const Duration(seconds: 10));
    expect(wywolania, 3); // pierwsza próba + 2 ponowienia
    awaria = false;
    c.invalidate(liczbaProvider);
    await tester.pump(const Duration(seconds: 1));
    expect(c.read(liczbaProvider), const AsyncData(4));
    awaria = true;
    c.invalidate(liczbaProvider);
    await tester.pump(const Duration(seconds: 10));
    // brak ponowień: retry dostaje numer próby 2 i zwraca null
    expect(wywolania, 5);
    expect(c.read(liczbaProvider), isA<AsyncError<int>>());
  });
}
