// Plik: packages/taskboard_server/test/routing_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

import 'helpers.dart';

Future<Response> send(Handler handler, String method, String path) =>
    Future.value(handler(Request(method, Uri.parse('http://localhost$path'))));

void main() {
  final handler = testHandler();

  test('GET /api/info zwraca wersję API i czas serwera', () async {
    final response = await send(handler, 'GET', '/api/info');
    expect(response.statusCode, 200);
    final body = jsonDecode(await response.readAsString());
    expect(body, containsPair('apiVersion', 1));
    expect(DateTime.parse(body['serverTime'] as String).isUtc, isTrue);
  });

  test('HEAD /api/info: status jak GET, bez treści', () async {
    final response = await send(handler, 'HEAD', '/api/info');
    expect(response.statusCode, 200);
    expect(await response.readAsString(), isEmpty);
  });

  test('zła metoda to 405 z nagłówkiem allow', () async {
    final response = await send(handler, 'DELETE', '/api/info');
    expect(response.statusCode, 405);
    expect(response.headers['allow'], 'GET, HEAD');
  });

  test('nieznana ścieżka API to 404 w JSON', () async {
    final response = await send(await loggedInHandler(), 'GET', '/api/nie-ma');
    expect(response.statusCode, 404);
    expect(response.mimeType, problemContentType);
  });

  group('pliki statyczne', () {
    late Directory dir;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('taskboard_public');
      File('${dir.path}/index.html').writeAsStringSync('<h1>Tablica</h1>');
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('serwowane pod / z publicDir', () async {
      final response = await send(testHandler(publicDir: dir.path), 'GET', '/');
      expect(response.statusCode, 200);
      expect(await response.readAsString(), '<h1>Tablica</h1>');
    });

    test('bez publicDir / to 404', () async {
      final response = await send(handler, 'GET', '/');
      expect(response.statusCode, 404);
    });

    test('nieznana ścieżka API nie trafia do plików', () async {
      // Plik, który pasowałby do ścieżki API, gdyby ta wpadła do plików.
      Directory('${dir.path}/api').createSync();
      File('${dir.path}/api/x').writeAsStringSync('plik, nie API');
      final response = await send(
        testHandler(publicDir: dir.path),
        'GET',
        '/api/x',
      );
      expect(response.mimeType, problemContentType);
    });
  });
}
