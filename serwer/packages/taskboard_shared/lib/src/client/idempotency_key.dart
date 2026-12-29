// Plik: packages/taskboard_shared/lib/src/client/idempotency_key.dart
import 'dart:math';

final _random = Random.secure();

/// Nowy klucz idempotencji: 128 losowych bitów jako 32 znaki szesnastkowe.
/// Losowość z `Random.secure` działa w VM, we Flutterze i w przeglądarce.
String newIdempotencyKey() => [
  for (var i = 0; i < 16; i++)
    _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
].join();
