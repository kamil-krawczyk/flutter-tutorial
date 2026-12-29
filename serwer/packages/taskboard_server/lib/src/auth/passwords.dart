// Plik: packages/taskboard_server/lib/src/auth/passwords.dart
import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

/// Parametry Argon2id. Domyślne to minimum zalecane przez OWASP:
/// 19 MiB pamięci, 2 iteracje, 1 wątek.
final class Argon2Params {
  final int memoryKib;
  final int iterations;
  final int parallelism;

  const Argon2Params({
    this.memoryKib = 19456,
    this.iterations = 2,
    this.parallelism = 1,
  });

  /// Tanie parametry TYLKO do testów.
  static const forTests = Argon2Params(memoryKib: 64, iterations: 1);
}

/// Haszuje hasła algorytmem Argon2id w formacie PHC:
/// `$argon2id$v=19$m=19456,t=2,p=1$<sól>$<skrót>`.
///
/// Parametry są zapisane razem ze skrótem, więc można je później
/// zaostrzyć bez psucia istniejących haseł ([needsRehash]).
class PasswordHasher {
  final Argon2Params params;
  final _random = Random.secure();

  PasswordHasher([this.params = const Argon2Params()]);

  Future<String> hash(String password) async {
    final salt = List<int>.generate(16, (_) => _random.nextInt(256));
    final hash = await _derive(password, salt, params);
    return '\$argon2id\$v=19\$m=${params.memoryKib},t=${params.iterations},'
        'p=${params.parallelism}\$${_b64(salt)}\$${_b64(hash)}';
  }

  /// Sprawdza hasło. Niepoprawny format to `false`, nie wyjątek.
  Future<bool> verify(String password, String encoded) async {
    final parsed = _parse(encoded);
    if (parsed == null) return false;
    final (params, salt, expected) = parsed;
    final actual = await _derive(password, salt, params);
    return _constantTimeEquals(actual, expected);
  }

  /// Czy skrót powstał ze słabszymi parametrami niż obecne.
  bool needsRehash(String encoded) => switch (_parse(encoded)) {
    (final p, _, _) =>
      p.memoryKib < params.memoryKib || p.iterations < params.iterations,
    null => true,
  };
}

/// Argon2id to około 100 ms pracy procesora: w osobnym isolacie, żeby nie
/// blokować serwera (moduł 0.1).
Future<List<int>> _derive(String password, List<int> salt, Argon2Params p) =>
    Isolate.run(() async {
      final algorithm = Argon2id(
        memory: p.memoryKib,
        iterations: p.iterations,
        parallelism: p.parallelism,
        hashLength: 32,
      );
      final key = await algorithm.deriveKey(
        secretKey: SecretKey(utf8.encode(password)),
        nonce: salt,
      );
      return key.extractBytes();
    });

(Argon2Params, List<int>, List<int>)? _parse(String encoded) {
  final match = RegExp(
    r'^\$argon2id\$v=19\$m=(\d+),t=(\d+),p=(\d+)\$([A-Za-z0-9+/]+)\$([A-Za-z0-9+/]+)$',
  ).firstMatch(encoded);
  if (match == null) return null;
  return (
    Argon2Params(
      memoryKib: int.parse(match[1]!),
      iterations: int.parse(match[2]!),
      parallelism: int.parse(match[3]!),
    ),
    base64.decode(base64.normalize(match[4]!)),
    base64.decode(base64.normalize(match[5]!)),
  );
}

String _b64(List<int> bytes) => base64.encode(bytes).replaceAll('=', '');

/// Porównanie w stałym czasie: czas nie zdradza, na którym bajcie
/// skróty się różnią.
bool _constantTimeEquals(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}
