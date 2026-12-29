// Plik: packages/taskboard_server/lib/src/observability/logger.dart
import 'dart:convert';
import 'dart:io';

enum Level { debug, info, warning, error }

/// Logi serwera na standardowe wyjście: jedna linia na zdarzenie.
///
/// Format `json` jest dla maszyn (zbieranie logów, wyszukiwanie po polach),
/// `text` dla ludzi przy pracy lokalnej. Treść to krótki, stały komunikat
/// i pola: `log.info('request', {'status': 200})`, a nie
/// `log.info('żądanie zakończone statusem 200')`. Po stałym komunikacie
/// łatwo filtrować, a po polach liczyć.
class Logger {
  final Level minimum;
  final bool json;
  final void Function(String line) _write;
  final DateTime Function() _now;

  Logger({
    this.minimum = Level.info,
    this.json = false,
    void Function(String line)? write,
    DateTime Function()? now,
  }) : _write = write ?? stdout.writeln,
       _now = now ?? (() => DateTime.now().toUtc());

  /// Logger, który niczego nie wypisuje (testy).
  factory Logger.silent() => Logger(write: (_) {});

  void debug(String message, [Map<String, Object?> fields = const {}]) =>
      log(Level.debug, message, fields);
  void info(String message, [Map<String, Object?> fields = const {}]) =>
      log(Level.info, message, fields);
  void warning(String message, [Map<String, Object?> fields = const {}]) =>
      log(Level.warning, message, fields);
  void error(String message, [Map<String, Object?> fields = const {}]) =>
      log(Level.error, message, fields);

  void log(Level level, String message, Map<String, Object?> fields) {
    if (level.index < minimum.index) return;
    final time = _now().toIso8601String();
    if (json) {
      _write(
        jsonEncode(
          {
            'time': time,
            'level': level.name,
            'msg': message,
            for (final MapEntry(:key, :value) in fields.entries) key: ?value,
          },
          // Czego JSON nie zna (wyjątek, ślad stosu, data), staje się tekstem.
          toEncodable: (value) => '$value',
        ),
      );
    } else {
      final extra = [
        for (final MapEntry(:key, :value) in fields.entries)
          if (value != null) '$key=$value',
      ];
      _write(
        [
          time,
          level.name.toUpperCase().padRight(7),
          message,
          ...extra,
        ].join(' '),
      );
    }
  }
}
