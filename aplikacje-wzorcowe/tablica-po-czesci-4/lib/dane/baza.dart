import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

part 'baza.g.dart';

/// Kopia projektu: czyja jest, numer ostatniej zmiany z serwera i kolejka
/// zmian zrobionych lokalnie.
@DataClassName('ZapisKopii')
class Kopie extends Table {
  IntColumn get projektId => integer()();

  /// E-mail właściciela. Każdy użytkownik tego urządzenia ma własną
  /// kopię projektu i własną kolejkę zmian.
  TextColumn get uzytkownik => text()();

  /// `lastSeq` z ProjectReplica; null: stanu projektu jeszcze nie pobrano.
  IntColumn get ostatniaZmiana => integer().nullable()();

  IntColumn get nastepneLokalneId => integer()();

  /// Kolejka PendingChange jako JSON, zawsze czytana i zapisywana w całości.
  TextColumn get kolejka => text()();

  @override
  Set<Column> get primaryKey => {projektId, uzytkownik};
}

/// Zadania z kopii. Ujemne id: zadanie jeszcze nie dotarło na serwer.
@DataClassName('ZapisZadania')
class Zadania extends Table {
  IntColumn get projektId => integer()();
  TextColumn get uzytkownik => text()();
  IntColumn get id => integer()();
  TextColumn get tytul => text()();
  BoolColumn get zrobione => boolean()();
  DateTimeColumn get termin => dateTime().nullable()();
  IntColumn get wersja => integer()();
  DateTimeColumn get zmienione => dateTime()();

  @override
  Set<Column> get primaryKey => {projektId, uzytkownik, id};
}

/// Lokalna baza aplikacji: kopie projektów do pracy bez sieci.
@DriftDatabase(tables: [Kopie, Zadania])
class BazaTablicy extends _$BazaTablicy {
  BazaTablicy(super.polaczenie);

  /// 2: kopie osobno dla każdego użytkownika (moduł 4.1).
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (migrator, od, _) async {
      if (od < 2) {
        // Nowy klucz główny wymaga przebudowy tabeli; alterTable kopiuje
        // wiersze do nowej. Zadanie dostaje właściciela swojej kopii.
        await migrator.alterTable(
          TableMigration(
            zadania,
            newColumns: [zadania.uzytkownik],
            columnTransformer: {
              zadania.uzytkownik: const CustomExpression<String>(
                "coalesce((SELECT uzytkownik FROM kopie "
                "WHERE kopie.projekt_id = zadania.projekt_id), '')",
              ),
            },
          ),
        );
        await migrator.alterTable(TableMigration(kopie));
      }
    },
  );

  /// Kopia z zadaniami w jednym zapytaniu. Złączenie zewnętrzne: kopia
  /// bez zadań to wciąż jeden wiersz.
  JoinedSelectStatement<HasResultSet, dynamic> _kopia(
    int projektId,
    String uzytkownik,
  ) =>
      select(kopie).join([
        leftOuterJoin(
          zadania,
          zadania.projektId.equalsExp(kopie.projektId) &
              zadania.uzytkownik.equalsExp(kopie.uzytkownik),
        ),
      ])..where(
        kopie.projektId.equals(projektId) & kopie.uzytkownik.equals(uzytkownik),
      );

  Future<ProjectReplica> wczytaj(int projektId, String uzytkownik) async =>
      _replika(projektId, await _kopia(projektId, uzytkownik).get());

  /// Kopia po każdej zmianie w tabelach, z której zapytanie czyta.
  Stream<ProjectReplica> obserwuj(int projektId, String uzytkownik) => _kopia(
    projektId,
    uzytkownik,
  ).watch().map((wiersze) => _replika(projektId, wiersze));

  /// Zapisuje całą kopię w jednej transakcji: obserwatorzy zobaczą stan
  /// po zapisie, nigdy w połowie.
  Future<void> zapisz(ProjectReplica kopia, String uzytkownik) =>
      transaction(() async {
        // ProjectReplica nie udostępnia licznika lokalnych id ani kolejki
        // w postaci JSON inaczej niż przez toJson().
        final json = kopia.toJson();
        await into(kopie).insertOnConflictUpdate(
          KopieCompanion.insert(
            projektId: kopia.projectId,
            uzytkownik: uzytkownik,
            ostatniaZmiana: Value(kopia.lastSeq),
            nastepneLokalneId: json['nextLocalId'] as int,
            kolejka: jsonEncode(json['pending']),
          ),
        );
        await (delete(zadania)..where(
              (z) =>
                  z.projektId.equals(kopia.projectId) &
                  z.uzytkownik.equals(uzytkownik),
            ))
            .go();
        await batch(
          (b) => b.insertAll(zadania, [
            for (final z in kopia.tasks.values)
              ZadaniaCompanion.insert(
                projektId: kopia.projectId,
                uzytkownik: uzytkownik,
                id: z.id,
                tytul: z.title,
                zrobione: z.done,
                termin: Value(z.due),
                wersja: z.version,
                zmienione: z.updatedAt,
              ),
          ]),
        );
      });

  /// Kolejki zmian wszystkich kopii użytkownika (JSON, jak w [zapisz]).
  Future<List<String>> kolejki(String uzytkownik) =>
      (selectOnly(kopie)
            ..addColumns([kopie.kolejka])
            ..where(kopie.uzytkownik.equals(uzytkownik)))
          .map((wiersz) => wiersz.read(kopie.kolejka)!)
          .get();

  /// Ile niezrobionych zadań użytkownika ma termin [dzien] albo wcześniejszy,
  /// we wszystkich jego kopiach. Nowa liczba po każdej zmianie w zadaniach.
  Stream<int> obserwujDoZrobienia(String uzytkownik, DateTime dzien) {
    final ile = zadania.id.count();
    final zapytanie = selectOnly(zadania)
      ..addColumns([ile])
      ..where(
        zadania.uzytkownik.equals(uzytkownik) &
            zadania.zrobione.not() &
            zadania.termin.isSmallerOrEqualValue(dzien),
      );
    return zapytanie.map((wiersz) => wiersz.read(ile)!).watchSingle();
  }

  /// Usuwa wszystkie kopie użytkownika razem z kolejkami zmian.
  Future<void> usunKopie(String uzytkownik) => transaction(() async {
    await (delete(zadania)..where((z) => z.uzytkownik.equals(uzytkownik))).go();
    await (delete(kopie)..where((k) => k.uzytkownik.equals(uzytkownik))).go();
  });

  ProjectReplica _replika(int projektId, List<TypedResult> wiersze) {
    // Brak wiersza: kopii nie ma albo należy do innego użytkownika.
    if (wiersze.isEmpty) return ProjectReplica(projektId);
    final zapis = wiersze.first.readTable(kopie);
    return ProjectReplica.fromJson({
        'projectId': projektId,
        'lastSeq': zapis.ostatniaZmiana,
        'nextLocalId': zapis.nastepneLokalneId,
        'tasks': const <Object?>[],
        'pending': jsonDecode(zapis.kolejka),
      })
      ..tasks.addAll({
        for (final wiersz in wiersze)
          if (wiersz.readTableOrNull(zadania) case final z?)
            z.id: Task(
              id: z.id,
              projectId: projektId,
              title: z.tytul,
              done: z.zrobione,
              due: z.termin,
              version: z.wersja,
              updatedAt: z.zmienione,
            ),
      });
  }
}

/// Baza na dysku: na desktopie plik tablica.sqlite w katalogu danych
/// aplikacji, w przeglądarce SQLite skompilowany do WebAssembly.
@Riverpod(keepAlive: true)
BazaTablicy baza(Ref ref) {
  final baza = BazaTablicy(
    driftDatabase(
      name: 'tablica',
      // Domyślny katalog dokumentów to na Linuksie ~/Documents.
      native: const DriftNativeOptions(
        databaseDirectory: getApplicationSupportDirectory,
      ),
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
        onResult: (wynik) => debugPrint(
          'Baza: ${wynik.chosenImplementation}, '
          'brakuje: ${wynik.missingFeatures}',
        ),
      ),
    ),
  );
  ref.onDispose(baza.close);
  return baza;
}
