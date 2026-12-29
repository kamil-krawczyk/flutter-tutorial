import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:tablica/dane/api.dart';
import 'package:tablica/dane/baza.dart';
import 'package:tablica/dane/repozytoria_api.dart';
import 'package:tablica/dane/repozytorium_zadan.dart';
import 'package:tablica/domena/model.dart';
import 'package:tablica/sesja/sesja.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';

final zadanieJson = {
  'id': 7,
  'projectId': 1,
  'title': 'Mleko',
  'done': false,
  'due': null,
  'version': 3,
  'updatedAt': '2026-12-14T10:00:00.000Z',
};

void main() {
  test('projekty z serwera jako Project ze wspólnego pakietu', () async {
    final zapytania = <http.Request>[];
    final container = ProviderContainer.test(
      overrides: [
        polaczenieTestowe((zapytanie) async {
          zapytania.add(zapytanie);
          return odpowiedzJson([
            {
              'id': 1,
              'name': 'Dom',
              'createdAt': '2026-12-14T10:00:00.000Z',
              'role': 'owner',
            },
          ]);
        }),
      ],
    );

    final repozytorium = container.read(repozytoriumProjektowProvider);
    final projekty = await repozytorium.pobierzProjekty();

    expect(projekty.single.name, 'Dom');
    expect(projekty.single.role, ProjectRole.owner);
    final zapytanie = zapytania.single;
    expect(zapytanie.url, Uri.parse('http://localhost:8080/api/projects'));
    expect(zapytanie.headers['x-app-version'], '0.1.0');
  });

  test('zmiany bez sieci czekają w kolejce, także po ponownym '
      'uruchomieniu', () async {
    final katalog = Directory.systemTemp.createTempSync('tablica');
    addTearDown(() => katalog.deleteSync(recursive: true));
    final plik = File('${katalog.path}/tablica.sqlite');
    // Baza w pliku, jak w aplikacji: przeżyje zamknięcie kontenera.
    Override bazaWPliku() => bazaProvider.overrideWith((ref) {
      final baza = BazaTablicy(NativeDatabase(plik));
      ref.onDispose(baza.close);
      return baza;
    });
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');

    final pierwszy = ProviderContainer(
      retry: bezPonawiania,
      overrides: [polaczenieTestowe(serwer.obsluz), bazaWPliku()],
    );
    await pierwszy
        .read(sesjaProvider.notifier)
        .zaloguj('ala@example.com', AtrapaSerwera.haslo);
    final repozytorium = pierwszy.read(repozytoriumZadanProvider);
    await repozytorium.synchronizuj(1); // kopia: Mleko z serwera
    serwer.bezSieci = true;
    await repozytorium.dodaj(1, 'Jajka');
    await repozytorium.ustawZrobione(1, 1, zrobione: true);
    await expectLater(
      repozytorium.synchronizuj(1),
      throwsA(isA<http.ClientException>()),
    );
    pierwszy.dispose(); // koniec aplikacji

    // Ponowne uruchomienie: nowy kontener, ta sama baza, sieć wróciła.
    serwer.bezSieci = false;
    final drugi = ProviderContainer.test(
      retry: bezPonawiania,
      overrides: [polaczenieTestowe(serwer.obsluz), bazaWPliku()],
    );
    await drugi.read(sesjaProvider.future); // sesja z preferencji
    final ponownie = drugi.read(repozytoriumZadanProvider);
    final kopia = await ponownie.obserwuj(1).first;
    expect(kopia.zadania.map((z) => z.title), ['Mleko', 'Jajka']);
    expect(kopia.niewyslane, {1, -1});

    final wynik = await ponownie.synchronizuj(1);

    expect(wynik.wyslane, 2);
    expect(serwer.zadania.values.map((z) => z.title), ['Mleko', 'Jajka']);
    expect(serwer.zadania[1]!.done, isTrue);
    final poSynchronizacji = await ponownie.obserwuj(1).first;
    expect(poSynchronizacji.zadania.map((z) => z.id), [1, 2]);
    expect(poSynchronizacji.oczekujace, 0);
  });

  test('kopia innego użytkownika jest niewidoczna', () async {
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    final container = ProviderContainer.test(
      retry: bezPonawiania,
      overrides: [polaczenieTestowe(serwer.obsluz), bazaTestowa()],
    );
    final sesja = container.read(sesjaProvider.notifier);
    await sesja.zaloguj('ala@example.com', AtrapaSerwera.haslo);
    await container.read(repozytoriumZadanProvider).synchronizuj(1);

    await sesja.wyloguj();
    await sesja.zaloguj('olek@example.com', AtrapaSerwera.haslo);
    final kopia = await container
        .read(repozytoriumZadanProvider)
        .obserwuj(1)
        .first;

    expect(kopia.pobrana, isFalse);
    expect(kopia.zadania, isEmpty);
  });

  test('modele ze wspólnego pakietu nie mają ==', () {
    expect(Task.fromJson(zadanieJson) == Task.fromJson(zadanieJson), isFalse);
  });
}
