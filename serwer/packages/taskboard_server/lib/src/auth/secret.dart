// Plik: packages/taskboard_server/lib/src/auth/secret.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Sekret do podpisywania tokenów: ze zmiennej `TOKEN_SECRET` (co najmniej
/// 32 znaki) albo z pliku [path], tworzonego przy pierwszym starcie.
///
/// Zmiana sekretu unieważnia wszystkie tokeny dostępu, więc przy sekrecie
/// losowanym przy każdym starcie restart zmuszałby klientów do odświeżania.
List<int> loadOrCreateSecret(String? fromEnvironment, String path) {
  if (fromEnvironment != null) {
    if (fromEnvironment.length < 32) {
      throw const FormatException(
        'TOKEN_SECRET musi mieć co najmniej 32 znaki',
      );
    }
    return utf8.encode(fromEnvironment);
  }
  final file = File(path);
  if (file.existsSync()) return base64.decode(file.readAsStringSync().trim());

  final random = Random.secure();
  final secret = List<int>.generate(32, (_) => random.nextInt(256));
  file.writeAsStringSync(base64.encode(secret));
  if (!Platform.isWindows) {
    // Tylko właściciel może czytać plik z sekretem.
    Process.runSync('chmod', ['600', path]);
  }
  return secret;
}
