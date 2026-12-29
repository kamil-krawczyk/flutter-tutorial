// Plik: packages/taskboard_server/lib/src/http/idempotency.dart
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shelf/shelf.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import 'authentication.dart';
import 'errors.dart';

/// Nagłówki odpowiedzi, które odtwarzamy razem z treścią.
const _replayedHeaders = ['content-type', 'location', 'etag'];

/// `Idempotency-Key` dla żądań `POST` zalogowanego użytkownika.
///
/// Pierwsze żądanie z danym kluczem wykonuje się normalnie, a jego
/// odpowiedź trafia do bazy. Powtórzenie (np. po utracie odpowiedzi
/// w sieci) dostaje zapamiętaną odpowiedź, a operacja nie wykonuje się
/// drugi raz. Klucze żyją [ttl]; klucz jest prywatny dla użytkownika.
Middleware idempotency(
  Database db, {
  Duration ttl = const Duration(hours: 24),
  Duration abandonedAfter = const Duration(minutes: 1),
  DateTime Function()? clock,
}) {
  final now = clock ?? () => DateTime.now().toUtc();
  return (Handler inner) {
    return (Request request) async {
      final key = request.headers[idempotencyKeyHeader];
      if (key == null || request.method != 'POST') return inner(request);
      if (key.isEmpty || key.length > 255 || key.contains(RegExp(r'\s'))) {
        throw const BadRequest('Idempotency-Key: 1–255 znaków bez spacji');
      }
      final userId = request.requiredUser.userId;
      final body = await request.read().expand((chunk) => chunk).toList();
      // Ten sam klucz z INNYM żądaniem to błąd klienta, a nie powtórzenie.
      final hash = sha256.convert([
        ...utf8.encode('${request.method} ${request.requestedUri.path}\n'),
        ...body,
      ]).toString();

      final started = now();
      db.execute('DELETE FROM idempotency_keys WHERE created_at < ?', [
        started.subtract(ttl).toIso8601String(),
      ]);
      final stored = db.select(
        'SELECT * FROM idempotency_keys WHERE user_id = ? AND key = ?',
        [userId, key],
      ).firstOrNull;

      if (stored != null) {
        if (stored['request_hash'] != hash) {
          throw ValidationFailed(const [
            FieldError(
              'Idempotency-Key',
              'Klucz użyty już z innym żądaniem; użyj nowego klucza',
            ),
          ]);
        }
        if (stored['status'] case final int status) {
          final headers = jsonDecode(stored['headers'] as String) as Map;
          return Response(
            status,
            body: stored['body'] as List<int>,
            headers: {
              ...headers.cast<String, String>(),
              'idempotent-replayed': 'true',
            },
          );
        }
        // Pierwsze żądanie jeszcze trwa. Po [abandonedAfter] uznajemy,
        // że serwer padł w trakcie (wiersz został bez odpowiedzi).
        final age = started.difference(
          DateTime.parse(stored['created_at'] as String),
        );
        if (age < abandonedAfter) {
          throw const Conflict(
            'Żądanie z tym kluczem jest w trakcie; spróbuj za chwilę',
            title: 'Żądanie w trakcie',
          );
        }
        db.execute(
          'DELETE FROM idempotency_keys WHERE user_id = ? AND key = ?',
          [userId, key],
        );
      }

      // Rezerwacja klucza przed wykonaniem: równoległe powtórzenie
      // zobaczy wiersz „w trakcie” zamiast wykonać operację drugi raz.
      // Między SELECT a INSERT nie ma `await`, więc nikt się nie wciśnie.
      db.execute(
        'INSERT INTO idempotency_keys (user_id, key, request_hash, created_at) '
        'VALUES (?, ?, ?, ?)',
        [userId, key, hash, started.toIso8601String()],
      );
      void release() => db.execute(
        'DELETE FROM idempotency_keys WHERE user_id = ? AND key = ?',
        [userId, key],
      );

      final Response response;
      try {
        response = await inner(request.change(body: body));
      } catch (_) {
        release(); // błąd: klient może spróbować ponownie tym samym kluczem
        rethrow;
      }
      if (response.statusCode >= 500) {
        release();
        return response;
      }
      final responseBody = await response
          .read()
          .expand((chunk) => chunk)
          .toList();
      db.execute(
        'UPDATE idempotency_keys SET status = ?, headers = ?, body = ? '
        'WHERE user_id = ? AND key = ?',
        [
          response.statusCode,
          jsonEncode({
            for (final name in _replayedHeaders) name: ?response.headers[name],
          }),
          responseBody,
          userId,
          key,
        ],
      );
      return response.change(body: responseBody);
    };
  };
}
