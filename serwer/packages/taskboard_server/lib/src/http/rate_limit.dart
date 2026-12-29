// Plik: packages/taskboard_server/lib/src/http/rate_limit.dart
import 'dart:math';

import 'package:shelf/shelf.dart';

import 'errors.dart';

/// Wiadro żetonów: mieści [capacity] żetonów, każde żądanie zabiera jeden,
/// a żetony wracają w tempie [refillPerSecond]. Pozwala na krótkie serie
/// (do pojemności wiadra), ale ogranicza średnie tempo.
class TokenBuckets {
  final int capacity;
  final double refillPerSecond;
  final DateTime Function() _now;
  final _buckets = <String, ({double tokens, DateTime at})>{};

  TokenBuckets({
    required this.capacity,
    required this.refillPerSecond,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Zabiera żeton dla [key]. Zwraca `Duration.zero`, gdy się udało,
  /// albo czas do pojawienia się następnego żetonu.
  Duration take(String key) {
    final now = _now();
    final bucket = _buckets[key];
    final elapsed = bucket == null
        ? 0.0
        : now.difference(bucket.at).inMicroseconds / 1e6;
    final tokens = min(
      capacity.toDouble(),
      (bucket?.tokens ?? capacity.toDouble()) + elapsed * refillPerSecond,
    );
    if (tokens < 1) {
      _buckets[key] = (tokens: tokens, at: now);
      final wait = (1 - tokens) / refillPerSecond;
      return Duration(microseconds: (wait * 1e6).ceil());
    }
    _buckets[key] = (tokens: tokens - 1, at: now);
    if (_buckets.length > 10000) _sweep(now);
    return Duration.zero;
  }

  /// Usuwa wiadra, które zdążyły się już napełnić: ich stan niczego nie
  /// zmienia, a mapa nie może rosnąć bez końca.
  void _sweep(DateTime now) => _buckets.removeWhere(
    (_, b) =>
        b.tokens +
            now.difference(b.at).inMicroseconds / 1e6 * refillPerSecond >=
        capacity,
  );
}

/// Ogranicza tempo żądań na klucz (domyślnie: adres IP klienta).
Middleware rateLimit(TokenBuckets buckets, String Function(Request) keyOf) {
  return (Handler inner) {
    return (Request request) {
      final wait = buckets.take(keyOf(request));
      if (wait > Duration.zero) {
        throw TooManyRequests(
          'Za dużo żądań, spróbuj później',
          retryAfter: wait,
        );
      }
      return inner(request);
    };
  };
}
