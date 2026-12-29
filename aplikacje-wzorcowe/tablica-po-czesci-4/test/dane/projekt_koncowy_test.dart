import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/dane/baza.dart';
import 'package:tablica/dane/repozytoria_api.dart';
import 'package:tablica/dane/repozytorium_zadan.dart';
import 'package:tablica/domena/model.dart';
import 'package:tablica/domena/repozytoria.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:tablica/ui/zadania/zadania_projektu.dart';
import 'package:taskboard_shared/taskboard_shared.dart' show PendingCreate;

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';

/// Kontener z atrapą serwera i bazą w pamięci, z zalogowaną Alą.
Future<ProviderContainer> kontenerAli(AtrapaSerwera serwer) async {
  final kontener = ProviderContainer.test(
    retry: bezPonawiania,
    overrides: [polaczenieTestowe(serwer.obsluz), bazaTestowa()],
  );
  await kontener
      .read(sesjaProvider.notifier)
      .zaloguj('ala@example.com', AtrapaSerwera.haslo);
  return kontener;
}

void main() {
  group('kopie per użytkownik', () {
    test('kolejka Ali przeżywa synchronizację Olka', () async {
      final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
      final kontener = await kontenerAli(serwer);
      final sesja = kontener.read(sesjaProvider.notifier);
      await kontener.read(repozytoriumZadanProvider).synchronizuj(1);
      serwer.bezSieci = true;
      await kontener.read(repozytoriumZadanProvider).dodaj(1, 'Jajka');
      serwer.bezSieci = false;

      // Sesja Ali się skończyła (bez wylogowania), loguje się Olek.
      await sesja.wyloguj();
      await sesja.zaloguj('olek@example.com', AtrapaSerwera.haslo);
      await kontener.read(repozytoriumZadanProvider).synchronizuj(1);
      await sesja.wyloguj();
      await sesja.zaloguj('ala@example.com', AtrapaSerwera.haslo);

      final kopia = await kontener
          .read(repozytoriumZadanProvider)
          .obserwuj(1)
          .first;
      expect(kopia.zadania.map((z) => z.title), ['Mleko', 'Jajka']);
      expect(kopia.oczekujace, 1);
    });

    test('usunKopie usuwa tylko kopie tego użytkownika', () async {
      final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
      final kontener = await kontenerAli(serwer);
      final sesja = kontener.read(sesjaProvider.notifier);
      await kontener.read(repozytoriumZadanProvider).synchronizuj(1);
      await sesja.wyloguj();
      await sesja.zaloguj('olek@example.com', AtrapaSerwera.haslo);
      final olek = kontener.read(repozytoriumZadanProvider);
      await olek.synchronizuj(1);

      await olek.usunKopie();

      final baza = kontener.read(bazaProvider);
      expect((await baza.wczytaj(1, 'olek@example.com')).lastSeq, isNull);
      expect((await baza.wczytaj(1, 'ala@example.com')).tasks, hasLength(1));
    });

    test('oczekujaceRazem liczy kolejki wszystkich projektów', () async {
      final serwer = AtrapaSerwera();
      final kontener = await kontenerAli(serwer);
      serwer.bezSieci = true; // zmiany tylko w kopiach
      final repozytorium = kontener.read(repozytoriumZadanProvider);
      await repozytorium.dodaj(1, 'Mleko');
      await repozytorium.dodaj(2, 'Raport');
      await repozytorium.dodaj(2, 'Faktura');

      expect(await repozytorium.oczekujaceRazem(), 3);
    });

    test('migracja ze schematu 1 zachowuje kopie i kolejki', () async {
      final baza = BazaTablicy(
        NativeDatabase.memory(
          setup: (db) {
            // Tabele w wersji z modułu 2.5, z jedną niewysłaną zmianą.
            db
              ..execute(
                'CREATE TABLE kopie (projekt_id INTEGER NOT NULL, '
                'uzytkownik TEXT NOT NULL, ostatnia_zmiana INTEGER NULL, '
                'nastepne_lokalne_id INTEGER NOT NULL, kolejka TEXT NOT NULL, '
                'PRIMARY KEY (projekt_id))',
              )
              ..execute(
                'CREATE TABLE zadania (projekt_id INTEGER NOT NULL, '
                'id INTEGER NOT NULL, tytul TEXT NOT NULL, '
                'zrobione INTEGER NOT NULL, termin TEXT NULL, '
                'wersja INTEGER NOT NULL, zmienione TEXT NOT NULL, '
                'PRIMARY KEY (projekt_id, id))',
              )
              ..execute(
                "INSERT INTO kopie VALUES (1, 'ala@example.com', 3, -2, "
                '\'[{"op":"create","localId":-1,'
                '"task":{"title":"Jajka"},"key":"k1"}]\')',
              )
              ..execute(
                "INSERT INTO zadania VALUES "
                "(1, 1, 'Mleko', 0, NULL, 1, '2026-12-14T00:00:00.000Z'), "
                "(1, -1, 'Jajka', 0, NULL, 0, '2026-12-14T00:00:00.000Z')",
              )
              ..execute('PRAGMA user_version = 1');
          },
        ),
      );
      addTearDown(baza.close);

      final kopia = await baza.wczytaj(1, 'ala@example.com');

      expect(kopia.lastSeq, 3);
      expect(
        kopia.tasks.values.map((z) => z.title),
        unorderedEquals(['Mleko', 'Jajka']),
      );
      expect(kopia.pending.single, isA<PendingCreate>());
    });
  });

  group('edycja zadania', () {
    test('pusty tytuł: NiepoprawneDane, kolejka pusta', () async {
      final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
      final kontener = await kontenerAli(serwer);
      final repozytorium = kontener.read(repozytoriumZadanProvider);
      await repozytorium.synchronizuj(1);

      await expectLater(
        repozytorium.zmien(1, 1, const TaskPatch(title: '  ')),
        throwsA(isA<NiepoprawneDane>()),
      );
      expect(await repozytorium.oczekujaceRazem(), 0);
    });

    test('termin: dzień jako północ UTC, przez bazę i serwer', () async {
      final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
      final kontener = await kontenerAli(serwer);
      final repozytorium = kontener.read(repozytoriumZadanProvider);
      await repozytorium.synchronizuj(1);
      final dzien = DateTime.utc(2026, 12, 21);

      await repozytorium.zmien(1, 1, TaskPatch(due: (value: dzien)));
      await repozytorium.synchronizuj(1);

      expect(serwer.zadania[1]!.due, dzien);
      final kopia = await repozytorium.obserwuj(1).first;
      expect(kopia.zadania.single.due, dzien);
      expect(kopia.zadania.single.due!.isUtc, isTrue);
    });

    test('409: ktoś zmienił tytuł w tym czasie, zostaje twój', () async {
      final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
      final kontener = await kontenerAli(serwer);
      final repozytorium = kontener.read(repozytoriumZadanProvider);
      await repozytorium.synchronizuj(1);
      serwer.bezSieci = true;
      await repozytorium.zmien(1, 1, const TaskPatch(title: 'Mleko 2%'));
      serwer
        ..bezSieci = false
        ..zmienZadanie(1, tytul: 'Mleko bez laktozy'); // Olek

      final wynik = await repozytorium.synchronizuj(1);

      expect(serwer.zapytania.where((z) => z == 'PATCH /api/tasks/1'), [
        'PATCH /api/tasks/1', // 409: wersja 1, a na serwerze już 2
        'PATCH /api/tasks/1', // ponowienie z wersją 2
      ]);
      expect(wynik.konflikty.single, contains('title'));
      expect(serwer.zadania[1]!.title, 'Mleko 2%');
    });
  });

  test('ćwiczenie 1: zadanie dodane bez sieci zmienia id', () async {
    final serwer = AtrapaSerwera();
    final kontener = await kontenerAli(serwer);
    final repozytorium = kontener.read(repozytoriumZadanProvider);
    serwer.bezSieci = true;
    await repozytorium.dodaj(1, 'Jajka');
    kontener.listen(zadanieProvider(1, -1), (_, _) {});
    await kontener.read(zadaniaProjektuProvider(1).future);
    expect(kontener.read(zadanieProvider(1, -1)).value?.title, 'Jajka');

    serwer.bezSieci = false;
    await repozytorium.synchronizuj(1);
    await kontener.pump();

    final poSynchronizacji = kontener.read(zadanieProvider(1, -1));
    expect(poSynchronizacji.hasValue, isTrue);
    expect(poSynchronizacji.value, isNull); // teraz to zadanie nr 1
  });

  group('członkowie przez REST', () {
    test('nieznany adres: NiepoprawneDane z polem email', () async {
      final kontener = await kontenerAli(AtrapaSerwera());

      await expectLater(
        kontener
            .read(repozytoriumProjektowProvider)
            .ustawCzlonka(1, 'nikt@example.com', ProjectRole.viewer),
        throwsA(
          isA<NiepoprawneDane>().having((b) => b.pola, 'pola', {'email'}),
        ),
      );
    });

    test('ostatni właściciel: OstatniWlasciciel', () async {
      final kontener = await kontenerAli(AtrapaSerwera());
      final repozytorium = kontener.read(repozytoriumProjektowProvider);

      await expectLater(
        repozytorium.usunCzlonka(1, 1),
        throwsA(isA<OstatniWlasciciel>()),
      );
      await repozytorium.ustawCzlonka(
        1,
        'olek@example.com',
        ProjectRole.editor,
      );
      final czlonkowie = await repozytorium.pobierzCzlonkow(1);
      expect(czlonkowie.map((c) => (c.email, c.role)), [
        ('ala@example.com', ProjectRole.owner),
        ('olek@example.com', ProjectRole.editor),
      ]);
    });
  });
}
