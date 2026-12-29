// Plik: packages/taskboard_server/lib/src/data/database.dart
import 'package:sqlite3/sqlite3.dart';

/// Otwiera bazę SQLite z ustawieniami, których oczekuje reszta serwera.
/// Ścieżka `:memory:` daje bazę w pamięci (testy).
Database openDatabase(String path) {
  if (path == ':memory:') {
    return sqlite3.openInMemory()..execute('PRAGMA foreign_keys = ON');
  }
  return sqlite3.open(path)..execute('''
    -- Klucze obce są w SQLite domyślnie WYŁĄCZONE, dla każdego połączenia.
    PRAGMA foreign_keys = ON;
    -- Gdy baza jest zajęta przez inny proces, czekaj do 5 s, zamiast
    -- od razu zgłaszać SQLITE_BUSY. Przed journal_mode, bo zmiana trybu
    -- też potrzebuje blokady.
    PRAGMA busy_timeout = 5000;
    -- WAL: odczyty nie czekają na zapis, zapis nie czeka na odczyty.
    PRAGMA journal_mode = WAL;
    -- W trybie WAL bezpieczne i znacznie szybsze niż domyślne FULL.
    PRAGMA synchronous = NORMAL;
  ''');
}
