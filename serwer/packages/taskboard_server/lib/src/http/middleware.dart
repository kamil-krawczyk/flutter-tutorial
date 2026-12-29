// Plik: packages/taskboard_server/lib/src/http/middleware.dart
import 'dart:math';

import 'package:shelf/shelf.dart';

const _requestIdKey = 'taskboard.requestId';
const requestIdHeader = 'x-request-id';
final _validRequestId = RegExp(r'^[A-Za-z0-9-]{1,64}$');

/// Typowany dostęp do danych, które middleware zapisał w `context`.
extension RequestIdAccess on Request {
  String? get requestId => context[_requestIdKey] as String?;
}

/// Nadaje żądaniu identyfikator: przyjmuje poprawny z nagłówka
/// `x-request-id` albo generuje nowy. Dodaje go do `context` i odpowiedzi.
Middleware requestId({String Function() generate = _randomId}) {
  return (Handler inner) {
    return (Request request) async {
      final incoming = request.headers[requestIdHeader];
      final id = incoming != null && _validRequestId.hasMatch(incoming)
          ? incoming
          : generate();
      final response = await inner(
        request.change(context: {_requestIdKey: id}),
      );
      return response.change(headers: {requestIdHeader: id});
    };
  };
}

/// Mierzy czas obsługi żądania i zapisuje go w nagłówku `server-timing`.
Middleware serverTiming() {
  return (Handler inner) {
    return (Request request) async {
      final stopwatch = Stopwatch()..start();
      final response = await inner(request);
      final ms = stopwatch.elapsedMicroseconds / 1000;
      return response.change(
        headers: {'server-timing': 'app;dur=${ms.toStringAsFixed(1)}'},
      );
    };
  };
}

final _random = Random.secure();

String _randomId() => [
  for (var i = 0; i < 16; i++)
    _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
].join();
