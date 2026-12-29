// Plik: packages/taskboard_server/test/login_api_test.dart
import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'accounts_test.dart' show tokenFrom;
import 'helpers.dart';

void main() {
  late MemoryMailer mailer;
  late Handler handler;

  /// Wysyła żądanie; zwraca odpowiedź i zdekodowaną treść.
  Future<(Response, Object?)> call(
    String method,
    String path, {
    Map<String, Object?>? body,
    String? token,
  }) async {
    final response = await handler(
      Request(
        method,
        Uri.parse('http://localhost$path'),
        headers: {
          if (body != null) 'content-type': 'application/json',
          if (token != null) 'authorization': 'Bearer $token',
        },
        body: body == null ? null : jsonEncode(body),
      ),
    );
    final text = await response.readAsString();
    return (response, text.isEmpty ? null : jsonDecode(text));
  }

  const ala = {'email': 'ala@example.com', 'password': 'hasło ali 123'};
  const wrong = {'email': 'ala@example.com', 'password': 'złe hasło 123'};

  Future<Map> login({String device = 'telefon'}) async {
    final (response, body) = await call(
      'POST',
      '/api/auth/login',
      body: {...ala, 'device': device},
    );
    expect(response.statusCode, 200);
    return body! as Map;
  }

  setUp(() async {
    mailer = MemoryMailer();
    handler = testHandler(mailer: mailer);
    await call('POST', '/api/auth/register', body: ala);
  });

  test('bez tokenu: 401 z www-authenticate', () async {
    final (response, _) = await call('GET', '/api/projects');
    expect(response.statusCode, 401);
    expect(response.headers['www-authenticate'], 'Bearer');
  });

  test('logowanie i dostęp z tokenem', () async {
    final tokens = await login();
    expect(tokens, containsPair('tokenType', 'Bearer'));
    expect(tokens, containsPair('expiresIn', 900));
    final (response, _) = await call(
      'GET',
      '/api/projects',
      token: tokens['accessToken'] as String,
    );
    expect(response.statusCode, 200);
  });

  test('zły e-mail i złe hasło: ten sam błąd', () async {
    final (a, aBody) = await call('POST', '/api/auth/login', body: wrong);
    final (b, bBody) = await call(
      'POST',
      '/api/auth/login',
      body: {...wrong, 'email': 'nikt@example.com'},
    );
    expect(a.statusCode, 401);
    expect(b.statusCode, 401);
    expect((aBody! as Map)['detail'], (bBody! as Map)['detail']);
  });

  test('za dużo prób: 429 z retry-after', () async {
    for (var i = 0; i < 5; i++) {
      await call('POST', '/api/auth/login', body: wrong);
    }
    final (response, _) = await call('POST', '/api/auth/login', body: ala);
    expect(response.statusCode, 429);
    expect(response.headers['retry-after'], '1');
  });

  test('zły token to 401, a nie żądanie anonimowe', () async {
    final (response, body) = await call('GET', '/api/info', token: 'śmieci');
    expect(response.statusCode, 401);
    expect((body! as Map)['detail'], 'Token jest nieprawidłowy albo wygasł');
  });

  test('odświeżenie, lista sesji i wylogowanie', () async {
    final phone = await login();
    await login(device: 'laptop');
    final (refreshed, newTokens) = await call(
      'POST',
      '/api/auth/refresh',
      body: {'refreshToken': phone['refreshToken']},
    );
    expect(refreshed.statusCode, 200);
    final access = (newTokens! as Map)['accessToken'] as String;

    final (_, list) = await call('GET', '/api/auth/sessions', token: access);
    expect(
      [for (final s in list! as List) (s as Map)['device']],
      ['telefon', 'laptop'],
    );

    final (logout, _) = await call('POST', '/api/auth/logout', token: access);
    expect(logout.statusCode, 204);
    final (after, _) = await call('GET', '/api/projects', token: access);
    expect(after.statusCode, 401);
  });

  test('reset hasła wylogowuje wszystkie urządzenia', () async {
    final tokens = await login();
    await call(
      'POST',
      '/api/auth/password-reset',
      body: {'email': 'ala@example.com'},
    );
    await call(
      'POST',
      '/api/auth/password-reset/confirm',
      body: {'token': tokenFrom(mailer), 'password': 'zupełnie nowe hasło'},
    );
    final (response, _) = await call(
      'GET',
      '/api/projects',
      token: tokens['accessToken'] as String,
    );
    expect(response.statusCode, 401);
  });
}
