// Plik: packages/taskboard_server/lib/src/http/json.dart
import 'dart:convert';

import 'package:shelf/shelf.dart';

const jsonContentType = 'application/json; charset=utf-8';

/// Odpowiedź z treścią JSON i jawnie ustawionym `content-type`.
Response jsonResponse(
  Object? body, {
  int statusCode = 200,
  Map<String, String> headers = const {},
}) {
  return Response(
    statusCode,
    body: jsonEncode(body),
    headers: {...headers, 'content-type': jsonContentType},
  );
}
