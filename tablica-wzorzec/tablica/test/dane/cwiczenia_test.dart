import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:tablica/dane/api.dart';
import 'package:tablica/dane/baza.dart';
import 'package:tablica/dane/konfiguracja.dart';
import 'package:tablica/dane/repozytorium_zadan.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';

void main() {
  test('ćwiczenie 2: adres i wersja z konfiguracji', () async {
    final zapytania = <http.Request>[];
    final container = ProviderContainer.test(
      overrides: [
        konfiguracjaProvider.overrideWithValue((
          adresSerwera: Uri.parse('https://tablica.example.com'),
          zaufaneCa: '',
          wersjaAplikacji: '9.9.9',
        )),
        polaczenieTestowe((zapytanie) async {
          zapytania.add(zapytanie);
          return odpowiedzJson({
            'apiVersion': 1,
            'serverTime': '2026-12-14T12:00:00.000Z',
          });
        }),
      ],
    );

    await container.read(infoSerweraProvider.future);

    expect(
      zapytania.single.url,
      Uri.parse('https://tablica.example.com/api/info'),
    );
    expect(zapytania.single.headers['x-app-version'], '9.9.9');
  });

  const ala = 'ala@example.com';

  test('moduł 2.5, ćwiczenie 1: bez kolejki operacji zmiana ginie', () async {
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    // Serwer odpowie na pobranie zmian dopiero na sygnał testu.
    final odpowiedz = Completer<void>();
    final container = ProviderContainer.test(
      retry: bezPonawiania,
      overrides: [
        polaczenieTestowe((zapytanie) async {
          if (zapytanie.url.path.endsWith('/changes')) await odpowiedz.future;
          return serwer.obsluz(zapytanie);
        }),
        bazaTestowa(),
      ],
    );
    await container
        .read(sesjaProvider.notifier)
        .zaloguj(ala, AtrapaSerwera.haslo);
    final baza = container.read(bazaProvider);

    // Synchronizacja bez kolejki: wczytaj, uzgodnij z serwerem, zapisz.
    final kopiaSynchronizacji = await baza.wczytaj(1, ala);
    final synchronizacja = synchronize(
      container.read(apiProvider),
      kopiaSynchronizacji,
    ).then((_) => baza.zapisz(kopiaSynchronizacji, ala));
    // W tym czasie użytkownik dodaje zadanie, też bez kolejki.
    final kopiaDodania = await baza.wczytaj(1, ala);
    kopiaDodania.add(const NewTask(title: 'Jajka'));
    await baza.zapisz(kopiaDodania, ala);
    odpowiedz.complete();
    await synchronizacja;

    final koniec = await baza.wczytaj(1, ala);
    expect(koniec.tasks.values.map((z) => z.title), ['Mleko']);
    expect(koniec.pending, isEmpty);
  });

  test('moduł 2.5, ćwiczenie 1: z kolejką operacji zmiana czeka', () async {
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    final odpowiedz = Completer<void>();
    final container = ProviderContainer.test(
      retry: bezPonawiania,
      overrides: [
        polaczenieTestowe((zapytanie) async {
          if (zapytanie.url.path.endsWith('/changes')) await odpowiedz.future;
          return serwer.obsluz(zapytanie);
        }),
        bazaTestowa(),
      ],
    );
    await container
        .read(sesjaProvider.notifier)
        .zaloguj(ala, AtrapaSerwera.haslo);
    final repozytorium = container.read(repozytoriumZadanProvider);

    final synchronizacja = repozytorium.synchronizuj(1);
    final dodanie = repozytorium.dodaj(1, 'Jajka');
    odpowiedz.complete();
    await synchronizacja;
    await dodanie;

    final koniec = await container.read(bazaProvider).wczytaj(1, ala);
    expect(
      koniec.tasks.values.map((z) => z.title),
      unorderedEquals(['Mleko', 'Jajka']),
    );
    expect(koniec.pending, hasLength(1));
  });

  test('moduł 2.5, ćwiczenie 3: odrzucona zmiana nie blokuje kolejki', () async {
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    final container = ProviderContainer.test(
      retry: bezPonawiania,
      overrides: [polaczenieTestowe(serwer.obsluz), bazaTestowa()],
    );
    await container
        .read(sesjaProvider.notifier)
        .zaloguj(ala, AtrapaSerwera.haslo);
    final repozytorium = container.read(repozytoriumZadanProvider);
    await repozytorium.synchronizuj(1);
    // Zadanie z za długim tytułem, z pominięciem walidacji w dodaj().
    final baza = container.read(bazaProvider);
    final kopia = await baza.wczytaj(1, ala)
      ..add(NewTask(title: 'x' * 201));
    await baza.zapisz(kopia, ala);
    await repozytorium.ustawZrobione(1, 1, zrobione: true);

    final wynik = await repozytorium.synchronizuj(1);

    // Odrzucone zadanie trafia do raportu i znika z kopii, a zmiana Mleka,
    // która stała za nim w kolejce, dociera na serwer.
    expect(wynik.konflikty, hasLength(1));
    expect(serwer.zadania[1]!.done, isTrue);
    expect((await baza.wczytaj(1, ala)).pending, isEmpty);
  });
}
