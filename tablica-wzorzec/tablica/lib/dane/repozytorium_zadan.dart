import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../domena/repozytoria.dart';
import '../sesja/sesja.dart';
import 'api.dart';
import 'baza.dart';
import 'blokada_web.dart' if (dart.library.io) 'blokada_io.dart';

part 'repozytorium_zadan.g.dart';

/// Zadania w lokalnej kopii (ProjectReplica z pakietu wspólnego), zapisanej
/// w bazie. Z serwerem rozmawia tylko [synchronizuj].
class RepozytoriumZadanLokalne implements RepozytoriumZadan {
  RepozytoriumZadanLokalne(this._baza, this._api, {required this.uzytkownik});

  final BazaTablicy _baza;
  final TaskboardApi _api;

  /// Właściciel kopii w bazie: e-mail zalogowanego użytkownika.
  final String uzytkownik;

  /// Ostatnia operacja na kopii. Każda następna czeka, aż ta się skończy:
  /// dwie operacje „wczytaj, zmień, zapisz” naraz zgubiłyby jedną zmianę.
  Future<void> _ostatnia = Future.value();

  Future<T> _poKolei<T>(Future<T> Function() operacja) {
    final wynik = _ostatnia.then((_) => zBlokada('tablica-kopie', operacja));
    _ostatnia = wynik.then((_) {}, onError: (Object _) {});
    return wynik;
  }

  @override
  Stream<KopiaZadan> obserwuj(int projektId) =>
      _baza.obserwuj(projektId, uzytkownik).map(_widok);

  @override
  Future<void> dodaj(int projektId, String tytul) async {
    final zadanie = NewTask(title: tytul.trim());
    // Bez sieci serwer sprawdzi tytuł dopiero przy synchronizacji, więc
    // sprawdzamy go od razu, tymi samymi regułami z pakietu wspólnego.
    final bledy = validateNewTask(zadanie);
    if (bledy.isNotEmpty) {
      throw NiepoprawneDane({for (final blad in bledy) blad.field});
    }
    await _zmien(projektId, (kopia) => kopia.add(zadanie));
  }

  @override
  Future<void> ustawZrobione(int projektId, int id, {required bool zrobione}) =>
      _zmien(projektId, (kopia) {
        // Zadania mogło już nie być (np. usunięte w innej karcie).
        if (kopia.tasks.containsKey(id)) {
          kopia.update(id, TaskPatch(done: zrobione));
        }
      });

  @override
  Future<void> zmien(int projektId, int id, TaskPatch zmiana) async {
    // Te same reguły co przy dodawaniu: kolejka offline przyjmuje tylko
    // zmiany, które serwer przyjmie (moduł 2.5, ćwiczenie 3).
    final bledy = validateTaskPatch(zmiana);
    if (bledy.isNotEmpty) {
      throw NiepoprawneDane({for (final blad in bledy) blad.field});
    }
    await _zmien(projektId, (kopia) {
      if (kopia.tasks.containsKey(id)) kopia.update(id, zmiana);
    });
  }

  @override
  Future<void> usun(int projektId, int id) => _zmien(projektId, (kopia) {
    if (kopia.tasks.containsKey(id)) kopia.delete(id);
  });

  Future<void> _zmien(int projektId, void Function(ProjectReplica) zmiana) =>
      _poKolei(() async {
        final kopia = await _baza.wczytaj(projektId, uzytkownik);
        zmiana(kopia);
        await _baza.zapisz(kopia, uzytkownik);
      });

  @override
  Future<WynikSynchronizacji> synchronizuj(int projektId) => _poKolei(() async {
    final kopia = await _baza.wczytaj(projektId, uzytkownik);
    try {
      final raport = await synchronize(_api, kopia);
      return (wyslane: raport.pushed, konflikty: raport.conflicts);
    } finally {
      // Także po błędzie: zmiany wysłane przed nim zniknęły już
      // z kolejki i nie mogą do niej wrócić.
      await _baza.zapisz(kopia, uzytkownik);
    }
  });

  @override
  Future<int?> ostatniaZmiana(int projektId) => _poKolei(
    () async => (await _baza.wczytaj(projektId, uzytkownik)).lastSeq,
  );

  @override
  Future<bool> aktualna(int projektId) => _poKolei(
    () async => _aktualna(await _baza.wczytaj(projektId, uzytkownik)),
  );

  @override
  Future<bool> zastosuj(int projektId, TaskChanged zmiana) =>
      _poKolei(() async {
        final kopia = await _baza.wczytaj(projektId, uzytkownik);
        if (!_aktualna(kopia)) return false;
        // Zmiana, którą kopia już ma, np. własna, pobrana przy synchronizacji.
        if (zmiana.seq <= kopia.lastSeq!) return true;
        kopia
          ..apply(zmiana)
          ..lastSeq = zmiana.seq;
        await _baza.zapisz(kopia, uzytkownik);
        return true;
      });

  @override
  Future<int> oczekujaceRazem() async {
    final kolejki = await _baza.kolejki(uzytkownik);
    return kolejki.fold<int>(
      0,
      (suma, kolejka) => suma + (jsonDecode(kolejka) as List).length,
    );
  }

  @override
  Future<void> usunKopie() => _poKolei(() => _baza.usunKopie(uzytkownik));

  /// Pobrana i bez kolejki. Zmiana z serwera w kopii z kolejką mogłaby
  /// nadpisać zadanie zmienione lokalnie; to rozstrzyga synchronizacja.
  static bool _aktualna(ProjectReplica kopia) =>
      kopia.lastSeq != null && kopia.pending.isEmpty;

  static KopiaZadan _widok(ProjectReplica kopia) => (
    zadania: kopia.tasks.values.toList()..sort(_wKolejnosci),
    niewyslane: {
      for (final zmiana in kopia.pending)
        switch (zmiana) {
          PendingCreate(:final localId) => localId,
          PendingUpdate(:final taskId) ||
          PendingDelete(:final taskId) => taskId,
        },
    },
    oczekujace: kopia.pending.length,
    pobrana: kopia.lastSeq != null,
  );

  /// Zadania z serwera po id, a za nimi nowe (id -1, -2, …).
  static int _wKolejnosci(Task a, Task b) => switch ((a.id < 0, b.id < 0)) {
    (false, true) => -1,
    (true, false) => 1,
    _ => a.id.abs().compareTo(b.id.abs()),
  };
}

/// Repozytorium zalogowanego użytkownika. Inny użytkownik dostaje nowe
/// repozytorium, które widzi tylko jego kopie.
@Riverpod(keepAlive: true)
RepozytoriumZadan repozytoriumZadan(Ref ref) {
  final email = ref.watch(
    sesjaProvider.select(
      (sesja) => switch (sesja.value) {
        Zalogowany(:final email) => email,
        _ => '', // bez sesji: pusty właściciel, nie pasuje do żadnej kopii
      },
    ),
  );
  return RepozytoriumZadanLokalne(
    ref.watch(bazaProvider),
    ref.watch(apiProvider),
    uzytkownik: email,
  );
}
