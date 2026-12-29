// Plik: packages/taskboard_server/test/auth_api_test.dart
import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'accounts_test.dart' show tokenFrom;
import 'helpers.dart';

void main() {
  late MemoryMailer mailer;
  late Handler handler;

  setUp(() {
    mailer = MemoryMailer();
    handler = testHandler(mailer: mailer);
  });

  Future<(int, String)> post(String path, Map<String, Object?> body) async {
    final response = await handler(
      Request(
        'POST',
        Uri.parse('http://localhost/api/auth/$path'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode(body),
      ),
    );
    return (response.statusCode, await response.readAsString());
  }

  const credentials = {'email': 'ola@example.com', 'password': 'hasło Oli 123'};

  test('rejestracja: ta sama odpowiedź dla nowego i zajętego adresu', () async {
    final first = await post('register', credentials);
    final second = await post('register', credentials);
    expect(first.$1, 202);
    expect(second, first);
    expect(mailer.sent.map((e) => e.subject), [
      'Potwierdź adres e-mail',
      'Próba rejestracji',
    ]);
  });

  test('za krótkie hasło i zły e-mail to 422 z polami', () async {
    final (status, body) = await post('register', {
      'email': 'to-nie-email',
      'password': 'krótkie',
    });
    expect(status, 422);
    final fields = [
      for (final e in (jsonDecode(body) as Map)['errors'] as List)
        (e as Map)['field'],
    ];
    expect(fields, ['email', 'password']);
  });

  test('weryfikacja e-maila: 204, a ponownie 400', () async {
    await post('register', credentials);
    final token = tokenFrom(mailer);
    expect((await post('verify-email', {'token': token})).$1, 204);
    expect((await post('verify-email', {'token': token})).$1, 400);
  });

  test('reset hasła: 202 zawsze, potwierdzenie z nowym hasłem', () async {
    await post('register', credentials);
    expect(
      (await post('password-reset', {'email': 'nikt@example.com'})).$1,
      202,
    );
    expect(
      (await post('password-reset', {'email': 'ola@example.com'})).$1,
      202,
    );
    final token = tokenFrom(mailer);
    expect(
      (await post('password-reset/confirm', {'token': token})).$1,
      422, // brak hasła
    );
    expect(
      (await post('password-reset/confirm', {
        'token': token,
        'password': 'nowe hasło Oli',
      })).$1,
      204,
    );
  });
}
