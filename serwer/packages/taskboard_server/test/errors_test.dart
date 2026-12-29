// Plik: packages/taskboard_server/test/errors_test.dart
import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:taskboard_server/src/http/errors.dart';
import 'package:taskboard_server/src/http/middleware.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late Handler handler;

  setUpAll(() async {
    handler = await loggedInHandler();
    await handler(
      Request(
        'POST',
        Uri.parse('http://localhost/api/projects'),
        headers: {'content-type': 'application/json'},
        body: '{"name": "Dom"}',
      ),
    );
  });

  Future<(Response, Problem)> post(String body, {String? type}) async {
    final response = await handler(
      Request(
        'POST',
        Uri.parse('http://localhost/api/projects/1/tasks'),
        headers: {'content-type': type ?? 'application/json'},
        body: body,
      ),
    );
    final json = jsonDecode(await response.readAsString());
    return (response, Problem.fromJson(json as Map<String, Object?>));
  }

  test('zły content-type to 415', () async {
    final (response, problem) = await post('{}', type: 'text/plain');
    expect(response.statusCode, 415);
    expect(response.mimeType, problemContentType);
    expect(problem.status, 415);
  });

  test('zepsuty JSON to 400', () async {
    final (response, problem) = await post('{"title": ');
    expect(response.statusCode, 400);
    expect(problem.detail, startsWith('Niepoprawny JSON'));
  });

  test('JSON, który nie jest obiektem, to 400', () async {
    final (response, _) = await post('[1, 2]');
    expect(response.statusCode, 400);
  });

  test('zły kształt danych to 422', () async {
    final (response, problem) = await post('{"title": 42}');
    expect(response.statusCode, 422);
    expect(problem.type, 'validation');
  });

  test('złamane reguły to 422 z listą pól', () async {
    final (response, problem) = await post('{"title": "   "}');
    expect(response.statusCode, 422);
    expect(problem.errors.single.field, 'title');
  });

  test('nieoczekiwany wyjątek to 500 bez szczegółów, z id żądania', () async {
    final failing = const Pipeline()
        .addMiddleware(requestId(generate: () => 'id-123'))
        .addMiddleware(errorHandling())
        .addHandler((request) => throw StateError('tajne dane'));
    final response = await failing(
      Request('GET', Uri.parse('http://localhost/')),
    );
    final text = await response.readAsString();
    expect(response.statusCode, 500);
    expect(response.headers['x-request-id'], 'id-123');
    expect(text, isNot(contains('tajne')));
    expect(
      Problem.fromJson(jsonDecode(text) as Map<String, Object?>),
      isA<Problem>().having((p) => p.requestId, 'requestId', 'id-123'),
    );
  });
}
