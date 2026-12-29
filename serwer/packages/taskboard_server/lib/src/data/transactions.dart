// Plik: packages/taskboard_server/lib/src/data/transactions.dart
import 'dart:async';

import 'package:sqlite3/sqlite3.dart';

extension Transactions on Database {
  /// Wykonuje [action] w transakcji: `COMMIT`, gdy się uda, `ROLLBACK`,
  /// gdy rzuci wyjątek.
  ///
  /// [action] musi być SYNCHRONICZNA. Serwer ma jedno połączenie z bazą,
  /// a `await` w środku transakcji oddałby sterowanie innym żądaniom,
  /// których zapytania trafiłyby do NASZEJ otwartej transakcji.
  T transaction<T>(T Function() action) {
    execute('BEGIN IMMEDIATE');
    try {
      final result = action();
      if (result is Future) {
        throw ArgumentError('Transakcja nie może zawierać kodu async');
      }
      execute('COMMIT');
      return result;
    } catch (_) {
      execute('ROLLBACK');
      rethrow;
    }
  }
}
