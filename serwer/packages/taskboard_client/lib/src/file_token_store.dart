// Plik: packages/taskboard_client/lib/src/file_token_store.dart
import 'dart:convert';
import 'dart:io';

import 'package:taskboard_shared/taskboard_shared.dart';

/// Tokeny klienta CLI w pliku JSON, czytelnym tylko dla właściciela.
class FileTokenStore implements TokenStore {
  final File _file;

  FileTokenStore(String path) : _file = File(path);

  /// `TASKBOARD_SESSION` albo `~/.taskboard_session.json`.
  factory FileTokenStore.standard() {
    final env = Platform.environment;
    final home = env['HOME'] ?? env['USERPROFILE'] ?? '.';
    return FileTokenStore(
      env['TASKBOARD_SESSION'] ?? '$home/.taskboard_session.json',
    );
  }

  @override
  Future<TokenPair?> read() async {
    if (!await _file.exists()) return null;
    return TokenPair.fromJson(
      jsonDecode(await _file.readAsString()) as Map<String, Object?>,
    );
  }

  @override
  Future<void> write(TokenPair? tokens) async {
    if (tokens == null) {
      if (await _file.exists()) await _file.delete();
      return;
    }
    await _file.writeAsString(jsonEncode(tokens.toJson()));
    if (!Platform.isWindows) await Process.run('chmod', ['600', _file.path]);
  }
}
