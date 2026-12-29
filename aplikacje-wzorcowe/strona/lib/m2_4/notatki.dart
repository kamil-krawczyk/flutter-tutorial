import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'notatki.g.dart';

@DataClassName('Notatka')
class Notatki extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get tresc => text()();
}

@DriftDatabase(tables: [Notatki])
class BazaNotatek extends _$BazaNotatek {
  BazaNotatek(super.polaczenie);

  @override
  int get schemaVersion => 1;

  /// Treści notatek od najnowszej; nowy wynik po każdym zapisie.
  Stream<List<String>> tresci() {
    final zapytanie = select(notatki)
      ..orderBy([(n) => OrderingTerm.desc(n.id)]);
    return zapytanie.map((notatka) => notatka.tresc).watch();
  }

  Future<void> dodaj(String tresc) =>
      into(notatki).insert(NotatkiCompanion.insert(tresc: tresc));
}

/// Magazyn wybrany przez drift w przeglądarce i brakujące funkcje
/// przeglądarki; null przed otwarciem bazy.
@Riverpod(keepAlive: true)
class MagazynBazy extends _$MagazynBazy {
  @override
  ({String magazyn, String brakuje})? build() => null;

  void ustaw(String magazyn, String brakuje) =>
      state = (magazyn: magazyn, brakuje: brakuje);
}

/// Baza przepisy: w przeglądarce SQLite w WebAssembly z plików w web/.
@Riverpod(keepAlive: true)
BazaNotatek baza(Ref ref) {
  final baza = BazaNotatek(
    driftDatabase(
      name: 'przepisy',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
        onResult: (wynik) => ref
            .read(magazynBazyProvider.notifier)
            .ustaw(
              wynik.chosenImplementation.name,
              wynik.missingFeatures.map((cecha) => cecha.name).join(', '),
            ),
      ),
    ),
  );
  ref.onDispose(baza.close);
  return baza;
}

/// Typ zwracany to lista napisów, a nie wierszy Notatka: tej klasy
/// riverpod_generator nie widzi, bo generuje ją drift w tym samym kroku.
@riverpod
Stream<List<String>> tresciNotatek(Ref ref) => ref.watch(bazaProvider).tresci();
