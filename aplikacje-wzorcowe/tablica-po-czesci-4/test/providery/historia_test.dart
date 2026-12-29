import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/domena/model.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:tablica/dane/repozytoria_api.dart';
import 'package:tablica/ui/zadania/zadania_projektu.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';

/// Każdy stan, który zobaczyłby obserwator [provider], jako krótki opis.
List<String> historia<T>(
  ProviderContainer kontener,
  ProviderListenable<AsyncValue<T>> provider,
) {
  final wpisy = <String>[];
  kontener.listen(
    provider,
    (_, stan) => wpisy.add(opis(stan)),
    fireImmediately: true,
  );
  return wpisy;
}

String opis<T>(AsyncValue<T> stan) {
  final poprzednia = stan.hasValue ? ', było ${stan.value}' : '';
  return switch (stan) {
    AsyncData(:final value, isLoading: false) => 'dane $value',
    AsyncError(:final error, isLoading: false) =>
      'błąd ${error.runtimeType}$poprzednia',
    _ => 'ładowanie$poprzednia',
  };
}

String opisSesji(StanSesji sesja) => switch (sesja) {
  BrakSesji() => 'brak',
  Zalogowany(:final email) => email,
  SesjaWygasla() => 'wygasła',
};

void main() {
  late AtrapaSerwera serwer;
  late ProviderContainer kontener;

  setUp(() {
    serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    kontener = ProviderContainer.test(
      retry: bezPonawiania,
      overrides: [polaczenieTestowe(serwer.obsluz), bazaTestowa()],
    );
  });

  test('sesja: logowanie, a potem koniec sesji na serwerze', () async {
    final stany = historia(
      kontener,
      sesjaProvider.select((s) => s.whenData(opisSesji)),
    );
    await kontener.read(sesjaProvider.future);
    await kontener
        .read(sesjaProvider.notifier)
        .zaloguj('ala@example.com', AtrapaSerwera.haslo);

    serwer.zakonczSesje(); // „wyloguj wszędzie” na innym urządzeniu
    // Pierwsze zapytanie po końcu sesji: 401, odświeżenie też 401.
    await expectLater(
      kontener.read(repozytoriumProjektowProvider).pobierzProjekty(),
      throwsA(isA<ApiException>()),
    );

    expect(stany, [
      'ładowanie',
      'dane brak',
      'dane ala@example.com',
      'dane wygasła',
    ]);
  });

  test('wylogowanie to nie wygaśnięcie', () async {
    final stany = historia(
      kontener,
      sesjaProvider.select((s) => s.whenData(opisSesji)),
    );
    final sesja = kontener.read(sesjaProvider.notifier);
    await sesja.zaloguj('ala@example.com', AtrapaSerwera.haslo);
    await sesja.wyloguj();

    expect(stany, [
      'ładowanie',
      'dane brak',
      'dane ala@example.com',
      'dane brak',
    ]);
    expect(serwer.zapytania.last, 'POST /api/auth/logout');
  });

  test('synchronizacja: stare dane w czasie ładowania i po błędzie', () async {
    await kontener
        .read(sesjaProvider.notifier)
        .zaloguj('ala@example.com', AtrapaSerwera.haslo);
    final stany = historia(kontener, synchronizacjaProvider(1));
    await kontener.read(synchronizacjaProvider(1).future);

    serwer.bezSieci = true;
    await kontener.read(synchronizacjaProvider(1).notifier).synchronizuj();

    expect(stany, [
      'ładowanie',
      'dane (konflikty: [], wyslane: 0)',
      'ładowanie, było (konflikty: [], wyslane: 0)',
      'błąd ClientException, było (konflikty: [], wyslane: 0)',
    ]);
  });
}
