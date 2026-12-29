// Plik: packages/taskboard_server/lib/src/auth/login_throttle.dart
import 'dart:math';

/// Ogranicza liczbę nieudanych prób logowania na klucz (np. konto albo
/// adres IP). Po [freeAttempts] porażkach każda kolejna wymaga odczekania
/// coraz dłużej: 1 s, 2 s, 4 s, … do [maxDelay].
///
/// Stan jest w pamięci jednego isolate'u: restart go kasuje, a przy wielu
/// isolate'ach (moduł 8.2) każdy liczy osobno.
class LoginThrottle {
  final int freeAttempts;
  final Duration maxDelay;
  final DateTime Function() _now;
  final _failures = <String, ({int count, DateTime last})>{};

  /// Po takim czasie bez nowych prób wpis można zapomnieć. Dłużej niż
  /// [maxDelay], więc nie skraca to żadnego czekania.
  static const _forgetAfter = Duration(hours: 1);
  static const _sweepSize = 10000;
  var _sweepAt = _sweepSize;

  LoginThrottle({
    this.freeAttempts = 5,
    this.maxDelay = const Duration(minutes: 15),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Ile jeszcze trzeba czekać, zanim [key] może spróbować (zero = może).
  Duration retryAfter(String key) {
    final failures = _failures[key];
    if (failures == null || failures.count < freeAttempts) {
      return Duration.zero;
    }
    final exponent = min(failures.count - freeAttempts, 20);
    final delay = Duration(seconds: 1 << exponent);
    final wait =
        (delay < maxDelay ? delay : maxDelay) -
        _now().difference(failures.last);
    return wait.isNegative ? Duration.zero : wait;
  }

  void recordFailure(String key) {
    final count = (_failures[key]?.count ?? 0) + 1;
    _failures[key] = (count: count, last: _now());
    if (_failures.length > _sweepAt) _sweep();
  }

  void recordSuccess(String key) => _failures.remove(key);

  /// Cofa jedną porażkę zapisaną na zapas; wcześniejsze zostają.
  void undoFailure(String key) {
    final failures = _failures[key];
    if (failures == null) return;
    if (failures.count == 1) {
      _failures.remove(key);
    } else {
      _failures[key] = (count: failures.count - 1, last: failures.last);
    }
  }

  /// Próby z losowymi adresami nie mogą zapełniać pamięci bez końca.
  void _sweep() {
    final oldest = _now().subtract(_forgetAfter);
    _failures.removeWhere((_, f) => f.last.isBefore(oldest));
    // Następne sprzątanie dopiero po podwojeniu: przegląd całej mapy przy
    // każdej próbie sam byłby kosztem do wykorzystania.
    _sweepAt = max(_sweepSize, _failures.length * 2);
  }
}
