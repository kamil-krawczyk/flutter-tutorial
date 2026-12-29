import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:tablica/dane/api.dart';
import 'package:tablica/dane/repozytoria_api.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:tablica/ui/projekty/projekty.dart';
import 'package:tablica/ui/zadania/zadania_projektu.dart';

import '../atrapy.dart';

void main() {
  final dom = nowyProjekt(1, 'Dom');
  final praca = nowyProjekt(2, 'Praca');

  test('projekt z gotowej listy: nadpisany FutureProvider', () async {
    final kontener = ProviderContainer.test(
      overrides: [
        projektyProvider.overrideWithValue(AsyncData([dom, praca])),
      ],
    );
    kontener.listen(projektProvider(2), (_, _) {});
    kontener.listen(projektProvider(99), (_, _) {});

    expect(await kontener.read(projektProvider(2).future), praca);
    expect(await kontener.read(projektProvider(99).future), isNull);
  });

  test('błąd listy przechodzi na projekt', () async {
    final kontener = ProviderContainer.test(
      retry: bezPonawiania,
      overrides: [
        projektyProvider.overrideWithValue(
          AsyncError(http.ClientException('brak sieci'), StackTrace.empty),
        ),
      ],
    );
    kontener.listen(projektProvider(1), (_, _) {});

    await expectLater(
      kontener.read(projektProvider(1).future),
      throwsA(isA<http.ClientException>()),
    );
  });

  test('atrapa repozytorium i notifiera: nowa sesja, nowe pobranie', () async {
    final repozytorium = RepozytoriumProjektowTestowe([dom]);
    final kontener = ProviderContainer.test(
      overrides: [
        repozytoriumProjektowProvider.overrideWithValue(repozytorium),
        sesjaProvider.overrideWith(
          () => SesjaTestowa(const Zalogowany('ala@example.com')),
        ),
      ],
    );
    await kontener.read(sesjaProvider.future);
    kontener.listen(projektyProvider, (_, _) {});
    expect(await kontener.read(projektyProvider.future), [dom]);

    repozytorium.projekty = [praca];
    await kontener
        .read(sesjaProvider.notifier)
        .zaloguj('olek@example.com', 'dowolne');

    expect(await kontener.read(projektyProvider.future), [praca]);
    expect(repozytorium.pobrania, 2);
  });

  test('cała rodzina albo jeden jej członek', () async {
    final kontener = ProviderContainer.test(
      overrides: [
        // Każdy projekt nazywa się „Projekt <id>”…
        projektProvider.overrideWith(
          (ref, id) async => nowyProjekt(id, 'Projekt $id'),
        ),
        // …poza projektem 7, do którego nie masz dostępu.
        projektProvider(7).overrideWithValue(const AsyncData(null)),
      ],
    );
    kontener.listen(projektProvider(3), (_, _) {});
    kontener.listen(projektProvider(7), (_, _) {});

    expect((await kontener.read(projektProvider(3).future))?.name, 'Projekt 3');
    expect(await kontener.read(projektProvider(7).future), isNull);
  });

  test('rodzina notifierów: podmieniony tylko build', () async {
    final kontener = ProviderContainer.test(
      overrides: [
        synchronizacjaProvider.overrideWithBuild(
          (ref, notifier) async =>
              (wyslane: notifier.projektId, konflikty: <String>[]),
        ),
      ],
    );
    kontener.listen(synchronizacjaProvider(5), (_, _) {});

    final wynik = await kontener.read(synchronizacjaProvider(5).future);
    expect(wynik.wyslane, 5);
  });
}
