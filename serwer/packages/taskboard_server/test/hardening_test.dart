// Plik: packages/taskboard_server/test/hardening_test.dart
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:taskboard_server/taskboard_server.dart';
import 'package:test/test.dart';

import 'helpers.dart';

const app = 'http://localhost:8000'; // aplikacja Flutter Web

Future<Response> send(
  Handler handler,
  String method,
  String path, [
  Map<String, String> headers = const {},
]) async => handler(
  Request(method, Uri.parse('http://localhost$path'), headers: headers),
);

void main() {
  group('limit żądań', () {
    test('wiadro: seria do pojemności, potem czekanie', () {
      var now = DateTime.utc(2026);
      final buckets = TokenBuckets(
        capacity: 3,
        refillPerSecond: 1,
        now: () => now,
      );
      expect(
        [for (var i = 0; i < 3; i++) buckets.take('ip')],
        [Duration.zero, Duration.zero, Duration.zero],
      );
      expect(buckets.take('ip'), const Duration(seconds: 1));
      expect(buckets.take('inny-ip'), Duration.zero); // osobne wiadro
      now = now.add(const Duration(seconds: 1));
      expect(buckets.take('ip'), Duration.zero);
    });

    test('ponad limit: 429 z retry-after', () async {
      final handler = testHandler(
        rateLimiter: TokenBuckets(capacity: 2, refillPerSecond: 0.5),
      );
      expect((await send(handler, 'GET', '/api/info')).statusCode, 200);
      expect((await send(handler, 'GET', '/api/info')).statusCode, 200);
      final limited = await send(handler, 'GET', '/api/info');
      expect(limited.statusCode, 429);
      expect(limited.headers['retry-after'], '2');
    });
  });

  group('CORS', () {
    final handler = testHandler(corsOrigins: {app});

    test('preflight z dozwolonego originu: 204, bez tokenu', () async {
      final response = await send(handler, 'OPTIONS', '/api/projects', {
        'origin': app,
        'access-control-request-method': 'POST',
        'access-control-request-headers': 'authorization, content-type',
      });
      expect(response.statusCode, 204);
      expect(response.headers['access-control-allow-origin'], app);
      expect(
        response.headers['access-control-allow-headers'],
        contains('authorization'),
      );
    });

    test('obcy origin nie dostaje zgody', () async {
      final response = await send(handler, 'OPTIONS', '/api/projects', {
        'origin': 'https://zla-strona.example',
        'access-control-request-method': 'POST',
      });
      expect(response.statusCode, 403);
      expect(response.headers['access-control-allow-origin'], isNull);
    });

    test('nagłówki CORS także na odpowiedziach błędów', () async {
      final response = await send(handler, 'GET', '/api/projects', {
        'origin': app,
      });
      expect(response.statusCode, 401);
      expect(response.headers['access-control-allow-origin'], app);
      expect(response.headers['vary'], 'origin');
    });
  });

  test('nagłówki bezpieczeństwa na odpowiedziach i błędach', () async {
    final handler = testHandler();
    for (final path in ['/api/info', '/api/projects']) {
      final response = await send(handler, 'GET', path);
      expect(
        response.headers['content-security-policy'],
        "default-src 'none'; frame-ancestors 'none'",
      );
      expect(response.headers['x-xss-protection'], '0');
    }
  });

  test('pliki statyczne nie dostają polityki API', () async {
    final dir = Directory.systemTemp.createTempSync('taskboard_public');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/index.html').writeAsStringSync('<h1>Tablica</h1>');
    final response = await send(testHandler(publicDir: dir.path), 'GET', '/');
    expect(response.statusCode, 200);
    expect(response.headers['content-security-policy'], isNull);
    expect(response.headers['x-content-type-options'], 'nosniff');
  });
}
