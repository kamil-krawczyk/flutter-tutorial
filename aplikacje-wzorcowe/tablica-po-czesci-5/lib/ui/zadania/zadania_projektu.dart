import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../dane/repozytorium_zadan.dart';
import '../../domena/model.dart';
import '../../domena/repozytoria.dart';

part 'zadania_projektu.g.dart';

/// Zadania jednego projektu z lokalnej kopii. Stan płynie z bazy: każda
/// zmiana, lokalna czy z synchronizacji, daje nową wartość strumienia.
@riverpod
class ZadaniaProjektu extends _$ZadaniaProjektu {
  @override
  Stream<KopiaZadan> build(int projektId) =>
      ref.watch(repozytoriumZadanProvider).obserwuj(projektId);

  RepozytoriumZadan get _repozytorium => ref.read(repozytoriumZadanProvider);

  Future<void> dodaj(String tytul) async {
    await _repozytorium.dodaj(projektId, tytul);
    _wyslij();
  }

  Future<void> przelacz(Task zadanie) async {
    await _repozytorium.ustawZrobione(
      projektId,
      zadanie.id,
      zrobione: !zadanie.done,
    );
    _wyslij();
  }

  /// Nowy tytuł albo termin. Walidację robi repozytorium.
  Future<void> zmien(Task zadanie, TaskPatch zmiana) async {
    await _repozytorium.zmien(projektId, zadanie.id, zmiana);
    _wyslij();
  }

  Future<void> usun(Task zadanie) async {
    await _repozytorium.usun(projektId, zadanie.id);
    _wyslij();
  }

  /// Zmiana jest już w kopii; na serwer pójdzie w tle. Bez `await`:
  /// użytkownik nie czeka na sieć, a jej brak nie jest błędem zmiany.
  void _wyslij() {
    if (!ref.mounted) return;
    unawaited(
      ref.read(synchronizacjaProvider(projektId).notifier).synchronizuj(),
    );
  }
}

/// Jedno zadanie z kopii projektu: dane, gdy kopia jest wczytana (null,
/// gdy zadania w niej nie ma), albo stan ładowania lub błędu kopii.
@riverpod
AsyncValue<Task?> zadanie(Ref ref, int projektId, int id) => ref
    .watch(zadaniaProjektuProvider(projektId))
    .whenData((kopia) => kopia.zadania.where((z) => z.id == id).firstOrNull);

/// Synchronizacja kopii projektu z serwerem: przy otwarciu ekranu, po
/// każdej zmianie i na żądanie. Stan to wynik ostatniej próby.
@riverpod
class Synchronizacja extends _$Synchronizacja {
  @override
  Future<WynikSynchronizacji> build(int projektId) =>
      ref.watch(repozytoriumZadanProvider).synchronizuj(projektId);

  /// Ponowna synchronizacja. Do jej końca stan zachowuje poprzedni wynik.
  Future<void> synchronizuj() async {
    state = const AsyncLoading();
    final wynik = await AsyncValue.guard(
      () => ref.read(repozytoriumZadanProvider).synchronizuj(projektId),
    );
    if (ref.mounted) state = wynik;
  }
}
